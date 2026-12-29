import simd
import Foundation

enum BattleView: String, CaseIterable, Codable {
    case classic = "Classic"
    case elevated = "Elevated"
    case oblique = "Oblique"

    var pitch: Float {
        switch self {
        case .classic: return 0
        case .elevated: return 38 * .pi / 180
        case .oblique: return 56 * .pi / 180
        }
    }
}

// Top-left view points, independent of the drawable's pixel density.
// Positive world Y runs towards the viewer. Only model vertices have height.
struct BattlefieldCamera {
    let bounds: V
    let scale: Float
    let cosine: Float
    let sine: Float
    let origin: V

    init(bounds: V, view: BattleView, pan: V, zoom: Float) {
        self.bounds = bounds
        cosine = cos(view.pitch)
        sine = sin(view.pitch)
        let fit: Float
        if view == .classic {
            fit = min((bounds.x-290)/880, (bounds.y-192)/810)
        } else {
            // Reserve horizontal approach lanes and clear the bottom dock.
            fit = min((bounds.x-290)/1000, (bounds.y-264)/(840*cosine))
        }
        scale = max(0.01, fit*zoom)
        origin = V(-112,-18) + pan * V(scale,scale*cosine)
    }

    func screen(_ point: V) -> V {
        bounds/2 + origin + point * V(scale,scale*cosine)
    }

    // Plane coordinates for a sprite attached to an elevated mesh vertex.
    func overlayAnchor(_ point: V, height: Float) -> V {
        point - V(0,height*sine/cosine)
    }

    // Hit-test the socket and the raised turret together. At oblique pitch
    // the top can project beyond the socket or over the next row's margin.
    func platform(at point: V, in towers: [Platform]) -> Platform? {
        let head = overlayAnchor(.zero,height:14)
        var nearest: Platform?
        var best: Float = 23*23
        for tower in towers {
            let delta = point-tower.pos
            let base = length_squared(delta)
            let top = length_squared(delta-head)
            let score = top < 14*14 ? min(base,top) : base
            if score < best {
                best = score
                nearest = tower
            }
        }
        return nearest
    }

    func worldDelta(_ delta: V) -> V {
        delta / V(scale,scale*cosine)
    }

    func world(_ point: V) -> V {
        worldDelta(point - bounds/2 - origin)
    }
}
