import Combine
import SwiftUI
import simd

enum Panel { case refit, launch, settings, research, pause, manual, records }

final class Session: ObservableObject {
    let simulation = Simulation()
    @Published var game: Game? { didSet { simulation.replace(with:game) } }
    @Published var panel: Panel? { didSet { updateSimulationControls() } }
    @Published var draft = Mission()
    @Published var prefs = Preferences() { didSet { updateSimulationControls() } }
    @Published var selected: Platform?
    @Published var tool: Int?
    @Published var moving = false
    @Published var speed: Float = 1 { didSet { updateSimulationControls() } }
    @Published var status = ""
    @Published var saveError = ""
    var msaa = false, frameMS = 0.0, renderSize = "", rt = false, deviceName = "", fps = 0, freshFPS = 0
    var supportsRTMSAA = false
    var supportsMSAA: Bool { prefs.tier == 3 ? supportsRTMSAA : msaa }
    let guide = HoverGuide()
    var pointerInside = false
    var pointer = V.zero, pan = V.zero, bounds = V(1200,800), zoom: Float = 1
    var keys = Set<UInt16>()
    var archive = Archive()
    let hudUpdates = PassthroughSubject<Void,Never>()
    var sound: Sound?
    var clock: Double = 0, lastHUD: Double = 0, lastSave: Double = 0, messageUntil: Double = 0
    let file = (CommandLine.arguments.contains("--benchmark") || windowBenchmark ? URL.temporaryDirectory.appending(path:"VOIDWARD-Benchmark") : CommandLine.arguments.contains("--test-profile") ? URL.temporaryDirectory.appending(path:"VOIDWARD-QA") : URL.applicationSupportDirectory).appending(path:"VOIDWARD/operations-v1.json")
    var tint: Int { liveries[prefs.tint] }
    let classicOverride = CommandLine.arguments.contains("--classic-view")
    var battleView: BattleView {
        get { classicOverride ? .classic : prefs.graphics.battleView ?? .oblique }
        set { prefs.graphics.battleView = newValue }
    }
    var camera: BattlefieldCamera {
        BattlefieldCamera(bounds:bounds,view:battleView,pan:pan,zoom:zoom)
    }
    var cursor: V {
        let raw = camera.world(pointer)
        if prefs.snap, tool != nil || moving {
            return polar((length(raw)/40).rounded()*40,(angle(raw)*48/tau).rounded()*tau/48)
        }
        return raw
    }
    var stopped: Bool { panel != nil || game?.finished == true || game?.choices.isEmpty == false }
    func load() {
        if FileManager.default.fileExists(atPath:file.path) {
            do {
                let data = try Data(contentsOf:file)
                let a = try Archive.decode(data)
                archive = a; prefs = a.prefs
            } catch {
                saveError = "Save unreadable. Original preserved in operations-v1.bad."
                do { try FileManager.default.moveItem(at:file,to:file.deletingPathExtension().appendingPathExtension("bad")) }
                catch { saveError = "Save unreadable. Saving disabled."; canSave = false }
            }
        }
        resolveGraphics()
    }
    func resolveGraphics() {
        if !rt && prefs.tier == 3 { prefs.tier = 2 }
        if !supportsMSAA && prefs.graphics.msaa { prefs.graphics.msaa = false }
    }
    var canSave = true
    let writer = DispatchQueue(label:"game.voidward.save",qos:.utility)
    func enter(_ run: Game?) {
        clear(); home(); keys.removeAll(); status = ""; speed = 1
        game = run?.snapshot(); panel = nil; save()
    }
    func home() { zoom = 1; pan = .zero }
    func clear() { guide.clear(); selected = nil; tool = nil; moving = false }
    func tell(_ text: String) { status = text; messageUntil = clock+2.6 }
    func back() {
        if panel != nil { panel = nil; save() }
        else if tool != nil || selected != nil { clear() }
        else if game != nil && !stopped { panel = .pause; save() }
    }
    private func updateSimulationControls() {
        simulation.controls(paused:panel != nil,speed:speed,autoLaunch:prefs.auto)
    }

    func change(save shouldSave:Bool = true,_ action:(Game)->Void) {
        guard let snapshot = simulation.mutate(action) else { return }
        let transitioned = applySnapshot(snapshot)
        objectWillChange.send()
        if shouldSave || transitioned { save() }
    }

    func changePlatform(_ id:Int,_ action:(Game,Platform)->Void) {
        change { game in
            guard let platform = game.towers.first(where:{ $0.id == id }) else { return }
            action(game,platform)
        }
    }

    func choose(_ i: Int) {
        guard let g = game, !stopped else { return }
        clear()
        if i < weapons.count && !g.available(i) { tell("Unlocks at wave \(weapons[i].unlock)"); return }
        let power = i-weapons.count
        if power >= 0 && g.cooldowns[power] > 0 { tell("Ability recharging"); return }
        if power >= 0 && g.radius(for:power) == nil { activate(power); return }
        tool = i
    }
    func click(repeatBuild: Bool) {
        guard game != nil, !stopped else { return }
        let point = cursor
        let movingID = moving ? selected?.id : nil
        if let kind = tool ?? (moving ? selected?.kind : nil) {
            if kind >= weapons.count { activate(kind-weapons.count,at:point); clear(); return }
            var problem: String?
            change(save:false) { game in
                problem = game.problem(kind,point,moving:movingID)
                guard problem == nil else { return }
                if let id = movingID {
                    let tower = game.towers.first { $0.id == id }
                    tower?.pos = point; tower?.drone = point
                } else { game.build(kind,point) }
            }
            if let problem { tell(problem); return }
            if movingID != nil { moving = false }
            else if !repeatBuild { clear() }
            sound?.play(0); save(); return
        }
        var focused: String?, selectedID: Int?
        change(save:false) { game in
            if let e = game.ship(at:point) { game.focus = e.id; focused = e.displayName }
            else { selectedID = camera.platform(at:point,in:game.towers)?.id }
        }
        if let focused { clear(); tell("Focus   /   \(focused)") }
        else { selected = game?.towers.first { $0.id == selectedID } }
    }
    func magnify(_ delta: Float) {
        let anchor = camera.world(pointer)
        zoom = min(3.6,max(0.6,zoom*exp(delta*Float(prefs.sensitivity))))
        pan += camera.world(pointer)-anchor
        clampPan()
    }
    func clampPan() { pan = simd_clamp(pan,V(repeating:-600),V(repeating:600)) }
    func upgradeAll() {
        guard !stopped else { return }
        var message = ""
        var count = 0
        change(save:false) { game in
            let before = game.credits, reactors = game.reactor
            count = game.upgradeAll()
            if count == 0 {
                if game.towers.isEmpty { message = "Build a platform first" }
                else if game.towers.allSatisfy({ $0.level == platformLimit }) { message = "All platforms at maximum" }
                else if game.used >= game.power && (game.systems?.buyReactors != true || game.reactorGain == 0)
                    && !game.towers.contains(where:{ $0.level < platformLimit && $0.upgradePower == 0 }) {
                    message = "Reactor at capacity"
                } else { message = "Insufficient credits" }
            } else {
                let extra = reactors == game.reactor ? "" : "  ·  \(game.reactor-reactors) reactor expansions"
                message = "\(count) upgrades\(extra)  ·  −\(before-game.credits) cr"
            }
        }
        tell(message)
        if count > 0 { sound?.play(0); save() }
    }

    private func activate(_ power:Int,at point:V = .zero) {
        var fired = false
        var message = ""
        change(save:false) { game in
            guard !game.finished, game.choices.isEmpty else { return }
            guard game.cooldowns[power] <= 0 else { message = "Ability recharging"; return }
            if power == 2 && game.hull == game.maxHull { message = "Hull already at maximum"; return }
            game.ability(power,at:point)
            fired = game.cooldowns[power] > 0
            if !fired && power == 8 { message = "No visible targets" }
        }
        if fired { sound?.play(2) }
        if !message.isEmpty { tell(message) }
    }

    func launch() {
        guard game?.phase == .prep else { return }
        clear()
        change { $0.start() }
        if speed == 0 { speed = 1 }
        sound?.play(2)
    }

    // UI state is main-thread only. The independent simulation can continue
    // stepping while AppKit lays out or redraws these readouts.
    func tickUI(_ delta: Double) {
        clock += delta
        if !status.isEmpty && clock > messageUntil { status = "" }
        guard game != nil else { return }
        if !stopped {
            for (code,v) in [(123,V(1,0)),(124,V(-1,0)),(125,V(0,-1)),(126,V(0,1))] where keys.contains(UInt16(code)) {
                let displacement = v*Float(delta)*480/zoom
                pan += displacement/V(1,camera.cosine)
                clampPan()
            }
        }
        if clock-lastHUD >= 0.16 {
            if let snapshot = simulation.snapshot(), applySnapshot(snapshot) { save() }
            guide.inspect(self)
            lastHUD = clock
            DispatchQueue.main.async { [weak self] in self?.hudUpdates.send() }
        }
        if clock-lastSave > 12 { save(); lastSave = clock }
    }

    @discardableResult func applySnapshot(_ snapshot: Game) -> Bool {
        guard let g = game else { return false }
        let phase = g.phase, wave = g.wave, choices = g.choices, reward = g.clearReward
        if snapshot.kills > g.kills { sound?.play(1) }
        if snapshot.hull < g.hull { sound?.play(3) }
        archive.record.kills += snapshot.kills-g.kills
        archive.record.bosses += snapshot.capitals-g.capitals
        g.refresh(from:snapshot)
        if phase != g.phase || wave != g.wave || choices != g.choices {
            moving = false
            if g.finished && phase != g.phase { archive.record.lastReport = RunReport(g) }
            if g.phase == .victory && phase != g.phase { archive.record.wins += 1 }
            let cleared = g.wave - (g.phase == .victory ? 0 : 1)
            if g.mission.endless { archive.record.best = max(archive.record.best,cleared) }
            else { archive.record.campaign = max(archive.record.campaign,cleared) }
            if wave != g.wave { tell("Wave cleared    +\(reward) cr") }
            objectWillChange.send()
            return true
        }
        return false
    }
}
