import SwiftUI

private struct LiquidGlassKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    var useLiquidGlass: Bool {
        get { self[LiquidGlassKey.self] }
        set { self[LiquidGlassKey.self] = newValue }
    }
}

struct GlassSurface: ViewModifier {
    let radius: CGFloat
    @Environment(\.useLiquidGlass) var enabled
    @Environment(\.accessibilityReduceTransparency) var reduce
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius:radius,style:.continuous)
        let solid = content.background(Color(hex:0x09121f),in:shape).overlay(shape.stroke(.white.opacity(0.14)))
        #if compiler(>=6.2)
        if #available(macOS 26.0,*), enabled && !reduce {
            content.glassEffect(.regular.tint(Color(hex:0x07172b).opacity(0.47)),in:shape)
        } else { solid }
        #else
        solid
        #endif
    }
}

struct ButtonSurface: ViewModifier {
    let fill: Color?
    let hover, large: Bool
    @Environment(\.useLiquidGlass) var enabled
    @Environment(\.accessibilityReduceTransparency) var reduce
    func body(content:Content) -> some View {
        let shape = RoundedRectangle(cornerRadius:large ? 14 : 8)
        let solid = content.background(fill ?? .white.opacity(hover ? 0.16 : 0.065),in:shape)
            .overlay(shape.stroke(.white.opacity(hover ? 0.45 : 0.13)))
        #if compiler(>=6.2)
        if #available(macOS 26.0,*), large && enabled && !reduce {
            if let fill {
                content.glassEffect(.regular.tint(fill).interactive(),in:shape)
            } else {
                content.glassEffect(.regular.interactive(),in:shape)
            }
        } else { solid }
        #else
        solid
        #endif
    }
}

struct SettingsView: View {
    @ObservedObject var s: Session
    @State private var page = 0
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Picker("",selection:$page) {
                Text("Display").tag(0); Text("Effects").tag(1); Text("Play & audio").tag(2)
            }.labelsHidden().pickerStyle(.segmented)
            VStack(alignment:.leading,spacing:16) {
                switch page {
                case 0: display
                case 1: effects
                default: play
                }
            }.frame(height:322,alignment:.topLeading)
            Divider()
            HStack {
                Button("Restore defaults") { s.prefs = Preferences() }.buttonStyle(Control(height:38))
                Spacer()
                Button("Done") { s.back() }.buttonStyle(Control(fill:s.accent,height:38))
            }
        }
    }
    @ViewBuilder var display: some View {
        HStack {
            IconLabel("GRAPHICS    /    \(s.deviceName.uppercased())",.screen).labelStyle()
            Spacer()
            ForEach(GraphicsPreset.allCases,id:\.self) { preset in
                Button(preset.rawValue) { s.prefs.apply(preset) }
                    .disabled(preset == .ultra && !s.supportsRTMSAA)
                    .help(preset == .ultra ? "60 fps · 115% · Metal RT · 4× MSAA" : "120 fps · Native · High")
            }
        }
        Picker("",selection:$s.prefs.tier) {
            ForEach(0..<(s.rt ? 4 : 3),id:\.self) { i in Text(tiers[i]).tag(i) }
        }.labelsHidden().pickerStyle(.segmented)
        Text(["Lightweight rendering and minimal effects","Reduced render scale and particle density","Supersampled detail and full effects","Ray-traced self-shadows and ambient occlusion"][s.prefs.tier]).foregroundStyle(Color.muted)
        Grid(alignment:.leading,verticalSpacing:10) {
            GridRow {
                Text("Battle camera")
                Picker("",selection:$s.battleView) {
                    ForEach(BattleView.allCases,id:\.self) { view in Text(view.rawValue).tag(view) }
                }.labelsHidden().pickerStyle(.segmented).gridCellColumns(2).disabled(s.classicOverride)
            }
            GridRow {
                Text("Render scale")
                Picker("",selection:$s.prefs.graphics.resolution) {
                    Text("Follow tier").tag(0)
                    ForEach([60,75,85,100,115,125,150],id:\.self) { i in
                        Text(i == 100 ? "100% · Native" : "\(i)%").tag(i)
                    }
                }.labelsHidden()
                Text("Target \(s.prefs.renderPercent)%").monospacedDigit().foregroundStyle(s.accent)
            }
            GridRow {
                Text("Frame limit")
                Picker("",selection:$s.prefs.fps) {
                    ForEach([30,60,90,120,144,165,240],id:\.self) { Text("\($0) fps").tag($0) }
                }.labelsHidden()
                Toggle("Frame statistics",isOn:$s.prefs.stats)
                .explain(.clock,"Frame statistics","Show presented and fresh simulation FPS, the 95th percentile frame interval and render resolution.")
            }
        }
        Toggle("Adapt resolution to frame time and GPU load",isOn:$s.prefs.graphics.adaptive)
            .explain(.clock,"Adaptive resolution","Lower render scale when frames run late and restore it when load falls.")
        Toggle("4× multisample anti-aliasing",isOn:Binding(
            get:{ s.supportsMSAA && s.prefs.graphics.msaa },
            set:{ s.prefs.graphics.msaa = $0 }
        )).disabled(!s.supportsMSAA)
            .explain(.screen,"Anti-aliasing","Smooths jagged geometry edges. Uses more GPU memory.")
        Text("Render scale is relative to display pixels. Very large frames are capped to limit GPU memory. The interface stays at native resolution.").font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
    }
    @ViewBuilder var effects: some View {
        IconLabel("SPACE & COMBAT",.effects).labelStyle()
        Picker("Backdrop detail",selection:$s.prefs.graphics.sky) {
            Text("Follow tier").tag(-1); Text("Low").tag(0); Text("Medium").tag(1); Text("High").tag(2)
        }.pickerStyle(.segmented)
        Picker("Debris sparks",selection:$s.prefs.graphics.sparks) {
            Text("Follow tier").tag(-1); Text("Off").tag(0); Text("Low").tag(4); Text("High").tag(9); Text("Max").tag(16)
        }.pickerStyle(.segmented)
        Grid(alignment:.leading,verticalSpacing:12) {
            GridRow { Text("Sky brightness"); Slider(value:$s.prefs.graphics.skyBrightness,in:0.25...1.4) }
            GridRow { Text("Flash strength"); Slider(value:$s.prefs.graphics.effectStrength,in:0.15...1) }
        }
        HStack(spacing:18) {
            Toggle("Glow",isOn:$s.prefs.graphics.glow)
                .explain(.effects,"Glow","Add light around engines, power cores and explosions.")
            Toggle("Engine trails",isOn:$s.prefs.graphics.trails)
                .explain(.ship(8),"Engine trails","Draw exhaust behind moving ships to show their heading.")
            Toggle("Reduced motion",isOn:$s.prefs.reduced)
                .explain(.clock,"Reduced motion","Stop decorative station rotation and remove debris sparks.")
        }
        if #available(macOS 26.0,*) {
            Toggle("Liquid Glass panels and controls",isOn:$s.prefs.graphics.glass)
                .explain(.screen,"Liquid Glass panels and controls","Use translucent native glass for the interface when supported.")
        }
    }
    @ViewBuilder var play: some View {
        HStack {
            Text("Interface & reactor"); Spacer()
            ForEach(liveries.indices,id:\.self) { i in
                Button { s.prefs.tint = i } label: {
                    Circle().fill(Color(hex:liveries[i])).frame(width:23,height:23)
                        .overlay { if i == s.prefs.tint { Glyph(.check,13).foregroundStyle(.black) } }
                }.buttonStyle(.plain).accessibilityLabel(["Mint","Amber","Lilac","Ice","Rose"][i])
            }
        }
        HStack(spacing:15) {
            Toggle("Orbit guides",isOn:$s.prefs.guides)
                .explain(.station,"Orbit guides","Show the rings where you can deploy platforms.")
            Toggle("Health bars",isOn:$s.prefs.health)
                .explain(.hull,"Health bars","Show remaining hull above damaged ships, elites and boss parts.")
            Toggle("Snap to grid",isOn:$s.prefs.snap)
                .explain(.focus,"Snap to grid","Align placements to evenly spaced orbits and angles.")
        }
        Toggle("Launch after 35s outside PAIN",isOn:$s.prefs.auto)
                .explain(.launch,"Launch after 35s outside PAIN","Automatically start waves after the preparation timer expires. Wave one waits for you.")
        Divider()
        Grid(alignment:.leading,verticalSpacing:10) {
            GridRow { Text("Zoom speed"); Slider(value:$s.prefs.sensitivity,in:0.25...2) }
            GridRow { IconLabel("Master volume",.sound); Slider(value:$s.prefs.volume) }
            GridRow { Text("Ambience"); Slider(value:$s.prefs.music) }
            GridRow { Text("Sound effects"); Slider(value:$s.prefs.effects) }
        }
    }
}
