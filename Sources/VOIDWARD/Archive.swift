import Foundation

let tiers = ["Eco","Balanced","High","Metal RT"]
let liveries = [0x69f2df,0xffb870,0xb4a0ff,0x9bceff,0xff7894]
struct Graphics: Codable {
    // Zero inherits the tier. An override follows the display's backing scale.
    var battleView: BattleView?
    var resolution = 0, sparks = -1, sky = -1
    var msaa = false, adaptive = true, glow = true, trails = true, glass = true
    var skyBrightness = 1.0, effectStrength = 1.0
}
enum GraphicsPreset: String, CaseIterable {
    case performance = "Performance"
    case ultra = "Ultra"
}

struct Preferences: Codable {
    mutating func apply(_ preset: GraphicsPreset) {
        let ultra = preset == .ultra
        tier = ultra ? 3 : 2
        fps = ultra ? 60 : 120
        graphics.resolution = ultra ? 115 : 100
        graphics.msaa = ultra
        graphics.adaptive = true
        graphics.sparks = ultra ? 9 : 4
        graphics.sky = 2
        graphics.glow = true
        graphics.trails = true
    }

    private var customGraphics: Graphics?
    var graphics: Graphics {
        get { customGraphics ?? Graphics() }
        set { customGraphics = newValue }
    }
    var renderPercent: Int { graphics.resolution == 0 ? [60,85,115,115][tier] : graphics.resolution }
    var particles: Int { graphics.sparks < 0 ? [0,4,9,9][tier] : graphics.sparks }
    var skyQuality: Int { graphics.sky < 0 ? [0,1,2,2][tier] : graphics.sky }

    var tier = 2, fps = 120, tint = 2
    var volume = 0.5, music = 0.32, effects = 0.65, sensitivity = 1.0
    var reduced = false, stats = false, snap = false, health = true, guides = true, auto = false
}
struct Record: Codable {
    var lastReport: RunReport?
    var wins = 0, best = 0, kills = 0, bosses = 0, campaign = 0
}
struct Archive: Codable {
    var prefs = Preferences(), record = Record()
    var runs = [String: Game]()
}

extension Archive {
    static func decode(_ data:Data) throws -> Archive {
        // Pre-release saves omitted asteroid flags and platform calibration.
        let archive: Archive
        do {
            archive = try JSONDecoder().decode(Archive.self,from:data)
        } catch DecodingError.keyNotFound(let key,_) where ["tuning","asteroid"].contains(key.stringValue) {
            guard var root = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                  var runs = root["runs"] as? [String:[String:Any]] else { throw CocoaError(.fileReadCorruptFile) }
            for (name,var game) in runs {
                for list in ["orders","enemies","towers"] {
                    guard var rows = game[list] as? [[String:Any]] else { continue }
                    for i in rows.indices {
                        if list == "towers" { rows[i]["tuning"] = rows[i]["tuning"] ?? 0 }
                        else { rows[i]["asteroid"] = rows[i]["asteroid"] ?? false }
                    }
                    game[list] = rows
                }
                runs[name] = game
            }
            root["runs"] = runs
            archive = try JSONDecoder().decode(Archive.self,from:JSONSerialization.data(withJSONObject:root))
        }
        guard archive.valid else { throw CocoaError(.fileReadCorruptFile) }
        for g in archive.runs.values {
            g.cooldowns += Array(repeating:0,count:powers.count-g.cooldowns.count)
            if g.systems == nil { g.systems = StationSystems() }
            if g.logbook == nil { g.logbook = CombatLog(partial:true) }
        }
        return archive
    }

    var valid: Bool {
        guard tiers.indices.contains(prefs.tier), liveries.indices.contains(prefs.tint), [30,60,90,120,144,165,240].contains(prefs.fps), (-1...2).contains(prefs.graphics.sky), (0...150).contains(prefs.graphics.resolution), (-1...16).contains(prefs.graphics.sparks) else { return false }
        if let r = record.lastReport {
            guard frames.indices.contains(r.mission.frame), difficulties.indices.contains(r.mission.difficulty) else { return false }
        }
        return runs.values.allSatisfy { g in
            let m = g.mission
            return (1...1000000).contains(g.wave) && difficulties.indices.contains(m.difficulty)
                && (g.systems?.valid ?? true) && frames.indices.contains(m.frame) && g.shields.count == 4 && [4,8,powers.count].contains(g.cooldowns.count)
                && g.lastHit.count == 4 && g.modules.count == 6 && !g.vectors.isEmpty
                && g.choices.allSatisfy { relics.indices.contains($0) }
                && g.towers.allSatisfy { weapons.indices.contains($0.kind) && priorities.indices.contains($0.priority) && calibrations.indices.contains($0.tuning) && (-1...1).contains($0.path) }
                && g.enemies.allSatisfy { hulls.indices.contains($0.kind) && bosses.indices.contains($0.boss ?? 0) }
                && g.orders.allSatisfy { hulls.indices.contains($0.kind) && bosses.indices.contains($0.boss ?? 0) }
                && (0...g.orders.count).contains(g.cursor)
        }
    }
}
