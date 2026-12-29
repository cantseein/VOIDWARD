import SwiftUI

extension Color {
    init(hex: Int) {
        let v = rgb(hex)
        self.init(red:Double(v.x),green:Double(v.y),blue:Double(v.z))
    }
    static let glass = Color(hex:0x09121f).opacity(0.95)
    static let muted = Color(hex:0xacbdd1)
    static let amber = Color(hex:0xffc47a)
}
extension Session { var accent: Color { Color(hex:tint) } }
extension View {
    func plate(_ radius: CGFloat = 14) -> some View {
        modifier(GlassSurface(radius:radius))
    }
    func labelStyle() -> some View {
        font(.system(size:11,weight:.semibold,design:.monospaced)).tracking(1.3).foregroundStyle(Color.muted)
    }
}
struct Control: ButtonStyle {
    var fill: Color? = nil
    var height: CGFloat = 32
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        ButtonFace(label:configuration.label,fill:fill,h:height,down:configuration.isPressed).opacity(enabled ? 1 : 0.42)
    }
    struct ButtonFace: View {
        let label: ButtonStyleConfiguration.Label
        let fill: Color?
        let h: CGFloat
        let down: Bool
        @State var hover = false
        var body: some View {
            label.font(.system(size:h > 40 ? 15 : 12,weight:.semibold))
                .foregroundStyle(fill == nil ? Color.white : Color(hex:0x04151b))
                .padding(.horizontal,h > 40 ? 18 : h == 30 || h == 40 ? 4 : 10).frame(height:h)
                .modifier(ButtonSurface(fill:fill,hover:hover,large:h >= 36))
                .contentShape(Rectangle()).brightness(down ? -0.16 : (hover ? 0.07 : 0))
                .onHover { hover = $0 }
        }
    }
}
struct Interface: View {
    @ObservedObject var s: Session
    let renderer: Renderer
    var body: some View {
        let playing = s.game != nil && !s.stopped
        ZStack {
            Battlefield(renderer:renderer)
            if let g = s.game { HUD(s:s,g:g) }
            else { MainMenu(s:s) }
            if s.panel != nil || s.game?.finished == true || s.game?.choices.isEmpty == false {
                Color.black.opacity(0.62).contentShape(Rectangle()).onTapGesture { if s.panel != nil { s.back() } }
                Dialog(s:s)
            }
            if !s.saveError.isEmpty {
                VStack { Spacer(); Text(s.saveError).padding(8).background(.red); }.padding(10)
            }
        }
        .overlay(alignment:.bottom) {
            HoverCard(guide:s.guide).padding(.bottom,playing ? 154 : 14)
                .offset(x:playing ? -112 : 0).allowsHitTesting(false)
        }
        .environment(\.guide,s.guide)
        .onChange(of:s.panel) { s.guide.clear() }
        .onChange(of:s.stopped) { s.guide.clear() }
        .frame(minWidth:1040,minHeight:680).preferredColorScheme(.dark)
        .tint(s.accent).foregroundStyle(.white)
        .environment(\.useLiquidGlass,s.prefs.graphics.glass)
        .onChange(of:s.prefs.volume) { s.sound?.update(s.prefs,active:true) }
        .onChange(of:s.prefs.music) { s.sound?.update(s.prefs,active:true) }
        .onChange(of:s.prefs.effects) { s.sound?.update(s.prefs,active:true) }
    }
}

struct MainMenu: View {
    @ObservedObject var s: Session
    func operation(_ name:String,_ icon:Symbol,_ primary:Bool,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:13) {
                Glyph(icon,21)
                Text(name); Spacer(); Glyph(.arrow,15)
            }.frame(width:302)
        }.buttonStyle(Control(fill:primary ? s.accent : nil,height:50))
        .explain(icon,name,icon == .play ? "Resume the saved operation at its last checkpoint." : icon == .endless ? "Survive escalating waves with every platform available." : "Defend the station for \(campaign.count) waves and defeat \(campaignBosses.count) capital ships.")
    }
    var body: some View {
        GeometryReader { geo in
            VStack(alignment:.leading,spacing:0) {
                HStack(spacing:14) {
                    Glyph(.crest,32).foregroundStyle(s.accent)
                    Text("ORBITAL DEFENCE").labelStyle()
                    Spacer()
                    Button { s.panel = .manual } label: { IconLabel("Field guide",.guide) }.explain(.guide,"Field guide","Review controls, platforms, enemies and capital ships.")
                    Button { s.panel = .records } label: { IconLabel("Statistics",.records) }.explain(.records,"Service record","View campaign progress, victories and medals.")
                    Button { s.panel = .settings } label: { IconLabel("Settings",.settings) }.explain(.settings,"Settings","Adjust graphics, audio, controls and the interface.")
                }.buttonStyle(Control(height:36))
                Spacer()
                VStack(alignment:.leading,spacing:12) {
                    HStack(spacing:10) {
                        Rectangle().frame(width:30,height:2)
                        Text("SECTOR  07   /   OUTER ORBIT").font(.system(size:11,weight:.semibold,design:.monospaced)).tracking(1.6)
                    }.foregroundStyle(s.accent)
                    Text("VOIDWARD").font(.system(size:min(geo.size.width*0.073,108),weight:.black))
                        .tracking(-3).italic().fixedSize()
                        .foregroundStyle(LinearGradient(stops:[
                            .init(color:Color(hex:0xffd6ab),location:0.09),
                            .init(color:.white,location:0.22),
                            .init(color:Color(hex:0xf5faff),location:0.48),
                            .init(color:Color(hex:0xb5c5e4),location:0.63),
                            .init(color:Color(hex:0xe2ebff),location:0.85)
                        ],startPoint:.top,endPoint:.bottom))
                        .shadow(color:Color(hex:0x5760ac).opacity(0.85),radius:0.5,y:2)
                        .shadow(color:Color(hex:0x865bff).opacity(0.32),radius:18,y:3)
                    Text("The last light in an endless void.").font(.system(size:19,weight:.regular)).foregroundStyle(Color.muted)
                }.padding(.bottom,38)
                VStack(alignment:.leading,spacing:11) {
                    ForEach(["Campaign","Endless"],id:\.self) { key in
                        if let g = s.archive.runs[key] {
                            operation("Continue \(key)  ·  \(g.wave)",.play,key == "Campaign" || s.archive.runs["Campaign"] == nil) { s.enter(g) }
                        }
                    }
                    operation("New Campaign",.campaign,s.archive.runs.isEmpty) { s.draft.endless = false; s.panel = .launch }
                    operation("Endless Survival",.endless,false) { s.draft.endless = true; s.panel = .launch }
                }
                Spacer()
                HStack {
                    Circle().fill(s.accent).frame(width:7,height:7).shadow(color:s.accent,radius:6)
                    Text("STATION ONLINE").labelStyle(); Spacer()
                    Text("\(s.deviceName.uppercased())   /   \(tiers[s.prefs.tier].uppercased())").labelStyle()
                }
            }.padding(.horizontal,geo.size.width*0.062).padding(.vertical,36)
        }
    }
}

struct Dialog: View {
    @ObservedObject var s: Session
    @State var tab = 0
    var title: String {
        switch s.panel {
        case .launch: return s.draft.endless ? "Endless Survival" : "New Campaign"
        case .settings: return "Settings"
        case .research: return "Research"
        case .manual: return "Field guide"
        case .refit: return "Station"
        case .records: return "Statistics"
        case .pause: return "Paused"
        case nil: return s.game?.finished == true ? (s.game?.phase == .victory ? "Signal secured" : "Station lost") : "Choose a module"
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Text(title).font(.system(size:26,weight:.bold)); Spacer()
                if s.panel != nil { Button { s.back() } label: { Glyph(.close,16) }.buttonStyle(Control()).accessibilityLabel("Close").help("Close this panel") }
            }
            Divider()
            switch s.panel {
            case .launch: launch
            case .settings: settings
            case .manual: guide
            case .refit: if let g = s.game { StationPanel(s:s,g:g) }
            case .records: StatisticsPanel(s:s)
            case .research: if let g = s.game { research(g) }
            case .pause, nil: if let g = s.game { intermission(g) }
            }
        }.padding(26).frame(width:[.research,.records,.refit].contains(s.panel) ? 720 : 548).plate(22)
        .shadow(color:.black.opacity(0.55),radius:45).contentShape(Rectangle())
    }
    func action(_ title:String, primary:Bool = false, _ perform:@escaping () -> Void) -> some View {
        Button(action:perform) { Text(title).frame(maxWidth:.infinity) }.buttonStyle(Control(fill:primary ? s.accent : nil,height:42))
    }
    func segments(_ items:[String],_ index:Binding<Int>) -> some View {
        Picker("",selection:index) {
            ForEach(items.indices,id:\.self) { i in Text(items[i]).tag(i) }
        }.labelsHidden().pickerStyle(.segmented)
    }
    var launch: some View {
        Group {
            IconLabel("DIFFICULTY",.hazard).labelStyle()
            Picker("",selection:$s.draft.difficulty) {
                ForEach(difficultyOrder,id:\.self) { i in Text(difficulties[i]).tag(i) }
            }.labelsHidden().pickerStyle(.segmented)
            if s.draft.pain {
                Text("PAIN   /   Elites from wave one. A boss every wave from 16. Forced launches after 18s, then 8s. No tactical freeze, hull patches or early bonus. Powers recharge 40% slower.").font(.callout.bold()).foregroundStyle(Color(hex:0xff8490)).fixedSize(horizontal:false,vertical:true)
            }
            IconLabel("STATION FRAME",.station).labelStyle()
            segments(frames,$s.draft.frame)
            Text(frameDetails[s.draft.frame]).foregroundStyle(s.accent)
            HStack {
                Text("Seed"); TextField("Seed",value:$s.draft.seed,format:.number.grouping(.never))
                    .textFieldStyle(.roundedBorder)
                Button { s.draft.seed = .random(in:1...UInt32.max) } label: { Glyph(.shuffle) }.buttonStyle(Control()).accessibilityLabel("Random seed").explain(.shuffle,"Random seed","Generate a different set of attack directions and formations.")
            }
            HStack {
                if !s.draft.endless && !s.draft.pain {
                    Toggle("All weapons",isOn:$s.draft.fullArsenal).explain(.weapon(0),"All weapons","Unlock every platform from wave one. Construction still costs credits and power.")
                }
                if !s.draft.pain { Toggle("+500 credits",isOn:$s.draft.rich).explain(.credits,"Starting funds","Add 500 credits to your starting budget.") }
                Toggle("Faster spawns",isOn:$s.draft.blitz).explain(.speed(2),"Faster spawns","Reduce the time between incoming ships by 35%.")
            }
            if s.archive.runs[s.draft.title] != nil {
                Text("Starting replaces the saved \(s.draft.title) run.").foregroundStyle(Color.amber)
            }
            action("Start \(s.draft.title)",primary:true) { s.enter(Game(s.draft)) }
        }
    }
    var settings: some View { SettingsView(s:s) }
    var guide: some View {
        VStack(alignment:.leading,spacing:15) {
            segments(["Controls","Platforms","Fleet","Bosses"],$tab)
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    if tab == 0 {
                        ForEach([
                            "Hover over equipment, research, ships or the station to see what they do. Space freezes combat for inspection outside PAIN.",
                            "Deploy platforms in the rings facing the red arrows. Start with a Railgun near the inner ring and two Pulse Cannons farther out.",
                            "1–9, 0, −, =, [, ], \\   Select a platform. Click to deploy. Hold Shift to build several. Click an existing platform to manage it. At level 3, choose a specialisation.",
                            "Tune each platform for range, fire rate, heavier shots or close defence. At level 4, fit Ion, Piercing or Snare payloads between waves. Move platforms for free during preparation.",
                            "Return   Call a wave early for credits. Space   Freeze or resume combat. You can still build while time is frozen.",
                            "Click a ship or boss subsystem to focus fire. Right click to clear. Drag with the right button or use arrows to pan. Scroll or pinch to zoom. Home or C recentres.",
                            "Shift + 1–4   Reinforce a shield clockwise from North. Opposite capacity drops. Repeat to balance.",
                            "Q   Aim EMP to strip shields, reveal and disable ships. W   Mark a delayed orbital strike. E   Repair hull. R   Boost fire rate and regeneration for 8 seconds.",
                            "Z   Barrier absorbs 85% of incoming damage. X   Stasis slows enemy flight and fire. V   Aim Repulse to push hostiles back. B   Mark a group to amplify platform damage.",
                            "N   Salvo fires orbital bolts at visible threats. M   Flux reloads platforms and cuts other cooldowns by 10 seconds.",
                            "U   Upgrade All spends credits on the cheapest levels. Configure branches and reactor purchases in Station. I   Statistics.",
                            "Spend research points during a run. Pick a permanent module every five waves. Clear \(campaign.count) waves to win a campaign. Endless escalates until the station falls.",
                            "Esc   Cancel placement or pause. ⌘,   Settings. ⌃⌘F   Full screen."
                        ],id:\.self) { Text($0).fixedSize(horizontal:false,vertical:true) }
                    } else {
                        ForEach(0..<(tab == 1 ? weapons.count : tab == 2 ? hulls.count : bosses.count),id:\.self) { i in
                            entry(tab == 3 ? i < firstPainBoss ? campaignBossOrder[i] : i : i)
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(height:390).id(tab)
        }
    }
    func entry(_ i:Int) -> some View {
        let info: Explanation
        switch tab {
        case 1:
            let w = weapons[i]
            info = Explanation(.weapon(i),w.name,w.info,"Wave \(w.unlock)   /   \(w.cost) cr   /   \(w.power) power",w.color)
        case 2:
            let h = hulls[i]
            info = Explanation(.ship(i),h.name,h.info,"",h.color)
        default:
            let b = capitalTypes[i]
            let wave = campaign.firstIndex { $0.boss == i }
            info = Explanation(.boss(i),b.name,b.info,wave.map { "Wave \($0+1)" } ?? "PAIN  /  16+",b.color)
        }
        return HStack(spacing:14) {
            Glyph(info.symbol,30).foregroundStyle(Color(hex:info.tint))
            VStack(alignment:.leading,spacing:4) {
                Text(info.title).bold().foregroundStyle(Color(hex:info.tint))
                Text(info.body).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                if !info.detail.isEmpty { Text(info.detail).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
    func research(_ g: Game) -> some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("\(g.points) RP").font(.headline).foregroundStyle(s.accent)
                segments(["Core","Weapons","Powers & economy"],$tab)
            }
            Text("Each row is a branch. Buy the left upgrade to unlock the right.").foregroundStyle(Color.muted)
            ScrollView {
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:9) {
                    ForEach(Array([0..<16,16..<28,28..<40][tab]),id:\.self) { i in
                        let known = g.techs.contains(i)
                        Button { s.change { $0.research(i) } } label: {
                            VStack(alignment:.leading,spacing:5) {
                                HStack(spacing:7) {
                                    Glyph(.research(i),20).foregroundStyle(s.accent)
                                    Text(tech[i].name).bold().lineLimit(1).minimumScaleFactor(0.8)
                                    Spacer()
                                    if known { Glyph(.check,15).foregroundStyle(s.accent) }
                                    else { Text("\(2+i%2) RP").font(.caption).foregroundStyle(Color.amber) }
                                }
                                Text(tech[i].info).font(.system(size:12)).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                            }.padding(12).frame(maxWidth:.infinity,minHeight:83,alignment:.leading).background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:9))
                        }.buttonStyle(.plain).disabled(known || g.points < 2+i%2 || (i%2 == 1 && !g.techs.contains(i-1)))
                            .explain(.research(i),tech[i].name,tech[i].info,known ? "Researched" : i%2 == 1 && !g.techs.contains(i-1) ? "Requires "+tech[i-1].name : "\(2+i%2) research points")
                    }
                }
            }.frame(height:400).id(tab)
        }
    }
    func intermission(_ g: Game) -> some View {
        VStack(spacing:12) {
            Text("\(g.mission.title)   /   \(difficulties[g.mission.difficulty])   /   Wave \(g.wave)   /   \(g.kills) kills")
            if g.choices.isEmpty {
                action("Statistics") { s.panel = .records }
                Text("\(frames[g.mission.frame])     •     Seed \(String(g.mission.seed))").foregroundStyle(Color.muted)
                ForEach(relics.indices,id:\.self) { i in
                    if g.modules[i] > 0 { Text("\(relics[i]) × \(g.modules[i])    \(benefits[i])").foregroundStyle(s.accent) }
                }
                if !g.finished {
                    action("Resume",primary:true) { s.back() }
                    action("Settings") { s.panel = .settings }
                } else { action("Retry",primary:true) { s.enter(Game(g.mission)) } }
                action(g.finished ? "Main menu" : "Save and return to menu") { s.save(); s.enter(nil) }
            } else {
                ForEach(g.choices,id:\.self) { i in
                    Button { s.change { $0.selectModule(i) } } label: {
                        HStack { Glyph(.module(i),20).foregroundStyle(s.accent); Text(relics[i]); Spacer(); Text(benefits[i]) }
                    }.buttonStyle(Control(height:44))
                        .explain(.module(i),relics[i],benefits[i]+" for the rest of this run. Stacks with previous modules.")
                }
            }
        }
    }
}
