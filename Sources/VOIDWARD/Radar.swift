import SwiftUI
import Combine

// Redraw the 44 pt radar without invalidating the layout of the entire HUD.
struct Radar:NSViewRepresentable {
    let s:Session, g:Game
    func makeNSView(context: Context) -> RadarView {
        let v = RadarView()
        v.wantsLayer = true
        v.updates = s.hudUpdates.sink { [weak v] in v?.needsDisplay = true }
        return v
    }
    func updateNSView(_ v:RadarView,context:Context) {
        v.game = g; v.tint = NSColor(s.accent); v.needsDisplay = true
    }
}
final class RadarView:NSView {
    var updates:AnyCancellable?
    var game:Game?
    var tint = NSColor.white
    override var isFlipped: Bool { true }
    override func hitTest(_ point:NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect:NSRect) {
        guard let g = game, let c = NSGraphicsContext.current?.cgContext else { return }
        c.clear(bounds)
        c.setStrokeColor(tint.withAlphaComponent(0.55).cgColor)
        c.strokeEllipse(in:bounds.insetBy(dx:1,dy:1))
        func dot(_ p:V,_ r:CGFloat) {
            c.fillEllipse(in:CGRect(x:bounds.midX+CGFloat(p.x)*bounds.width/1220-r,
                                    y:bounds.midY+CGFloat(p.y)*bounds.height/1220-r,width:2*r,height:2*r))
        }
        c.setFillColor(tint.cgColor); dot(.zero,2.3)
        c.setFillColor(red:0.67,green:0.76,blue:0.84,alpha:1)
        for t in g.towers { dot(t.pos,0.75) }
        c.setFillColor(red:1,green:0.35,blue:0.41,alpha:1)
        if g.phase == .prep { for a in g.vectors { dot(polar(505,a),1.8) } }
        for e in g.enemies where !e.cloaked { dot(e.pos,e.boss == nil ? 1.2 : 2.7) }
    }
}

// Fixed-size numerical readouts avoid remeasuring the glass panels when a
// digit changes. AppKit draws only the labels whose strings actually changed.
struct Readout: NSViewRepresentable {
    let s:Session
    var color:Color = .white
    var size:CGFloat = 13
    var right = false, center = false
    let value:()->String

    func makeNSView(context:Context) -> ReadoutView {
        let v = ReadoutView()
        v.wantsLayer = true
        v.setAccessibilityElement(true)
        v.setAccessibilityRole(.staticText)
        v.updates = s.hudUpdates.sink { [weak v] in v?.refresh() }
        return v
    }
    func updateNSView(_ v:ReadoutView,context:Context) {
        v.read = value; v.color = NSColor(color); v.size = size; v.right = right; v.center = center
        v.refresh(); v.needsDisplay = true
    }
}
final class ReadoutView:NSView {
    var updates:AnyCancellable?
    var read:(()->String)?
    var color = NSColor.white, size:CGFloat = 13, right = false, center = false
    private var text = ""
    override func hitTest(_ point:NSPoint) -> NSView? { nil }
    func refresh() {
        guard let next = read?(), next != text else { return }
        text = next; setAccessibilityValue(next); needsDisplay = true
    }
    override func draw(_ dirtyRect:NSRect) {
        NSGraphicsContext.current?.cgContext.clear(bounds)
        let label = NSAttributedString(string:text,attributes:[.font:NSFont.monospacedDigitSystemFont(ofSize:size,weight:.semibold),.foregroundColor:color])
        let measured = label.size()
        label.draw(at:NSPoint(x:center ? (bounds.width-measured.width)/2 : right ? bounds.width-measured.width : 0,y:(bounds.height-measured.height)/2))
    }
}
