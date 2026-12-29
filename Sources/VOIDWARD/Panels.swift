import SwiftUI

struct StationPanel: View {
    @ObservedObject var s:Session
    @State private var confirmDismantling = false
    let g:Game
    func setting<T>(_ key:WritableKeyPath<StationSystems,T>) -> Binding<T> {
        Binding(get:{ (g.systems ?? StationSystems())[keyPath:key] },set:{ value in
            s.change { $0.systems?[keyPath:key] = value }
        })
    }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                IconLabel(frames[g.mission.frame],.station).bold()
                Text(frameDetails[g.mission.frame]).foregroundStyle(Color.muted)
                Spacer()
                IconLabel("\(g.credits) cr",.credits).foregroundStyle(Color.amber)
            }
            Picker("Armour finish",selection:setting(\.finish)) {
                ForEach(finishes.indices,id:\.self) { Text(finishes[$0]).tag($0) }
            }.pickerStyle(.segmented)
            Divider()
            Text("STATION SYSTEMS").labelStyle()
            ForEach(systemNames.indices,id:\.self) { i in
                let rank = g.rank(i)
                let icon = [Symbol.hull,.shield,.focus,.clock][i]
                HStack(spacing:12) {
                    Glyph(icon,24).foregroundStyle(s.accent)
                    VStack(alignment:.leading,spacing:4) {
                        Text(systemNames[i]).bold()
                        Text(systemNotes[i]).font(.callout).foregroundStyle(Color.muted)
                    }
                    Spacer()
                    HStack(spacing:3) {
                        ForEach(0..<4,id:\.self) { j in
                            Capsule().fill(j < rank ? s.accent : .white.opacity(0.15)).frame(width:18,height:6)
                        }
                    }
                    Button {
                        s.change { $0.refit(i) }
                    } label: {
                        Text(rank == 4 ? "MAX" : "+  \(g.refitCost(i)) cr").frame(width:84)
                    }.buttonStyle(Control()).disabled(rank == 4 || g.credits < g.refitCost(i))
                        .explain(icon,systemNames[i],systemNotes[i],"Rank \(rank) of 4")
                }
            }
            Divider()
            Text("UPGRADE ALL    /    U").labelStyle()
            HStack {
                Picker("At level 3",selection:setting(\.branch)) {
                    Text("First path").tag(0); Text("Second path").tag(1)
                }.pickerStyle(.segmented)
                Spacer()
                Toggle("Buy reactor capacity as needed",isOn:setting(\.buyReactors))
            }
            Text("Buys the cheapest levels first, up to level \(platformLimit). Existing paths stay locked. To choose a specific path, upgrade that platform to level 3 manually.").font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
            Divider()
            Button { confirmDismantling = true } label: { IconLabel("Dismantle All Weapons…",.sell) }
                .buttonStyle(Control()).disabled(g.towers.isEmpty || g.finished)
        }.alert("Dismantle all weapons?",isPresented:$confirmDismantling) {
            Button("Cancel",role:.cancel) {}
            Button("Dismantle All",role:.destructive) {
                s.change { $0.sellAll() }
                s.clear()
            }
        } message: {
            Text("Every deployed weapon will be removed. You’ll receive the usual sell refunds and free all weapon reactor load.")
        }
    }
}

struct StatisticsPanel: View {
    @ObservedObject var s:Session
    @State private var tab = 0
    var reports:[RunReport] {
        var list = [RunReport]()
        if let g = s.game { list.append(RunReport(g)) }
        else {
            for key in ["Campaign","Endless"] {
                if let g = s.archive.runs[key] { list.append(RunReport(g)) }
            }
        }
        if s.game?.finished != true, let last = s.archive.record.lastReport { list.append(last) }
        return list
    }
    var body: some View {
        let list = reports
        VStack(alignment:.leading,spacing:16) {
            Picker("Report",selection:$tab) {
                ForEach(list.indices,id:\.self) { i in
                    Text(list[i].phase == .victory || list[i].phase == .defeat ? "Last result" : list[i].mission.title).tag(i)
                }
                Text("Career").tag(list.count)
            }.labelsHidden().pickerStyle(.segmented)
            if list.indices.contains(tab) { report(list[tab]) }
            else { career }
        }
    }
    func metric(_ label:String,_ value:String,_ icon:Symbol) -> some View {
        VStack(alignment:.leading,spacing:6) {
            IconLabel(label,icon).labelStyle()
            Text(value).font(.system(size:19,weight:.bold,design:.rounded)).monospacedDigit()
        }.frame(maxWidth:.infinity,alignment:.leading).padding(12)
            .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:10))
    }
    func report(_ r:RunReport) -> some View {
        let rows = r.weaponsByID.keys.filter { weapons.indices.contains($0) }.sorted {
            r.weaponsByID[$0]!.damage > r.weaponsByID[$1]!.damage
        }
        let log = r.log
        let total = r.weaponsByID.values.reduce(Float(0)) { $0+$1.damage }
        let seconds = Int(log.battleTime)
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("\(r.mission.title)   /   \(difficulties[r.mission.difficulty])   /   \(frames[r.mission.frame])   /   Wave \(r.wave)").bold()
                Spacer()
                Text("\(r.phase.rawValue.capitalized)   ·   \(seconds/60)m \(seconds%60)s in battle").foregroundStyle(s.accent)
            }
            HStack {
                metric("KILLS","\(r.kills)",.focus)
                metric("GUN DAMAGE",Int(total).formatted(),.weapon(0))
                metric("BLOCKED",Int(log.blocked).formatted(),.shield)
                metric("SALVAGE",log.salvage.formatted(),.credits)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:13) {
                    if log.partial { Text("New counters began when this save was updated.").foregroundStyle(Color.amber) }
                    Text("PLATFORMS    /    INCLUDING SOLD").labelStyle()
                    if rows.isEmpty { Text("Deploy a platform to start comparing weapons.").foregroundStyle(Color.muted) }
                    else {
                        Grid(alignment:.leading,horizontalSpacing:16,verticalSpacing:9) {
                            GridRow {
                                Text("Weapon"); Text("Built"); Text("Peak"); Text("Kills"); Text("Damage"); Text("Share")
                            }.font(.caption.bold()).foregroundStyle(Color.muted)
                            ForEach(rows,id:\.self) { k in
                                let item = r.weaponsByID[k]!
                                let share = Double(item.damage/max(1,total))
                                let color = Color(hex:weapons[k].color)
                                GridRow {
                                    IconLabel(weapons[k].short,.weapon(k)).foregroundStyle(color).frame(width:114,alignment:.leading)
                                    Text("\(item.count)"); Text("Lv \(item.peak)"); Text("\(item.kills)")
                                    Text(Int(item.damage).formatted()).frame(width:93,alignment:.trailing)
                                    HStack {
                                        Capsule().fill(.white.opacity(0.1)).frame(width:130,height:6)
                                            .overlay(alignment:.leading) { Capsule().fill(color).frame(width:130*share,height:6) }
                                        Text(share.formatted(.percent.precision(.fractionLength(1))))
                                    }
                                }
                            }
                        }.monospacedDigit()
                    }
                    Divider()
                    Text("STATION & ECONOMY").labelStyle()
                    Text("\(r.capitals) capitals   ·   \(log.eliteKills) elites   ·   \(r.platforms) active platforms   ·   \(r.research) research unlocks")
                    Text("Hull \(Int(ceil(r.hull))) / \(Int(r.maxHull))   ·   \(Int(log.lost)) lost   ·   \(Int(log.restored)) repaired   ·   \(r.used)/\(r.power) power")
                    Text("\(r.credits) cr left   ·   \(log.upgrades) upgrades for \(log.upgradeSpend) cr   ·   \(log.reactorSpend) cr reactor   ·   \(log.refitSpend) cr refits")
                    Divider()
                    Text("POWER ACTIVATIONS").labelStyle()
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),alignment:.leading),count:5),spacing:10) {
                        ForEach(powers.indices,id:\.self) { i in
                            IconLabel("\(powers[i])  \(log.casts[i] ?? 0)",.power(i)).font(.callout)
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,12)
            }.frame(height:300)
        }
    }
    var career: some View {
        let r = s.archive.record
        return VStack(alignment:.leading,spacing:15) {
            HStack {
                metric("KILLS",r.kills.formatted(),.focus)
                metric("CAPITALS","\(r.bosses)",.boss(0))
                metric("VICTORIES","\(r.wins)",.medal)
            }
            Text("Campaign   \(r.campaign) / \(campaign.count)     •     Endless   \(r.best) waves").bold()
            ProgressView(value:Double(r.campaign),total:Double(campaign.count)).tint(s.accent)
            Divider()
            ForEach(Array(["First Contact","Capital Killer","The Last Light","Long Watch","A Thousand Lights"].enumerated()),id:\.offset) { i,name in
                let earned = [r.campaign >= 10,r.bosses > 0,r.wins > 0,r.best >= 30,r.kills >= 1000][i]
                HStack {
                    IconLabel(name,earned ? .medal : .locked).foregroundStyle(earned ? s.accent : Color.muted)
                    Spacer()
                    Text(["Clear campaign wave 10.","Destroy a capital ship.","Win a campaign.","Clear 30 Endless waves.","Destroy 1,000 hostiles."][i]).foregroundStyle(Color.muted)
                }
            }
        }
    }
}
