import Foundation
import simd

typealias V = SIMD2<Float>
typealias V3 = SIMD3<Float>
typealias V4 = SIMD4<Float>
let tau = Float.pi * 2
func polar(_ r: Float, _ a: Float) -> V { V(cos(a), sin(a)) * r }
func angle(_ p: V) -> Float { atan2(p.y, p.x) }

struct RNG {
    var state: UInt64
    mutating func next() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float(state >> 40) / 16777216
    }
}

let difficulties = ["Cadet","Commander","Nightmare","PAIN","Agony"]
// Saved missions use index 3 for PAIN.
let difficultyOrder = [0,1,2,4,3]
let frames = ["Citadel","Vanguard","Foundry","Bastion","Relay"]
let frameDetails = ["+180 hull and 35 extra shield per sector", "+20% fire rate and +20 range", "+160 credits and 15% more salvage","+55 shields per arc and 25% faster regeneration","+8 power and 15% faster ability recharge"]
let calibrations = ["Standard","Long range","Rapid fire","Heavy shot","Guard"]
let calibrationNotes = [
    "Balanced",
    "+22% range, −14% damage",
    "+25% fire rate, −14% range",
    "+30% damage, 25% longer reload",
    "+20% fire rate near the station, −8% range"
]
let firstBuildRadius: Float = 95
let lastBuildRadius: Float = 360
let buildLimit = 84

enum Payload: Int, Codable, CaseIterable {
    case standard, ion, penetrator, snare

    var name: String { ["Standard","Ion","Piercing","Snare"][rawValue] }
    var detail: String {
        ["Standard damage.","+45% shield damage, −16% hull damage.",
         "+35 percentage points of armour penetration, −18% shield damage.",
         "Slow ships for 0.8 seconds, −18% damage."][rawValue]
    }
}
let priorities = ["Nearest","Station","Strongest","Weakest","Fastest","Elite","Support"]
let weaponKeys = Array("1234567890-=[]\\;").map(String.init)
let powerKeys = Array("QWERZXVBNM").map(String.init)
let powers = ["EMP","Strike","Repair","Surge","Barrier","Stasis","Repulse","Mark","Salvo","Flux"]
let relics = ["Amplifier","Phase coil","Salvage rig","Coolant","Bulwark","Relay"]
let benefits = ["+12% damage","+24 range","+12% bounties","−10% ability delay","+40 shields per arc","+10 power"]


struct Mission: Codable {
    var endless = false, difficulty = 1, frame = 0
    var seed: UInt32 = 4945505
    var fullArsenal = false, blitz = false, rich = false
    var benchmarkFleet: Bool? = nil
    var pain: Bool { difficulty == 3 }
    var title: String { endless ? "Endless" : "Campaign" }
}

final class Platform: Codable, Identifiable {
    let id, kind: Int
    var pos: V
    var level = 1, path = -1, priority = 1, spent: Int, kills = 0
    var tuning = 0
    var payload: Payload?
    var fresh = true
    var cooldown: Float = 0, facing: Float, damage: Float = 0
    var beamTarget: Int?, heat: Int?
    var drone: V
    var weapon: Weapon { weapons[kind] }
    var upgradePower: Int { kind == terminusWeapon ? 0 : 1 }
    var power: Int { weapon.power + (level - 1) * upgradePower }
    var cost: Int { Int(Float(weapon.cost) * (0.58 + Float(level) * 0.24)) }
    var refund: Int { fresh ? spent : spent * 3 / 4 }
    init(_ id: Int, _ kind: Int, _ p: V) {
        self.id = id; self.kind = kind; pos = p; facing = angle(p)
        spent = weapons[kind].cost; drone = p
    }
}

final class Ship: Codable {
    let id, kind: Int
    let elite: Bool
    var markUntil: Float?
    var veilUntil: Float?
    var asteroid = false
    var boss: Int?, parent: Int?, slot = 0
    var pos, previous: V
    var hp, maxHP, shield, cap: Float
    var age: Float = 0, delay: Float = 1, jam: Float = 0, slow: Float = 0, reveal: Float = 0
    var displayName: String {
        if asteroid { return "Asteroid" }
        if parent != nil { return "Capital subsystem" }
        return boss.map { bosses[$0] } ?? spec.name
    }
    var spec: Hull { hulls[kind] }
    var cloaked: Bool { reveal <= 0 && ((veilUntil ?? 0) > age || (kind == 6 && age.truncatingRemainder(dividingBy: 8) < 3)) }
    var radius: Float { asteroid ? 13 : parent != nil ? 11 : boss != nil ? 46 : spec.size }
    var phase: Int { hp > maxHP * 0.65 ? 1 : hp > maxHP * 0.3 ? 2 : 3 }
    init(_ id: Int, _ k: Int, _ p: V, _ scale: Float, elite: Bool = false, boss: Int? = nil) {
        self.id = id; kind = k; pos = p; previous = p; self.elite = elite; self.boss = boss
        hp = (boss.map { capitalTypes[$0].hp } ?? hulls[k].hp) * scale
        shield = (boss.map { capitalTypes[$0].shield } ?? hulls[k].shield) * scale
        maxHP = hp; cap = shield; delay = hulls[k].interval * 0.7
    }
}

enum EffectStyle: Int, Codable { case explosion, plasma, laser, arc, disc, pulse, rail, cryo }
struct Effect: Codable {
    var style: EffectStyle?
    var p: V, end: V?, color: Int, size: Float, life: Float, duration: Float
}

struct Missile: Codable {
    var p, velocity, aim: V
    let source, target: Int
    let damage: Float
    var life: Float = 3
}

struct Field: Codable {
    let p: V, source: Int, radius: Float, damage: Float
    var duration: Float, tick: Float = 0
}

struct Order: Codable {
    let time: Float, kind: Int, p: V, elite: Bool
    var boss: Int?
    var asteroid = false
}

enum Phase: String, Codable { case prep, battle, defeat, victory }

final class Game: Codable {
    let mission: Mission
    var systems: StationSystems? = StationSystems()
    var logbook: CombatLog? = CombatLog()
    var wave = 1, kills = 0, credits: Int, reactor = 0, points = 0, capitals = 0
    var hull: Float, maxHull: Float
    var shields: [Float], lastHit = [Float](repeating: -10, count: 4), reinforced = -1
    var techs = Set<Int>(), modules = [Int](repeating: 0, count: 6), choices = [Int]()
    var time: Float = 0, elapsed: Float = 0, prep: Float = 40, surge: Float = 0, repair: Float = 0
    var cooldowns = [Float](repeating: 0, count: powers.count)
    var barrierUntil: Float?, stasisUntil: Float?
    var barrier: Bool { (barrierUntil ?? 0) > time }
    var stasis: Bool { (stasisUntil ?? 0) > time }
    var barrierSeconds: Float { techs.contains(28) ? 7 : 5 }
    var stasisSeconds: Float { techs.contains(30) ? 8 : 6 }
    var stasisSlow: Int { techs.contains(31) ? 80 : 60 }
    var markSeconds: Float { techs.contains(34) ? 12 : 8 }
    var markBonus: Int { techs.contains(35) ? 75 : 45 }
    var repairPoints: Float { techs.contains(15) ? 230 : 155 }
    func powerInfo(_ i:Int) -> String {
        switch i {
        case 0: return "Strip shields, disable weapons and reveal cloaked ships in an area."
        case 1: return "Call down a delayed orbital blast for \(420+wave*14) damage."
        case 2: return "Restore \(Int(repairPoints)) hull over three seconds."
        case 3: return "Boost platform fire and shield recovery for eight seconds."
        case 4: return "Block 85% of damage for \(Int(barrierSeconds)) seconds." + (techs.contains(29) ? " Recharge each arc by 55." : "")
        case 5: return "Slow enemy movement and fire by \(stasisSlow)% for \(Int(stasisSeconds)) seconds."
        case 6: return techs.contains(33) ? "Push ships back, deal impact damage and jam weapons." : "Push ships back and deal impact damage in an area."
        case 8: return "Fire eight orbital bolts at the toughest visible hostiles. Spare bolts hit the strongest target."
        case 9: return "Reload every platform and cut ten seconds from all other power cooldowns."
        default: return "Reveal targets and boost platform damage by \(markBonus)% for \(Int(markSeconds)) seconds."
        }
    }
    func radius(for power: Int) -> Float? {
        switch power {
        case 0: return empRadius
        case 1: return techs.contains(37) ? 180 : 136
        case 6: return techs.contains(32) ? 220 : 160
        case 7: return 185
        default: return nil
        }
    }
    var strike: V?, strikeDelay: Float = 0
    var phase = Phase.prep
    var towers = [Platform](), enemies = [Ship](), effects = [Effect]()
    var missiles = [Missile](), fields = [Field]()
    var orders = [Order](), vectors = [Float](), cursor = 0, focus: Int?, serial = 0
    var hazard: String?
    var finished: Bool { phase == .victory || phase == .defeat }
    var fleet: Fleet { campaign[min(wave,campaign.count)-1] }
    var name: String { mission.endless ? "Survival" : fleet.name }
    var used: Int { towers.reduce(0) { $0 + $1.power } }
    var power: Int { min(reactorLimit, 14 + (mission.frame == 4 ? 8 : 0) + reactor * 5 + (techs.contains(12) ? 8 : 0) + modules[5] * 10) }
    var reactorGain: Int { min(5,reactorLimit-power) }
    var reactorCost: Int { (135 + reactor * 65) * (techs.contains(39) ? 85 : 100) / 100 }
    var bonus: Int { mission.pain ? 0 : 20 + min(50, wave * 3) }
    var clearReward: Int { 65 + wave*5 + (techs.contains(38) ? 35 : 0) }
    var remaining: Int { orders.count - cursor + enemies.count }
    var empRadius: Float { techs.contains(3) ? 200 : 155 }
    var anomaly: V { polar(232,vectors[0]) }
    var liveHazard: Bool { phase == .battle && elapsed > 4 && elapsed < 18 }
    var massiveFleet: Bool { mission.endless && wave > campaign.count && mission.benchmarkFleet != true }
    var scheduledHostileLimit: Int { massiveFleet ? 1008 : 252 }
    init(_ m: Mission, planImmediately: Bool = true) {
        var rules = m
        if m.pain {
            rules.rich = false; rules.fullArsenal = false
            prep = 18
        }
        mission = rules
        credits = [570,470,415,345,380][m.difficulty] + (m.frame == 2 ? 160 : 0) + (rules.rich ? 500 : 0)
        hull = m.frame == 0 ? 640 : 460; maxHull = hull
        shields = .init(repeating: m.frame == 0 ? 150 : m.frame == 3 ? 170 : 115, count: 4)
        if planImmediately { plan() }
    }

    func plan() {
        var rng = RNG(state: UInt64(mission.seed) &+ UInt64(wave) &* 982451653)
        let endless = mission.endless
        let lanes = (endless ? min(6,1 + wave/6) : fleet.directions) + (mission.pain && wave >= 3 ? 1 : 0)
        let heading = wave == 1 ? -1.19 : rng.next() * tau
        vectors = (0..<lanes).map { heading + Float($0) * (lanes == 2 ? 2.35 : tau / Float(lanes)) }
        hazard = endless ? (wave >= 7 && wave % 3 == 1 ? ["asteroids","flare","anomaly"][Int(rng.next()*3)] : nil) : fleet.hazard
        if mission.pain && hazard == nil && wave >= 4 {
            hazard = ["asteroids","flare","anomaly"][wave%3]
        }
        var boss = endless ? (wave % 15 == 0 ? endlessBossOrder[(wave/15-1)%endlessBossOrder.count] : nil) : fleet.boss
        // Milestones keep their original flagship and consume no roster slot.
        if mission.pain && wave > 15 && boss == nil {
            let milestones = endless ? wave/15-1 : campaign.prefix(wave-1).dropFirst(15).compactMap(\.boss).count
            boss = firstPainBoss + (wave-16-milestones)%warships.count
        }
        let density = massiveFleet ? 5 : 1
        let count = endless ? min(400,7 + wave * 2) * density : fleet.count
        let mix = fleet.mix.map { hullCodes.firstIndex(of: $0)! }
        let spacing = (endless ? max(0.09,0.45 - Float(wave)*0.01) : fleet.spacing) / Float(density)
        let interval = spacing * (mission.blitz ? 0.65 : 1) * (mission.pain ? 0.76 : 1)
        orders = []; cursor = 0
        for i in 0..<Int(Float(count) * [0.85,1,1.2,1.48,1.34][mission.difficulty]) {
            let k = endless ? Int(rng.next() * Float(min(hulls.count,2+wave/3))) : mix[i%mix.count]
            let p = polar(545 + rng.next()*35, vectors[i%lanes] + (rng.next()-0.5)*0.35)
            let elite = mission.pain ? i%5 == 4 : wave >= (endless ? 7 : 31) && rng.next() < min(0.24,Float(wave)*0.003)
            orders.append(Order(time: Float(i)*interval, kind:k, p:p, elite:elite))
        }
        if let b = boss { orders.append(Order(time:2.8,kind:7,p:polar(580,heading),elite:true,boss:b)) }
        if hazard == "asteroids" {
            for i in 0..<12 {
                orders.append(Order(time:4+Float(i)*0.24,kind:1,p:polar(500,heading+rng.next()-0.5),elite:false,asteroid:true))
            }
        }
        orders.sort { $0.time < $1.time }
    }

    func nextID() -> Int { serial += 1; return serial }
    func available(_ k: Int) -> Bool { mission.endless || mission.fullArsenal || wave >= weapons[k].unlock }
    func range(_ k: Int, _ level: Int = 1, _ path: Int = -1) -> Float {
        var r = weapons[k].range + Float((level-1)*12 + modules[1]*24)
        if k == 9 && techs.contains(18) { r += 45 }
        if k == 11 && techs.contains(22) { r += 55 }
        if k <= 2 && techs.contains(1) { r += 36 }
        if k == 6 { r += (techs.contains(9) ? 35 : 0) + (path == 0 ? 28 : 0) }
        if k == 1 && path == 1 { r += 31 }
        return r + Float(rank(2)*8) + (mission.frame == 1 ? 20 : 0)
    }
    func reach(_ t: Platform) -> Float {
        range(t.kind,t.level,t.path) * [1,1.22,0.86,1,0.92][t.tuning]
    }
    func capacity(_ i: Int) -> Float {
        let frameCapacity = mission.frame == 0 ? 150 : mission.frame == 3 ? 170 : 115
        let base = frameCapacity + (techs.contains(10) ? 26 : 0) + modules[4]*40 + rank(1)*20
        return Float(base) * (reinforced == i ? 1.5 : reinforced >= 0 && (reinforced+2)%4 == i ? 0.75 : 1)
    }
    func divert(_ i: Int) {
        reinforced = reinforced == i ? -1 : i
        for j in 0..<4 { shields[j] = min(shields[j],capacity(j)) }
    }
    func ship(at point: V) -> Ship? {
        var nearestHull: Ship?, nearestEdge: Ship?
        var hullDistance = Float.infinity, edgeDistance = Float.infinity
        for e in enemies where e.hp > 0 && !e.cloaked {
            let d = distance_squared(point,e.pos)
            if d <= e.radius*e.radius {
                if d < hullDistance { nearestHull = e; hullDistance = d }
            } else if d <= (e.radius+9)*(e.radius+9) && d < edgeDistance {
                nearestEdge = e; edgeDistance = d
            }
        }
        return nearestHull ?? nearestEdge
    }
    func problem(_ k: Int, _ p: V, moving: Int? = nil) -> String? {
        guard !finished, available(k) else { return "Locked" }
        guard (firstBuildRadius*firstBuildRadius...lastBuildRadius*lastBuildRadius).contains(length_squared(p)) else { return "Place inside the build rings" }
        if towers.contains(where: { $0.id != moving && distance_squared($0.pos,p) < 37*37 }) { return "Too close to another platform" }
        if moving != nil { return phase == .prep ? nil : "Move during preparation" }
        if credits < weapons[k].cost { return "Insufficient credits" }
        if used + weapons[k].power > power { return "Expand the reactor first" }
        return towers.count >= buildLimit ? "Platform limit reached" : nil
    }
    @discardableResult func build(_ k: Int,_ p: V) -> Platform? {
        guard problem(k,p) == nil else { return nil }
        let t = Platform(nextID(),k,p)
        credits -= t.spent; towers.append(t); flash(p,t.weapon.color,36)
        return t
    }
    func fit(_ payload: Payload, to platform: Platform) {
        guard phase == .prep, platform.level >= 4 else { return }
        platform.payload = payload == .standard ? nil : payload
    }
    func expand() {
        guard credits >= reactorCost, reactorGain > 0 else { return }
        logbook?.reactorSpend += reactorCost
        credits -= reactorCost; reactor += 1
    }
    func upgrade(_ t: Platform,_ path: Int = -1) {
        guard !finished, t.level < platformLimit, used + t.upgradePower <= power, credits >= t.cost, t.level == 2 ? (0...1).contains(path) : path == -1 else { return }
        logbook?.upgrades += 1; logbook?.upgradeSpend += t.cost
        credits -= t.cost; t.spent += t.cost; t.level += 1
        if path >= 0 { t.path = path }
        flash(t.pos,t.weapon.color,40)
    }
    func sell(_ t: Platform) {
        guard towers.contains(where: { $0 === t }) else { return }
        logbook?.retire(t)
        credits += t.refund; towers.removeAll { $0 === t }
        fields.removeAll { $0.source == t.id }; missiles.removeAll { $0.source == t.id }
    }
    func sellAll() {
        guard !finished else { return }
        for platform in towers { sell(platform) }
    }
    func research(_ i: Int) {
        guard tech.indices.contains(i), !techs.contains(i), points >= 2+i%2, i%2 == 0 || techs.contains(i-1) else { return }
        points -= 2+i%2; techs.insert(i)
        if i == 14 { maxHull += 120; hull += 120 }
    }
    func selectModule(_ i: Int) {
        guard choices.contains(i) else { return }
        modules[i] += 1; choices = []
    }
    func start() {
        guard phase == .prep, choices.isEmpty else { return }
        if prep > 0 { credits += bonus }
        phase = .battle; elapsed = 0
        for t in towers { t.fresh = false }
    }
    func flash(_ p: V,_ color: Int,_ size: Float,to end: V? = nil,life: Float = 0.42, style: EffectStyle? = nil) {
        if effects.count < 512 { effects.append(.init(style:style,p:p,end:end,color:color,size:size,life:life,duration:life)) }
    }
}
