import simd

// Render-only slots shared by mesh construction and instanced draws.
// Game and save IDs stay relative to their own catalogs.
enum Model {
    static let hub = 0
    static let weaponsStart = hub + 1
    static let shipsStart = weaponsStart + weapons.count
    static let capitalsStart = shipsStart + hulls.count
    static let fittingsStart = capitalsStart + capitalTypes.count
    static let rock = fittingsStart + frames.count
    static let deck = rock + 1
    static let mount = deck + 1
    static let bearing = mount + 1
    static let fighter = bearing + 1
    static let subsystem = fighter + 1
    static let missile = subsystem + 1
    static let disc = missile + 1
    static let shard = disc + 1
    static let count = shard + 1
    static let rayTraceable = hub...rock

    static func mesh(at slot: Int) -> Mesh {
        switch slot {
        case hub: return .station()
        case weaponsStart..<shipsStart: return .turret(slot-weaponsStart)
        case shipsStart..<capitalsStart: return .ship(slot-shipsStart)
        case capitalsStart..<fittingsStart: return .capital(slot-capitalsStart)
        case fittingsStart..<rock: return .fittingsForFrame(slot-fittingsStart)
        case rock: return .rock()
        case deck: return .deck()
        case mount: return .mount()
        case bearing: return .bearing()
        case fighter: return .fighter()
        case subsystem: return .subsystem()
        case missile: return .missile()
        case disc: return .blade()
        case shard: return .shard()
        default: preconditionFailure("Unknown mesh slot")
        }
    }
}

extension Mesh {
    // Leave headroom for directional lighting and heat. Preserve hue on
    // the SDR target instead of clipping pastel emitters to solid white.
    mutating func balanceEmitters() {
        for i in vertices.indices {
            let c = vertices[i].color
            guard c.w > 0.4 else { continue }
            let light = min(1,c.w)
            let rgb = V3(c.x,c.y,c.z)
            vertices[i].color = V4((rgb*0.4+rgb*rgb*0.6)*0.83,light*0.86)
        }
    }

    private func position(_ profile: V, at angle: Float) -> V3 {
        V3(polar(profile.x,angle),profile.y)
    }

    // Flat normals per face give the machined edges a distinct highlight.
    private mutating func face(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ material: Material) {
        let normal = normalize(cross(b-a,d-a))
        let base = UInt32(vertices.count)
        for point in [a,b,c,d] {
            vertices.append(Vertex(point,normal,material))
        }
        indices.append(contentsOf:[base,base+1,base+2,base,base+2,base+3])
    }

    // Sweep a (radius, height) profile around the hub or a tower socket.
    // Increasing radius faces up. Descending height faces out.
    mutating func band(_ a: V, _ b: V, _ material: Material, sides: Int = 144,
                       center: Float = 0, span: Float = tau) {
        let start = center-span/2
        let step = span/Float(sides)
        for i in 0..<sides {
            let left = start+Float(i)*step
            let right = start+Float(i+1)*step
            face(position(a,at:left),position(b,at:left),position(b,at:right),position(a,at:right),material)
        }
    }

    // An annular plate with bevels on all four edges. The bottom is buried
    // in the supporting ring. The exposed gaps reveal the structure below.
    mutating func plate(_ inner: Float, _ outer: Float, bottom: Float, top: Float,
                        center: Float, span: Float, bevel: Float, facets: Int,
                        material: Material, edge: Material) {
        let inset = bevel / ((inner+outer)*0.5)
        let left = center-span/2
        let a = V(inner,bottom), b = V(inner+bevel,top)
        let c = V(outer-bevel,top), d = V(outer,bottom)
        func section(_ fraction: Float) -> (V3,V3,V3,V3) {
            let angle = left + span*fraction
            let crown = angle + inset*(1-2*fraction)
            return (position(a,at:angle),position(b,at:crown),position(c,at:crown),position(d,at:angle))
        }
        var (p,q,r,s) = section(0)
        face(p,s,r,q,edge)
        for i in 1...facets {
            let (u,v,w,x) = section(Float(i)/Float(facets))
            face(p,q,v,u,edge)
            face(q,r,w,v,material)
            face(r,s,x,w,edge)
            (p,q,r,s) = (u,v,w,x)
        }
        face(p,q,r,s,edge)
    }
}
