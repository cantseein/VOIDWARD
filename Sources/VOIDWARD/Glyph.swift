import SwiftUI

// A common 24-point grid keeps small glyphs crisp at every backing scale.
enum Symbol: Hashable {
    case weapon(Int), power(Int), ship(Int), boss(Int), research(Int), module(Int)
    case crest, guide, records, settings, play, campaign, endless, arrow, close, shuffle, check
    case medal, locked, launch, pause, credits, energy, reactor, lab, hull, shield, repair
    case sell, move, upgrade, focus, hazard, station, sound, screen, effects, clock, rock
    case sector(Int), speed(Int)

    var drawing: Path {
        var icon = Path()
        func shape(_ points:[CGFloat], _ width:CGFloat = 0) {
            var p = Path()
            p.move(to:CGPoint(x:points[0],y:points[1]))
            for i in stride(from:2,to:points.count,by:2) {
                p.addLine(to:CGPoint(x:points[i],y:points[i+1]))
            }
            if width == 0 { p.closeSubpath(); icon.addPath(p) }
            else { icon.addPath(p.strokedPath(.init(lineWidth:width,lineCap:.round,lineJoin:.round))) }
        }
        func stroke(_ points:CGFloat...) { shape(points,2.1) }
        func disc(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ w:CGFloat = 0) {
            let p = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
            icon.addPath(w == 0 ? p : p.strokedPath(.init(lineWidth:w)))
        }
        func repeatAround(_ count:Int,_ points:[CGFloat],_ width:CGFloat = 0) {
            for j in 0..<count {
                let a = CGFloat(j)*2 * .pi/CGFloat(count)
                var q = [CGFloat]()
                for i in stride(from:0,to:points.count,by:2) {
                    let x = points[i]-12, y = points[i+1]-12
                    q += [12+x*cos(a)-y*sin(a),12+x*sin(a)+y*cos(a)]
                }
                shape(q,width)
            }
        }
        switch self {
        case .crest:
            shape([1,4,7,7,12,16,17,7,23,4,12,24])
            shape([12,0,15,5,12,11,9,5])
        case .weapon(0):
            disc(7,17,4,2.3); stroke(9,10,15,4); stroke(14,15,20,9); shape([10,12,20,2,22,4,12,14])
        case .weapon(1):
            shape([2,16,16,2,20,2,5,17]); shape([7,19,22,4,22,8,8,22]); stroke(3,15,9,21)
        case .weapon(2):
            shape([13,1,17,9,19,7,21,15,17,21,12,23,7,21,3,15,6,7,8,12,11,9])
            disc(12,16.5,3)
        case .weapon(3):
            stroke(3,7,7,3,10,3); stroke(21,17,17,21,14,21)
            shape([14,1,5,14,11,14,9,23,19,10,13,10])
        case .weapon(4):
            disc(12,12,3); repeatAround(3,[12,6,16,6,20,10,20,13],2.2)
        case .weapon(5):
            shape([6,13,11,6,18,2,22,2,22,6,18,13,11,18]); shape([3,11,10,8,6,14,2,15])
            shape([10,18,16,14,13,21,9,22]); stroke(3,21,7,17)
        case .weapon(6):
            shape([12,2,16,10,23,14,22,18,14,15,12,22,10,15,2,18,1,14,8,10]); stroke(3,5,5,8); stroke(21,5,19,8)
        case .weapon(7):
            disc(12,12,5.6); disc(12,12,9,1.6); shape([1,17,22,6,23,8,2,19])
        case .weapon(8):
            repeatAround(6,[12,2,12,12],1.8); repeatAround(6,[9,4,12,7,15,4],1.6)
        case .weapon(9):
            shape([10,22,11,4,13,4,14,22]); shape([2,6,6,4,9,18,7,18]); shape([22,6,18,4,15,18,17,18])
        case .weapon(10):
            stroke(3,5,3,11,8,16); stroke(21,5,21,11,16,16)
            shape([12,1,17,10,12,15,7,10]); stroke(12,17,12,22)
        case .weapon(12):
            disc(7,17,4,2); stroke(10,14,21,3); stroke(14,2,11,6); stroke(22,10,18,13)
        case .weapon(13):
            disc(12,12,5,2); repeatAround(4,[12,5,14,1,21,6,15,5])
        case .weapon(14):
            repeatAround(3,[6,6,12,2,18,6],2.4); disc(12,12,4.3); disc(12,12,7,1.4)
        case .weapon(terminusWeapon):
            disc(12,12,8,1.8); shape([12,5,14,10,19,12,14,14,12,19,10,14,5,12,10,10])
            repeatAround(4,[12,0,12,4],2)
        case .weapon:
            shape([21,2,17,13,11,15,9,12,10,9]); stroke(5,11,13,19); stroke(3,21,9,15); stroke(3,5,7,5)
        case .power(0):
            disc(12,12,4,2); repeatAround(4,[7,4,12,2,17,4],2)
        case .power(1):
            shape([20,1,13,16,8,11]); stroke(3,16,3,19,12,22,21,19,21,16); stroke(4,10,9,5)
        case .power(2),.repair:
            shape([9,3,15,3,15,9,21,9,21,15,15,15,15,21,9,21,9,15,3,15,3,9,9,9])
        case .power(3):
            for y:CGFloat in [3,12] { shape([3,y+6,12,y,21,y+6,21,y+10,12,y+4,3,y+10]) }
        case .power(4),.shield:
            stroke(12,2,21,5,20,14,12,22,4,14,3,5,12,2); shape([12,6,17,8,16,13,12,17])
        case .power(5),.clock:
            stroke(5,3,19,3,17,8,8,16,5,21,19,21,16,16,7,8,5,3); shape([8,6,16,6,12,11])
        case .power(6):
            repeatAround(4,[8,6,12,2,16,6],2.3); disc(12,12,2.5)
        case .power(8):
            for x:CGFloat in [6,12,18] { shape([x,2,x+2,14,x,19,x-2,14]) }; stroke(3,21,21,21)
        case .power(9):
            stroke(20,9,19,5,12,2,5,5,3,11); stroke(4,15,5,19,12,22,19,19,21,13)
            shape([7,13,14,5,12,11,17,11,10,19,12,13])
        case .power,.focus:
            repeatAround(4,[3,8,3,3,8,3],2); shape([12,6,18,12,12,18,6,12])
        case .ship(let i):
            switch i {
            case 0: shape([12,2,21,21,12,16,3,21])
            case 1: for (x,y):(CGFloat,CGFloat) in [(12,2),(6,11),(18,11)] { shape([x,y,x+4,y+10,x,y+7,x-4,y+10]) }
            case 2: shape([12,1,17,9,16,21,8,21,7,9]); stroke(3,9,3,18); stroke(21,9,21,18)
            case 3: shape([12,1,14,12,23,20,14,17,12,23,10,17,1,20,10,12])
            case 4: shape([12,1,17,5,18,19,12,23,6,19,7,5]); stroke(3,7,2,17); stroke(21,7,22,17)
            case 5: disc(12,12,9,2); shape([12,5,17,13,12,19,7,13])
            case 6: stroke(2,5,5,18,12,11,19,18,22,5); shape([12,1,15,6,12,10,9,6])
            case 7: shape([12,1,16,8,16,22,8,22,8,8]); repeatAround(2,[3,4,5,4,5,20,2,16])
            case 8: return Symbol.power(3).drawing
            case 9: stroke(2,8,2,16,7,21); stroke(22,8,22,16,17,21); shape([10,3,14,3,14,9,18,9,18,13,14,13,14,18,10,18,10,13,6,13,6,9,10,9])
            case 10: repeatAround(4,[5,5,10,10],3); disc(12,12,3); stroke(2,9,2,15); stroke(22,9,22,15)
            case 11: shape([12,1,21,13,18,22,12,13,6,22,3,13])
            case 13: stroke(2,17,12,5,22,17); stroke(3,20,12,14,21,20); disc(12,10,2)
            case 14: stroke(2,12,5,4,12,2,19,4,22,12); shape([3,14,12,9,21,14,12,23])
            case 15: disc(12,12,7,2); repeatAround(4,[10,1,14,1,13,5,11,5]); disc(12,12,3)
            default: stroke(12,2,21,12,12,22,3,12,12,2); shape([12,6,16,12,12,18,8,12])
            }
        case .boss(let i):
            let n = i < firstPainBoss ? [2,6,4,3,5,8,7][i] : warships[i-firstPainBoss].fins
            repeatAround(n,[12,1,15,7,12,9,9,7])
            disc(12,12,4.6,1.7); disc(12,12,1.35)
            if i == 0 { stroke(2,6,2,18); stroke(22,6,22,18) }
        case .guide:
            stroke(12,7,3,4,3,18,12,21,21,18,21,4,12,7,12,21); stroke(6,9,9,10); stroke(15,10,18,9)
        case .records:
            shape([3,13,7,13,7,21,3,21]); shape([10,8,14,8,14,21,10,21]); shape([17,3,21,3,21,21,17,21])
        case .settings:
            disc(12,12,6.6,2.5); disc(12,12,2.25); repeatAround(8,[12,2,12,5],2.6)
        case .play: shape([6,2,22,12,6,22])
        case .campaign:
            disc(12,12,9,1.8); shape([16,5,14,14,8,19,10,10])
        case .endless:
            stroke(3,8,8,8,16,16,21,16,23,12,21,8,16,8,8,16,3,16,1,12,3,8)
        case .arrow: stroke(4,20,19,5); stroke(7,5,19,5,19,17)
        case .close: stroke(5,5,19,19); stroke(5,19,19,5)
        case .shuffle: stroke(2,6,7,6,16,18,22,18); stroke(2,18,7,18,16,6,22,6); stroke(18,2,22,6,18,10); stroke(18,14,22,18,18,22)
        case .check: stroke(3,12,10,19,21,5)
        case .medal: disc(12,15,6,2); disc(12,15,2.5); stroke(9,9,5,2,10,2,12,6,14,2,19,2,15,9)
        case .locked: stroke(7,11,7,6,10,3,14,3,17,6,17,11); shape([4,10,20,10,20,21,4,21])
        case .launch,.speed(2):
            shape([2,4,12,12,2,20]); shape([12,4,22,12,12,20])
        case .speed(1): return Symbol.play.drawing
        case .speed: for x:CGFloat in [2,9,16] { shape([x,5,x+6,12,x,19]) }
        case .pause: shape([5,4,10,4,10,20,5,20]); shape([14,4,19,4,19,20,14,20])
        case .credits: stroke(12,2,21,7,21,17,12,22,3,17,3,7,12,2); stroke(15,9,12,7,8,10,8,14,12,17,15,15)
        case .energy: shape([15,1,3,14,11,14,8,23,21,9,13,9])
        case .reactor: disc(12,12,3.5); repeatAround(3,[9,6,5,3,12,1,19,3,15,6])
        case .lab: repeatAround(3,[12,3,20,17],2); repeatAround(3,[12,1,15,5,9,5]); disc(12,12,2.2)
        case .hull: stroke(2,7,12,2,22,7,12,13,2,7); stroke(3,12,12,17,21,12); stroke(3,17,12,22,21,17)
        case .sell: stroke(20,7,6,7,2,11,6,15,17,15,20,18,17,21,5,21); stroke(12,2,12,5)
        case .move: repeatAround(4,[8,6,12,2,16,6],2); stroke(12,3,12,21); stroke(3,12,21,12)
        case .upgrade: stroke(3,12,12,3,21,12); stroke(12,3,12,21)
        case .hazard: stroke(12,2,23,21,1,21,12,2); stroke(12,9,12,13); disc(12,17,1.2)
        case .station: disc(12,12,7,2); disc(12,12,3); repeatAround(4,[12,1,12,6],2)
        case .sound: stroke(2,10,2,14); stroke(7,5,7,19); stroke(12,2,12,22); stroke(17,7,17,17); stroke(22,10,22,14)
        case .screen: stroke(2,4,22,4,22,17,2,17,2,4); stroke(12,17,12,21); stroke(7,21,17,21)
        case .effects: shape([12,1,15,9,23,12,15,15,12,23,9,15,1,12,9,9])
        case .rock: shape([9,2,19,5,22,16,15,22,5,19,2,9])
        case .sector(let i):
            disc(12,12,7,1.8)
            shape([5,5,12,1,19,5,12,9])
            return icon.applying(CGAffineTransform(translationX:12,y:12).rotated(by:CGFloat(i)*CGFloat.pi/2).translatedBy(x:-12,y:-12))
        case .research(let i):
            let marks:[Symbol] = [.weapon(1),.weapon(3),.weapon(5),.weapon(4),.weapon(6),.shield,.reactor,.hull,
                .weapon(8),.weapon(9),.weapon(10),.weapon(11),.weapon(0),.weapon(2),.power(4),.power(5),.power(6),.power(7),.power(1),.credits]
            let base = marks[i/2].drawing
            if i%2 == 0 { return base }
            icon.addPath(base,transform:CGAffineTransform(scaleX:0.76,y:0.76))
            stroke(15,21,19,17,23,21); stroke(15,16,19,12,23,16)
        case .module(let i):
            let marks:[Symbol] = [.energy,.focus,.credits,.clock,.shield,.reactor]
            return marks[i].drawing
        }
        return icon
    }
}

struct Glyph: View, Equatable {
    let symbol: Symbol
    let size: CGFloat
    init(_ symbol: Symbol,_ size: CGFloat = 18) { self.symbol = symbol; self.size = size }
    var body: some View {
        symbol.drawing.applying(CGAffineTransform(scaleX:size/24,y:size/24))
            .fill(.foreground).frame(width:size,height:size).accessibilityHidden(true)
    }
}

struct IconLabel: View {
    let name: String, symbol: Symbol
    init(_ name:String,_ symbol:Symbol) { self.name = name; self.symbol = symbol }
    var body: some View {
        HStack(spacing:6) { Glyph(symbol,16).equatable(); Text(name) }
    }
}
