import MetalKit

private func checkGuide() {
    let icons = weapons.indices.map(Symbol.weapon) + powers.indices.map(Symbol.power)
        + hulls.indices.map(Symbol.ship) + bosses.indices.map(Symbol.boss)
        + tech.indices.map(Symbol.research) + relics.indices.map(Symbol.module)
    for icon in icons { precondition(!icon.drawing.isEmpty) }
    let s = Session(), g = Game(Mission())
    s.game = g; s.pointerInside = true
    let p = V(152,0)
    s.pointer = s.camera.screen(p)
    g.build(0,p)
    s.guide.inspect(s)
    precondition(s.guide.current?.symbol == .weapon(0))
    let tip = Explanation(.power(0),powers[0],g.powerInfo(0))
    s.guide.hover(tip,true)
    g.enemies = [Ship(12,12,p,1)]
    s.guide.inspect(s)
    precondition(s.guide.current == tip)
    s.guide.hover(tip,false)
    precondition(s.guide.current?.symbol == .ship(12))
    s.pointerInside = false
    s.guide.inspect(s)
    precondition(s.guide.current == nil)
    print("Verified \(icons.count) gameplay glyphs and hover selection")
}

private func checkInteraction() {
    let session = Session()
    session.canSave = false
    for view in BattleView.allCases {
        session.battleView = view
        session.game = Game(Mission())
        session.home()
        session.pointer = session.camera.screen(V(185,-117))
        let anchor = session.cursor
        session.magnify(0.45)
        precondition(distance(anchor,session.cursor) < 0.001)
        session.tool = 0
        session.click(repeatBuild:false)
        let tower = session.game!.towers[0]
        precondition(distance(anchor,tower.pos) < 0.001)
        session.click(repeatBuild:false)
        precondition(session.selected?.id == tower.id)
        session.clear()
        session.pointer = session.camera.screen(session.camera.overlayAnchor(anchor,height:17))
        session.pointerInside = true
        session.guide.inspect(session)
        precondition(session.guide.current?.symbol == .weapon(0))
        session.click(repeatBuild:false)
        precondition(session.selected?.id == tower.id)
        session.pointer = session.camera.screen(anchor)
        session.change(save:false) { game in
            game.enemies.append(Ship(game.nextID(),0,anchor,1))
        }
        session.click(repeatBuild:false)
        precondition(session.game?.focus == session.game?.enemies.first?.id)
        session.tool = 0
        session.prefs.snap = true
        session.pointer = session.camera.screen(V(0,197))
        precondition(distance(session.cursor,V(0,200)) < 0.001)
        session.click(repeatBuild:true)
        precondition(session.tool == 0 && session.game?.towers.count == 2)
        session.prefs.snap = false
        session.clear()
    }
    print("Verified zoom anchor, build, selection and focus")
}

// The tower at (142,0) is submitted before the deck. Read depth back to
// verify that it wins at the clicked point, even with the camera pitched.
private func checkDepth(_ renderer: Renderer, _ texture: MTLTexture, _ camera: BattlefieldCamera) throws {
    let stride = texture.width * MemoryLayout<Float>.stride
    let buffer = renderer.device.makeBuffer(length:stride*texture.height,options:.storageModeShared)!
    let command = renderer.queue.makeCommandBuffer()!
    let blit = command.makeBlitCommandEncoder()!
    blit.copy(from:texture,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(),
              sourceSize:MTLSize(width:texture.width,height:texture.height,depth:1),
              to:buffer,destinationOffset:0,destinationBytesPerRow:stride,destinationBytesPerImage:stride*texture.height)
    blit.endEncoding()
    command.commit()
    command.waitUntilCompleted()
    if let error = command.error { throw error }
    func depth(_ point: V) -> Float {
        let p = camera.screen(point)
        return buffer.contents().load(fromByteOffset:Int(p.y)*stride+Int(p.x)*4,as:Float.self)
    }
    let deck = depth(V(101,0))
    if camera.sine == 0 {
        precondition(deck == 1)
    } else {
        precondition(deck > 0.5 && deck < 0.51)
        precondition(depth(V(0,100)) < deck && depth(V(0,-100)) > deck)
    }
    precondition(depth(V(142,0)) < deck)
}

// Exercise the same display-thread scene builder without changing any run.
private func checkCombatAssets(_ renderer: Renderer) {
    let s = Session()
    s.bounds = V(1280,800)
    s.prefs.reduced = false
    s.prefs.tier = 2
    s.prefs.graphics.sparks = 4
    s.battleView = .oblique
    let g = Game(Mission())
    for kind in weapons.indices {
        let tower = Platform(g.nextID(),kind,polar(156,Float(kind)*tau/Float(weapons.count)))
        g.towers.append(tower)
    }
    for kind in hulls.indices {
        let p = polar(215,Float(kind)*tau/Float(hulls.count))
        g.enemies.append(Ship(g.nextID(),kind,p,1))
    }
    for kind in capitalTypes.indices {
        g.spawn(Order(time:0,kind:7,p:polar(320,Float(kind)*tau/Float(capitalTypes.count)),elite:true,boss:kind))
    }
    let tower = g.towers[0], ship = g.enemies[0]
    ship.previous -= V(8,0)
    let input = SceneInput(s)
    renderer.compose(input,game:g,clock:0,blend:0.25)
    for k in weapons.indices { precondition(renderer.units[Model.weaponsStart+k].count == 1) }
    for k in hulls.indices { precondition(renderer.units[Model.shipsStart+k].count == 1) }
    for k in capitalTypes.indices { precondition(renderer.units[Model.capitalsStart+k].count == 1) }
    precondition(renderer.units[Model.subsystem].count == 4*capitalTypes.count)
    let reactors = renderer.sprites.filter { $0.style.y == 15 }
    precondition(reactors.count == capitalTypes.count && reactors.allSatisfy { $0.style.z == 0 })
    precondition(renderer.units[Model.shipsStart][0].transform.x == ship.pos.x-6)
    precondition(renderer.units[Model.bearing].count == weapons.count)
    let missile = Missile(p:V(130,76),velocity:V(0,240),aim:ship.pos,source:g.towers[5].id,target:ship.id,damage:1)
    g.missiles.append(missile)
    g.shields[0] = g.capacity(0)*0.5
    g.shields[1] = 0
    g.time = 0.03
    tower.facing = 1
    let end = tower.pos+polar(80,tower.facing)
    g.flash(tower.pos,tower.weapon.color,2,to:end,style:.pulse)
    g.flash(V(72,-98),weapons[13].color,4,to:ship.pos,style:.disc)
    g.flash(V(230,98),0xff984a,32,style:.explosion)
    let flagship = g.enemies.first { $0.boss != nil }!
    flagship.pos = V(210,0)
    flagship.delay = 0.25
    g.flash(V(140,-178),0xff557a,flagship.radius*2.6+8,life:1.1,style:.explosion)
    renderer.compose(input,game:g,clock:10,blend:1)
    precondition(renderer.sprites.contains { $0.style.y == 15 && $0.style.z > 0.7 })
    precondition(renderer.sprites.contains { $0.style.y == 16 })
    let head = renderer.units[Model.weaponsStart][0].transform
    let yaw = renderer.units[Model.bearing][0].transform.w
    precondition(head.w == tower.facing && yaw > 0 && yaw < head.w)
    precondition(distance(V(head.x,head.y),tower.pos-polar(2.6,tower.facing)) < 0.001)
    let flight = renderer.units[Model.missile][0].transform
    precondition(V(flight.x,flight.y) == missile.p && flight.w == angle(missile.velocity))
    precondition(!renderer.units[Model.shard].isEmpty && renderer.units[Model.disc].count == 1)
    let sectors = renderer.energy.filter { $0.anchor.z == 63 }
    precondition(sectors.count == 3 && abs(sectors[0].shape.y-0.37) < 0.001)
    let beam = renderer.energy.first { $0.shape.w == 0 }!
    precondition(V(beam.anchor.x,beam.anchor.y) == tower.pos)
    precondition(V(beam.shape.x,beam.shape.y) == end-tower.pos)
    renderer.compose(input,game:g,clock:20,blend:1)
    precondition(renderer.units[Model.bearing][0].transform.w == yaw)
    s.prefs.reduced = true
    renderer.compose(SceneInput(s),game:g,clock:21,blend:1)
    precondition(renderer.units[Model.shard].isEmpty && renderer.units[Model.disc].isEmpty)
    precondition(!renderer.sprites.contains { $0.style.y == 16 })
    precondition(renderer.units[Model.missile].count == 1)
    precondition(renderer.units[Model.weaponsStart][0].transform.x == tower.pos.x)
    print("Verified turret and fleet instances, interpolation, bearings, ordnance, sectors and reduced motion")
}

// At 60 Hz the renderer advances two fixed ticks per presentation. Compare
// the entire saveable game after the same combat interval at both cadences.
private func checkPresetSimulation(_ renderer: Renderer) throws {
    let initial = Game(Mission(endless:true,blitz:true))
    initial.wave = 150
    initial.plan()
    initial.credits = 90_000
    initial.reactor = 92
    for j in 0..<buildLimit {
        let p = polar(Float(142+71*(j%4)),Float(j)*tau/Float(buildLimit))
        initial.build(j%terminusWeapon,p)
    }
    initial.start()
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let expected = initial.snapshot()
    for _ in 0..<600 { expected.step(1.0/120) }
    let reference = try encoder.encode(expected)
    for preset in GraphicsPreset.allCases {
        let session = Session()
        session.bounds = V(1380,792)
        session.prefs.apply(preset)
        session.game = initial.snapshot()
        let input = SceneInput(session)
        let fps = session.prefs.fps
        for frame in 0..<(5*fps) {
            session.simulation.advance(1.0/Double(fps)) { game, timing in
                renderer.compose(input,game:game,clock:Double(frame)/Double(fps),blend:timing.blend)
            }
        }
        let result = try encoder.encode(session.simulation.snapshot()!)
        precondition(result == reference)
    }
    print("Verified identical combat state after 600 fixed steps on Performance and Ultra")
}

// Offscreen smoke test exercises the same passes and shaders as the window.
func smokeTest(_ device: MTLDevice) throws {
    checkGuide()
    checkInteraction()
    let s = Session(), r = try Renderer(device,s,allowRT:!CommandLine.arguments.contains("--high"))
    s.prefs.apply(.ultra)
    s.resolveGraphics()
    precondition(s.prefs.tier == (s.rt ? 3 : 2))
    precondition(s.prefs.graphics.msaa == s.supportsMSAA)
    s.prefs = Preferences()
    checkCombatAssets(r)
    try checkPresetSimulation(r)
    print("Device \(device.name), Metal RT \(s.rt)")
    let w = 1280, h = 800
    s.bounds = V(Float(w),Float(h))
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
    d.usage = .renderTarget
    let output = device.makeTexture(descriptor:d)!
    d.pixelFormat = .depth32Float; d.storageMode = .private
    let depth = device.makeTexture(descriptor:d)!
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = output; pass.colorAttachments[0].storeAction = .store
    pass.depthAttachment.texture = depth; pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.clearDepth = 1
    for stage in 0..<(6+BattleView.allCases.count) {
        if stage == 5 && !s.supportsRTMSAA { continue }
        let fixture = stage >= 6
        let i = fixture || (stage == 4 && !s.rt) ? 2 : min(stage,3)
        if i == 3 && !s.rt { continue }
        s.prefs.tier = i
        if stage == 5 {
            d.textureType = .type2DMultisample; d.sampleCount = 4
            pass.depthAttachment.texture = device.makeTexture(descriptor:d)
            d.pixelFormat = .bgra8Unorm
            pass.colorAttachments[0].texture = device.makeTexture(descriptor:d)
            pass.colorAttachments[0].resolveTexture = output
            pass.colorAttachments[0].storeAction = .multisampleResolve
        }
        if fixture {
            pass.colorAttachments[0].texture = output
            pass.colorAttachments[0].resolveTexture = nil
            pass.colorAttachments[0].storeAction = .store
            pass.depthAttachment.texture = depth
            pass.depthAttachment.storeAction = .store
            s.battleView = BattleView.allCases[stage-6]
            s.prefs.tint = 2
            let g = Game(Mission(endless:true))
            g.wave = 150
            g.plan()
            g.reactor = 1000
            g.credits = 90000
            for j in 0..<buildLimit {
                let p = polar(Float(142+71*(j%4)),Float(j)*tau/Float(buildLimit))
                g.build(j%weapons.count,p)
            }
            precondition(g.towers.count == buildLimit)
            g.effects.removeAll()
            s.game = g
        } else if stage != 4 {
            let g = Game(Mission(endless:stage != 5))
            g.wave = stage == 5 ? campaign.count : 45; g.plan()
            g.credits = 10000; g.reactor = 30
            for j in 0..<24 { g.build(j%terminusWeapon,polar(j%2 == 0 ? 170 : 265,Float(j)*tau/24)) }
            g.start()
            for _ in 0..<(stage == 5 ? 1290 : 1060) { g.step(1/120) }
            s.game = g
        } else { s.game = nil }
        var times = [Double]()
        for _ in 0..<12 {
            let cmd = r.queue.makeCommandBuffer()!
            r.encode(cmd,pass); cmd.commit(); cmd.waitUntilCompleted()
            if let error = cmd.error { throw error }
            times.append((cmd.gpuEndTime-cmd.gpuStartTime)*1000)
        }
        print("\(tiers[i]) \(stage == 5 ? "4× MSAA" : "") \(s.game == nil ? "title" : "combat") 1280x800 median GPU ms \(times.sorted()[6])")
        if fixture {
            try checkDepth(r,depth,s.camera)
            print("Verified \(s.battleView.rawValue) depth and placement")
        }
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bitmapFormat:[],bytesPerRow:w*4,bitsPerPixel:32)!
        output.getBytes(bitmap.bitmapData!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
        let bytes = bitmap.bitmapData!
        for j in stride(from:0,to:w*h*4,by:4) { let a = bytes[j]; bytes[j] = bytes[j+2]; bytes[j+2] = a; bytes[j+3] = 255 }
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/frame-\(stage).png"))
    }
}
