import MetalKit
import simd

struct Camera {
    var screen, view: V4
    // cos(pitch), sin(pitch) for the orthographic view rotation.
    var pitch = V(1,0)
    var paint = V4(repeating:1), core = V4(repeating:1)
}
struct Instance {
    var transform, pose: V4
}
// Mirrored by Energy in Shaders.swift. One draw for translucent shield
// sectors and finite-width shot segments, with depth tests but no writes.
struct Energy {
    let anchor, shape, color: V4
}
struct Sprite {
    var rect, color, style: V4
}

struct SceneInput {
    let bounds, cursor: V
    let camera: BattlefieldCamera
    let selectedID, tool: Int?
    let moving: Bool
    let stationFrame: Int
    let prefs: Preferences

    init(_ session: Session) {
        bounds = session.bounds; camera = session.camera; cursor = session.cursor
        selectedID = session.selected?.id; tool = session.tool
        moving = session.moving; stationFrame = session.draft.frame; prefs = session.prefs
    }
}

private struct DisplayInput {
    let scene: SceneInput
    let skyScale: Float
    let resizing: Bool
    let samples, fps: Int
    let title: Bool
}

struct RenderScene {
    let camera: Camera
    let units: [[Instance]]
    let energy: [Energy]
    let sprites, rings, groundMarks: [Sprite]
    let skyScale: Float
    let resizing: Bool
    let tier: Int
    let measure: Bool
    let steps: Int
}

final class Renderer {
    let device: MTLDevice, queue: MTLCommandQueue, state: Session
    let surface, sky, background, ink, overlay, flux: MTLRenderPipelineState
    var smoothSurface, smoothBackground, smoothInk, smoothFlux, smoothRT: MTLRenderPipelineState?
    var budget = ResolutionBudget()
    let presentations = FrameTimings()
    let benchmarkTrace = windowBenchmark ? WindowFrameTrace() : nil
    var skyScale: Float = 2
    var resizing = false

    var traced: MTLRenderPipelineState?
    var structures = [MTLAccelerationStructure]()
    let depth, readDepth: MTLDepthStencilState
    private struct MeshBuffers {
        let vertices, indices: MTLBuffer
        let indexType: MTLIndexType
        let count: Int
    }
    private var meshes = [MeshBuffers]()
    var scenery: MTLTexture?, skyKey = V4.zero
    var last = 0.0, sample = 0.0, frameCount = 0
    var camera = Camera(screen:.zero,view:.zero)
    let uploads = UploadPool()
    var sprites = [Sprite](), rings = [Sprite](), groundMarks = [Sprite]()
    var energy = [Energy]()
    var traverse = Traverse()
    var fleetMarks = FleetMarks()
    var units = [[Instance]](repeating:[],count:Model.count)

    init(_ d: MTLDevice,_ s: Session, allowRT: Bool = true) throws {
        device = d; state = s; queue = d.makeCommandQueue()!
        let lib = try d.makeLibrary(source:shaderSource,options:nil)
        func pipeline(_ vertex:String,_ fragment:String,_ library:MTLLibrary, depth:Bool = true, samples:Int = 1) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.rasterSampleCount = samples
            desc.vertexFunction = library.makeFunction(name:vertex)
            desc.fragmentFunction = library.makeFunction(name:fragment)
            let color = desc.colorAttachments[0]!
            color.pixelFormat = .bgra8Unorm
            if depth { desc.depthAttachmentPixelFormat = .depth32Float }
            if fragment == "ink" || fragment == "radiance" {
                color.isBlendingEnabled = true
                color.sourceRGBBlendFactor = .sourceAlpha
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
                color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            return try d.makeRenderPipelineState(descriptor:desc)
        }
        sky = try pipeline("full","cosmos",lib,depth:false)
        background = try pipeline("full","backdrop",lib)
        ink = try pipeline("sprites","ink",lib)
        overlay = try pipeline("sprites","ink",lib,depth:false)
        flux = try pipeline("energy","radiance",lib)
        surface = try pipeline("geometry","metalSurface",lib)
        let z = MTLDepthStencilDescriptor()
        z.isDepthWriteEnabled = true; z.depthCompareFunction = .less
        depth = d.makeDepthStencilState(descriptor:z)!
        z.isDepthWriteEnabled = false
        readDepth = d.makeDepthStencilState(descriptor:z)!
        s.deviceName = d.name
        if d.supportsTextureSampleCount(4) {
            smoothSurface = try? pipeline("geometry","metalSurface",lib,samples:4)
            smoothBackground = try? pipeline("full","backdrop",lib,samples:4)
            smoothInk = try? pipeline("sprites","ink",lib,samples:4)
            smoothFlux = try? pipeline("energy","radiance",lib,samples:4)
            s.msaa = smoothFlux != nil && smoothSurface != nil && smoothInk != nil && smoothBackground != nil
        }
        for i in units.indices {
            var m = Model.mesh(at:i)
            if (Model.weaponsStart..<Model.capitalsStart).contains(i) || i > Model.bearing {
                m.balanceEmitters()
            }
            // Small hulls repeat thousands of times. Keep the full index
            // range for large structures such as the station reactor.
            let compact = m.vertices.count <= Int(UInt16.max)+1
            let indexBuffer: MTLBuffer?
            if compact {
                let local = m.indices.map(UInt16.init)
                indexBuffer = d.makeBuffer(bytes:local,length:local.count*MemoryLayout<UInt16>.stride)
            } else {
                indexBuffer = d.makeBuffer(bytes:m.indices,length:m.indices.count*MemoryLayout<UInt32>.stride)
            }
            guard let vertices = d.makeBuffer(bytes:m.vertices,length:m.vertices.count*MemoryLayout<Vertex>.stride),
                  let indices = indexBuffer else {
                throw CocoaError(.fileWriteOutOfSpace)
            }
            meshes.append(MeshBuffers(vertices:vertices,indices:indices,
                                      indexType:compact ? .uint16 : .uint32,count:m.indices.count))
        }
        if allowRT && d.supportsRaytracing && d.supportsRaytracingFromRender {
            do {
                let rt = try d.makeLibrary(source:"#define USE_RT 1\n"+shaderSource,options:nil)
                traced = try pipeline("geometry","tracedSurface",rt)
                if s.msaa { smoothRT = try? pipeline("geometry","tracedSurface",rt,samples:4) }
                buildStructures()
                s.rt = structures.count == Model.rayTraceable.count
                s.supportsRTMSAA = s.rt && smoothRT != nil
            } catch { NSLog("RT unavailable: %@",String(describing:error)) }
        }
    }

    // Reuse one local-space acceleration structure per mesh. All instances
    // share it even as ships rotate and move, without a per-frame rebuild.
    func buildStructures() {
        guard let command = queue.makeCommandBuffer(),
              let encoder = command.makeAccelerationStructureCommandEncoder() else { return }
        var built = [MTLAccelerationStructure]()
        // Everything from the deck onwards is raster-only in every view.
        for mesh in meshes[Model.rayTraceable] {
            let geo = MTLAccelerationStructureTriangleGeometryDescriptor()
            geo.vertexBuffer = mesh.vertices; geo.vertexStride = MemoryLayout<Vertex>.stride
            geo.indexBuffer = mesh.indices; geo.indexType = mesh.indexType
            geo.vertexFormat = .float3; geo.triangleCount = mesh.count/3; geo.opaque = true
            let desc = MTLPrimitiveAccelerationStructureDescriptor()
            desc.geometryDescriptors = [geo]
            let sizes = device.accelerationStructureSizes(descriptor:desc)
            guard let accel = device.makeAccelerationStructure(size:sizes.accelerationStructureSize),
                  let scratch = device.makeBuffer(length:sizes.buildScratchBufferSize,options:.storageModePrivate) else { break }
            encoder.build(accelerationStructure:accel,descriptor:desc,scratchBuffer:scratch,scratchBufferOffset:0)
            built.append(accel)
        }
        encoder.endEncoding(); command.commit(); command.waitUntilCompleted()
        if command.status == .completed && built.count == Model.rayTraceable.count { structures = built }
    }

    // The main thread publishes only viewport and settings. The Metal thread
    // steps the simulation and encodes the same frame before presenting it.
    private let inputLock = NSLock()
    private var displayInput: DisplayInput?
    private var latestGPUTime = 0.0
    private let encodingLock = NSLock()
    private var previousTarget = 0.0
    private var animationStart: Double?

    func prepare(view: GameView, backing: CGFloat, fps: Int) {
        let now = CACurrentMediaTime()
        let dt = last == 0 ? 0 : min(max(now-last,0),0.1)
        last = now
        let s = state
        s.bounds = V(Float(view.bounds.width),Float(view.bounds.height))
        guard s.bounds.x >= 400, s.bounds.y >= 300 else { return }
        s.tickUI(dt)
        frameCount += 1
        let prefs = s.prefs, graphics = prefs.graphics
        let maximum = prefs.renderPercent
        if budget.maximum != maximum || !graphics.adaptive { budget.reset(maximum) }
        // The rotating title exposes subpixel edges even at idle. Keep its
        // sampling independent of the combat resolution controller.
        let title = s.game == nil && !windowBenchmark
        let antialias = title ? inputLock.withLock { !titleMSAAFailed } : graphics.msaa
        let samples = s.supportsMSAA && antialias ? 4 : 1
        let resizing = view.inLiveResize
        let cap = sqrt((samples == 4 ? 12000000.0 : 24000000.0)/(view.bounds.width*view.bounds.height))
        let scale = min(cap,backing*CGFloat(title ? max(100,maximum) : budget.percent)/100)
        let size = sustainedWindowBenchmark ? benchmarkDrawableSize : CGSize(width:round(view.bounds.width*scale),height:round(view.bounds.height*scale))
        if view.metalLayer.drawableSize != size { view.metalLayer.drawableSize = size }
        if !title && graphics.adaptive && !s.stopped && !resizing && frameCount%6 == 0 {
            let gpu = inputLock.withLock { latestGPUTime }
            budget.observe(gpu*Double(fps))
        }
        if now-sample >= 1 {
            let timings = presentations.take()
            if let stats = timings {
                s.frameMS = stats.p95; s.fps = stats.fps; s.freshFPS = stats.freshFPS
                if !title && graphics.adaptive && !s.stopped && !resizing {
                    budget.presentation(p95MS:stats.p95,presentedFPS:stats.fps,targetFPS:fps)
                }
            }
            s.renderSize = "\(Int(size.width))×\(Int(size.height))"
            if windowBenchmark && sample > 0, let timings {
                print("Metal allocations \(device.currentAllocatedSize/1048576) MiB")
                print("Window \(s.renderSize) | \(timings.fps) presented FPS | \(timings.freshFPS) fresh FPS | p99 \(timings.p99) ms | \(s.game?.enemies.count ?? 0) ships")
            }
            sample = now; frameCount = 0
        }
        let input = DisplayInput(scene:SceneInput(s),skyScale:Float(backing),resizing:resizing,samples:samples,fps:fps,title:title)
        inputLock.withLock { displayInput = input }
    }

    func draw(_ drawable: CAMetalDrawable, target: Double, traceIndex index: Int?) {
        let trace = benchmarkTrace
        encodingLock.lock()
        defer { encodingLock.unlock() }
        guard let input = inputLock.withLock({ displayInput }),
              let pass = renderPass(for: drawable.texture, samples: input.samples, title: input.title),
              let command = queue.makeCommandBuffer() else { drawable.present(); return }
        let delta = previousTarget == 0 ? 1/Double(input.fps) : target - previousTarget
        previousTarget = target
        if animationStart == nil { animationStart = target }
        let animationTime = target-(animationStart ?? target)
        let prefs = input.scene.prefs
        var stepCount = 0
        var ships = 0
        let started = index == nil ? 0 : CACurrentMediaTime()
        var stepped = 0.0
        state.simulation.advance(delta) { game, frame in
            if index != nil { stepped = CACurrentMediaTime() }
            compose(input.scene,game:game,clock:animationTime,blend:frame.blend)
            stepCount = frame.steps
            ships = game?.enemies.count ?? 0
        }
        let scene = RenderScene(camera:camera,units:units,energy:energy,sprites:sprites,rings:rings,groundMarks:groundMarks,
                                skyScale:input.skyScale,resizing:input.resizing,tier:prefs.tier,
                                measure:prefs.stats || prefs.graphics.adaptive,steps:stepCount)
        let composed = index == nil ? 0 : CACurrentMediaTime()
        encode(scene, command, pass)
        if scene.measure {
            let steps = scene.steps, activeShips = ships
            drawable.addPresentedHandler { [presentations] in
                let time = $0.presentedTime
                if let trace, let index { trace.presented(index,time:time,steps:steps,ships:activeShips) }
                presentations.record(time,steps:steps)
            }
            if prefs.graphics.adaptive {
                command.addCompletedHandler { [weak self] buffer in
                    guard let self else { return }
                    self.inputLock.withLock { self.latestGPUTime = buffer.gpuEndTime-buffer.gpuStartTime }
                }
            }
        }
        if let trace, let index {
            command.addCompletedHandler { buffer in
                trace.completed(index,start:buffer.gpuStartTime,end:buffer.gpuEndTime)
            }
        }
        command.commit()
        let requested = index == nil ? 0 : CACurrentMediaTime()
        drawable.present()
        if let trace, let index {
            trace.submitted(index,.init(started:started,stepped:stepped,composed:composed,requested:requested))
        }
    }

    private var colourTarget: MTLTexture?
    private var titleMSAAFailed = false
    private var depthTarget: MTLTexture?

    private func renderPass(for texture: MTLTexture, samples: Int, title: Bool = false) -> MTLRenderPassDescriptor? {
        let width = texture.width, height = texture.height
        if depthTarget?.width != width || depthTarget?.height != height || depthTarget?.sampleCount != samples {
            let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:width,height:height,mipmapped:false)
            desc.storageMode = device.supportsFamily(.apple1) ? .memoryless : .private
            desc.usage = .renderTarget
            if samples == 4 { desc.textureType = .type2DMultisample; desc.sampleCount = 4 }
            depthTarget = device.makeTexture(descriptor:desc)
            desc.pixelFormat = texture.pixelFormat
            colourTarget = samples == 4 ? device.makeTexture(descriptor:desc) : nil
        }
        // A partial MSAA allocation must not leave a cached depth target
        // paired with a missing colour target for every subsequent frame.
        if samples == 4 && (depthTarget == nil || colourTarget == nil) {
            depthTarget = nil
            colourTarget = nil
            if windowBenchmark { fatalError("Could not allocate benchmark MSAA targets") }
            if title {
                inputLock.withLock { titleMSAAFailed = true }
                return renderPass(for:texture,samples:1)
            }
            DispatchQueue.main.async { [weak state] in
                state?.prefs.graphics.msaa = false
                state?.tell("4× MSAA unavailable at this resolution")
            }
            return renderPass(for:texture,samples:1)
        }
        guard let depthTarget else { return nil }
        let pass = MTLRenderPassDescriptor()
        let colour = pass.colorAttachments[0]!
        colour.texture = samples == 4 ? colourTarget : texture
        colour.resolveTexture = samples == 4 ? texture : nil
        colour.loadAction = .dontCare
        colour.storeAction = samples == 4 ? .multisampleResolve : .store
        pass.depthAttachment.texture = depthTarget
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        return pass
    }

    // Offscreen callers do not start a display link.
    func encode(_ command: MTLCommandBuffer,_ pass: MTLRenderPassDescriptor) {
        compose(SceneInput(state),game:state.game,clock:state.clock,blend:1)
        encode(RenderScene(camera: camera, units: units, energy: energy, sprites: sprites, rings: rings, groundMarks: groundMarks,
                           skyScale: skyScale, resizing: resizing, tier: state.prefs.tier,
                           measure: false, steps: 0), command, pass)
    }

    private func encode(_ scene:RenderScene,_ command: MTLCommandBuffer,_ pass: MTLRenderPassDescriptor) {
        var camera = scene.camera
        let smooth = pass.colorAttachments[0].texture?.sampleCount == 4
        // Cache the undimmed sky at display resolution. Resize and tier changes
        // can reuse it without re-running the procedural noise pass every frame.
        let factor = min(scene.skyScale * [0.5,0.75,1][Int(camera.screen.w)],4096/max(camera.screen.x,camera.screen.y))
        let key = V4(round(camera.screen.x*factor),round(camera.screen.y*factor),camera.screen.w,camera.view.w)
        if scenery == nil || (!scene.resizing && skyKey != key) {
            let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:Int(key.x),height:Int(key.y),mipmapped:false)
            desc.usage = [.renderTarget,.shaderRead]; desc.storageMode = .private
            scenery = device.makeTexture(descriptor:desc)
            guard let scenery else { return }
            let capture = MTLRenderPassDescriptor()
            capture.colorAttachments[0].texture = scenery; capture.colorAttachments[0].storeAction = .store
            guard let enc = command.makeRenderCommandEncoder(descriptor:capture) else { return }
            enc.setRenderPipelineState(sky)
            enc.setFragmentBytes(&camera,length:MemoryLayout<Camera>.stride,index:0)
            enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            enc.endEncoding(); skyKey = key
        }
        guard var enc = command.makeRenderCommandEncoder(descriptor:pass) else { return }
        enc.setRenderPipelineState(smooth ? smoothBackground! : background)
        enc.setFragmentTexture(scenery,index:0)
        enc.setFragmentBytes(&camera,length:MemoryLayout<Camera>.stride,index:0)
        enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        enc.setVertexBytes(&camera,length:MemoryLayout<Camera>.stride,index:0)
        enc.setDepthStencilState(depth)
        enc.setFrontFacing(.clockwise); enc.setCullMode(.back)
        let rayTracing = scene.tier == 3
        var currentPipeline: MTLRenderPipelineState?
        for i in scene.units.indices where !scene.units[i].isEmpty {
            // On tilted boards, spend ray queries on the hub and capitals.
            // The deck and ordinary fleets use the same lit raster material.
            let prominent = i == Model.hub || (Model.capitalsStart..<Model.rock).contains(i)
            let pipeline: MTLRenderPipelineState
            if rayTracing, camera.pitch.y == 0 || prominent,
               let traced = smooth ? smoothRT : traced, structures.indices.contains(i) {
                pipeline = traced
                enc.setFragmentAccelerationStructure(structures[i],bufferIndex:1)
            } else {
                pipeline = smooth ? smoothSurface! : surface
            }
            if pipeline !== currentPipeline {
                enc.setRenderPipelineState(pipeline)
                currentPipeline = pipeline
            }
            let mesh = meshes[i]
            enc.setVertexBuffer(mesh.vertices,offset:0,index:1)
            draw(scene.units[i],mesh.count,2,enc,command,mesh:mesh)
        }
        enc.setCullMode(.none)
        enc.setDepthStencilState(readDepth)
        if !scene.groundMarks.isEmpty {
            enc.setRenderPipelineState(smooth ? smoothInk! : ink)
            draw(scene.groundMarks,4,1,enc,command,primitive:.triangleStrip)
        }
        if !scene.energy.isEmpty {
            enc.setRenderPipelineState(smooth ? smoothFlux! : flux)
            draw(scene.energy,2*(16+1),1,enc,command,primitive:.triangleStrip)
        }

        // The remaining sprites use analytical coverage and never read depth.
        // Blend once per pixel in crowded MSAA frames. Small scenes stay on
        // tile to avoid an extra store/load for just a few lights.
        if smooth, scene.sprites.count + scene.rings.count > 512,
           let target = pass.colorAttachments[0].resolveTexture {
            enc.endEncoding()
            let post = MTLRenderPassDescriptor()
            post.colorAttachments[0].texture = target
            post.colorAttachments[0].loadAction = .load
            post.colorAttachments[0].storeAction = .store
            guard let next = command.makeRenderCommandEncoder(descriptor:post) else { return }
            enc = next
            enc.setRenderPipelineState(overlay)
            enc.setVertexBytes(&camera,length:MemoryLayout<Camera>.stride,index:0)
        } else {
            enc.setDepthStencilState(nil)
            enc.setRenderPipelineState(smooth ? smoothInk! : ink)
        }
        if !scene.rings.isEmpty {
            draw(scene.rings,2*(32+1),1,enc,command,primitive:.triangleStrip)
        }
        if !scene.sprites.isEmpty { draw(scene.sprites,4,1,enc,command,primitive:.triangleStrip) }
        enc.endEncoding()
    }
    // Metal's transient byte bindings are limited to 4 KiB per call.
    private func draw<T>(_ items:[T],_ count:Int,_ index:Int,_ enc:MTLRenderCommandEncoder,_ command:MTLCommandBuffer, mesh:MeshBuffers? = nil,
                         primitive: MTLPrimitiveType = .triangle) {
        func render(_ instances:Int) {
            if let mesh {
                enc.drawIndexedPrimitives(type:.triangle,indexCount:count,indexType:mesh.indexType,
                                          indexBuffer:mesh.indices,indexBufferOffset:0,instanceCount:instances)
            } else {
                enc.drawPrimitives(type:primitive,vertexStart:0,vertexCount:count,instanceCount:instances)
            }
        }
        let stride = MemoryLayout<T>.stride
        items.withUnsafeBytes { data in
            if data.count > 4096, let buffer = uploads.acquire(device,data.count) {
                buffer.contents().copyMemory(from:data.baseAddress!,byteCount:data.count)
                enc.setVertexBuffer(buffer,offset:0,index:index)
                render(items.count)
                command.addCompletedHandler { [uploads] _ in uploads.recycle(buffer) }
                return
            }
            var offset = 0
            while offset < items.count {
                let n = min(items.count-offset,4096/stride)
                enc.setVertexBytes(data.baseAddress!+offset*stride,length:n*stride,index:index)
                render(n)
                offset += n
            }
        }
    }
}

// Recycle only completed GPU uploads. Keeping the queue bounded avoids
// waiting for a previous frame on the render thread during a burst of effects.
final class UploadPool {
    private let lock = NSLock()
    // Dense fleets request 13 large uploads in a single frame. Leave
    // room for growth and keep larger slots for sprite and shield batches.
    private let capacity = 20
    private var available = [MTLBuffer]()
    func acquire(_ device: MTLDevice,_ bytes:Int) -> MTLBuffer? {
        let cached: MTLBuffer? = lock.withLock {
            var best: Int?
            var smallest = Int.max
            for (index,buffer) in available.enumerated() where buffer.length >= bytes && buffer.length < smallest {
                best = index
                smallest = buffer.length
            }
            guard let best else { return nil }
            return available.remove(at:best)
        }
        return cached ?? device.makeBuffer(length:max(65536,bytes*2),options:.storageModeShared)
    }
    func recycle(_ buffer:MTLBuffer) {
        lock.withLock {
            if available.count < capacity { available.append(buffer) }
            else if let i = available.firstIndex(where:{ $0.length < buffer.length }) { available[i] = buffer }
        }
    }
}

// Report intervals for frames that actually reached the screen, including
// any missed display deadlines. Callbacks may arrive on Metal worker threads.
final class FrameTimings {
    private struct Interval {
        let seconds: Double
        let steps: Int
    }
    private let lock = NSLock()
    private var intervals = [Interval]()
    private var previous = 0.0
    private var previousSteps = 0
    func record(_ timestamp:Double, steps:Int) {
        lock.withLock {
            guard timestamp > previous else { return }
            if previous > 0 {
                let interval = Interval(seconds:timestamp-previous,steps:max(0,steps-previousSteps))
                intervals.append(interval)
            }
            previousSteps = steps
            previous = timestamp
        }
    }

    func take() -> (fps:Int,freshFPS:Int,p95:Double,p99:Double)? {
        lock.withLock {
            guard !intervals.isEmpty else { return nil }
            defer { intervals.removeAll(keepingCapacity:true) }
            let sorted = intervals.map(\.seconds).sorted()
            let duration = sorted.reduce(0,+)
            let fps = Int((Double(sorted.count)/duration).rounded())
            let fresh = intervals.filter { $0.steps > 0 }.count
            let freshFPS = Int((Double(fresh)/duration).rounded())
            return (fps,freshFPS,sorted[sorted.count*95/100]*1000,sorted[sorted.count*99/100]*1000)
        }
    }
}
