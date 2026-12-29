import simd

// The same dimensions place the emissive geometry and its soft light sprites.
enum OrbitalDeck {
    static let pylons = 12
    static let pylonRadius: Float = 395
    static let coreHeight: Float = 34
    static let conduitRadius: Float = 402
}

private enum Alloy {
    static let cavity = Material(0x0c0a18)
    static let graphite = Material(0x19172c,metalness:0.22)
    static let steel = Material(0x404058,metalness:0.62)
    static let bevel = Material(0x6c6a88,metalness:0.72)
    static let edge = Material(0x9e97b6,metalness:0.88)
    static let violet = Material(0x9448ff,emission:0.82)
    static let plasma = Material(0xaa68ff,emission:1.52)
    static let copper = Material(0xa4683f,emission:0.12,metalness:0.38)
}

extension Mesh {
    static func deck() -> Mesh {
        var mesh = Mesh()
        mesh.armour()
        mesh.outerRing()
        mesh.reactor()
        return mesh
    }

    // Radii leave clearance under the 95...360 build annulus, including
    // the feet of mounts at the two extremes. Seams are purely visual.
    private mutating func armour() {
        band(V(48,-10),V(382,-10),Alloy.cavity)
        let tracks: [Float] = [76,124,192,261,330,380]
        let finishes = [0x29293f,0x2b2941,0x242439,0x303046,0x27253e]
        for row in 0..<(tracks.count-1) {
            let inner = tracks[row]+5
            let outer = tracks[row+1]-5
            let count = [12,16,24,32,36][row]
            let step = tau/Float(count)
            for i in 0..<count {
                let angle = (Float(i)+(row.isMultiple(of:2) ? 0 : 0.5))*step
                let tint = finishes[(i*7+row*3+i/4)%finishes.count]
                let material = Material(tint,metalness:0.36)
                plate(inner,outer,bottom:-10,top:-5.5,center:angle,
                      span:step-0.9/inner,bevel:1.4,facets:144/count,
                      material:material,edge:Alloy.steel)
                // Most of each plate is quiet. Group service details near
                // the seams so range circles and beam paths stay distinct.
                if (i+row)%3 == 0 {
                    box(angle,V3(outer-6,0,-5.4),V3(5,17,0.4),0x111022)
                    for slot in -2...2 {
                        box(angle,V3(outer-6,Float(slot)*3,-5),V3(3.6,1.1,0.6),0x393550)
                    }
                }
                if i.isMultiple(of:2) {
                    box(angle,V3(inner+4,0,-5.2),V3(1.3,9,0.8),0x514b66)
                }
                // Short clamp plates bridge alternate radial joints.
                if row == 2 || row == 4 {
                    let joint = angle+step/2
                    box(joint,V3(inner+10,0,-5.3),V3(13,8,0.8),0x191927)
                    box(joint,V3(inner+10,0,-4.7),V3(11,5,0.7),0x464359)
                    box(joint,V3(inner+7,0,-4.2),V3(1.5,3,0.5),0x98704a)
                }
            }
        }
        for (index,radius) in tracks.dropFirst().dropLast().enumerated() {
            serviceRing(radius,index:index)
        }
    }

    private mutating func serviceRing(_ radius: Float, index: Int) {
        let inner = radius-4
        let outer = radius+4
        band(V(inner,-10),V(inner+1.5,-4.7),Alloy.steel)
        band(V(inner+1.5,-4.7),V(inner+3,-4.7),Alloy.bevel)
        band(V(inner+3,-4.7),V(inner+3,-7.5),Alloy.graphite)
        band(V(inner+3,-7.5),V(outer-2,-7.5),Alloy.cavity)
        band(V(outer-2,-7.5),V(outer-1,-5),Alloy.steel)
        band(V(outer-1,-5),V(outer,-5),Alloy.graphite)
        band(V(outer,-5),V(outer,-10),Alloy.steel)
        let step = tau/24
        for i in 0..<24 {
            let angle = Float(i)*step
            let beam = index.isMultiple(of:2) ? Alloy.violet : Alloy.copper
            band(V(radius,-6.5),V(radius+1.25,-6.5),beam,sides:6,
                 center:angle+step/2,span:step*0.91)
            box(angle,V3(radius,0,-5.5),V3(10,4,2.5),0x322e49)
        }
    }

    private mutating func outerRing() {
        // A recessed equipment bay under the overhanging flight deck.
        band(V(374,-10),V(395,-7),Alloy.graphite)
        band(V(395,-7),V(401,-8),Alloy.steel)
        band(V(401,-8),V(399,-10),Alloy.steel)
        band(V(399,-10),V(399,-23),Alloy.cavity)
        band(V(399,-23),V(402,-24),Alloy.steel)
        band(V(402,-24),V(396,-28),Alloy.graphite)
        band(V(376,-7),V(379,-2),Alloy.steel)
        band(V(379,-2),V(381,-2),Alloy.bevel)
        let step = tau/Float(OrbitalDeck.pylons)
        for i in 0..<OrbitalDeck.pylons {
            let angle = Float(i)*step
            // Two staggered armour layers bridge every pair of radial ribs.
            for j in 0..<4 {
                let a = angle+(Float(j)+0.5)*step/4
                plate(381,401,bottom:-8,top:0,center:a,span:step/4-0.003,
                      bevel:2.2,facets:4,material:j == 1 ? Alloy.steel : Alloy.graphite,edge:Alloy.bevel)
                box(a,V3(391,0,0.2),V3(9,2,1),0x514f68)
                for side: Float in [-1,1] {
                    box(a,V3(387,side*17,0.2),V3(3,6,0.7),0x1e1b2d)
                    box(a,V3(387,side*17,0.6),V3(1.5,2,0.4),0x946734)
                }
                if j == 0 || j == 3 {
                    box(a,V3(400,0,-16),V3(4,34,9),0x373044)
                    box(a,V3(402,0,-16),V3(1,22,3),0x9c6134,0.35)
                }
            }
            let mid = angle+step/2
            band(V(401,-10),V(401,-21),Alloy.steel,sides:8,center:mid,span:step*0.45)
            band(V(402,-12),V(402,-17),Alloy.violet,sides:8,center:mid,span:step*0.38)
            for side: Float in [-1,1] {
                let a = mid+side*step*0.094
                band(V(402.3,-13),V(402.3,-16),Alloy.plasma,sides:4,center:a,span:step*0.174)
                box(angle,V3(394,side*21,-11),V3(21,5,29),0x28243c)
                box(angle,V3(404.7,side*21,-9),V3(1.1,2,8),0x83603c)
            }
            pylon(angle)
        }
    }

    private mutating func pylon(_ angle: Float) {
        let radius = OrbitalDeck.pylonRadius
        box(angle,V3(radius,0,-13),V3(24,49,28),0x3b3658)
        plate(381,407,bottom:1,top:5,center:angle,span:0.12,
              bevel:3,facets:3,material:Alloy.bevel,edge:Alloy.steel)
        box(angle,V3(radius,0,5),V3(3,32,0.6),0x29223f)
        for i in -3...3 {
            box(angle,V3(radius,Float(i)*4,5.4),V3(2.6,2,0.5),0x555066)
        }
        box(angle,V3(407,0,-10),V3(1,47,17),0x130f24)
        box(angle,V3(407.6,0,-10),V3(0.4,44,10),0x943eff,1.4)
        box(angle,V3(407.9,0,-10),V3(0.2,42,5),0xebbaff,1.8)
        box(angle,V3(402,0,5.2),V3(3.4,42,0.9),0xc485ff,1.45)
        for side: Float in [-1,1] {
            box(angle,V3(388,side*17,5.1),V3(9,5,1.6),0x595078)
        }
    }

    private mutating func reactor() {
        // The rotating frame fittings sit in the gap between the armoured
        // reactor drum and its fixed shield collar.
        band(V(32,-8),V(56,-5),Alloy.graphite)
        band(V(56,-5),V(60,1),Alloy.steel)
        band(V(60,1),V(67,1),Alloy.cavity)
        band(V(67,1),V(70,-4),Alloy.bevel)
        band(V(70,-4),V(77,-4),Alloy.graphite)
        band(V(77,-4),V(80,-10),Alloy.steel)
        band(V(38,9),V(42,5),Alloy.bevel,sides:64)
        band(V(42,5),V(42,-6),Alloy.graphite,sides:64)
        band(V(30,9),V(34,9),Alloy.graphite,sides:64)
        band(V(34,9),V(35,9),Alloy.violet,sides:64)
        band(V(35,9),V(38,9),Alloy.steel,sides:64)
        band(V(30,17),V(30,9),Alloy.cavity,sides:64)
        band(V(30.5,15),V(30.5,11),Alloy.plasma,sides:64)
        band(V(25,25),V(31,17),Alloy.steel,sides:64)
        band(V(16,25),V(25,25),Alloy.bevel,sides:64)
        band(V(12,21),V(16,25),Alloy.cavity,sides:64)
        for i in 0..<12 {
            let a = Float(i)*tau/12
            box(a,V3(31,0,11),V3(5,4,13),0x2f2943)
            plate(17,29,bottom:20,top:26,center:a,span:0.47,
                  bevel:1.5,facets:3,material:Alloy.steel,edge:Alloy.graphite)
        }
        let crown = OrbitalDeck.coreHeight
        band(V(12,crown-5),V(12,21),Alloy.graphite,sides:48)
        band(V(12.2,crown-6),V(12.2,crown-8),Alloy.plasma,sides:48)
        band(V(9,crown-2),V(12,crown-5),Alloy.violet,sides:48)
        band(V(5,crown),V(9,crown-2),Alloy.plasma,sides:48)
        band(V(0.1,crown),V(5,crown),Material(0xf5deff,emission:2),sides:48)
    }

    // This socket is instanced at the actual platform position. Its outer
    // radius stays inside half the minimum 37-unit centre spacing.
    static func mount() -> Mesh {
        var mesh = Mesh()
        mesh.band(V(1,-3),V(13,-3),Alloy.cavity,sides:24)
        mesh.band(V(13,-3),V(14,0),Alloy.steel,sides:24)
        mesh.band(V(14,0),V(15.5,0),Alloy.edge,sides:24)
        mesh.band(V(15.5,0),V(16.5,-1.5),Alloy.bevel,sides:24)
        mesh.band(V(16.5,-1.5),V(16.5,-4),Alloy.graphite,sides:24)
        mesh.band(V(16.5,-4),V(18.45,-5),Alloy.steel,sides:24)
        mesh.band(V(18.45,-5),V(18.45,-10),Alloy.cavity,sides:24)
        for i in 0..<6 {
            let angle = Float(i)*tau/6
            mesh.box(angle,V3(15,0,0.3),V3(4,3,1.6),0x514b6a)
            mesh.box(angle,V3(15,0,1.2),V3(2,1.6,0.5),0xbd94ff,0.62)
        }
        return mesh
    }
}
