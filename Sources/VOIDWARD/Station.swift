import Foundation

let platformLimit = 8
let reactorLimit = 5000
let finishes = ["Titanium","Obsidian","Ivory","Copper"]
let systemNames = ["Hull plating","Shield banks","Targeting","Coolant loop"]
let systemNotes = ["+65 maximum and current hull","+20 capacity per shield arc","+8 range on all platforms","−5% power cooldown per rank"]

struct StationSystems: Codable {
    var ranks = [0,0,0,0]
    var branch = 0, finish = 0
    var buyReactors = true
    var valid: Bool {
        ranks.count == systemNames.count && ranks.allSatisfy { (0...4).contains($0) }
            && finishes.indices.contains(finish) && (0...1).contains(branch)
    }
}

struct WeaponTotals: Codable {
    var count = 0, kills = 0, peak = 0
    var damage: Float = 0
    mutating func include(_ t:Platform) {
        count += 1; peak = max(peak,t.level); kills += t.kills; damage += t.damage
    }
}
struct CombatLog: Codable {
    var partial = false
    var blocked: Float = 0, lost: Float = 0, restored: Float = 0, battleTime: Float = 0
    var eliteKills = 0, upgrades = 0, upgradeSpend = 0, reactorSpend = 0, refitSpend = 0, salvage = 0
    var casts = [Int:Int]()
    var sold = [Int:WeaponTotals]()
    mutating func retire(_ t:Platform) { sold[t.kind,default:WeaponTotals()].include(t) }
}
struct RunReport: Codable {
    let mission: Mission, phase: Phase
    let wave, kills, capitals, power, used, credits, research, platforms: Int
    let hull, maxHull: Float
    let log: CombatLog
    let weaponsByID: [Int:WeaponTotals]
    init(_ g:Game) {
        mission = g.mission; phase = g.phase; wave = g.wave; kills = g.kills
        capitals = g.capitals; power = g.power; used = g.used; credits = g.credits
        research = g.techs.count; platforms = g.towers.count
        hull = g.hull; maxHull = g.maxHull; log = g.logbook ?? CombatLog(partial:true)
        var totals = log.sold
        for t in g.towers { totals[t.kind,default:WeaponTotals()].include(t) }
        weaponsByID = totals
    }
}

extension Game {
    func rank(_ i:Int) -> Int { systems?.ranks[i] ?? 0 }
    func refitCost(_ i:Int) -> Int { [300,650,1250,2200][min(3,rank(i))] }
    func refit(_ i:Int) {
        guard !finished, systems != nil, systemNames.indices.contains(i), rank(i) < 4, credits >= refitCost(i) else { return }
        let price = refitCost(i)
        credits -= price; logbook?.refitSpend += price
        systems?.ranks[i] += 1
        if i == 0 { hull += 65; maxHull += 65 }
        if i == 1 { for j in shields.indices { shields[j] = min(capacity(j),shields[j]+20) } }
        flash(.zero,0x67f7e2,92)
    }

    // Buy the cheapest affordable level while respecting the reactor policy.
    func upgradeAll() -> Int {
        guard !finished else { return 0 }
        var count = 0
        while true {
            let spare = power - used
            let canBuyPower = systems?.buyReactors == true && reactorGain > 0
            guard let next = towers.filter({ platform in
                guard platform.level < platformLimit else { return false }
                if platform.upgradePower <= spare { return platform.cost <= credits }
                return canBuyPower && reactorGain >= platform.upgradePower-spare && reactorCost+platform.cost <= credits
            }).min(by: {
                $0.cost == $1.cost ? $0.level < $1.level : $0.cost < $1.cost
            }) else { break }
            if next.upgradePower > spare { expand() }
            upgrade(next,next.level == 2 ? (systems?.branch ?? 0) : -1)
            count += 1
        }
        return count
    }
}
