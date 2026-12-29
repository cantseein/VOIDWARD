import Foundation
import simd

extension Mesh {
    // Lathe a short housing, lens or barrel around an axis tilted from +Z
    // towards the gun's local +X. Keep the end faces independently shaded.
    private mutating func drum(_ origin: V3, radius r: Float, length h: Float,
                               tilt: Float = 0, paint: Int, glow: Float = 0, sides: Int = 10) {
        let axis = simd_quatf(angle:tilt,axis:V3(0,1,0))
        let mat = Material(paint,emission:glow,metalness:glow == 0 ? 0.46 : 0)
        let bevel = min(h*0.3,r*0.22)
        let first = vertices.count
        // Close both ends, including the breech visible behind a tilted gun.
        for i in 0..<sides {
            let a = polar(1,Float(i)*tau/Float(sides))
            let b = polar(1,Float(i+1)*tau/Float(sides))
            for top in [true,false] {
                let z: Float = top ? h : 0
                let n = V3(0,0,top ? 1 : -1)
                let base = UInt32(vertices.count)
                vertices.append(Vertex(V3(0,0,z),n,mat))
                vertices.append(Vertex(V3(top ? a*(r-bevel) : b*r,z),n,mat))
                vertices.append(Vertex(V3(top ? b*(r-bevel) : a*r,z),n,mat))
                indices.append(contentsOf:[base,base+1,base+2])
            }
        }
        band(V(r-bevel,h),V(r,h-bevel),mat,sides:sides)
        band(V(r,h-bevel),V(r,0),mat,sides:sides)
        for i in first..<vertices.count {
            let v = vertices[i]
            vertices[i] = Vertex(axis.act(V3(v.p.x,v.p.y,v.p.z))+origin,
                                 axis.act(V3(v.n.x,v.n.y,v.n.z)),mat)
        }
    }

    // Independent traverse bearing. Its side cheeks slew under the fast
    // weapon head and its central spindle stays seated through recoil.
    static func bearing() -> Mesh {
        var m = Mesh()
        m.drum(V3(0,0,-0.19),radius:0.79,length:0.39,paint:0x38364f,sides:16)
        m.drum(V3(0,0,0.18),radius:0.58,length:0.18,paint:0x17182c)
        for side: Float in [-1,1] {
            m.box(0,V3(-0.09,side*0.66,0.27),V3(0.74,0.23,0.27),0x9095b1)
            m.box(0,V3(-0.15,side*0.66,0.41),V3(0.41,0.11,0.04),0x353451)
        }
        return m
    }

    static func turret(_ kind: Int) -> Mesh {
        var m = Mesh()
        let c = weapons[kind].color, steel = 0x929abd, shell = 0xd3d6ed, dark = 0x29283e
        let sides: [Float] = [-1,1]
        func core(_ x: Float, _ z: Float, _ r: Float) {
            m.drum(V3(x,0,z-0.16),radius:r+0.075,length:0.19,paint:dark)
            m.drum(V3(x,0,z),radius:r,length:0.14,paint:c,glow:1.05)
        }
        func barrel(_ a: Float,_ y: Float,_ length: Float,_ width: Float) {
            m.box(a,V3(length/2,y,0.52),V3(length,width,0.23),steel)
            m.box(a,V3(length-0.1,y,0.52),V3(0.23,width+0.04,0.29),dark)
            m.box(a,V3(length*0.58,y,0.65),V3(length*0.67,width*0.46,0.05),c,0.94)
            m.box(a,V3(length+0.03,y,0.52),V3(0.05,width*0.7,0.13),c,1.2)
        }
        switch kind {
        case 0: // Pulse – paired short reciprocating cannons
            m.box(0,V3(-0.21,0,0.47),V3(0.9,1.02,0.39),shell)
            for s in sides { barrel(0,s*0.26,1.04,0.28) }
            core(-0.24,0.68,0.29)
        case 1: // Split accelerator rails with an open channel
            m.box(0,V3(-0.17,0,0.45),V3(0.94,0.76,0.29),dark)
            for s in sides {
                m.box(0,V3(0.47,s*0.22,0.55),V3(2.08,0.19,0.28),shell)
                m.box(0,V3(0.61,s*0.11,0.66),V3(1.85,0.09,0.11),c,1)
                for x: Float in [0.24,0.56,0.88] {
                    m.box(0,V3(x,s*0.27,0.55),V3(0.11,0.21,0.34),dark)
                }
            }
            core(-0.41,0.7,0.21)
        case 2: // Plasma containment vessel
            m.drum(V3(-0.48,0,0.62),radius:0.48,length:1.08,tilt:tau/4,paint:c,glow:0.7)
            for x: Float in [-0.45,0.31] {
                m.drum(V3(x,0,0.62),radius:0.54,length:0.16,tilt:tau/4,paint:steel)
            }
            m.drum(V3(0.58,0,0.62),radius:0.39,length:0.33,tilt:tau/4,paint:dark)
            m.drum(V3(0.9,0,0.62),radius:0.26,length:0.05,tilt:tau/4,paint:c,glow:1.5)
        case 3: // Tesla coil and fork electrodes
            m.drum(V3(0,0,0.26),radius:0.21,length:0.81,paint:c,glow:0.96)
            for z: Float in [0.41,0.64,0.87] {
                m.drum(V3(0,0,z),radius:0.36,length:0.11,paint:shell)
            }
            for s in sides {
                m.box(s*0.8,V3(0.65,0,0.6),V3(0.2,0.18,0.76),steel)
                m.box(s*0.8,V3(0.65,0,1),V3(0.24,0.21,0.19),c,1.1)
            }
        case 4: // Gravity – three curved field shoes
            core(0,0.49,0.27)
            for j in 0..<3 {
                let a = Float(j)*tau/3
                m.plate(0.41,0.83,bottom:0.29,top:0.69,center:a,span:1.54,bevel:0.09,
                        facets:4,material:Material(steel),edge:Material(dark))
                m.band(V(0.52,0.7),V(0.66,0.7),Material(c,emission:1),sides:4,center:a,span:1.24)
            }
        case 5: // Two three-cell launch pods
            for s in sides {
                m.box(0,V3(0,s*0.37,0.56),V3(1.31,0.56,0.54),steel)
                m.box(0,V3(0,s*0.37,0.81),V3(1.22,0.48,0.11),dark)
                for x: Float in [-0.4,0,0.4] {
                    m.drum(V3(x,s*0.37,0.85),radius:0.155,length:0.12,paint:c,glow:1,sides:6)
                }
            }
        case 6: // Catapult and split hangar doors
            m.box(0,V3(0,0,0.38),V3(1.54,1.18,0.16),dark)
            for s in sides {
                m.box(s*0.17,V3(-0.14,s*0.47,0.63),V3(1.12,0.31,0.43),shell)
                m.box(0,V3(0.07,s*0.18,0.48),V3(1.38,0.1,0.05),c,1.32)
            }
            m.box(0,V3(-0.51,0,0.56),V3(0.19,0.62,0.19),c,1)
        case 7: // A dark throat suspended in a luminous torus
            m.drum(V3(0,0,0.31),radius:0.55,length:0.53,paint:0x0f0a1e)
            m.band(V(0.33,0.91),V(0.66,0.85),Material(c,emission:1.12),sides:16)
            m.band(V(0.66,0.85),V(0.64,0.46),Material(steel),sides:16)
            for s in sides { m.box(0,V3(0,s*0.68,0.68),V3(0.34,0.17,0.78),shell) }
        case 8: // Faceted cryogenic trident
            for i in -1...1 {
                let y = Float(i)*0.38
                m.hull(V3(i == 0 ? 1.39 : 0.88,y,0.72),V3(0,y+0.22,0.5),
                       V3(-0.58,y,0.43),V3(0,y-0.22,0.5),0.24,c)
            }
            core(-0.28,0.63,0.21)
        case 9:
            for j in -2...2 { barrel(Float(j)*0.36,0,1.08,0.19) }
            core(-0.17,0.56,0.31)
        case 10: // Inward facing collector vanes
            for j in 0..<3 {
                let a = Float(j)*tau/3
                m.box(a,V3(0.53,0,0.61),V3(0.29,0.38,0.69),steel)
                m.box(a,V3(0.46,0.14,0.95),V3(0.34,0.51,0.13),c,0.9)
            }
            core(0,0.5,0.26)
        case 11: // Heavy sniper with swept stabilisers
            barrel(0,0,1.51,0.4)
            for s in sides {
                m.hull(V3(0.56,s*0.23,0.49),V3(-0.55,s*0.72,0.73),
                       V3(-0.81,s*0.57,0.78),V3(-0.23,s*0.18,0.42),0.19,c)
            }
            core(-0.14,0.63,0.24)
        case 12: // Helios focusing optics
            m.drum(V3(-0.45,0,0.61),radius:0.17,length:1.75,tilt:tau/4,paint:c,glow:1.18)
            for j in 0..<3 {
                m.drum(V3(Float(j)*0.4,0,0.61),radius:0.49-Float(j)*0.095,
                       length:0.17,tilt:tau/4,paint:j == 1 ? dark : shell)
            }
        case 13:
            m = blade()
            core(0,0.67,0.21)
        case 14: // High elevation mortar
            let axis = V3(0.48,0,0.877)
            let pivot = V3(-0.32,0,0.34)
            m.drum(pivot,radius:0.42,length:0.94,tilt:0.5,paint:steel)
            m.drum(pivot+axis*0.62,radius:0.46,length:0.18,tilt:0.5,paint:c,glow:1)
            m.drum(pivot+axis*0.91,radius:0.41,length:0.12,tilt:0.5,paint:dark)
            m.drum(pivot+axis*1.02,radius:0.29,length:0.04,tilt:0.5,paint:c,glow:1)
        case terminusWeapon:
            for j in 0..<4 {
                let a = Float(j)*tau/4
                m.box(a,V3(0.65,0,0.72),V3(0.29,0.32,0.91),0xc09151)
                m.box(a,V3(0.64,0,1.19),V3(0.25,0.23,0.23),c,1.2)
            }
            m.drum(V3(0,0,0.34),radius:0.3,length:1.06,paint:c,glow:1.14,sides:6)
            m.band(V(0.38,0.83),V(0.79,0.83),Material(c,emission:0.79),sides:16)
        default: preconditionFailure("Missing weapon mesh")
        }
        return m
    }

    static func blade() -> Mesh {
        var m = Mesh()
        let c = weapons[13].color
        m.drum(V3(0,0,0.34),radius:0.64,length:0.24,paint:0x646b89)
        for j in 0..<8 {
            m.box(Float(j)*tau/8,V3(0.67,0.17,0.57),V3(0.26,0.44,0.12),c,0.86)
        }
        return m
    }
}
