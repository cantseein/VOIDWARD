import Foundation

// Run on the thread that owns the source, or under the simulation lock.
extension Game {
    func snapshot() -> Game {
        let copy = Game(mission, planImmediately:false)
        copy.refresh(from:self)
        return copy
    }

    // Keep the HUD's Game and Platform identities stable across updates.
    func refresh(from source:Game) {
        let g = self
        let existing = Dictionary(uniqueKeysWithValues:towers.map { ($0.id,$0) })
        g.systems = source.systems; g.logbook = source.logbook
        g.wave = source.wave; g.kills = source.kills; g.credits = source.credits; g.reactor = source.reactor
        g.points = source.points; g.capitals = source.capitals; g.hull = source.hull; g.maxHull = source.maxHull
        g.shields = source.shields; g.lastHit = source.lastHit; g.reinforced = source.reinforced
        g.techs = source.techs; g.modules = source.modules; g.choices = source.choices
        g.time = source.time; g.elapsed = source.elapsed; g.prep = source.prep; g.surge = source.surge; g.repair = source.repair
        g.cooldowns = source.cooldowns; g.strike = source.strike; g.strikeDelay = source.strikeDelay; g.phase = source.phase
        g.barrierUntil = source.barrierUntil; g.stasisUntil = source.stasisUntil
        g.effects = source.effects; g.missiles = source.missiles; g.fields = source.fields; g.orders = source.orders
        g.vectors = source.vectors; g.cursor = source.cursor; g.focus = source.focus; g.serial = source.serial; g.hazard = source.hazard
        g.towers = source.towers.map { t in
            let copy = existing[t.id] ?? Platform(t.id,t.kind,t.pos)
            copy.pos = t.pos
            copy.level = t.level; copy.path = t.path; copy.priority = t.priority
            copy.payload = t.payload; copy.spent = t.spent; copy.kills = t.kills; copy.tuning = t.tuning
            copy.fresh = t.fresh; copy.cooldown = t.cooldown; copy.facing = t.facing
            copy.beamTarget = t.beamTarget; copy.heat = t.heat
            copy.damage = t.damage; copy.drone = t.drone
            return copy
        }
        g.enemies = source.enemies.map { e in
            let copy = Ship(e.id,e.kind,e.pos,1,elite:e.elite,boss:e.boss)
            copy.asteroid = e.asteroid; copy.parent = e.parent; copy.slot = e.slot
            copy.previous = e.previous; copy.hp = e.hp; copy.maxHP = e.maxHP
            copy.shield = e.shield; copy.cap = e.cap; copy.age = e.age; copy.delay = e.delay
            copy.veilUntil = e.veilUntil; copy.jam = e.jam; copy.slow = e.slow; copy.reveal = e.reveal; copy.markUntil = e.markUntil
            return copy
        }
    }
}
