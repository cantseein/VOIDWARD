import simd

extension Mesh {
    // Common axes with the capital ships. All dimensions are fractions of
    // the simulation hull radius. Only the instance transform changes in flight.
    static func ship(_ k: Int) -> Mesh {
        var m = Mesh()
        let c = hulls[k].color, steel = 0x9e8299, graphite = 0x392a43
        let sides: [Float] = [-1,1]
        func keel(_ nose: Float, _ beam: Float, _ h: Float, _ color: Int) {
            m.hull(V3(nose,0,0),V3(-0.21,beam,0),V3(-1,0,0),V3(-0.21,-beam,0),h,color)
        }
        switch k {
        case 0: // Scout – dart with short tail planes
            keel(1.21,0.46,0.45,c)
            for s in sides {
                m.hull(V3(0.21,0,0),V3(-0.52,0.91*s,0.06),V3(-0.88,0.88*s,0.23),
                       V3(-0.65,0,0.12),0.16,c)
            }
        case 1: // Swarmer – low triangle count for the smallest fighter
            keel(1.1,0.79,0.48,c)
            m.box(0,V3(-0.72,0,0),V3(0.35,0.49,0.33),0xffb26e,1.1)
            for s in sides { m.box(0,V3(0.25,s*0.52,0.08),V3(0.94,0.17,0.2),c,0.58) }
        case 2:
            keel(1.14,0.6,0.53,graphite)
            for s in sides {
                m.hull(V3(0.78,0.41*s,0),V3(-0.55,s,0),V3(-0.91,0.47*s,0),
                       V3(0.08,0,0),0.37,c)
            }
        case 3: // Needle fuselage with raked fins
            keel(1.42,0.28,0.39,c)
            for s in sides {
                m.hull(V3(0.48,0,0),V3(-0.8,s,0.14),V3(-0.62,0.39*s,0),
                       V3(-0.38,0,0),0.17,c)
            }
        case 4:
            keel(1,0.92,0.61,0x704354)
            for s in sides {
                for j in 0..<3 {
                    let x = 0.57-Float(j)*0.53
                    m.hull(V3(x+0.42,s*0.36,0),V3(x,s*0.94,0.06),
                           V3(x-0.38,s*0.84,0),V3(x-0.12,s*0.27,0.19),0.38,j == 1 ? steel : c)
                }
            }
        case 5: // Wide carrier shoulders and shield projector
            keel(0.84,0.75,0.55,graphite)
            for s in sides {
                m.hull(V3(0.89,s*0.76,0),V3(-0.38,s,0),V3(-0.94,s*0.54,0),
                       V3(0.17,0,0),0.38,c)
            }
            m.band(V(0.21,0.48),V(0.81,0.24),Material(steel),sides:12)
        case 6:
            keel(1.2,0.28,0.45,0x553e7d)
            for s in sides {
                m.hull(V3(1.07,s*0.83,0),V3(-0.62,s*0.91,0),V3(-0.79,0,0),
                       V3(0.23,0,0),0.27,0x704789)
                m.box(s*0.44,V3(0.42,s*0.25,0.2),V3(0.98,0.08,0.11),c,1)
            }
        case 7: // Siege ship – broad twin outriggers and central bore
            keel(1.07,0.73,0.59,0x714556)
            for s in sides {
                m.hull(V3(0.98,s*0.62,0),V3(-0.45,s*1.04,0),V3(-0.95,s*0.61,0),
                       V3(0,s*0.28,0),0.5,c)
                m.box(0,V3(0.72,s*0.14,0.24),V3(0.97,0.19,0.28),steel)
            }
            m.box(0,V3(0.87,0,0.27),V3(0.75,0.1,0.13),c,1.5)
        default: m = specialist(k)
        }
        m.fittings(k)
        return m
    }

    static func subsystem() -> Mesh {
        var m = Mesh()
        m.band(V(0.03,0.51),V(0.93,0.34),Material(0x744759),sides:8)
        m.band(V(0.93,0.34),V(0.87,-0.31),Material(0x382638),sides:8)
        m.rim(8,0.63,0.46,0.17,0.23,0xff8164,0.84)
        m.box(0,V3(0,0,0.51),V3(0.54,0.54,0.27),0xffdf9d,1.1)
        return m
    }

    static func fighter() -> Mesh {
        var m = Mesh()
        let c = weapons[6].color
        m.hull(V3(1.27,0,0),V3(-0.61,1,0),V3(-0.35,0,0),V3(-0.61,-1,0),0.38,0xcedaf7)
        m.box(0,V3(0.04,0,0.31),V3(0.84,0.32,0.26),c,1.1)
        for s: Float in [-1,1] { m.box(0,V3(-0.61,s*0.59,0),V3(0.38,0.31,0.33),c,1.32) }
        return m
    }

    static func missile() -> Mesh {
        var m = Mesh()
        m.hull(V3(1.26,0,0),V3(0,0.33,0),V3(-1,0,0),V3(0,-0.33,0),0.31,0xffdfba)
        for s: Float in [-1,1] { m.box(-s*0.49,V3(-0.68,s*0.05,0),V3(0.67,0.18,0.26),0xff7753) }
        m.box(0,V3(-0.92,0,0),V3(0.33,0.32,0.32),0xff994b,1.8)
        return m
    }

    static func shard() -> Mesh {
        var m = Mesh()
        m.hull(V3(1,0,0),V3(-0.3,0.56,0),V3(-0.91,0,0),V3(-0.37,-0.31,0.26),0.39,0x9b6c73)
        m.box(0,V3(-0.43,0,0.22),V3(0.46,0.16,0.2),0xff8531,1.23)
        return m
    }
}
