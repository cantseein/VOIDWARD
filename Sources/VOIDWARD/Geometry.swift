import simd
import Foundation

func rgb(_ c: Int) -> V3 { V3(Float(c>>16),Float((c>>8)&255),Float(c&255))/255 }
struct Material {
    enum Tint: Int { case fixed, finish, reactor }
    let albedo: V3
    let emission: Float
    let metalness: Float
    let tint: Tint

    init(_ colour: Int, emission: Float = 0, metalness: Float = 0, tint: Tint = .fixed) {
        albedo = rgb(colour)
        self.emission = emission
        self.metalness = metalness
        self.tint = tint
    }
}

struct Vertex {
    // The position stays first for Metal's acceleration structure descriptor.
    let p, n: V4
    var color: V4

    init(_ position: V3, _ normal: V3, _ material: Material) {
        p = V4(position,material.metalness)
        n = V4(normal,Float(material.tint.rawValue))
        color = V4(material.albedo,material.emission)
    }
}
struct Mesh {
    var vertices = [Vertex]()
    var indices = [UInt32]()
    var usesLivery = false
    // Boxes in radial coordinates, with separate flat face normals for brushed metal.
    mutating func box(_ a: Float,_ center: V3,_ size: V3,_ color: Int,_ emission: Float = 0) {
        let x = V3(cos(a),sin(a),0), y = V3(-sin(a),cos(a),0), z = V3(0,0,1)
        let c = x*center.x + y*center.y + z*center.z
        let axes = [x,y,z]
        var tint = Material.Tint.fixed
        if usesLivery {
            switch color {
            case 0x52efff, 0x59efff: if emission > 1 { tint = .reactor }
            case 0x8893a1, 0xdde3e3, 0x9fadc2, 0xe38a42: tint = .finish
            default: break
            }
        }
        let metal: Float = emission > 0 ? 0 : (tint == .finish ? 0.68 : 0.24)
        let material = Material(color, emission:emission, metalness:metal, tint:tint)
        for i in 0..<3 {
            let j = (i+1)%3, k = (i+2)%3
            let u = axes[j]*size[j]*0.5, half = axes[k]*size[k]*0.5
            for sign: Float in [-1,1] {
                let v = half*sign
                let n = axes[i] * sign, d = c+n*size[i]*0.5
                let first = UInt32(vertices.count)
                for p in [d-u-v,d+u-v,d+u+v,d-u+v] {
                    vertices.append(Vertex(p,n,material))
                }
                indices.append(contentsOf:[first,first+1,first+2,first,first+2,first+3])
            }
        }
    }

    static func station() -> Mesh {
        var m = Mesh(usesLivery:true), rng = RNG(state:719)
        let dark = 0x364053, steel = 0x8893a1, white = 0xdde3e3, cyan = 0x52efff, gold = 0xffaf58
        // Sweep one closed profile instead of overlapping flat-topped boxes.
        // The bevel catches light at the silhouette without coplanar seams.
        func ring(_ r: Float,_ z: Float,_ width: Float,_ height: Float,_ color: Int,_ glow: Float = 0) {
            let inside = r-width/2, outside = r+width/2
            let top = z+height/2, bottom = z-height/2
            let bevel = min(0.35,min(width,height)*0.24)
            let finish = color == steel ? Material.Tint.finish : .fixed
            let surface = Material(color,emission:glow,metalness:glow > 0 ? 0 : 0.42,tint:finish)
            let edge = glow > 0 ? surface : Material(0x9fadc2,metalness:0.72,tint:.finish)
            let profile = [
                V(inside,top-bevel), V(inside+bevel,top), V(outside-bevel,top),
                V(outside,top-bevel), V(outside,bottom+bevel), V(outside-bevel,bottom),
                V(inside+bevel,bottom), V(inside,bottom+bevel)
            ]
            let sides = r > 24 ? 144 : 72
            for i in profile.indices {
                m.band(profile[i],profile[(i+1)%profile.count],i.isMultiple(of:2) ? edge : surface,sides:sides)
            }
        }
        ring(43,0,7,4,dark)
        ring(33,-1,2,2,steel)
        ring(30,-1,1,1,dark)
        ring(17,1,5,5,steel)
        ring(13,3,2,2,dark)
        ring(10,6,2,1,cyan,1.5)
        for i in 0..<12 {
            let a = Float(i)*tau/12
            m.box(a,V3(26,0,0),V3(31,3,1.76),dark)
            m.box(a,V3(25,0,1),V3(27,1.65,1),steel)
            m.box(a,V3(24,0,1.6),V3(10,0.35,0.3),cyan,1.4)
            m.box(a,V3(10,0,2),V3(10,2.5,8.72),steel)
            m.box(a,V3(5.55,0,8),V3(3.2,1.54,8),white)
            m.box(a,V3(3.4,0,8),V3(1.5,1.04,8.5),cyan,2)
            if i%3 == 0 {
                m.box(a,V3(44,0,0),V3(17,7,7),dark)
                m.box(a,V3(46,0,4),V3(12,5,2),white)
                for j: Float in [-1,1] {
                    m.box(a,V3(51,j*2,3.16),V3(10,0.86,2.12),steel)
                    m.box(a,V3(55,j*2,4),V3(1,1,1),gold,2)
                    m.box(a,V3(36,j*6,-3),V3(5,10,0.7),0x334d88)
                    for l in 1...9 { m.box(a,V3(36,j*Float(l+1),-2.63),V3(4.86,0.18,0.2),steel) }
                }
            }
        }
        for i in 0..<72 {
            let a = Float(i)*tau/72, h = rng.next()*2+1
            let c = i%6 == 1 ? 0xe38a42 : i%3 == 0 ? steel : white
            m.box(a,V3(43,0,2),V3(6,3.45,h),c)
            if i%6 != 0 && i%6 != 5 {
                m.box(a,V3(44,0,2.08+h/2),V3(1.12,3.37,0.21),0xb477ff,1.55)
            }
            m.box(a,V3(43,0,-2.3),V3(6,3.35,1.5),c)
            m.box(a,V3(46.7,0,-1.2),V3(0.4,2.9,0.28),i%4 == 0 ? gold : cyan,2)
            if i%3 == 0 { m.box(a,V3(33,0,0),V3(3,4,2),white) }
            // Recessed service channels flank the light strip. Keep each
            // module on its own footprint so the panel tops never coincide.
            let roof = 2+h/2
            for side: Float in [-1,1] {
                m.box(a,V3(42,side*0.81,roof+0.09),V3(2.25,1.24,0.26),dark)
                let length = 0.84+0.94*rng.next()
                m.box(a,V3(42,side*0.81,roof+0.32),V3(length,0.86,0.34),steel)
                if i%3 == 1 {
                    m.box(a,V3(42,side*0.81,roof+0.52),V3(0.46,0.65,0.12),gold,1.25)
                }
            }
            if i%6 == 0 {
                let height = 5 + rng.next()*7
                m.box(a,V3(43,0,height/2),V3(0.32,0.32,height),steel)
                m.box(a,V3(43,0,height),V3(0.55,0.55,0.55),gold,2)
            }
        }
        // Dock collars, inset observation windows and external cooling pipes.
        for i in 0..<12 {
            let a = (Float(i)+0.5)*tau/12
            m.box(a,V3(37,0,1),V3(12,5,4),dark)
            m.box(a,V3(38,0,3.3),V3(8.5,4.6,0.8),steel)
            for j in 0..<4 {
                m.box(a,V3(40-Float(j)*1.47,0,3.82),V3(0.48,3.5,0.18),j == 0 ? cyan : dark,j == 0 ? 1.2 : 0)
            }
            for side: Float in [-1,1] {
                m.box(a,V3(28,side*2,2.5),V3(12,0.48,0.48),gold,0.45)
                m.box(a,V3(42,side*4.6,2.9),V3(4,1.2,0.45),white)
            }
        }
        // Elevated transit loop. Paired rails carry the cabin lights over
        // the gaps between the radial docks.
        ring(28,3.2,1.6,0.8,0x182338)
        ring(28.65,3.65,0.26,0.2,0x67daff,1.5)
        for bay in 0..<36 {
            let a = (Float(bay)+0.5)*tau/36
            let height: Float = bay%3 == 1 ? 2.6 : 1.25
            m.box(a,V3(28,0,3.7+height/2),V3(1.55,3.65,height),dark)
            m.box(a,V3(28,0,3.78+height),V3(1.8,3.9,0.24),steel)
            for pane in -1...1 where (bay+pane)%5 != 0 {
                let lamp = bay%4 == 0 ? 0xffbd72 : 0x89f6ff
                m.box(a,V3(28.79,Float(pane),3.85+height/2),V3(0.09,0.65,0.36),lamp,1.9)
            }
        }
        ring(9,8.8,1.6,0.9,steel)
        ring(6.2,9.5,0.65,0.45,cyan,2)
        m.box(0,V3(0,0,5),V3(5,5,15),cyan,3)
        return m
    }

    // Faceted, swept hulls have a separate keel and ridge, so their silhouettes
    // stay legible when approaching from any bearing.
    mutating func hull(_ tip: V3, _ left: V3, _ back: V3, _ right: V3, _ height: Float, _ paint: Int) {
        let center = (tip+left+right+back)/4
        let corners = [tip,left,back,right]
        for i in 0..<4 {
            let a = corners[i], b = corners[(i+1)%4]
            for sign: Float in [1,-1] {
                let c = center+V3(0,0,height*sign)
                var normal = normalize(cross(b-a,c-a))
                let flip = normal.z*sign < 0
                if flip { normal = -normal }
                let first = UInt32(vertices.count)
                indices.append(contentsOf:[first,first+1,first+2])
                for p in flip ? [b,a,c] : [a,b,c] {
                    vertices.append(Vertex(p,normal,Material(paint,emission:0.24)))
                }
            }
        }
    }

    static func rock() -> Mesh {
        var m = Mesh()
        m.hull(V3(1,0,0),V3(0.1,-0.85,0),V3(-1,0,0),V3(-0.3,0.8,0),0.82,0xc99d85)
        m.hull(V3(0.6,-0.4,0.25),V3(-0.5,-0.79,0.25),V3(-0.8,0,0.25),V3(0.28,0.8,0.25),0.7,0x786b69)
        return m
    }


}

extension Mesh {
    // The nose points along local +X. Beacons and hardpoints use the same
    // colours as the field guide and the corresponding hover card.
    mutating func rim(_ count:Int,_ r:Float,_ z:Float,_ width:Float,_ height:Float,_ color:Int,_ emission:Float = 0) {
        for j in 0..<count {
            box(Float(j)*tau/Float(count),V3(r,0,z),V3(width,r*tau/Float(count)*0.89,height),color,emission)
        }
    }

    mutating func fittings(_ k:Int) {
        let accent = hulls[k].color, graphite = 0x24283f, alloy = 0x9aa6bd
        // Layered canopy, forward sensor and individual drive housings.
        if k != 9 && k != 10 {
            hull(V3(0.73,0,0.37),V3(0.13,0.19,0.42),V3(-0.38,0,0.41),V3(0.13,-0.19,0.42),0.27,graphite)
            box(0,V3(0.32,0,0.65),V3(0.24,0.13,0.045),0xffd99f,1.2)
        }
        if k == 1 { return }
        for side:Float in [-1,1] {
            let y:Float = side*(k == 7 || k == 4 ? 0.65 : 0.32)
            box(0,V3(-0.63,y,0.21),V3(0.66,0.23,0.27),graphite)
            box(0,V3(-0.98,y,0.2),V3(0.16,0.18,0.2),0xff9a54,1.65)
            box(0,V3(-0.59,y,0.36),V3(0.38,0.085,0.032),accent,0.8)
            switch k {
            case 2,4,7:
                // Forward batteries flanked by vented armour panels.
                box(0,V3(0.44,y,0.39),V3(1.14,0.22,0.19),graphite)
                box(0,V3(0.96,y,0.43),V3(0.5,0.092,0.11),alloy)
                box(0,V3(1.21,y,0.44),V3(0.07,0.12,0.13),accent,1.45)
                for j in 0..<(k == 2 ? 2 : 4) {
                    box(0,V3(0.48-Float(j)*0.21,y,0.5),V3(0.146,0.24,0.04),j == 0 ? accent : alloy)
                }
                if k == 7 {
                    box(0,V3(-0.11,side*0.23,0.46),V3(1.3,0.14,0.22),graphite)
                    box(0,V3(-0.14,side*0.23,0.58),V3(1.03,0.046,0.03),accent,1.7)
                }
            case 3,6,8:
                hull(V3(0.31,y,0.16),V3(-0.51,side*0.97,0.12),V3(-1.25,side*0.89,0.05),V3(-0.45,y,0.1),0.19,k == 6 ? 0x413363 : graphite)
                box(0,V3(-0.81,side*0.86,0.21),V3(0.43,0.067,0.08),accent,1.3)
            case 5,9,10:
                box(0,V3(-0.05,side*0.89,0.14),V3(0.92,0.2,0.34),graphite)
                box(0,V3(0.1,side*0.89,0.32),V3(0.51,0.09,0.08),accent,1.5)
            case 11:
                box(side*0.81,V3(0.75,-side*0.47,0.4),V3(0.22,0.93,0.24),graphite)
            case 12:
                box(0,V3(0,side*0.81,0.15),V3(0.23,0.23,0.25),accent,1.75)
            default: break
            }
        }
        if k == 5 { rim(10,0.47,0.61,0.095,0.11,accent,1.1) }
    }

    static func specialist(_ kind:Int) -> Mesh {
        var m = Mesh()
        let c = hulls[kind].color, metal = 0x6c7493
        switch kind {
        case 8:
            for side: Float in [-1,1] {
                m.hull(V3(1.25,0,0),V3(-0.5,side*0.92,0),V3(-1,side*0.84,0),V3(-0.2,side*0.1,0),0.4,c)
                m.box(-side*0.52,V3(-0.45,side*0.16,0.34),V3(0.87,0.12,0.16),c,1.6)
            }
        case 9:
            m.box(0,.zero,V3(1.6,0.88,0.46),metal)
            m.box(0,.zero,V3(0.85,1.75,0.46),metal)
            for a in [0,tau/4] { m.box(a,V3(0,0,0.34),V3(1.41,0.33,0.21),c,1.25) }
        case 10:
            for side: Float in [-1,1] {
                m.box(side*0.78,V3(0,0,0),V3(2.14,0.38,0.45),metal)
                m.box(side*0.78,V3(0,0,0.27),V3(2.06,0.13,0.12),c,1.3)
                m.box(0,V3(0.48,side*0.42,0),V3(0.17,1.04,0.19),c,1)
            }
        case 11:
            m.hull(V3(1.4,0,0),V3(0.1,-0.83,0),V3(-1,0,0),V3(0.1,0.83,0),0.64,c)
            for side: Float in [-1,1] {
                m.box(-side*0.5,V3(-0.13,side*0.42,0.17),V3(1.45,0.35,0.4),metal)
                m.box(0,V3(-0.75,side*0.36,0.4),V3(0.46,0.31,0.19),c,1.5)
            }
        case 13:
            m.hull(V3(0.9,0,0),V3(0.18,-1.04,0),V3(-1.04,0,0),V3(0.18,1.04,0),0.44,0x4a395d)
            for a:Float in [-0.55,0.55] {
                m.box(a,V3(0.24,0,0.31),V3(1.47,0.2,0.18),c,1.5)
                m.box(a,V3(0.74,0,0.25),V3(0.19,0.4,0.18),0xdac9f2)
            }
            m.rim(8,0.26,0.53,0.065,0.19,c,1.65)
        case 14:
            m.hull(V3(1.17,0,0),V3(0.27,-0.95,0),V3(-1.06,0,0),V3(0.27,0.95,0),0.68,0x756278)
            for side:Float in [-1,1] {
                m.box(side*0.8,V3(0.77,0,0.35),V3(0.34,1.02,0.34),0xc4bdac)
                m.box(side*0.8,V3(0.98,0,0.46),V3(0.10,0.89,0.13),c,1.4)
                for j in 0..<4 {
                    m.box(0,V3(-0.12-Float(j)*0.2,side*0.46,0.32),V3(0.15,0.31,0.23),0x373c4e)
                }
            }
        case 15:
            m.hull(V3(0.86,0,0),V3(-0.21,-0.82,0),V3(-1.22,0,0),V3(-0.21,0.82,0),0.41,0x794359)
            m.rim(10,0.51,0.47,0.18,0.29,0xa59298)
            m.rim(10,0.34,0.49,0.11,0.15,c,1.25)
            for side:Float in [-1,1] {
                m.box(0,V3(-0.7,side*0.58,0.22),V3(0.78,0.22,0.24),0x4b3e51)
                m.box(0,V3(-1.12,side*0.58,0.27),V3(0.19,0.18,0.19),c,1.9)
            }
        default:
            m.hull(V3(1.17,0,0),V3(0,-0.87,0),V3(-1.17,0,0),V3(0,0.87,0),0.82,c)
            for a in [tau/8,-tau/8] { m.box(a,V3(0,0,0.45),V3(1.51,0.1,0.2),0xffeafa,1) }
        }
        m.box(0,V3(0,0,0.66),V3(0.35,0.28,0.19),0xf5fcff,1.1)
        return m
    }

    static func capital(_ index:Int) -> Mesh {
        var m = Mesh()
        let c = capitalTypes[index].color
        let design = index < firstPainBoss ? nil : warships[index-firstPainBoss]
        let fins = design?.fins ?? [2,6,4,3,5,8,7][index]
        let sweep: Float = design?.sweep ?? [0.12,0.57,0,0.08,0.28,0.84,0.35][index]
        let base: Float = index == 0 ? 1.15 : 0.78
        m.hull(V3(base,0,0),V3(0,-0.64,0),V3(-base,0,0),V3(0,0.64,0),0.42,0x515573)
        for i in 0..<fins {
            let a = Float(i)*tau/Float(fins) + (fins == 2 ? tau/4 : 0)
            let extent: Float = index == 6 && i%2 == 0 ? 1.14 : 0.93
            func point(_ x:Float,_ y:Float) -> V3 {
                V3(cos(a)*x-sin(a)*y,sin(a)*x+cos(a)*y,0.12)
            }
            m.hull(point(extent,sweep*0.39),point(0.6,-0.19),point(0.23,0),point(0.58,0.22),0.28,c)
            m.box(a,V3(0.51,0,0.38),V3(0.39,0.095,0.13),0xc9eeff,0.52)
            m.box(a,V3(0.37,0,0.39),V3(0.15,0.24,0.17),0x28344b)
            if let design {
                let span = design.span
                m.box(a,V3(0.72,0,0.32),V3(0.12,span,0.09),0x17253d)
                m.box(a,V3(0.72,0,0.38),V3(0.055,span,0.04),c,1.8)
            }
            if index == 0 || index == 3 { m.box(a,V3(0.53,0,0.18),V3(0.26,0.81,0.22),0x876254) }
        }
        for i in 0..<12 {
            let a = Float(i)*tau/12
            m.box(a,V3(0.31,0,0.44),V3(0.11,0.14,0.12),c,1.6)
        }
        m.rim(24,0.42,0.48,0.09,0.13,0x1d233b)
        m.rim(16,0.24,0.53,0.05,0.08,0xcecede)
        for i in 0..<fins {
            let a = Float(i)*tau/Float(fins) + (fins == 2 ? tau/4 : 0)
            for side:Float in [-1,1] {
                m.box(a,V3(0.58,side*0.116,0.34),V3(0.36,0.063,0.08),0x342745)
                m.box(a,V3(0.66,side*0.116,0.39),V3(0.14,0.034,0.04),c,1.7)
            }
        }
        m.box(tau/8,V3(0,0,0.45),V3(0.29,0.29,0.21),c,1.5)
        return m
    }
}

extension Mesh {
    // Bolt each frame's fittings onto the common station. The meshes share
    // the station pose and remain independent of its paint and reactor colour.
    static func fittingsForFrame(_ frame:Int) -> Mesh {
        var m = Mesh(usesLivery:true)
        let steel = 0x9fadc2, dark = 0x303956, light = 0x59efff
        let count = [4,3,6,8,5][frame]
        for i in 0..<count {
            let a = (Float(i)+0.5)*tau/Float(count)
            switch frame {
            case 0,3:
                let length:Float = frame == 0 ? 21 : 15
                m.box(a,V3(46,0,3),V3(8,length,4),dark)
                m.box(a,V3(47,0,5.2),V3(6,length-2,1.5),steel)
                m.box(a,V3(49,0,6),V3(1,length-3,0.7),light,1.3)
                if frame == 3 { m.box(a,V3(52,0,3),V3(3,6,3),light,0.8) }
            case 1:
                for side:Float in [-1,1] {
                    m.box(a,V3(41,side*3,5),V3(27,3,3),steel)
                    m.box(a,V3(46,side*3,7),V3(14,1,1),light,1.7)
                }
            case 2:
                m.box(a,V3(34,0,3),V3(16,6,5),dark)
                for j in -2...2 {
                    m.box(a,V3(35+Float(j)*2.7,0,6),V3(1.3,6.5,1.4),0xff9e42,0.7)
                }
            default:
                m.box(a,V3(35,0,5),V3(32,1.5,1.5),steel)
                m.box(a,V3(49,0,6),V3(5,9,2),dark)
                for side:Float in [-1,1] {
                    m.box(a,V3(49,side*6,6),V3(4,4,2),light,1.4)
                }
            }
        }
        return m
    }
}
