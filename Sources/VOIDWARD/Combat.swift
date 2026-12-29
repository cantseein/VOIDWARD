import Foundation
import simd

// First contact of a finite segment with a circle at the origin. Moving
// targets use the projectile's motion relative to the target.
private func impactFraction(from offset: V, along travel: V, radius: Float) -> Float? {
    let outside = length_squared(offset)-radius*radius
    if outside <= 0 { return 0 }
    let speedSquared = length_squared(travel), approach = dot(offset,travel)
    guard speedSquared > 0, approach < 0 else { return nil }
    let discriminant = approach*approach-speedSquared*outside
    guard discriminant >= 0 else { return nil }
    let fraction = outside/(-approach+sqrt(discriminant))
    return fraction <= 1 ? fraction : nil
}

extension Game {
    func ability(_ i: Int, at p: V = .zero) {
        guard !finished, cooldowns.indices.contains(i), cooldowns[i] <= 0 else { return }
        switch i {
        case 0:
            for e in enemies where distance_squared(e.pos,p) < empRadius*empRadius {
                e.shield = max(0,e.shield * 0.25 - 95); e.jam = max(e.jam,techs.contains(3) ? 5.4 : 3.6)
                e.reveal = max(e.reveal,6); e.slow = max(e.slow,3)
            }
            flash(p,0x56eeff,empRadius)
        case 1: strike = p; strikeDelay = techs.contains(36) ? 0.55 : 1.1
        case 2:
            guard hull < maxHull else { return }
            repair = 3; flash(.zero,0x8dffac,85)
        case 3: surge = 8; flash(.zero,0xbc8bff,110)
        case 4:
            barrierUntil = time + barrierSeconds
            if techs.contains(29) {
                for j in 0..<4 { shields[j] = min(capacity(j),shields[j]+55) }
            }
            flash(.zero,0xffde89,98)
        case 5:
            stasisUntil = time + stasisSeconds
            flash(.zero,0x77cfff,475,life:0.85)
        case 6:
            let r = radius(for:i)!
            for e in enemies where distance_squared(e.pos,p) < r*r {
                if e.parent == nil && e.boss == nil {
                    e.pos = polar(min(590,length(e.pos)+125),angle(e.pos))
                }
                if techs.contains(33) { e.jam = max(e.jam,2.5) }
                let impact = 65+Float(wave)*3
                let absorbed = min(e.shield,impact)
                e.shield -= absorbed
                if impact > absorbed { hit(e,impact-absorbed) }
            }
            flash(p,0xff9166,r)
        case 7:
            let r = radius(for:i)!
            let duration = markSeconds
            for e in enemies where distance_squared(e.pos,p) < r*r {
                e.reveal = max(duration,e.reveal); e.markUntil = time+duration
            }
            flash(p,0xff74ba,r)
        case 8:
            let targets = enemies.filter { $0.hp > 0 && !$0.cloaked }.sorted { $0.hp > $1.hp }
            guard !targets.isEmpty else { return }
            let bolts = min(8,targets.count)
            for j in 0..<bolts {
                let e = targets[j]
                let amount = Float(85+4*wave) * Float(j == 0 ? 9-bolts : 1)
                let absorbed = min(e.shield,amount)
                e.shield -= absorbed
                if amount > absorbed { hit(e,amount-absorbed) }
                flash(e.pos+V(47,-185),0x92cfff,6,to:e.pos,life:0.37,style:.rail)
            }
        case 9:
            for t in towers { t.cooldown = 0 }
            for j in 0..<i { cooldowns[j] = max(0,cooldowns[j]-10) }
            flash(.zero,0x77ffe8,325,life:0.6)
        default: return
        }
        logbook?.casts[i,default:0] += 1
        cooldowns[i] = abilityDelay(i)
    }

    func abilityDelay(_ i:Int) -> Float {
        let delay: Float = [22,30,40,techs.contains(13) ? 29 : 37,48,42,32,28,44,65][i]
        return delay * (1-Float(rank(3))*0.05) * (mission.frame == 4 ? 0.85 : 1) * pow(0.9,Float(modules[3])) * (mission.pain ? 1.4 : 1)
    }

    func spawn(_ order: Order) {
        let difficulty: Float = [0.78,1,1.19,1.56,1.375][mission.difficulty]
        var scale = 1 + Float(wave-1) * (mission.endless ? 0.035 : 0.016)
        if order.elite { scale *= 1.6 }
        if order.boss != nil { scale = mission.endless ? 0.72 + Float(wave)*0.023 : 1 }
        let e = Ship(nextID(), order.kind, order.p, scale*difficulty, elite: order.elite, boss: order.boss)
        if order.asteroid { e.asteroid = true; e.hp = 95*difficulty; e.maxHP = e.hp }
        enemies.append(e)
        if let boss = e.boss {
            for slot in 0..<4 {
                let part = Ship(nextID(),7,e.pos,1)
                part.hp = e.hp * (boss == 1 ? 0.074 : 0.048); part.maxHP = part.hp
                part.cap = 0; part.shield = 0; part.parent = e.id; part.slot = slot
                part.delay = 1.5 + Float(slot)*0.6
                enemies.append(part)
            }
        }
    }

    private func attack(_ e: Ship, _ strength: Float, opposite: Bool = false, adjacent: Bool = false) {
        let a = angle(opposite ? -e.pos : e.pos) + (adjacent ? tau/4 : 0)
        let i = Int(floor(a / tau * 4 + 5.5)) % 4
        let amount = strength * [0.8,1,1.22,1.85,1.535][mission.difficulty] * (barrier ? 0.15 : 1)
        let blocked = min(shields[i],amount)
        shields[i] -= blocked; lastHit[i] = time
        logbook?.blocked += blocked; logbook?.lost += min(hull,amount-blocked)
        hull = max(0,hull-(amount-blocked))
        flash(e.pos,0xff5577,3,to:polar(58,a),life:0.2)
        flash(polar(58,a),blocked > 0 ? 0x66deff : 0xff5522,20)
    }

    private func advance(_ dt: Float) {
        var reinforcements = [Order]()
        let speed: Float = [0.9,1,1.12,1.34,1.23][mission.difficulty]
        let lens = liveHazard && hazard == "anomaly" ? anomaly : nil
        let fleetDT = dt * (stasis ? Float(100-stasisSlow)/100 : 1)
        for e in enemies where e.hp > 0 {
            e.previous = e.pos; e.age += fleetDT; e.slow -= dt; e.jam -= dt; e.reveal -= dt
            let r = length(e.pos), spec = e.spec
            let reach: Float = e.boss != nil ? 245 : spec.range
            // Keep a telegraph window when a fast ship reaches firing range.
            if e.jam <= 0 {
                let traveling = e.parent == nil && r > reach
                let floor: Float = traveling ? (e.kind == 15 ? 2.2 : e.kind == 7 ? 1.1 : 0.22) : 0
                e.delay = max(floor,e.delay-fleetDT)
            }
            if let parent = e.parent {
                guard let b = enemies.first(where: { $0.id == parent && $0.hp > 0 }) else { e.hp = 0; continue }
                e.pos = b.pos + polar(46,Float(e.slot)*tau/4 + e.age*0.36)
                if e.jam <= 0 && e.delay <= 0 && length(b.pos) < 420 {
                    switch b.boss {
                    case 0: if e.slot >= 2 { attack(e,14) }
                    case 1: reinforcements.append(.init(time:0,kind:1,p:e.pos,elite:true))
                    case 2: jamTowers(e,165,0.65)
                    case 3:
                        reinforcements.append(.init(time:0,kind:1,p:e.pos,elite:false,asteroid:true))
                    case 4:
                        b.shield = min(b.cap,b.shield + b.cap*0.05)
                        flash(e.pos,0x83edff,4,to:b.pos,life:0.35)
                    case 5:
                        if e.slot.isMultiple(of:2) { healEscorts(e,240,160) }
                        else { jamTowers(e,200,0.95) }
                    case 6:
                        let kind = b.phase == 1 ? 8 : 11
                        reinforcements.append(.init(time:0,kind:kind,p:e.pos,elite:b.phase == 3))
                    case let id? where id >= firstPainBoss:
                        let ship = warships[id-firstPainBoss]
                        switch e.slot.isMultiple(of:2) ? ship.primary : ship.secondary {
                        case .cannon: attack(e,14)
                        case .swarm: reinforcements.append(.init(time:0,kind:1,p:e.pos,elite:true))
                        case .jam: jamTowers(e,175,0.7)
                        case .rock: reinforcements.append(.init(time:0,kind:1,p:e.pos,elite:false,asteroid:true))
                        case .recharge:
                            b.shield = min(b.cap,b.shield+b.cap*0.05)
                            flash(e.pos,0x83edff,4,to:b.pos,life:0.35)
                        case .heal: healEscorts(e,240,160)
                        case .blink: reinforcements.append(.init(time:0,kind:8,p:e.pos,elite:false))
                        case .ram: reinforcements.append(.init(time:0,kind:11,p:e.pos,elite:false))
                        case .cloak: cloakEscorts(e)
                        case .flak: attack(e,12,adjacent:true)
                        }
                    default: break
                    }
                    e.delay = 4 - Float(b.phase)*0.5
                }
                continue
            }
            if e.asteroid {
                if r > 69 { e.pos -= (e.pos/r)*fleetDT*72*speed }
                else { attack(e,42); e.hp = 0; flash(e.pos,0xffab64,47) }
                continue
            }
            if r > reach {
                let forward = e.pos / r
                var v = -forward * spec.speed * speed * (e.slow > 0 ? 0.4 : 1)
                if e.kind == 3 { v += V(-forward.y,forward.x) * sin(e.age * 5) * 85 }
                if e.kind == 8 && e.age >= 1.55 && e.age-fleetDT < 1.55 && e.jam <= 0 && e.slow <= 0 {
                    let landing = forward*max(reach,r-145)
                    flash(e.pos,spec.color,3,to:landing,life:0.34)
                    e.pos = landing; e.previous = landing
                }
                if e.kind == 11 && r < 245 { v *= 2.15 }
                if let lens, distance_squared(lens,e.pos) < 132*132 { v += (lens-e.pos)*0.45 }
                e.pos += v * fleetDT
            } else if e.jam <= 0 && e.delay <= 0 {
                if let b = e.boss {
                    let strike = capitalTypes[b].damage * (0.85+0.15*Float(e.phase))
                    attack(e,strike)
                    if b == 6 { attack(e,strike*0.72,opposite:true) }
                    e.delay = 5.6-Float(e.phase)*0.55
                    if b >= firstPainBoss {
                        switch warships[b-firstPainBoss].power {
                        case .rapid: e.delay -= Float(e.phase)*0.52
                        case .mirror: attack(e,strike*0.55,opposite:true)
                        case .armour: break // Handled when the hull takes damage.
                        case .veil: cloakEscorts(e)
                        case .disrupt: jamTowers(e,210,0.85)
                        case .broadside: attack(e,strike*0.6,adjacent:true)
                        case .repair: healEscorts(e,275,210)
                        case .debris:
                            reinforcements.append(.init(time:0,kind:1,p:e.pos,elite:false,asteroid:true))
                        case .siphon:
                            e.shield = min(e.cap,e.shield+e.cap*0.12)
                            flash(e.pos,0x76ffcf,62)
                        case .eclipse:
                            if e.phase == 3 { attack(e,strike,opposite:true) }
                        }
                    }
                } else {
                    attack(e,spec.damage); e.delay = spec.interval
                    if e.kind == 15 {
                        attack(e,spec.damage*0.58,adjacent:true)
                        flash(e.pos,spec.color,82,life:0.72,style:.plasma)
                    }
                    if e.kind == 13 { cloakEscorts(e) }
                    if e.kind == 9 { healEscorts(e,165,88) }
                    if e.kind == 10 { jamTowers(e,150,0.72) }
                    if e.kind == 11 { flash(e.pos,spec.color,72); e.hp = 0 }
                    if e.kind == 5 {
                        for ally in enemies where distance_squared(ally.pos,e.pos) < 150*150 {
                            ally.shield = min(ally.cap,ally.shield+55)
                        }
                        flash(e.pos,0xff71b0,150)
                    }
                }
            }
        }
        let supportLimit = scheduledHostileLimit - 2
        for order in reinforcements where enemies.count < supportLimit { spawn(order) }
    }

    private func cloakEscorts(_ tender: Ship) {
        for escort in enemies where escort.hp > 0 && escort.kind != 13 && escort.boss == nil
            && escort.parent == nil && !escort.asteroid && distance_squared(escort.pos,tender.pos) < 155*155 {
            escort.veilUntil = escort.age + 1.55
        }
        flash(tender.pos,tender.spec.color,155,life:0.48)
    }

    private func jamTowers(_ e:Ship,_ radius:Float,_ delay:Float) {
        for t in towers where distance_squared(t.pos,e.pos) < radius*radius {
            // Overlapping pulses stall a weapon without indefinitely stacking delays.
            t.cooldown = max(t.cooldown,delay)
        }
        flash(e.pos,0xc785ff,radius)
    }

    private func healEscorts(_ e:Ship,_ radius:Float,_ amount:Float) {
        for ally in enemies where ally !== e && ally.hp > 0 && ally.hp < ally.maxHP
            && ally.boss == nil && ally.parent == nil && !ally.asteroid && distance_squared(e.pos,ally.pos) < radius*radius {
            ally.hp = min(ally.maxHP,ally.hp+amount)
            flash(e.pos,0x85ffbd,2,to:ally.pos,life:0.25)
        }
        flash(e.pos,0x85ffbd,radius)
    }

    private func target(_ t: Platform) -> Ship? {
        let radius = reach(t)
        var best: Ship?, score = Float.infinity
        let detects = t.kind == 3 || t.kind == 4 || t.kind == 8 || t.kind == terminusWeapon
        for e in enemies where e.hp > 0 {
            let d = distance_squared(e.pos,t.pos)
            if d > radius*radius || (!detects && e.cloaked) { continue }
            if e.id == focus { return e }
            let rating: Float
            switch t.priority {
            case 0: rating = d
            case 1: rating = length_squared(e.pos)
            case 2: rating = -e.hp
            case 3: rating = e.hp
            case 4: rating = -e.spec.speed
            case 5: rating = (e.elite ? 0 : 1e6) + d
            default: rating = (e.kind == 5 || e.kind == 9 || e.kind == 10 || e.kind == 13 || e.parent != nil ? 0 : 1e6) + d
            }
            if rating < score { score = rating; best = e }
        }
        return best
    }

    private func hit(_ e: Ship, _ amount: Float, _ t: Platform? = nil) {
        guard e.hp > 0 else { return }
        var damage = amount
        if let t {
            if (e.markUntil ?? 0) > time { damage *= 1 + Float(markBonus)/100 }
            if e.slow > 0 && techs.contains(17) { damage *= 1.2 }
            var factor: Float = t.kind == 3 ? (techs.contains(2) ? 1.6875 : 1.35) : t.kind < 2 ? 0.85 : 1
            let payload = t.payload ?? .standard
            if payload == .ion { factor *= 1.45 }
            if payload == .penetrator { factor *= 0.82 }
            if payload == .snare {
                damage *= 0.82
                e.slow = max(e.slow,0.8)
            }
            let absorbed = min(e.shield, damage*factor)
            e.shield -= absorbed; damage -= absorbed/factor
            if payload == .ion { damage *= 0.84 }
            var pen = t.weapon.penetration
            if t.kind < 2 && techs.contains(0) { pen += 0.18 }
            if (t.kind == 0 && t.path == 1) || (t.kind == 1 && t.path == 0) { pen = 0.91 }
            if payload == .penetrator { pen += 0.35 }
            damage *= 1 - max(0,1-pen) * (e.parent == nil ? e.spec.armour : 0.27)
            if let id = e.boss, id == 0 || (id >= firstPainBoss && warships[id-firstPainBoss].power == .armour), enemies.contains(where: { $0.parent == e.id && $0.slot < 2 && $0.hp > 0 }) { damage *= 0.48 }
            if e.kind == 14 && e.jam <= 0 {
                let towardGun = t.pos - e.pos
                let forward = -e.pos
                let alignment = dot(towardGun,forward)
                if alignment > 0 && alignment * alignment > 0.58*length_squared(towardGun)*length_squared(forward) {
                    damage *= 0.42
                }
            }
            t.damage += absorbed + min(damage,e.hp)
        } else { e.shield = 0 }
        e.hp -= max(0,damage)
        if e.hp <= 0 {
            kills += 1; t?.kills += 1
            if e.boss != nil { capitals += 1 }
            let loot = e.boss.map { capitalTypes[$0].bounty } ?? (e.parent == nil ? e.spec.bounty : 65)
            let multiplier: Float = [1.14,1,0.95,0.76,0.855][mission.difficulty]
            let bounty = Int(Float(loot)*multiplier*((mission.frame == 2 ? 1.15 : 1)+Float(modules[2])*0.12))
            credits += bounty; logbook?.salvage += bounty
            if e.elite { logbook?.eliteKills += 1 }
            flash(e.pos,e.boss == nil ? 0xff984a : 0xff557a,e.radius*2.6+8,life:e.boss == nil ? 0.54 : 1.1,style:.explosion)
        }
    }

    private func blast(_ p: V, _ radius: Float, _ damage: Float, _ t: Platform? = nil) {
        for e in enemies where distance_squared(e.pos,p) <= radius*radius {
            e.reveal = max(e.reveal,2); hit(e,damage,t)
        }
        flash(p,t?.weapon.color ?? 0xffab51,radius,style:.plasma)
    }

    private func fire(_ t: Platform, _ e: Ship) {
        let k = t.kind, path = t.path, color = t.weapon.color
        var damage = t.weapon.damage * pow(1.38,Float(min(4,t.level-1))) * pow(1.17,Float(max(0,t.level-5))) * (1 + Float(modules[0])*0.12)
        var delay = t.weapon.interval * pow(0.93,Float(t.level-1))
        if k == 0 && techs.contains(24) { delay /= 1.2 }
        if k == 1 && techs.contains(25) && e.spec.armour >= 0.19 { damage *= 1.3 }
        if t.tuning == 1 { damage *= 0.86 }
        if t.tuning == 2 { delay *= 0.8 }
        if t.tuning == 3 { delay *= 1.25; damage *= 1.3 }
        if t.tuning == 4 && length_squared(e.pos) < 180*180 { delay /= 1.2 }
        t.facing = angle(e.pos-t.pos)
        switch k {
        case 0,1:
            if k == 0 {
                if path == 0 { delay *= 0.66 }
                if path == 1 { delay *= 1.4; damage *= 1.95 }
            } else if path == 0 { damage *= 1.53 }
            var end = e.pos
            if k == 1 && path == 1 {
                let travel = polar(reach(t),t.facing)
                end = t.pos + travel
                var contacts = [(ship: Ship, fraction: Float)]()
                for ship in enemies where ship !== e && ship.hp > 0 {
                    if let contact = impactFraction(from:t.pos-ship.pos,along:travel,radius:ship.radius+6) {
                        // Preserve fleet order for simultaneous contacts.
                        let index = contacts.firstIndex { $0.fraction > contact } ?? contacts.count
                        if index < 3 {
                            if contacts.count == 3 { contacts.removeLast() }
                            contacts.insert((ship,contact),at:index)
                        }
                    }
                }
                for contact in contacts {
                    hit(contact.ship,damage,t)
                }
            }
            hit(e,damage,t)
            flash(t.pos,color,k == 0 ? 1.8 : 4,to:end,life:k == 0 ? 0.11 : 0.24,style:k == 0 ? .pulse : .rail)
        case 2:
            flash(t.pos,color,5,to:e.pos,life:0.15)
            blast(e.pos,(path == 0 ? 87 : 62) + (techs.contains(26) ? 20 : 0),damage*(path == 0 ? 1.21 : 1),t)
            if path == 1 { fields.append(Field(p:e.pos,source:t.id,radius:68,damage:damage*0.22,duration:2.6)) }
        case 3:
            var p = t.pos, next: Ship? = e, seen = Set<Int>()
            if liveHazard && hazard == "flare" { damage *= 1.2 }
            for _ in 0..<(path == 0 ? 7 : 4) {
                guard let s = next else { break }
                flash(p,color,2.5,to:s.pos,life:0.18,style:.arc)
                s.reveal = max(s.reveal,3); s.jam = max(s.jam,path == 1 ? 1 : 0.2)
                if path == 1 { s.slow = 1.4 }
                hit(s,damage,t); damage *= techs.contains(27) ? 0.96 : 0.88; seen.insert(s.id); p = s.pos
                next = enemies.first { $0.hp > 0 && !seen.contains($0.id) && distance(p,$0.pos) < (path == 0 ? 168 : 110) }
            }
        case 4,7:
            let duration: Float = k == 4 ? 1.6 : (path == 0 ? 5 : path == 1 ? 2 : 3.6) + (techs.contains(7) ? 1.4 : 0)
            let radius: Float = k == 4 ? 88 : path == 0 ? 164 : 130
            fields.append(Field(p:e.pos,source:t.id,radius:radius,damage:damage,duration:duration))
            flash(t.pos,color,3,to:e.pos,life:0.2)
        case 5:
            for j in 0..<(path == 0 ? 3 : 1) {
                let dir = t.facing + (path == 0 ? Float(j-1)*0.8 : 0)
                missiles.append(.init(p:t.pos,velocity:polar(240,dir),aim:e.pos,source:t.id,target:e.id,
                                      damage:damage*(path == 0 ? 0.59 : path == 1 ? 1.85 : 1)))
            }
        case 8:
            e.slow = max(e.slow,1.1+(techs.contains(16) ? 1.2 : 0))
            e.reveal = max(e.reveal,2.5)
            if path == 0 { e.jam = max(e.jam,0.48) }
            flash(t.pos,color,3,to:e.pos,life:0.23,style:.cryo)
            if path == 1 { blast(e.pos,68,damage,t) } else { hit(e,damage,t) }
        case 9:
            let axis = polar(1,t.facing), radius = reach(t)
            let halfAngle: Float = path == 0 ? 0.78 : 0.45
            let threshold = cos(halfAngle)
            for ship in enemies where ship.hp > 0 {
                let d = ship.pos-t.pos, r = length(d)
                if r <= radius && dot(d,axis) >= r*threshold {
                    let agile = ship.spec.speed >= 100 && techs.contains(19)
                    hit(ship,damage*(agile ? 1.45 : 1)*(path == 1 ? 1.52 : 1),t)
                }
            }
            for j in -2...2 { flash(t.pos,color,1.6,to:t.pos+polar(radius,t.facing+Float(j)*halfAngle/2),life:0.14) }
        case 10:
            let initial = e.shield
            if initial > 0 && techs.contains(21) { damage *= 1.6 }
            hit(e,damage,t)
            let drain = initial-e.shield
            if drain > 0 {
                let sector = shields.indices.min { shields[$0]/capacity($0) < shields[$1]/capacity($1) }!
                let charge = drain * (path == 0 ? 0.55 : 0.25) * (techs.contains(20) ? 2 : 1)
                shields[sector] = min(capacity(sector),shields[sector]+charge)
                flash(t.pos,color,2,to:polar(63,Float(sector-1)*tau/4),life:0.34)
                if path == 1 { blast(e.pos,95,drain*1.5,t) }
            }
            flash(e.pos,color,4,to:t.pos,life:0.28)
        case 11:
            let missing = 1-e.hp/e.maxHP
            if path == 0 && missing > 0.65 { damage *= 2 }
            if path == 1 && missing < 0.35 { damage *= 1.9 }
            if techs.contains(23) && (e.elite || e.parent != nil) { damage *= 1.4 }
            hit(e,damage*(1+1.7*missing),t)
            flash(t.pos,color,6,to:e.pos,life:0.3); flash(e.pos,color,34)
        case 12:
            let heat = t.beamTarget == e.id ? min((t.heat ?? 0)+1,12) : 0
            t.beamTarget = e.id; t.heat = heat
            damage *= 1 + Float(heat)*(path == 0 ? 0.22 : 0.12)
            hit(e,damage,t)
            flash(t.pos,color,3+Float(heat)*0.22,to:e.pos,life:0.17,style:.laser)
            if path == 1, let other = enemies.first(where:{ $0 !== e && $0.hp > 0 && distance_squared($0.pos,e.pos) < 110*110 }) {
                hit(other,damage*0.72,t)
                flash(e.pos,color,3,to:other.pos,life:0.17,style:.laser)
            }
        case 13:
            var seen = Set<Int>(), origin = t.pos, next:Ship? = e
            for _ in 0..<(path == 0 ? 7 : 4) {
                guard let ship = next else { break }
                seen.insert(ship.id)
                flash(origin,color,4,to:ship.pos,life:0.24,style:.disc)
                hit(ship,damage,t); damage *= path == 1 ? 1.04 : 0.82
                origin = ship.pos
                var best:Float = 156*156
                next = nil
                for candidate in enemies where candidate.hp > 0 {
                    let d = distance_squared(candidate.pos,origin)
                    if d < best && !seen.contains(candidate.id) { best = d; next = candidate }
                }
            }
        case 14:
            flash(t.pos,color,5,to:e.pos,life:0.2,style:.pulse)
            blast(e.pos,98,damage,t)
            fields.append(Field(p:e.pos,source:t.id,radius:98,damage:damage*0.8,duration:path == 0 ? 1.36 : 0.7,tick:0.62))
        case terminusWeapon:
            if path == 0 { delay *= 0.60 }
            if path == 1 { damage *= 2 }
            let radius = reach(t)
            flash(t.pos,color,56,life:0.24,style:.plasma)
            flash(t.pos,color,8,to:e.pos,life:0.13,style:.rail)
            for ship in enemies where distance_squared(ship.pos,t.pos) <= radius*radius {
                ship.reveal = max(ship.reveal,2)
                hit(ship,damage,t)
            }
        default:
            if path == 0 { delay *= 0.72 }
            if path == 1 { damage *= 1.6 }
            flash(t.drone,color,2,to:e.pos,life:0.14); hit(e,damage,t)
        }
        t.cooldown += delay
    }

    private func ordnance(_ dt: Float) {
        // Reuse ID lookups when a large fleet has many live projectiles.
        let ships = missiles.count >= 12
            ? Dictionary(enemies.lazy.map { ($0.id,$0) },uniquingKeysWith:{ first,_ in first }) : nil
        let platforms = fields.count+missiles.count >= 12
            ? Dictionary(towers.lazy.map { ($0.id,$0) },uniquingKeysWith:{ first,_ in first }) : nil
        func source(_ id:Int) -> Platform? {
            if let platforms { return platforms[id] }
            return towers.first { $0.id == id }
        }
        let turnSpeed = min(1,dt*(techs.contains(4) ? 17.4 : 12))
        for i in missiles.indices.reversed() {
            var m = missiles[i]
            let target: Ship?
            if let ships { target = ships[m.target] }
            else { target = enemies.first { $0.id == m.target } }
            let liveTarget = target.flatMap { $0.hp > 0 ? $0 : nil }
            let oldAim = liveTarget?.previous ?? m.aim
            m.aim = liveTarget?.pos ?? m.aim
            let flightTime = min(dt,max(0,m.life))
            m.life -= dt
            let d = m.aim - m.p
            if length_squared(d) > 0 { m.velocity += (normalize(d)*410-m.velocity)*turnSpeed }
            let travel = m.velocity*flightTime
            let targetTravel = (m.aim-oldAim)*(dt > 0 ? flightTime/dt : 0)
            let impact = impactFraction(from:m.p-oldAim,along:travel-targetTravel,radius:max(12,liveTarget?.radius ?? 0))
            m.p += travel*(impact ?? 1)
            if impact != nil || m.life <= 0 {
                if let t = source(m.source) {
                    blast(m.p,techs.contains(5) ? 106 : 82,m.damage,t)
                }
                missiles.remove(at:i)
            } else {
                missiles[i] = m
            }
        }
        for i in fields.indices.reversed() {
            var f = fields[i]
            guard let t = source(f.source) else { fields.remove(at:i); continue }
            f.duration -= dt; f.tick -= dt
            if t.kind == 14 {
                if f.tick <= 0 {
                    blast(f.p,f.radius,f.damage,t); f.tick += 0.62
                    if t.path == 1 {
                        for e in enemies where distance_squared(e.pos,f.p) < f.radius*f.radius {
                            e.jam = max(e.jam,1.6)
                        }
                    }
                }
                if f.duration <= 0 { fields.remove(at:i) } else { fields[i] = f }
                continue
            }
            for e in enemies where e.hp > 0 && distance_squared(e.pos,f.p) < f.radius*f.radius {
                if t.kind != 2 {
                    let pull: Float = (t.kind == 7 ? 2.6 : t.path == 1 ? 1.8 : 0.94) * (techs.contains(6) ? 1.3 : 1)
                    if e.boss == nil && e.parent == nil { e.pos += (f.p-e.pos)*dt*pull }
                    e.slow = max(e.slow,t.path == 0 ? 1.2 : 0.35); e.reveal = max(e.reveal,2)
                }
                if f.tick <= 0 { hit(e,f.damage,t) }
            }
            if f.tick <= 0 { f.tick += 0.32 }
            if f.duration <= 0 {
                if t.kind == 7 && t.path == 1 { blast(f.p,175,f.damage*7,t) }
                fields.remove(at:i)
            } else { fields[i] = f }
        }
    }

    func step(_ dt: Float) {
        guard !finished, choices.isEmpty else { return }
        time += dt; surge -= dt
        for i in effects.indices { effects[i].life -= dt }
        effects.removeAll { $0.life <= 0 }
        if repair > 0 {
            let amount = min(maxHull-hull,min(dt,repair)*repairPoints/3)
            hull += amount; logbook?.restored += amount; repair -= dt
        }
        for i in cooldowns.indices { cooldowns[i] = max(0,cooldowns[i]-dt) }
        for i in 0..<4 {
            if time-lastHit[i] > (techs.contains(11) ? 3 : 4) {
                let rate: Float = (surge > 0 ? 34 : 21) * (liveHazard && hazard == "flare" ? 0.5 : 1)
                shields[i] = min(capacity(i),shields[i]+rate*dt*(mission.frame == 3 ? 1.25 : 1)*(mission.pain ? 0.45 : 1))
            }
        }
        if phase == .prep {
            if wave > 1 || mission.pain { prep = max(0,prep-dt) }
            if mission.pain && prep <= 0 { start() }
            return
        }
        elapsed += dt; logbook?.battleTime += dt
        let hostileLimit = scheduledHostileLimit
        while cursor < orders.count && orders[cursor].time <= elapsed && enemies.count < hostileLimit {
            spawn(orders[cursor]); cursor += 1
        }
        advance(dt)
        if hull <= 0 { phase = .defeat; return }
        if let p = strike {
            strikeDelay -= dt
            if strikeDelay <= 0 { blast(p,radius(for:1)!,420+Float(wave)*14); strike = nil }
        }
        ordnance(dt)
        for t in towers {
            t.cooldown -= dt * (surge > 0 ? 1.65 : 1) * (mission.frame == 1 ? 1.2 : 1)
            if t.kind == 6 {
                let goal = t.pos + polar(65+sin(time*2)*28,t.facing+sin(time*3)*0.75)
                t.drone += (goal-t.drone)*dt*5
                if time.truncatingRemainder(dividingBy:techs.contains(8) ? 14 : 11) < 1 { t.cooldown = max(0,t.cooldown); continue }
            }
            if t.cooldown <= 0 {
                if let e = target(t) { fire(t,e) } else { t.cooldown = 0.045; t.beamTarget = nil }
            }
        }
        // Resolve splits after all weapons fire, so newborns cannot be hit by
        // the shot that destroyed the parent. Preserve stable spawn order.
        var splits = [V]()
        enemies.removeAll { ship in
            if ship.hp > 0 { return false }
            if ship.kind == 12 { splits.append(ship.pos) }
            return true
        }
        for p in splits where enemies.count <= hostileLimit-2 {
            for side: Float in [-1,1] {
                spawn(.init(time:0,kind:1,p:p+polar(15,angle(p)+side*tau/4),elite:true))
            }
        }
        if let f = focus, !enemies.contains(where: { $0.id == f }) { focus = nil }
        if remaining == 0 {
            if wave == campaign.count && !mission.endless { phase = .victory; return }
            credits += clearReward; points += wave%5 == 0 ? 3 : 1
            if wave%5 == 0 {
                var rng = RNG(state: UInt64(mission.seed)+UInt64(wave))
                var pool = Array(0..<6)
                choices = (0..<3).map { _ in pool.remove(at:Int(rng.next()*Float(pool.count))) }
            }
            wave += 1; prep = mission.pain ? 8 : 35; phase = .prep; strike = nil
            missiles = []; fields = []; plan()
        }
    }
}
