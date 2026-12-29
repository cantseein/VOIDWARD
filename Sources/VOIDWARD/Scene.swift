import Foundation
import simd

// A dense wave can pile hundreds of identical translucent indicators on
// the same pixels. Each cell tracks four independent cues per hull type.
// Only this visual scratch buffer survives the frame, never ship state.
struct FleetMarks {
    struct Cues: OptionSet {
        let rawValue: UInt64
        static let exhaust = Cues(rawValue:1)
        static let shield = Cues(rawValue:2)
        static let slow = Cues(rawValue:4)
        static let jam = Cues(rawValue:8)
        static let all: Cues = [.exhaust,.shield,.slow,.jam]
    }

    // Health bars span several cue cells and overlap across ship types.
    // Reserve their actual projected horizontal extent, independently of exhaust.
    private var bars = [Bool]()
    private var barRows = 0
    private var cells = [UInt64]()
    private var columns = 0
    private var cellSize: Float = 10

    mutating func reset(bounds: V, scale: Float) {
        cellSize = min(10,max(4,10*scale))
        columns = Int(bounds.x/cellSize)+1
        barRows = Int(bounds.y/cellSize)+1
        let count = columns*barRows
        if cells.count != count {
            cells = Array(repeating:0,count:count)
            bars = Array(repeating:false,count:count)
        } else {
            cells.withUnsafeMutableBufferPointer { $0.update(repeating:0) }
            bars.withUnsafeMutableBufferPointer { $0.update(repeating:false) }
        }
    }

    mutating func claimBar(at point: V, halfWidth: Float) -> Bool {
        let row = Int(floor(point.y/cellSize))
        let left = max(0,Int(floor((point.x-halfWidth)/cellSize)))
        let right = min(columns-1,Int(floor((point.x+halfWidth)/cellSize)))
        guard row >= 0, row < barRows, left <= right else { return false }
        let span = (row*columns+left)...(row*columns+right)
        for index in span where bars[index] { return false }
        for index in span { bars[index] = true }
        return true
    }

    mutating func claim(_ ship: Ship, at point: V) -> Cues {
        let shift = ship.kind*4
        guard shift < UInt64.bitWidth else { return .all }
        let index = Int(point.y/cellSize)*columns+Int(point.x/cellSize)
        var cues: Cues = [.exhaust]
        if ship.shield > 0 { cues.insert(.shield) }
        if ship.slow > 0 { cues.insert(.slow) }
        if ship.jam > 0 { cues.insert(.jam) }
        let occupied = cells[index] >> shift
        cells[index] |= cues.rawValue << shift
        return Cues(rawValue:cues.rawValue & ~occupied)
    }
}

extension Renderer {
    func sprite(_ p: V,_ half: V,_ color: Int,_ alpha: Float,_ style: Float = 0,_ rotation: Float = 0,_ width: Float = 0,_ arc: Float = 0) {
        sprites.append(Sprite(rect:V4(p.x,p.y,half.x,half.y),color:V4(rgb(color),alpha),style:V4(rotation,style,width,arc)))
    }
    func ring(_ p: V,_ radius: Float,_ color: Int,_ alpha: Float,_ width: Float = 1,_ arc: Float = 0,_ rotation: Float = 0) {
        if radius*camera.view.z > 14 {
            let half = radius/0.96
            rings.append(Sprite(rect:V4(p.x,p.y,half,half),color:V4(rgb(color),alpha),
                                style:V4(rotation,5,width/radius*0.5,arc)))
        } else {
            sprite(p,V(repeating:radius/0.96),color,alpha,2,rotation,width/radius*0.5,arc)
        }
    }
    func line(_ a: V,_ b: V,_ color: Int,_ alpha: Float,_ w: Float) {
        sprite((a+b)/2,V(distance(a,b)/2,w),color,alpha,4,angle(b-a))
    }
    func compose(_ s: SceneInput,game: Game?,clock: Double,blend: Float) {
        let tint = liveries[s.prefs.tint], menu = game == nil
        let prefs = s.prefs, graphics = prefs.graphics
        func glow(_ p: V,_ radius: Float,_ color: Int,_ alpha: Float) {
            if graphics.glow { sprite(p,V(repeating:radius),color,alpha,1) }
        }
        func contactShadow(_ p: V, radius: Float) {
            groundMarks.append(Sprite(rect:V4(p.x,p.y,radius,radius),
                                  color:V4(0.009,0.005,0.025,0.86),style:V4(0,-1,0,0)))
        }
        let t: Float = prefs.reduced ? 0 : (game?.time ?? Float(clock))
        let origin = menu ? V(s.bounds.x*0.215,-s.bounds.y*0.035) : s.camera.origin
        let scale = menu ? min(s.bounds.x*0.0043,s.bounds.y*0.007) : s.camera.scale
        let yaw: Float = menu ? t*0.045 : t*0.095
        let tilted = !menu && s.camera.sine != 0
        let tilt: Float = menu ? -0.93+0.035*sin(t*0.2) : (tilted ? 0 : -0.14)
        let roll: Float = menu ? -0.42 : 0
        let rot = simd_quatf(angle:roll,axis:V3(0,0,1)) * simd_quatf(angle:tilt,axis:V3(1,0,0)) * simd_quatf(angle:yaw,axis:V3(0,0,1))
        camera = Camera(screen:V4(s.bounds.x,s.bounds.y,Float(graphics.skyBrightness),Float(prefs.skyQuality)),view:V4(origin.x,origin.y,scale,menu ? 1 : 0))
        if tilted { camera.pitch = V(s.camera.cosine,s.camera.sine) }
        let finish = game?.systems?.finish ?? 0
        camera.paint = [V4(1,1,1,1),V4(0.28,0.32,0.43,1),V4(1.46,1.38,1.25,1),V4(1.38,0.69,0.4,1)][finish]
        camera.core = V4(rgb(tint),t)
        for i in units.indices { units[i].removeAll(keepingCapacity:true) }
        sprites.removeAll(keepingCapacity:true); rings.removeAll(keepingCapacity:true)
        groundMarks.removeAll(keepingCapacity:true)
        energy.removeAll(keepingCapacity:true)
        if tilted {
            contactShadow(V(2,4),radius:84)
            units[Model.deck].append(Instance(transform:V4(0,0,1,0),pose:V4(0,0,1,0)))
        }
        let hubBrightness: Float = tilted ? 0.52 : 1
        units[Model.hub].append(Instance(transform:V4(0,0,1,yaw),pose:V4(tilt,roll,hubBrightness,-1)))
        let frame = game?.mission.frame ?? s.stationFrame
        units[Model.fittingsStart+frame].append(units[Model.hub][0])
        let center = rot.act(V3(0,0,tilted ? OrbitalDeck.coreHeight : 10))
        let hub = V(center.x,center.y)
        let core = menu ? hub : s.camera.overlayAnchor(hub,height:center.z)
        let pulse = 0.9 + 0.1*cos(t*2.4)
        glow(core,29,0xad65ff,0.52*pulse)
        glow(core,13,tint,0.74*pulse)
        glow(core,6,0xffedff,0.85)
        if menu {
            // Place the diamond flare on the cached eclipse's upper-left
            // limb. Convert its screen-height coordinates back to world units.
            let height = s.bounds.y/scale
            let skyCenter = (V(s.bounds.x*0.22,0)-origin)/scale
            let flare = skyCenter + V(-0.278,-0.279)*height
            if graphics.glow {
                let shimmer = 0.91+0.09*sin(t*0.73)
                glow(flare,0.115*height,0xff8543,0.74*shimmer)
                sprite(flare,V(0.21,0.004)*height,0xffb96f,0.83*shimmer,1,-0.12)
                sprite(flare,V(0.056,0.002)*height,0xfff6e4,shimmer,1,1.45)
                glow(flare,0.022*height,0xfffbe9,shimmer)
            }
            // Two bands of sunlit fragments move at different orbital speeds.
            // Keep the flight paths outside the station's projected silhouette.
            var debris = RNG(state:1701)
            for i in 0..<86 {
                let near = i.isMultiple(of:3)
                let speed: Float = near ? 0.042 : 0.019
                let a = debris.next()*tau+t*speed
                let radius: Float = (near ? 0.53 : 0.44)+debris.next()*0.046
                let track = polar(radius,a)
                let offset = V(track.x,track.y*0.78)
                let point = skyCenter + V(offset.x*0.92+offset.y*0.392,offset.y*0.92-offset.x*0.392)*height
                let size = (near ? Float(0.0021) : 0.0011)*(0.4+debris.next())
                let glint = 0.45+0.44*cos(5*a+Float(i)+t*0.61)
                let colour = track.y < 0 ? 0xffcb91 : 0x99cfff
                sprite(point,V(size,size*0.54)*height,colour,glint,1,a)
                if near && graphics.glow { glow(point,size*height*3,colour,glint*0.44) }
            }
            // Pinpoint beacons and a narrow anamorphic streak at the reactor.
            if graphics.glow {
                sprite(core,V(38,1.35),tint,0.42*pulse,1,-0.12)
                sprite(core,V(15,0.54),0xfff4ff,0.76*pulse,1,-0.12)
                for arm in 0..<4 {
                    let a = Float(arm)*tau/4
                    for side: Float in [-2,2] {
                        let tip = rot.act(V3(polar(55,a)+polar(side,a+tau/4),4))
                        glow(V(tip.x,tip.y),3.8,0xffae52,0.72)
                    }
                }
            }
            // Project the luminous armour strips with the same attitude as
            // the title model. Foreshorten each halo along its local tangent.
            if graphics.glow {
                for sector in 0..<12 {
                    let a = (Float(sector)*6+2.5)*tau/72
                    let lamp = rot.act(V3(polar(44,a),3.3))
                    let tangent = rot.act(V3(polar(1,a+tau/4),0))
                    let axis = V(tangent.x,tangent.y)
                    let intensity = 0.65+0.14*cos(3*a-t*1.6)
                    sprite(V(lamp.x,lamp.y),V(19*length(axis),6),0xba77ff,intensity,1,angle(axis))
                }
            }
            for i in 0..<5 {
                let orbit = 61+Float(i)*4
                let bearing = t*0.07+Float(i)*1.26
                let altitude = Float(i)*3
                let f = rot.act(V3(polar(orbit,bearing),altitude))
                let tangent = rot.act(V3(polar(1,bearing+tau/4),0))
                let pos = V(f.x,f.y)
                units[Model.fighter].append(Instance(transform:V4(pos.x,pos.y,0.94,angle(V(tangent.x,tangent.y))),pose:V4(0,0,1,0)))
                glow(pos,2.4,tint,0.8)
                if graphics.trails && !prefs.reduced {
                    var head = pos
                    for j in 1...8 {
                        let point = rot.act(V3(polar(orbit,bearing-Float(j)*0.023),altitude))
                        let tail = V(point.x,point.y)
                        let fade = 1-Float(j)/9
                        line(head,tail,tint,0.68*fade*fade,0.18+0.27*fade)
                        head = tail
                    }
                }
            }
            return
        }
        guard let g = game else { return }
        let strength = Float(graphics.effectStrength)
        if tilted && graphics.glow {
            let step = tau/Float(OrbitalDeck.pylons)
            for j in 0..<OrbitalDeck.pylons {
                let a = Float(j)*step
                let p = s.camera.overlayAnchor(polar(OrbitalDeck.conduitRadius,a),height:5)
                let charge = pow(max(0,cos(a*3-t*1.6)),4)
                sprite(p,V(29,61),0xb06aff,0.45+0.21*charge,1,a)
                // The illuminated side walls face the viewer on the near half.
                if j > 0 && j < OrbitalDeck.pylons/2 {
                    let wall = s.camera.overlayAnchor(polar(OrbitalDeck.conduitRadius,a),height:-10)
                    sprite(wall,V(33,62),0xb475ff,0.66+0.18*charge,1,a)
                }
                let mid = a+step/2
                if sin(mid) > 0 {
                    let strip = s.camera.overlayAnchor(polar(OrbitalDeck.conduitRadius,mid),height:-14)
                    sprite(strip,V(24,76),0xa563ff,0.6,1,mid)
                }
            }
            glow(core,64,0xbb70ff,1)
            glow(core,27,0xffcdff,1)
            glow(core,9,0xfffaff,1)
        }
        let red = 0xff6580
        let placing = s.tool != nil || s.moving
        if prefs.guides || placing {
            let visibility: Float = tilted && !placing ? 0.55 : 1
            for r: Float in [firstBuildRadius,160,240,322,lastBuildRadius] {
                ring(.zero,r,0x89c3ec,visibility*(r == lastBuildRadius || r == firstBuildRadius ? 0.42 : 0.2),0.9,r == lastBuildRadius ? 0 : -18)
            }
            for i in 0..<64 {
                let a = Float(i)*tau/64
                line(polar(lastBuildRadius,a),polar(lastBuildRadius + (i%4 == 0 ? 19 : 6),a),tint,0.45*visibility,1.6)
                if i%8 == 0 { line(polar(firstBuildRadius,a),polar(lastBuildRadius-1,a),0x89c3ec,0.15*visibility,1.4) }
            }
        }
        for a in g.vectors {
            if g.phase == .prep { line(polar(95,a),polar(530,a),red,0.18,9) }
            for i in 0..<3 {
                let p = polar((lastBuildRadius+23)+Float(i)*16-6*sin(t*2),a)
                for sign: Float in [-1,1] { line(p,p+polar(16,a+sign*0.74),red,0.95-Float(i)*0.22,3) }
            }
        }
        for i in 0..<4 {
            let a = Float(i-1)*tau/4
            ring(.zero,63,0x344662,0.85,4,0.74,a)
            let fraction = g.shields[i]/g.capacity(i)
            let hit = max(0,1-(g.time-g.lastHit[i])/0.35)*strength
            shield(.zero,radius:63,facing:a,arc:0.74*fraction,height:14,
                   color:g.reinforced == i ? 0xffcc73 : tint,opacity:1,hit:hit)
            if hit > 0 && fraction <= 0 { ring(.zero,63,red,hit,4,0.74,a) }
        }
        if g.barrier {
            for i in 0..<8 {
                shield(.zero,radius:81,facing:Float(i)*tau/8,arc:0.37,height:20,color:0xffde89,opacity:1)
            }
            glow(.zero,107,0xffde89,0.32)
        }
        if g.repair > 0 { ring(.zero,69,0x8dffac,0.94,2.6,-5,t) }
        if g.stasis { ring(.zero,290,0x77cfff,0.75,2,-14,-t*0.06) }
        if g.surge > 0 { ring(.zero,73,0xca8bff,0.9,2,-3,t) }
        if g.hazard == "anomaly" && (g.phase == .prep || g.elapsed < 18) {
            ring(g.anomaly,132,0xcd83ff,0.8,2,-8,t*0.1); glow(g.anomaly,100,0xa062ff,0.5)
        }
        for f in g.fields {
            let c = g.towers.first { $0.id == f.source }?.weapon.color ?? tint
            glow(f.p,f.radius,c,0.43); ring(f.p,f.radius,c,0.53,1.6,-5,t)
        }
        weaponsInMotion(g,s)
        for tower in g.towers {
            let p = tower.pos, c = tower.weapon.color
            if tilted {
                contactShadow(p+V(2,3),radius:27)
                units[Model.mount].append(.init(transform:V4(p.x,p.y,1,0),pose:V4(0,0,1,0)))
            }
            groundMarks.append(Sprite(rect:V4(p.x,p.y,18/0.96,18/0.96),color:V4(rgb(c),0.88),
                                      style:V4(0,2,0.046,0)))
            if graphics.glow {
                let lens = s.camera.overlayAnchor(p,height:9)
                glow(lens,12,c,0.24)
            }
            if let payload = tower.payload {
                let mark = [c,0x71e7ff,0xffb276,0xc5a4ff][payload.rawValue]
                ring(p,21,mark,0.55,1.2,-3,Float(tower.id))
            }
            for j in 0..<tower.level {
                sprite(p+V(Float(j)*5-Float(tower.level-1)*2.5,21),V(1.7,1.2),c,1)
            }
            if tower.id == s.selectedID { ring(p,g.reach(tower),c,0.8,1.6,-8); ring(p,24,0xffffff,1,2) }
            if tower.kind == 6 {
                let d = tower.drone
                units[Model.fighter].append(.init(transform:V4(d.x,d.y,7,tower.facing),pose:V4(0,0,1,21)))
                glow(d,12,c,0.52)
            }
        }
        // Expanded Endless formations stack hundreds of translucent layers
        // over the deck. Limit that buildup without dimming priority targets.
        let fleetOpacity: Float = tilted ? min(1,256/Float(max(1,g.enemies.count))) : 1
        // At high density exhaust halos overlap heavily. Shrink the
        // decorative area with fleet opacity, keeping priority ships full size.
        let haloScale = max(0.4,sqrt(fleetOpacity))
        let crowded = g.enemies.count > 512
        if crowded { fleetMarks.reset(bounds:s.bounds,scale:scale) }
        for e in g.enemies {
            let p = mix(e.previous,e.pos,t:V(repeating:blend)), r = e.radius
            let screen = s.camera.screen(p)
            let pad = (r*3+30)*scale
            if screen.x < -pad || screen.x > s.bounds.x+pad || screen.y < -pad || screen.y > s.bounds.y+pad { continue }
            let heading = angle(-p)
            let exhaust = -polar(r,heading)
            let cloaked = e.cloaked
            let priority = e.id == g.focus || e.boss != nil || e.parent != nil
            var cues = FleetMarks.Cues.all
            if crowded && !priority && !e.asteroid,
               screen.x >= 0, screen.y >= 0, screen.x < s.bounds.x, screen.y < s.bounds.y {
                cues = fleetMarks.claim(e,at:screen)
            }
            let opacity: Float = priority ? 1 : fleetOpacity
            let color = e.boss.map { capitalTypes[$0].color } ?? (e.elite ? 0xffb45d : e.spec.color)
            if e.asteroid {
                units[Model.rock].append(.init(transform:V4(p.x,p.y,r,e.age*1.3),pose:V4(0,0,1,40)))
                line(p,p*1.11,0xffbc82,0.58,5)
            } else if graphics.trails && cues.contains(.exhaust) {
                let reach:Float = 1.1 + 0.12*sin(t*20+e.age)
                sprite(p+exhaust*(0.84+reach*0.5),V(r*reach*0.5,r*0.38),color,opacity*(cloaked ? 0.1 : 0.95),13,heading)
            }
            if !e.asteroid {
                let model = e.parent != nil ? Model.subsystem :
                    (e.boss.map { Model.capitalsStart+$0 } ?? (Model.shipsStart+e.kind))
                let light: Float = cloaked ? 0.28 : e.jam > 0 ? 0.68 : 1
                let depth: Float = e.parent != nil ? 72 : 40
                units[model].append(.init(transform:V4(p.x,p.y,r,heading),pose:V4(0,0,light,depth)))
                if let boss = e.boss {
                    // The iris sits over the raised reactor, well inside the
                    // phase markers and the four targetable subsystems.
                    let reactor = s.camera.overlayAnchor(p,height:r*0.56)
                    let armed = e.jam <= 0 && length(e.pos) <= 245
                    let charge: Float = armed ? max(0,1-e.delay/1.15) : 0
                    let spin = t*(0.32+Float(e.phase)*0.17)
                    let blades = boss < firstPainBoss ? [2,6,4,3,5,8,7][boss] : warships[boss-firstPainBoss].fins
                    sprite(reactor,V(repeating:r*0.51),color,0.93,15,heading+spin,charge,Float(blades))
                    if charge > 0 {
                        glow(reactor,r*0.84,color,charge*0.52*strength)
                        if graphics.glow && !prefs.reduced {
                            sprite(reactor,V(r*0.82,2.1),0xffefce,charge*charge*strength,1,heading)
                        }
                    }
                    // One bright segment per phase, inside the subsystem orbit's outer edge.
                    let phase = Float(e.phase)
                    glow(p,r*1.65,color,0.24)
                    ring(p,r+12,color,0.86,2,-1.9,-t*0.25)
                    for segment in 0..<e.phase {
                        ring(p,r+8,0xffefce,0.92,1.6,0.36,t*0.32+Float(segment)*tau/phase)
                    }
                }
                if e.kind == 8 && e.age > 1 && e.age < 1.55 && e.jam <= 0 && e.slow <= 0 {
                    ring(polar(max(e.spec.range,length(p)-145,0),angle(p)),13,color,0.9,2,-2)
                }
                if e.kind == 11 && length(p) < 245 { line(p,polar(63,angle(p)),color,0.44,2.5) }
            }
            if cues.contains(.exhaust) {
                glow(p+exhaust,r*1.6*(priority ? 1 : haloScale),color,opacity*(cloaked ? 0.1 : 0.47))
            }
            if (e.markUntil ?? 0) > g.time { ring(p,r+4,0xff74ba,1,2.5,-1.2,t) }
            if e.id == g.focus {
                for i in 0..<4 {
                    let dir = polar(1,Float(i)*tau/4)
                    line(p+dir*(r+10),p+dir*(r+20),0xffcf75,1,3)
                }
            }
            if e.kind == 14 && e.jam <= 0 {
                shield(p,radius:r*1.18,facing:heading,arc:acos(sqrt(0.58)),height:r*0.81,
                       color:0xffcf8f,opacity:0.93,depth:41)
            }
            if e.kind == 15 && e.jam <= 0 && e.delay <= 2.2 && length_squared(p) <= e.spec.range*e.spec.range {
                let charge = min(1,max(0,1-e.delay/2.2))
                ring(p,r*(2.7-1.5*charge),color,0.57+charge*0.36,2.4,-3,t*0.4)
                glow(p,19+13*charge,color,0.38+charge*0.52)
            }
            if e.shield > 0 && cues.contains(.shield) {
                let alpha = opacity*(0.32+0.5*e.shield/max(1,e.cap))
                shield(p,radius:r*1.28,facing:heading,arc:2.5,height:r*0.56,
                       color:0xb6afff,opacity:alpha,depth:40)
            }
            if e.slow > 0 && cues.contains(.slow) { ring(p,r+2,0x91faff,opacity*0.89,1.8,-1.6,-t*0.4) }
            if e.reveal > 0 && (e.kind == 6 || (e.veilUntil ?? 0) > e.age) {
                ring(p,r+5,0x78f6ff,opacity,2,0.92,angle(p))
            }
            if e.id == g.focus || (e.jam > 0 && cues.contains(.jam)) { ring(p,r+7,e.jam > 0 ? tint : red,1,2,-2,t) }
            if e.kind == 7 && e.delay < 1 && length(e.pos) <= 290 { line(p,.zero,red,0.52,2.5) }
            if prefs.health && (e.hp < e.maxHP || e.elite || e.parent != nil) {
                // Billboard the health bar while its anchor follows the hull.
                let halfHeight = 1.5/camera.pitch.x
                let y = (r+6)/camera.pitch.x
                if crowded && !priority && !fleetMarks.claimBar(at:screen-V(0,(r+6)*scale),halfWidth:r*scale) {
                    continue
                }
                sprite(p-V(0,y),V(r,halfHeight),0x411331,1)
                let w = r*e.hp/e.maxHP
                sprite(p+V(w-r,-y),V(w,halfHeight),color,1)
            }
        }
        for m in g.missiles {
            let trail = m.velocity*0.11
            let heading = angle(m.velocity)
            units[Model.missile].append(.init(transform:V4(m.p.x,m.p.y,6.6,heading),pose:V4(0,0,1,52)))
            let motor = m.p-polar(6,heading)
            if graphics.trails { sprite(motor-trail*0.5,V(length(trail)*0.5,4),0xff9664,1,13,heading) }
            glow(motor,9,0xffcf8b,0.86)
        }
        let sparkCount = prefs.reduced ? 0 : prefs.particles
        // Bound the translucent fill cost when a fleet dies together. Keep
        // every contact and blast radius, scaling only decorative layers.
        let density = min(1,96/Float(max(1,g.effects.count)))
        let radiusScale = sqrt(density)
        for e in g.effects {
            let age = min(1,max(0,1-e.life/max(0.001,e.duration)))
            let a = (1-age)*strength
            if let end = e.end {
                let delta = end-e.p
                let radius = max(0.73,e.size*0.37)
                let beamOpacity = a*(0.34+0.66*density)
                if e.style == .arc && !prefs.reduced {
                    // Deterministic offsets in the interior only. Chained
                    // contacts are the exact endpoints of each recorded arc.
                    var start = e.p
                    let normal = polar(min(6,length(delta)*0.1),angle(delta)+tau/4)
                    for i in 1...9 {
                        let offset = i == 9 ? 0 : sin(Float(i)*8+floor(age*4)*17)
                        let next = i == 9 ? end : e.p+delta*(Float(i)/9)+normal*offset
                        beam(start,next,e.color,beamOpacity,1.38)
                        start = next
                    }
                } else {
                    beam(e.p,end,e.color,beamOpacity,radius)
                }
                if let style = e.style {
                    let type:Float
                    switch style {
                    case .disc: type = 9
                    case .pulse: type = 10
                    case .rail: type = 11
                    case .cryo: type = 12
                    default: type = 7
                    }
                    if style != .arc {
                        sprite(e.p+delta*0.5,V(length(delta)*0.5,max(4,e.size*2)),e.color,a*density*0.51,
                               type,angle(delta),prefs.reduced ? 0.65 : age,density)
                    }
                    if style == .disc && !prefs.reduced {
                        let p = e.p+delta*min(1,age*1.65)
                        units[Model.disc].append(.init(transform:V4(p.x,p.y,9*min(1,a*4),age*8),pose:V4(0,0,1,52)))
                    }
                    glow(e.p,11,e.color,a*density)
                } else {
                    if density > 0.5 { line(e.p,end,e.color,a*density*0.46,e.size*2) }
                }
                let impact = max(0,1-age*3)
                if impact > 0 && !prefs.reduced {
                    ring(end,3+age*25,e.color,a*impact*fleetOpacity,1.8)
                }
                glow(end,15,e.color,a*fleetOpacity)
            } else {
                let explosive = e.style == .explosion || e.style == .plasma
                if explosive && prefs.tier > 0 && !prefs.reduced {
                    let radius = e.size*(e.style == .explosion ? 1.2 : 0.71)*radiusScale
                    // Only capital deaths reach this size. Reuse the blast
                    // quad so the expanding debris wave needs no extra pass.
                    let capital = e.style == .explosion && e.size > 120
                    let seed = e.p.x*0.067+e.p.y*0.019
                    sprite(e.p,V(repeating:radius),e.color,a*radiusScale,capital ? 16 : 6,0,age,seed)
                    if age < 0.32 {
                        sprite(e.p,V(radius*1.2,radius*0.1),0xfff3cd,a*(1-age/0.32),1)
                    }
                }
                ring(e.p,e.size*(0.05+(explosive ? sqrt(age) : age)*0.95),e.color,a*radiusScale,explosive ? 2.7 : 2)
                glow(e.p,e.size*radiusScale,e.color,a*density*0.65)
                // A spark spans 100–127% of the expanding radius.
                let distance = e.size*(explosive ? age*(2.1-age) : age)
                let limit = explosive ? (e.size > 80 ? 16 : 8) : 3
                let debris = 0..<min(sparkCount,Int(ceil(Float(limit)*density)))
                for index in debris {
                    if e.style == .explosion && index < 3 && units[Model.shard].count < 384 {
                        let rotation = Float(index)*2.4
                        let ember = e.p+polar(distance*1.135*(0.62+abs(cos(rotation))*0.55),rotation)
                        let size = min(7,e.size*0.14)*sqrt(a)
                        units[Model.shard].append(.init(transform:V4(ember.x,ember.y,size,rotation+age*5),
                            pose:V4(age*9,rotation,0.56+a,42)))
                    } else {
                        // Metal reconstructs the burst from the event and particle index.
                        sprite(e.p,V(e.size,explosive ? 1.4 : 2),e.color,a,14,Float(index),age,explosive ? 1 : 0)
                    }
                }
            }
        }
        if let p = g.strike { ring(p,g.radius(for:1)!,0xffba64,1,3); ring(p,119*g.strikeDelay+1,red,1,2) }
        let selected = s.selectedID.flatMap { id in g.towers.first { $0.id == id } }
        if let k = s.tool ?? (s.moving ? selected?.kind : nil) {
            let p = s.cursor
            let ok = k >= weapons.count || g.problem(k,p,moving:s.moving ? s.selectedID : nil) == nil
            let c = ok ? (k >= weapons.count ? tint : weapons[k].color) : red
            let radius = k >= weapons.count ? (g.radius(for:k-weapons.count) ?? 0) : (selected.map { g.reach($0) } ?? g.range(k))
            sprite(p,V(repeating:radius),c,0.07,3); ring(p,radius,c,0.88,1.7)
            ring(p,18,c,1,3); glow(p,26,c,0.68)
        }
    }
}
