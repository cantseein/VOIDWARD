import Foundation
import simd

// Presentation state belongs to the display thread. Only the lower carriage
// has inertia. The weapon axis is always the simulation's last firing bearing.
struct Traverse {
    private weak var game: Game?
    private var angles = [Int:Float]()
    private var time: Float = 0

    mutating func update(_ g: Game, reduced: Bool) {
        if g !== game || g.time < time || reduced {
            angles.removeAll(keepingCapacity:true)
            game = g
        }
        if angles.count > buildLimit { angles = angles.filter { id,_ in g.towers.contains { $0.id == id } } }
        let dt = max(0,g.time-time)
        for tower in g.towers {
            let current = angles[tower.id] ?? tower.facing
            let delta = tower.facing-current
            let arc = atan2(sin(delta),cos(delta))
            angles[tower.id] = tower.facing - arc*exp(-dt*19)
        }
        time = g.time
    }

    func bearing(_ tower: Platform) -> Float { angles[tower.id] ?? tower.facing }
}

extension Renderer {
    func shield(_ center: V, radius: Float, facing: Float, arc: Float, height: Float,
                color: Int, opacity: Float, hit: Float = 0, depth: Float = 1) {
        guard arc > 0, opacity > 0 else { return }
        energy.append(Energy(anchor:V4(center.x,center.y,radius,depth),
                             shape:V4(facing,arc,hit,height),color:V4(rgb(color),opacity)))
    }

    func beam(_ start: V, _ end: V, _ color: Int, _ opacity: Float, _ radius: Float) {
        let d = end-start
        guard length_squared(d) > 0.001 else { return }
        energy.append(Energy(anchor:V4(start.x,start.y,radius,43),shape:V4(d.x,d.y,0,0),
                             color:V4(rgb(color),opacity)))
    }

    // Reuse actual firing events. A cooldown can also mean a failed target
    // search or a jam, and damage may be dealt long after the gun fired.
    func weaponsInMotion(_ g: Game, _ input: SceneInput) {
        let prefs = input.prefs
        traverse.update(g,reduced:prefs.reduced)
        struct Source: Hashable {
            let position: V
            let color: Int
        }
        var discharge = [Source:Float]()
        for effect in g.effects {
            guard let end = effect.end else { continue }
            let amount = max(0,1-(effect.duration-effect.life)/0.16)
            if amount > 0 {
                let p = effect.color == weapons[10].color ? end : effect.p
                let source = Source(position:p,color:effect.color)
                discharge[source] = max(amount,discharge[source] ?? 0)
            }
        }
        var launches = [Int:Float]()
        for m in g.missiles where m.life > 2.84 {
            launches[m.source] = max(launches[m.source] ?? 0,1-(3-m.life)/0.16)
        }
        let clock = prefs.reduced ? 0 : g.time
        for tower in g.towers {
            let p = tower.pos, kind = tower.kind, color = tower.weapon.color
            let kick = kind == 5 ? launches[tower.id] ?? 0 : discharge[Source(position:p,color:color)] ?? 0
            let heat = tower.beamTarget == nil ? 0 : Float(tower.heat ?? 0)/12
            let pulse = (kick*0.36+heat*0.24)*Float(prefs.graphics.effectStrength)
            let light: Float = 1 + pulse + (g.surge > 0 ? 0.13 : 0)
            units[Model.bearing].append(.init(transform:V4(p.x,p.y,16,traverse.bearing(tower)),pose:V4(0,0,1,0)))
            let spin: Float
            switch kind {
            case 4: spin = 1.25
            case 10: spin = -1.8
            case 13: spin = 5
            default: spin = 0
            }
            let recoil: Float = prefs.reduced || spin != 0 || kind == 12 ? 0 : kick*kick*2.6
            let mount = p-polar(recoil,tower.facing)
            units[Model.weaponsStart+kind].append(.init(
                transform:V4(mount.x,mount.y,16,tower.facing+spin*clock),pose:V4(0,0,light,0)))
            if tower.path >= 0 {
                // The chosen upgrade branch adds one or two gold bars on
                // each cheek. Existing level pips still give the exact rank.
                for side: Float in [-1,1] {
                    for i in 0...min(tower.path,1) {
                        let a = traverse.bearing(tower)+side*(tau/4+Float(i)*0.25)
                        shield(p,radius:13.5,facing:a,arc:0.085,height:7,color:0xffcb73,opacity:1,hit:0.7)
                    }
                }
            }
            if pulse > 0 && prefs.graphics.glow {
                sprite(input.camera.overlayAnchor(p,height:10),V(repeating:17),color,pulse,1)
            }
        }
    }
}
