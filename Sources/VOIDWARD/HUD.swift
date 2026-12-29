import SwiftUI

let branches = [
    ["Rapid fire","Armour piercing"],["Heavy damage","Pierce four ships"],["Wider blast","Burning ground"],
    ["Long chains","Stun and slow"],["Longer slow","Stronger pull"],["Triple salvo","Heavy payload"],
    ["Reach and speed","Heavy rounds"],["Larger field","Collapse blast"],
    ["Weapon jam","Area damage"],["Wider cone","Heavy shot"],
    ["More recharge","Drain explosion"],["Finish weak hulls","Crack fresh hulls"],
    ["More heat damage","Split beam"],["Seven hits","Rising damage"],["Third blast","Jam on echo"],["40% shorter reload","Double damage"]
]
struct HUD: View {
    @ObservedObject var s: Session
    let g: Game
    var body: some View {
        HStack(spacing:10) {
            VStack(spacing:10) {
                header
                ZStack(alignment:.top) {
                    Color.clear.allowsHitTesting(false)
                    VStack(spacing:6) {
                        Live(s,{ g.enemies.first { $0.boss != nil }?.hp }) {
                            if let boss = g.enemies.first(where: { $0.boss != nil }), let b = boss.boss {
                                VStack {
                                    IconLabel("\(bosses[b])   /   Phase \(boss.phase)",.boss(b)).bold().foregroundStyle(Color(hex:capitalTypes[b].color))
                                    ProgressView(value:boss.hp,total:boss.maxHP).tint(.red)
                                }.frame(width:300).padding(10).plate()
                                    .explain(.boss(b),bosses[b],capitalTypes[b].info,"Destroy the four subsystems to disrupt its attacks.",capitalTypes[b].color)
                            }
                        }
                        if let h = g.hazard {
                            IconLabel(h == "flare" ? "Solar flare  ·  slower shields, stronger Tesla" : h == "anomaly" ? "Gravity anomaly  ·  course drift" : "Debris front  ·  extra hostiles",.hazard).foregroundStyle(Color.amber).padding(8).plate().allowsHitTesting(false)
                        }
                        Spacer()
                        if !s.status.isEmpty || !hint.isEmpty {
                            Text(s.status.isEmpty ? hint : s.status).font(.system(size:13,weight:.medium))
                                .padding(.horizontal,15).padding(.vertical,9).plate(18).allowsHitTesting(false)
                        }
                    }
                }
                VStack(spacing:5) {
                    Live(s,{ g.cooldowns.map { Int(ceil($0)) } }) {
                        PowerStrip(s:s,g:g,remaining:g.cooldowns.map { Int(ceil($0)) })
                    }
                    Divider()
                    WeaponDock(s:s,g:g)
                }.padding(7).plate(18)
            }
            VStack(spacing:12) {
                Live(s,{ [Int(ceil(g.hull)), g.credits >= g.reactorCost ? 1 : 0] }) {
                    station
                }
                ScrollView {
                    Live(s,{ s.selected.map { [Int($0.damage), $0.kills, g.credits >= $0.cost ? 1 : 0] } ?? operationValues }) {
                        if let t = s.selected { inspector(t) }
                        else { operation }
                    }
                }.scrollIndicators(.automatic)
                HStack {
                    Button { s.panel = .manual } label: { Glyph(.guide) }.accessibilityLabel("Field guide").explain(.guide,"Field guide","Look up controls, weapon roles and enemy weaknesses.")
                    Button { s.panel = .settings } label: { Glyph(.settings) }.accessibilityLabel("Settings").explain(.settings,"Settings","Adjust display, effects, controls and audio.")
                    Button { s.panel = .pause; s.save() } label: { IconLabel("Menu",.pause).frame(maxWidth:.infinity) }.explain(.pause,"Pause","Stop the action and open the operation menu.","Esc")
                    Button { s.panel = .records } label: { Glyph(.records) }.accessibilityLabel("Statistics").explain(.records,"Statistics","Inspect damage, kills, credits and power usage for this run.","I")
                }.buttonStyle(Control())
                if g.phase == .prep {
                    Live(s,{ Int(ceil(g.prep)) }) {
                        Button { s.launch() } label: {
                            HStack { Text("Start wave"); Spacer(); if g.mission.pain { Text("\(Int(ceil(g.prep)))s") } else if g.prep > 0 { Text("+\(g.bonus)") }; Glyph(.launch) }
                        }.buttonStyle(Control(fill:s.accent,height:46)).explain(.launch,"Start wave",g.bonus > 0 && g.prep > 0 ? "Call the fleet early to earn \(g.bonus) bonus credits." : "Launch the inbound wave immediately.","Return")
                    }
                }
            }.frame(width:218)
        }.padding(16).padding(.top,9)
    }
    var hint: String {
        if s.moving { return "Click a new location   ·   Esc to cancel" }
        if let k = s.tool {
            if k >= weapons.count { return "Click to target \(powers[k-weapons.count])   ·   Esc to cancel" }
            return "\(weapons[k].name)    /    \(weapons[k].power) power    /    Shift for multiple    /    Esc to cancel"
        }
        if s.speed == 0 { return "Tactical pause   ·   Space to resume" }
        if g.phase == .prep && g.wave == 1 && g.towers.isEmpty { return "Select a platform below, then build in the rings facing the red arrows." }
        return ""
    }
    var header: some View {
        HStack(spacing:14) {
            Button { s.home() } label: {
                Radar(s:s,g:g).frame(width:44,height:44).allowsHitTesting(false)
            }.buttonStyle(.plain).explain(.station,"Threat radar","Red dots show incoming ships. Click to recenter the camera.","C  /  Home").accessibilityLabel("Recenter camera")
            VStack(alignment:.leading,spacing:3) {
                Text("\(g.mission.pain ? "PAIN  •  " : "")WAVE \(g.wave)\(g.mission.endless ? "" : " / \(campaign.count)")").labelStyle()
                Text(g.name).font(.system(size:16,weight:.bold)).lineLimit(1)
            }
            Spacer()
            if s.prefs.stats {
                Live(s,{ s.renderSize+String(s.fps)+String(s.freshFPS)+String(s.frameMS) }) {
                    VStack(alignment:.trailing,spacing:2) {
                        Text("\(s.fps) FPS  •  \(s.frameMS,specifier:"%.1f") ms")
                        Text("\(s.freshFPS) fresh  •  \(s.renderSize)").foregroundStyle(Color.muted)
                    }.font(.system(size:11,design:.monospaced)).help("Presented FPS and 95th percentile frame interval. Fresh FPS counts only displayed frames with a new simulation step.")
                }
            }
            HStack(spacing:4) {
                Glyph(.credits,16).foregroundStyle(Color.amber)
                Readout(s:s,color:.amber,size:14) { "\(g.credits)" }.frame(width:69,height:19)
            }.explain(.credits,"Credits","Spend salvage on platforms, upgrades and repairs.")
            IconLabel("\(g.used)/\(g.power)",.energy).foregroundStyle(s.accent).explain(.energy,"Reactor load","Platforms consume power. Expand the reactor to raise capacity.")
            Divider().frame(height:23)
            HStack(spacing:4) {
                ForEach(g.mission.pain ? [1,2,3] : [0,1,2,3],id:\.self) { i in
                    Button { s.speed = Float(i) } label: {
                        if i == 0 { Glyph(.pause,14) } else { Text("\(i)×") }
                    }.buttonStyle(Control(fill:s.speed == Float(i) ? s.accent : nil,height:29))
                        .accessibilityLabel(i == 0 ? "Tactical pause" : "\(i)× speed")
                        .explain(i == 0 ? .pause : .speed(i),i == 0 ? "Tactical pause" : "\(i)× speed",i == 0 ? "Freeze combat while you build and aim." : "Run the simulation at \(i)× normal speed.")
                }
            }
        }.font(.system(size:14,weight:.semibold)).monospacedDigit().padding(.horizontal,14).frame(height:62).plate()
    }
    var station: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                IconLabel("HULL",.hull).labelStyle(); Spacer()
                Text("\(Int(g.hull.rounded(.up))) / \(Int(g.maxHull))").monospacedDigit().bold()
            }
            ProgressView(value:g.hull,total:g.maxHull).tint(g.hull < g.maxHull*0.3 ? .red : s.accent)
            IconLabel("SHIELD ROUTING",.shield).labelStyle()
            HStack(spacing:5) {
                ForEach(0..<4,id:\.self) { i in
                    Button { s.change { $0.divert(i) } } label: {
                        VStack(spacing:2) {
                            HStack(spacing:2) { Glyph(.sector(i),12); Text(["N","E","S","W"][i]) }
                            Readout(s:s,size:12,center:true) { "\(Int(g.shields[i]))" }.frame(width:30,height:15).allowsHitTesting(false)
                        }.frame(maxWidth:.infinity)
                    }.buttonStyle(Control(fill:g.reinforced == i ? s.accent : nil,height:40))
                        .explain(.sector(i),["North","East","South","West"][i]+" shield","Increase this arc’s capacity by 50%. The opposite arc loses 25%. Click again to balance.","Shift + \(i+1)  ·  Capacity \(Int(g.capacity(i)))")
                }
            }
            Button { s.change { $0.expand() } } label: {
                HStack { IconLabel(g.reactorGain == 0 ? "Reactor" : "Reactor +\(g.reactorGain)",.reactor); Spacer(); Text(g.reactorGain == 0 ? "MAX" : "\(g.reactorCost) cr").foregroundStyle(Color.amber) }
            }.buttonStyle(Control()).disabled(g.credits < g.reactorCost || g.reactorGain == 0).explain(.reactor,"Expand reactor","Buy up to five power per expansion. Maximum capacity is 5,000 power.")
            Button { s.panel = .research } label: {
                HStack { IconLabel("Research",.lab); Spacer(); Text("\(g.points) RP").foregroundStyle(s.accent) }
            }.buttonStyle(Control()).explain(.lab,"Research","Spend research points on permanent upgrades for this run.")
            HStack {
                Text("PLATFORMS").labelStyle()
                Spacer()
                Text("\(g.towers.count) / \(buildLimit)").monospacedDigit()
            }.explain(.station,"Platform capacity","Build between the inner and outer guide rings. Each platform needs space and reactor power.")
            HStack(spacing:6) {
                Button { s.upgradeAll() } label: { Text("Upgrade All").frame(maxWidth:.infinity) }
                    .explain(.upgrade,"Upgrade All","Buy the cheapest levels first. Choose the default branch and reactor policy in Station.",g.systems?.buyReactors == true ? "U  ·  Auto-expand reactor" : "U  ·  Spare power only")
                Button { s.panel = .refit } label: { IconLabel("Station",.station) }
                    .accessibilityLabel("Station").explain(.station,"Station","Customise plating, upgrade systems and configure Upgrade All.")
            }.buttonStyle(Control())
        }.padding(13).plate()
    }
    var waveHint: String {
        if let b = g.orders.first(where:{ $0.boss != nil })?.boss { return capitalTypes[b].info }
        if !g.mission.endless && !g.fleet.note.isEmpty { return g.fleet.note }
        return g.vectors.count == 1 ? "One approach vector. Concentrate fire along the red arrows." : "\(g.vectors.count) approach vectors. Overlap firing arcs around the station."
    }
    var operationValues:[Int] {
        let shield = max(0,(g.barrierUntil ?? 0)-g.time)
        let freeze = max(0,(g.stasisUntil ?? 0)-g.time)
        let hp = g.focus.flatMap { id in g.enemies.first { $0.id == id }?.hp } ?? 0
        return [Int(ceil(g.prep)),g.focus ?? -1,Int(ceil(max(g.surge,0))),
                Int(ceil(shield)),Int(ceil(freeze)),Int(g.hull),Int(hp),g.credits >= 55 ? 1 : 0]
    }
    var operation: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                IconLabel(g.phase == .prep ? "INBOUND" : "HOSTILES",.ship(3)).labelStyle(); Spacer()
                Readout(s:s,right:true) { "\(g.remaining)" }.frame(width:45,height:18)
            }
            if g.phase == .prep {
                if g.mission.pain { Text("PAIN   /   Forced launch").bold().foregroundStyle(.red) } else if g.wave > 1 { Text(g.prep > 0 ? "Early bonus  ·  \(Int(ceil(g.prep)))s" : "Ready for launch").foregroundStyle(Color.amber) }
                Text(waveHint)
                    .font(.system(size:12)).lineLimit(4).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
                if g.hull < g.maxHull && !g.mission.pain {
                    Button {
                        s.change { game in
                            guard game.phase == .prep, !game.mission.pain, game.credits >= 55, game.hull < game.maxHull else { return }
                            let amount = min(game.maxHull-game.hull,118)
                            game.logbook?.restored += amount; game.hull += amount; game.credits -= 55
                        }
                    } label: { IconLabel("Patch +118   /   55 cr",.repair) }.buttonStyle(Control()).disabled(g.credits < 55).explain(.repair,"Patch hull","Restore up to 118 hull during preparation.")
                }
            } else {
                Readout(s:s,color:.muted) { "\(g.kills) kills    ·    \(Int(g.elapsed))s" }.frame(height:18)
            }
            Divider()
            if let focus = g.focus, let e = g.enemies.first(where: { $0.id == focus }) {
                Text("Focus  ·  \(e.displayName)").font(.caption).foregroundStyle(Color.amber)
                ProgressView(value:e.hp,total:e.maxHP).tint(Color.amber)
            }
            if g.barrier { Text("Barrier   \(Int(ceil((g.barrierUntil ?? g.time)-g.time)))s").foregroundStyle(Color.amber) }
            if g.stasis { Text("Stasis   \(Int(ceil((g.stasisUntil ?? g.time)-g.time)))s").foregroundStyle(s.accent) }
            if g.surge > 0 { Text("Surge   \(Int(ceil(g.surge)))s").foregroundStyle(s.accent) }
        }.padding(13).plate()
    }
    func inspector(_ t: Platform) -> some View {
        VStack(alignment:.leading,spacing:9) {
            HStack { IconLabel("\(t.weapon.short)  /  LV \(t.level)",.weapon(t.kind)).bold(); Spacer(); Button { s.clear() } label: { Glyph(.close,16) }.buttonStyle(.plain).accessibilityLabel("Close inspector") }
            if t.path >= 0 { Text(t.weapon.paths[t.path]).foregroundStyle(s.accent).font(.caption) }
            Text("\(t.kills) kills   ·   \(Int(t.damage)) damage").foregroundStyle(Color.muted)
            Picker("Target",selection:Binding(get:{ t.priority },set:{ value in s.changePlatform(t.id) { _, platform in platform.priority = value } })) {
                ForEach(priorities.indices,id:\.self) { Text(priorities[$0]).tag($0) }
            }
            .explain(.focus,"Target priority","Choose which hostile this platform attacks first. A manually focused ship takes precedence.")
            Picker("Tune",selection:Binding(get:{ t.tuning },set:{ value in s.changePlatform(t.id) { _, platform in platform.tuning = value } })) {
                ForEach(calibrations.indices,id:\.self) { Text(calibrations[$0]).tag($0) }
            }.explain(.settings,"Weapon tuning",calibrationNotes[t.tuning])
            Text("Range \(Int(g.reach(t)))  ·  \(calibrationNotes[t.tuning])")
                .font(.caption).foregroundStyle(s.accent)
            if t.level >= 4 {
                let payload = t.payload ?? .standard
                Picker("Payload",selection:Binding(get:{ payload },set:{
                    let payload = $0
                    s.changePlatform(t.id) { $0.fit(payload,to:$1) }
                })) {
                    ForEach(Payload.allCases,id:\.self) { Text($0.name).tag($0) }
                }.disabled(g.phase != .prep)
                    .explain(.weapon(t.kind),"Payload",payload.detail,"Change payloads between waves")
                Text(payload.detail).font(.caption).foregroundStyle(Color.muted)
            } else {
                Text("Payloads unlock at level 4").font(.caption).foregroundStyle(Color.muted)
            }
            if t.level < platformLimit {
                let powerCost = t.upgradePower == 0 ? "No extra power" : "+\(t.upgradePower) power"
                Text("UPGRADE  \(t.cost) CR  ·  \(powerCost)").labelStyle()
                ForEach(t.level == 2 ? [0,1] : [-1],id:\.self) { path in
                    Button { s.changePlatform(t.id) { $0.upgrade($1,path) } } label: {
                        VStack {
                            Text(path == -1 ? "Upgrade" : t.weapon.paths[path]).lineLimit(1).minimumScaleFactor(0.75)
                            if path >= 0 { Text(branches[t.kind][path]).font(.caption2) }
                        }.frame(maxWidth:.infinity)
                    }.buttonStyle(Control(fill:s.accent,height:path == -1 ? 32 : 40)).disabled(g.credits < t.cost || g.used + t.upgradePower > g.power)
                        .explain(.upgrade,path < 0 ? "Upgrade" : t.weapon.paths[path],path < 0 ? "Increase damage, fire rate and range." : branches[t.kind][path]+". This choice locks the specialisation.","\(t.cost) cr  ·  \(powerCost)")
                }
            }
            HStack {
                if g.phase == .prep { Button { s.moving = true } label: { IconLabel("Move",.move) }.explain(.move,"Move","Reposition this platform for free between waves.") }
                Button { s.changePlatform(t.id) { $0.sell($1) }; s.clear() } label: { IconLabel("+\(t.refund)",.sell) }.accessibilityLabel("Sell platform").explain(.sell,"Sell platform","Dismantle the platform and free its reactor power.","Refund  ·  \(t.refund) cr")
            }.buttonStyle(Control())
        }.padding(12).plate()
    }
}

// The HUD refreshes several times a second for radar and health. Keep the
// controls independent of those updates while their displayed values are stable.
private struct WeaponDock: View {
    @ObservedObject var s: Session
    let g: Game
    var body: some View {
        HStack(spacing:3) {
            ForEach(weapons.indices,id:\.self) { i in
                let w = weapons[i], unlocked = g.available(i)
                let color = Color(hex:w.color)
                Button { s.choose(i) } label: {
                    VStack(spacing:5) {
                        HStack(spacing:4) {
                            Text(weaponKeys[i]).font(.system(size:10,design:.monospaced)).foregroundStyle(Color.muted)
                            Glyph(.weapon(i),22).equatable().foregroundStyle(color)
                        }
                        Text(w.short).font(.system(size:11.5,weight:.medium)).lineLimit(1).minimumScaleFactor(0.62)
                        Text(unlocked ? "\(w.cost)" : "W \(w.unlock)").font(.system(size:11,design:.monospaced)).foregroundStyle(unlocked ? Color.amber : Color.muted)
                    }.frame(maxWidth:.infinity).frame(height:70)
                        .background(color.opacity(s.tool == i ? 0.23 : 0.055),in:RoundedRectangle(cornerRadius:9))
                        .overlay(RoundedRectangle(cornerRadius:9).stroke(color.opacity(s.tool == i ? 1 : 0.2)))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(!unlocked)
                    .accessibilityLabel(w.name)
                    .explain(.weapon(i),w.name,w.info,(unlocked ? weaponKeys[i] : "Wave \(w.unlock)")+"  ·  \(w.cost) cr  ·  \(w.power) power  ·  Range \(Int(g.range(i)))",w.color)
            }
        }
    }
}

private struct PowerStrip: View {
    @ObservedObject var s: Session
    let g: Game
    let remaining: [Int]
    var body: some View {
        HStack(spacing:5) {
            ForEach(powers.indices,id:\.self) { i in
                let delay = remaining[i]
                let id = weapons.count+i
                Button { s.choose(id) } label: {
                    HStack(spacing:3) {
                        Glyph(.power(i),15).equatable()
                        Text(powerKeys[i]).font(.system(size:11,weight:.bold,design:.monospaced))
                            .foregroundStyle(s.tool == id ? Color.black : s.accent)
                        Text(delay > 0 ? "\(delay)s" : powers[i]).lineLimit(1).minimumScaleFactor(0.69)
                    }.frame(maxWidth:.infinity)
                }.buttonStyle(Control(fill:s.tool == id ? s.accent : nil,height:30))
                    .disabled(delay > 0)
                    .explain(.power(i),powers[i],g.powerInfo(i),"\(powerKeys[i])  ·  \(g.radius(for:i) == nil ? "Instant" : "Click to target")  ·  \(Int(ceil(g.abilityDelay(i))))s cooldown",s.tint)
                    .accessibilityLabel("\(powerKeys[i])  \(powers[i])")
            }
        }
    }
}

// Only invalidate the small view whose displayed value changed. Updating
// the entire HUD with each radar pulse forces a full glass and control layout.
private struct Live<Value:Equatable,Content:View>: View {
    let session:Session
    let sample:()->Value
    let content:()->Content
    @State private var refresh = false
    init(_ session:Session,_ sample:@escaping ()->Value,@ViewBuilder content:@escaping ()->Content) {
        self.session = session; self.sample = sample; self.content = content
    }
    var body:some View {
        let _ = refresh
        let previous = sample()
        content().onReceive(session.hudUpdates.filter { sample() != previous }) { refresh.toggle() }
    }
}
