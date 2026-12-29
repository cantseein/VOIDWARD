import SwiftUI
import simd

struct Explanation: Equatable {
    let symbol: Symbol
    let title, body, detail: String
    let tint: Int
    init(_ symbol:Symbol,_ title:String,_ body:String,_ detail:String = "",_ tint:Int = 0x7eeedc) {
        self.symbol = symbol; self.title = title; self.body = body; self.detail = detail; self.tint = tint
    }
}

final class HoverGuide: ObservableObject {
    @Published private(set) var current: Explanation?
    private var control: Explanation?
    private var world: Explanation?
    private func update() {
        let next = control ?? world
        if current != next { current = next }
    }
    func hover(_ item:Explanation,_ inside:Bool) {
        if inside { control = item }
        else if control?.title == item.title { control = nil }
        update()
    }
    func refresh(_ old:Explanation,_ item:Explanation) {
        if control == old { control = item; update() }
    }
    func clear() { control = nil; world = nil; update() }
    func inspect(_ s:Session) {
        guard let g = s.game, !s.stopped, s.pointerInside, s.tool == nil, !s.moving,
              s.pointer.x < s.bounds.x-242, s.pointer.y > 90, s.pointer.y < s.bounds.y-150 else {
            if world != nil { world = nil; update() }
            return
        }
        let p = s.cursor
        if let e = g.ship(at:p) {
            if e.asteroid {
                world = Explanation(.rock,"Asteroid","Destroy it before impact to prevent shield damage.")
            } else if let b = e.boss ?? e.parent.flatMap({ id in g.enemies.first(where: { $0.id == id })?.boss }) {
                let c = capitalTypes[b]
                world = Explanation(.boss(b),e.parent == nil ? c.name : "\(c.name) · Subsystem",c.info,"Click to focus fire",c.color)
            } else {
                world = Explanation(.ship(e.kind),(e.elite ? "Elite " : "")+e.spec.name,e.spec.info,"Click to focus fire",e.spec.color)
            }
        } else if let t = s.camera.platform(at:p,in:g.towers) {
            world = Explanation(.weapon(t.kind),t.weapon.name+" · Lv \(t.level)",t.weapon.info,"Click to manage  ·  Range \(Int(g.reach(t)))",t.weapon.color)
        } else if length_squared(p) <= 64*64 {
            world = Explanation(.station,frames[g.mission.frame],frameDetails[g.mission.frame],"Protect the hull to survive",s.tint)
        } else { world = nil }
        update()
    }
}

private struct GuideKey: EnvironmentKey { static let defaultValue: HoverGuide? = nil }
extension EnvironmentValues {
    var guide: HoverGuide? {
        get { self[GuideKey.self] }
        set { self[GuideKey.self] = newValue }
    }
}

private struct Explain: ViewModifier {
    @Environment(\.guide) var guide
    let item: Explanation
    func body(content:Content) -> some View {
        content.contentShape(Rectangle())
            .onHover { guide?.hover(item,$0) }
            .onChange(of:item) { old,new in guide?.refresh(old,new) }
            .onDisappear { guide?.hover(item,false) }
            .accessibilityHint([item.body,item.detail].joined(separator:" "))
    }
}

extension View {
    func explain(_ icon:Symbol,_ title:String,_ body:String,_ detail:String = "",_ tint:Int = 0x7eeedc) -> some View {
        modifier(Explain(item:Explanation(icon,title,body,detail,tint)))
    }
}

struct HoverCard: View {
    @ObservedObject var guide: HoverGuide
    var body: some View {
        if let tip = guide.current {
            HStack(spacing:13) {
                Glyph(tip.symbol,28).foregroundStyle(Color(hex:tip.tint))
                VStack(alignment:.leading,spacing:4) {
                    Text(tip.title).font(.system(size:14,weight:.bold)).foregroundStyle(Color(hex:tip.tint))
                    Text(tip.body).font(.system(size:13)).foregroundStyle(.white)
                    if !tip.detail.isEmpty { Text(tip.detail).font(.system(size:11,weight:.medium,design:.monospaced)).foregroundStyle(Color.muted) }
                }.fixedSize(horizontal:false,vertical:true)
            }.padding(.horizontal,17).padding(.vertical,12).frame(maxWidth:454,alignment:.leading)
                .background(Color(hex:0x071321).opacity(0.98),in:RoundedRectangle(cornerRadius:15))
                .overlay(RoundedRectangle(cornerRadius:15).stroke(Color(hex:tip.tint).opacity(0.45)))
                .shadow(color:.black.opacity(0.48),radius:14,y:4)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
