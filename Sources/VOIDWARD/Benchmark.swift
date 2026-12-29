import MetalKit

let windowBenchmark = CommandLine.arguments.contains("--window-benchmark")
let sustainedWindowBenchmark = windowBenchmark && CommandLine.arguments.contains("--sustained")
// Opt-in workload, separate from the historical 256-hostile comparison.
let fleetBenchmark = windowBenchmark && CommandLine.arguments.contains("--fleet-stress")
let benchmarkDrawableSize = CGSize(width:3174,height:1822)
let benchmarkAlphaLayer = windowBenchmark && CommandLine.arguments.contains("--benchmark-alpha-layer")

extension Session {
    func beginWindowBenchmark(_ trace:WindowFrameTrace) {
        setlinebuf(stdout)
        prefs = Preferences()
        prefs.stats = true
        print("VOIDWARD benchmark PID \(ProcessInfo.processInfo.processIdentifier)")
        if fleetBenchmark {
            let preset: GraphicsPreset = CommandLine.arguments.contains("--ultra") ? .ultra : .performance
            guard !sustainedWindowBenchmark, preset != .ultra || supportsRTMSAA else {
                print("Fleet stress runs separately from --sustained. Ultra requires Metal RT and 4× MSAA.")
                exit(1)
            }
            prefs.apply(preset)
            print("Fleet stress · \(preset.rawValue) · adaptive target \(prefs.renderPercent)%")
        } else {
            prefs.tier = rt && !CommandLine.arguments.contains("--high") ? 3 : 2
            prefs.graphics.msaa = supportsRTMSAA && prefs.tier == 3
            prefs.graphics.adaptive = false
        }
        print("Target \(prefs.fps) Hz, main display max \(NSScreen.main?.maximumFramesPerSecond ?? 0) Hz")
        let sustained = sustainedWindowBenchmark
        if sustained && (prefs.tier != 3 || !prefs.graphics.msaa) {
            print("The sustained run requires Metal RT and 4× MSAA.")
            exit(1)
        }
        let g = Game(Mission(endless:true,blitz:true,benchmarkFleet:!fleetBenchmark))
        let saturation = fleetBenchmark || CommandLine.arguments.contains("--saturation")
        let stress = saturation || CommandLine.arguments.contains("--stress")
        let count = saturation ? buildLimit : stress ? 64 : 48
        g.wave = stress ? 150 : 90; g.plan(); g.credits = 90000; g.reactor = stress ? 92 : 42
        for j in 0..<count {
            let radius = saturation ? Float(142+71*(j%4)) : Float(120+50*(j%4))
            // Retain the original 15-platform mix for A/B presentation runs.
            g.build(j%(stress ? terminusWeapon : 12),polar(radius,Float(j)*tau/Float(count)))
        }
        if stress && !sustained && !fleetBenchmark { speed = 2 }
        if sustained {
            // Repeat the real late-wave formation before the last ships die,
            // so the full measurement contains combat across multiple fleets.
            let formation = g.orders
            let cadence = (formation.last?.time ?? 20)+0.5
            g.orders = (0..<Int(ceil(130/Double(cadence)))).flatMap { rotation in
                formation.map { next in
                    let position = polar(length(next.p),angle(next.p)+Float(rotation)*0.42)
                    return Order(time:next.time+Float(rotation)*cadence,kind:next.kind,p:position,
                                 elite:next.elite,boss:next.boss,asteroid:next.asteroid)
                }
            }
        }
        print("\(tiers[prefs.tier]) MSAA \(prefs.graphics.msaa) wave \(g.wave), \(g.towers.count) platforms, \(Int(speed))×")
        g.hull = sustained || fleetBenchmark ? 2_000_000 : 90_000
        g.maxHull = g.hull
        g.start()
        if fleetBenchmark {
            // Overlap two wave-150 formations, keeping a single capital.
            // Seed once before Simulation takes ownership. Combat then runs
            // normally, including movement, targeting, deaths and shield hits.
            for j in 0..<3072 {
                let order = g.orders[j % g.orders.count]
                if j < g.orders.count {
                    g.spawn(order)
                } else if order.boss == nil {
                    // Offset the second group so each ship occupies its own position.
                    let p = polar(length(order.p),angle(order.p)+0.42)
                    g.spawn(Order(time:0,kind:order.kind,p:p,elite:order.elite,asteroid:order.asteroid))
                }
            }
            g.cursor = g.orders.count
            print("Initial fleet \(g.enemies.count) including subsystems")
        }
        game = g
        let duration = sustained ? 120.0 : (fleetBenchmark ? 30.0 : 9.0)
        let warmup = sustained || fleetBenchmark ? 5.0 : 2.0
        DispatchQueue.main.asyncAfter(deadline:.now()+warmup) {
            let startCombat = self.simulation.snapshot()?.elapsed ?? 0
            let wallStart = Date()
            let start = CACurrentMediaTime()
            print("Measuring \(Int(duration)) seconds after \(Int(warmup)) seconds of warm-up")
            DispatchQueue.main.asyncAfter(deadline:.now()+duration+0.12) {
                let measured = trace.printSummary(in:start...(start+duration),startedAt:wallStart, fps:self.prefs.fps)
                let end = self.simulation.snapshot()
                let combat = (end?.elapsed ?? 0)-startCombat
                if let end {
                    print("End state \(end.phase.rawValue) | hull \(Int(end.hull)) | active battle time \(combat) s")
                }
                if (sustained || fleetBenchmark) && (self.stopped || end?.phase != .battle || combat < Float(duration - 0.5)) {
                    print("Invalid benchmark. Combat must remain active for the full measurement.")
                    exit(2)
                }
                if measured < duration-0.5 {
                    print("Invalid benchmark. Presentation intervals must cover the measurement window.")
                    exit(2)
                }
                var usage = rusage()
                if getrusage(RUSAGE_SELF,&usage) == 0 {
                    print(String(format:"Process peak resident size %.1f MiB",Double(usage.ru_maxrss)/1048576))
                }
                NSApp.terminate(nil)
            }
        }
    }
}


// Exercise the live update/encoding path and periodic saves on a crowded wave.
// The window compositor and SwiftUI layout are deliberately excluded.
func benchmark(_ device: MTLDevice) throws {
    let s = Session(), renderer = try Renderer(device,s)
    s.bounds = V(1380,792)
    let w = 2760, h = 1584
    let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
    desc.usage = .renderTarget; desc.storageMode = .private
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = device.makeTexture(descriptor:desc)
    pass.colorAttachments[0].storeAction = .store
    desc.pixelFormat = .depth32Float
    pass.depthAttachment.texture = device.makeTexture(descriptor:desc)
    pass.depthAttachment.loadAction = .clear; pass.depthAttachment.clearDepth = 1
    for tier in [2,3] where tier == 2 || s.rt {
        s.prefs.tier = tier
        let g = Game(Mission(endless:true,blitz:true,benchmarkFleet:true))
        g.wave = 90; g.plan(); g.credits = 90000; g.reactor = 42
        for j in 0..<48 {
            let radius = Float(120 + 50*(j%4))
            g.build(j%8,polar(radius,Float(j)*tau/48))
        }
        g.hull = 90000; g.maxHull = g.hull
        s.game = g; s.speed = 3; g.start()
        var cpu = [Double](), gpu = [Double](), saves = [Double]()
        var peak = 0
        for i in 0..<600 {
            try autoreleasepool {
                let start = CACurrentMediaTime()
                for _ in 0..<3 { g.step(1.0/120) }
                s.clock += 1.0/120
                let cmd = renderer.queue.makeCommandBuffer()!
                renderer.encode(cmd,pass)
                cmd.commit()
                cpu.append((CACurrentMediaTime()-start)*1000)
                peak = max(peak,g.enemies.count)
                if i%30 == 0 {
                    let a = CACurrentMediaTime()
                    s.save()
                    saves.append((CACurrentMediaTime()-a)*1000)
                }
                cmd.waitUntilCompleted()
                if let error = cmd.error { throw error }
                gpu.append((cmd.gpuEndTime-cmd.gpuStartTime)*1000)
            }
        }
        s.flushSaves()
        func report(_ a:[Double]) -> String {
            let sorted = a.sorted()
            return [50,95,99,100].map { String(format:"%.2f",sorted[min(a.count-1,a.count*$0/100)]) }.joined(separator:"/")
        }
        print("\(tiers[tier]) 120 Hz simulation, 2760×1584, \(peak) ships, \(g.towers.count) platforms. p50/p95/p99/max ms   CPU \(report(cpu))   GPU \(report(gpu))   save caller \(report(saves))")
    }
}
