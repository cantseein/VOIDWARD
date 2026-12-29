import Foundation

func XCTAssertEqual<T: Equatable>(_ a: T,_ b: T, line: Int = #line) {
    if a != b { XCTFail("Mismatch at line \(line): \(a) != \(b)") }
}
func XCTAssertNil<T>(_ a: T?, line: Int = #line) {
    if a != nil { XCTFail("Expected nil at line \(line)") }
}
func XCTFail(_ reason: String) { print(reason); exit(1) }

@main
struct GameTests {
    static func main() throws {
        let suite = GameTests()
        suite.testPlacementAndUpgrades()
        suite.testDismantleAll()
        try suite.testResume()
        try suite.testArchiveMigration()
        suite.testUndefendedStationFalls()
        suite.testCustomisation()
        suite.testAbilities()
        suite.testDifficultyAndSectors()
        suite.testPain()
        try suite.testPainFlagships()
        try suite.testExpansion()
        try suite.testLateEndlessAndTerminus()
        try suite.testFleet()
        try suite.testRefinedCombat()
        suite.testHitRegistration()
        suite.testTargetPriorities()
        try suite.testStation()
        suite.testAdaptiveScale()
        suite.testSimulationClock()
        try suite.testBattleCamera()
        suite.testCampaign()
        suite.testEndless()
        print("Passed placement, Upgrade All, station refits, statistics, resume, defeat, tuning, modules, abilities, PAIN, new arsenal, adaptive scale, Campaign 70 and Endless 30")
    }
    func testDismantleAll() {
        let g = Game(Mission())
        let pulse = g.build(0,V(150,0))!
        g.start()
        let rail = g.build(1,V(-150,0))!
        pulse.kills = 2
        g.missiles.append(Missile(p:.zero,velocity:V(1,0),aim:.zero,source:pulse.id,target:99,damage:10))
        g.fields.append(Field(p:.zero,source:rail.id,radius:90,damage:10,duration:2))
        let credits = g.credits + pulse.refund + rail.refund

        g.sellAll()
        XCTAssertEqual(g.towers.isEmpty,true)
        XCTAssertEqual(g.used,0)
        XCTAssertEqual(g.missiles.isEmpty,true)
        XCTAssertEqual(g.fields.isEmpty,true)
        XCTAssertEqual(g.phase,.battle)
        XCTAssertEqual(g.credits,credits)
        XCTAssertEqual(g.logbook?.sold[0]?.kills,2)
        XCTAssertEqual(g.logbook?.sold[1]?.count,1)
        g.sellAll()
        XCTAssertEqual(g.credits,credits)
    }

    func testBattleCamera() throws {
        var archive = Archive()
        for view in BattleView.allCases {
            archive.prefs.graphics.battleView = view
            let saved = try Archive.decode(JSONEncoder().encode(archive))
            XCTAssertEqual(saved.prefs.graphics.battleView,view)
            for bounds in [V(1040,680), V(1280,800), V(1920,1080)] {
                for zoom: Float in [0.6,1,3.6] {
                    let camera = BattlefieldCamera(bounds:bounds,view:view,pan:V(-600,427),zoom:zoom)
                    for point in [V.zero,V(95,0),V(0,-360),V(174,205),V(-580,180)] {
                        let screen = camera.screen(point)
                        let result = camera.world(screen)
                        XCTAssertEqual(abs(result.x-point.x) < 0.001,true)
                        XCTAssertEqual(abs(result.y-point.y) < 0.001,true)
                        let delta = camera.worldDelta(screen-camera.screen(.zero))
                        XCTAssertEqual(abs(delta.x-point.x) < 0.001,true)
                        XCTAssertEqual(abs(delta.y-point.y) < 0.001,true)
                    }
                }
                let home = BattlefieldCamera(bounds:bounds,view:view,pan:.zero,zoom:1)
                let front = Platform(1,0,V(0,198)), rear = Platform(2,1,V(0,160))
                for row in [[front,rear],[rear,front]] {
                    for tower in row {
                        XCTAssertEqual(home.platform(at:tower.pos,in:row)?.id,tower.id)
                        let head = home.overlayAnchor(tower.pos,height:17)
                        XCTAssertEqual(home.platform(at:head,in:row)?.id,tower.id)
                    }
                }
                XCTAssertNil(home.platform(at:.zero,in:[front,rear]))
                if view == .classic {
                    XCTAssertEqual(home.scale,min((bounds.x-290)/880,(bounds.y-192)/810))
                } else {
                    XCTAssertEqual(home.screen(V(0,378)).y < bounds.y-150,true)
                    XCTAssertEqual(home.screen(V(0,-378)).y > 90,true)
                    XCTAssertEqual(home.screen(V(378,0)).x < bounds.x-242,true)
                }
            }
        }
    }

    func testSimulationClock() {
        let g = Game(Mission(endless:true))
        g.start()
        let simulation = Simulation()
        simulation.replace(with:g)
        let tick = 1.0/120
        for n in 1...120 {
            let jitter = n.isMultiple(of:2) ? 0.00009 : -0.00009
            simulation.advance(tick+jitter) { run, frame in
                XCTAssertEqual(run?.phase,.battle)
                XCTAssertEqual(frame.steps,n)
            }
        }
        // The main thread can read or edit without holding references into the
        // render thread's run, including when a display interval was missed.
        XCTAssertEqual(g.elapsed,0)
        let changed = simulation.mutate { $0.divert(2) }!
        changed.divert(0)
        simulation.advance(tick*2) { run, frame in
            XCTAssertEqual(frame.steps,122)
            XCTAssertEqual(run?.reinforced,2)
        }
        simulation.controls(paused:true,speed:1,autoLaunch:false)
        simulation.advance(tick) { _, frame in XCTAssertEqual(frame.steps,122) }
        simulation.controls(paused:false,speed:2,autoLaunch:false)
        simulation.advance(tick) { _, frame in XCTAssertEqual(frame.steps,124) }

        let nearBoundary = Simulation()
        nearBoundary.replace(with:g)
        nearBoundary.advance(tick*0.49) { _, frame in XCTAssertEqual(frame.steps,0) }
        for n in 1...120 {
            let jitter = n.isMultiple(of:2) ? -tick*0.02 : tick*0.02
            nearBoundary.advance(tick+jitter) { _, frame in XCTAssertEqual(frame.steps,n) }
        }
        nearBoundary.controls(paused:false,speed:0,autoLaunch:false)
        nearBoundary.advance(tick) { _, frame in XCTAssertEqual(frame.steps,120) }
    }
    func testStation() throws {
        let g = Game(Mission(frame:3,fullArsenal:true))
        XCTAssertEqual(g.capacity(0),170)
        let expensive = g.build(1,V(140,0))!, cheap = g.build(0,V(-140,0))!
        g.credits = cheap.cost
        XCTAssertEqual(g.upgradeAll(),1)
        XCTAssertEqual(cheap.level,2)
        XCTAssertEqual(g.credits,0)
        g.credits = 100000
        g.upgrade(cheap,1)
        g.systems?.buyReactors = false
        let spare = g.power-g.used
        XCTAssertEqual(g.upgradeAll(),spare)
        XCTAssertEqual(g.reactor,0)
        g.systems?.buyReactors = true
        let short = g.reactorCost + min(expensive.cost,cheap.cost)-1
        g.credits = short
        XCTAssertEqual(g.upgradeAll(),0)
        XCTAssertEqual(g.credits,short)
        g.credits = 100000
        XCTAssertEqual(g.upgradeAll(),14-2-spare)
        XCTAssertEqual(cheap.path,1); XCTAssertEqual(expensive.path,0)
        XCTAssertEqual(cheap.level,8); XCTAssertEqual(expensive.level,8)
        XCTAssertEqual(g.logbook?.upgrades,14)
        XCTAssertEqual(g.upgradeAll(),0)
        let range = g.reach(cheap), delay = g.abilityDelay(5)
        for i in systemNames.indices {
            for _ in 0..<5 { g.refit(i) }
            XCTAssertEqual(g.rank(i),4)
        }
        XCTAssertEqual(g.capacity(0),250)
        XCTAssertEqual(g.reach(cheap),range+32)
        XCTAssertEqual(g.abilityDelay(5),delay*0.8)
        g.sell(expensive)
        XCTAssertEqual(RunReport(g).weaponsByID[1]?.peak,8)
        let target = Ship(700,7,V(270,0),5)
        g.enemies = [target]
        cheap.cooldown = 1; g.ability(8)
        XCTAssertEqual(target.shield < target.cap,true)
        g.ability(9)
        XCTAssertEqual(cheap.cooldown,0)
        XCTAssertEqual(g.cooldowns[8],g.abilityDelay(8)-10)
        let data = try JSONEncoder().encode(Archive(record:Record(lastReport:RunReport(g)),runs:["Campaign":g.snapshot()]))
        let saved = try Archive.decode(data)
        XCTAssertEqual(saved.record.lastReport?.log.casts[8],1)
        XCTAssertEqual(saved.runs["Campaign"]?.rank(3),4)
        XCTAssertEqual(saved.runs["Campaign"]?.towers.first?.level,8)
        var legacy = try JSONSerialization.jsonObject(with:data) as! [String:Any]
        var run = (legacy["runs"] as! [String:[String:Any]])["Campaign"]!
        run["cooldowns"] = Array(0..<8); run["systems"] = nil; run["logbook"] = nil
        legacy["runs"] = ["Campaign":run]
        let migrated = try Archive.decode(JSONSerialization.data(withJSONObject:legacy)).runs["Campaign"]!
        XCTAssertEqual(migrated.cooldowns,[0,1,2,3,4,5,6,7,0,0])
        XCTAssertEqual(migrated.logbook?.partial,true)
        XCTAssertEqual(migrated.rank(2),0)
    }
    func testRefinedCombat() throws {
        let g = Game(Mission(endless:true))
        let gun = g.build(0,V(358,0))!
        XCTAssertNil(g.build(0,V(-361,0)))
        g.fit(.ion,to:gun)
        XCTAssertNil(gun.payload)
        g.credits = 10000
        g.upgrade(gun); g.upgrade(gun,0); g.upgrade(gun)
        g.fit(.ion,to:gun)
        gun.tuning = 4
        XCTAssertEqual(gun.payload,.ion)
        g.start()
        g.fit(.snare,to:gun)
        XCTAssertEqual(gun.payload,.ion)

        let tender = Ship(41,13,V(245,0),1), escort = Ship(42,2,V(230,20),1)
        let bulwark = Ship(43,14,V(-195,0),1)
        let bomber = Ship(44,15,V(0,195),1)
        g.orders = []; g.enemies = [tender,escort,bulwark,bomber]
        tender.delay = 0
        bomber.delay = 0
        g.step(1/120)
        XCTAssertEqual(escort.cloaked,true)
        XCTAssertEqual(tender.cloaked,false)
        XCTAssertEqual(g.shields[2] < 150 && g.shields[3] < 150,true)
        g.ability(0,at:tender.pos)
        XCTAssertEqual(escort.cloaked,false)
        let copy = g.snapshot()
        let data = try JSONEncoder().encode(Archive(runs:["Endless":copy]))
        let saved = try Archive.decode(data).runs["Endless"]!
        XCTAssertEqual(saved.enemies.first { $0.id == escort.id }?.veilUntil,escort.veilUntil)
        XCTAssertEqual(saved.towers.first?.payload,.ion)
        XCTAssertEqual(saved.towers.first?.tuning,4)

        func shoot(_ position:V, jammed:Bool) -> Float {
            let run = Game(Mission())
            let platform = run.build(0,position)!
            platform.priority = 0
            run.start(); run.orders = []
            let foe = Ship(21,14,V(200,0),1)
            foe.shield = 0
            if jammed { foe.jam = 2 }
            run.enemies = [foe]
            run.step(1/120)
            return platform.damage
        }
        let frontal = shoot(V(100,0),jammed:false)
        let rear = shoot(V(295,0),jammed:false)
        let disabled = shoot(V(100,0),jammed:true)
        XCTAssertEqual(frontal < rear * 0.5,true)
        XCTAssertEqual(abs(disabled-rear) < 0.001,true)
    }
    func testTargetPriorities() {
        // Each priority has a different winner. Check the first shot, not
        // just the displayed picker value, with a cloaked ship even closer.
        for priority in priorities.indices {
            let g = Game(Mission())
            let t = g.build(0,V(200,0))!
            t.priority = priority
            g.start()
            g.orders = []
            let kinds = [0,2,7,1,3,4,5]
            let positions = [V(210,0),V(113,0),V(270,0),V(220,30),V(230,-30),V(250,35),V(250,-35)]
            let targets = kinds.indices.map { Ship(g.nextID(),kinds[$0],positions[$0],1,elite:$0 == 5) }
            let hidden = Ship(g.nextID(),6,t.pos,1)
            hidden.veilUntil = 5
            g.enemies = [hidden] + targets.reversed()
            g.step(1/120)
            let hit = targets.filter { $0.hp < $0.maxHP || $0.shield < $0.cap }
            XCTAssertEqual(hit.map(\.id),[targets[priority].id])
            XCTAssertEqual(hidden.shield,hidden.cap)
        }
    }

    func testHitRegistration() {
        let missiles = Game(Mission(endless:true))
        let battery = missiles.build(5,V(150,0))!
        let scout = Ship(60,0,V(200,0),5)
        missiles.start(); missiles.orders = []; missiles.enemies = [scout]
        battery.cooldown = 1
        // Both endpoints of the missile's step lie beyond the impact radius.
        missiles.missiles = [Missile(p:V(185,0),velocity:V(4300,0),aim:scout.pos,
                                    source:battery.id,target:scout.id,damage:100)]
        missiles.step(1/120)
        XCTAssertEqual(missiles.missiles.isEmpty,true)
        XCTAssertEqual(scout.hp < scout.maxHP,true)
        let explosion = missiles.effects.first { $0.style == .plasma }
        XCTAssertEqual(explosion.map { (186...190).contains($0.p.x) },true)

        let rail = Game(Mission())
        rail.credits = 2000
        let gun = rail.build(1,V(120,0))!
        rail.upgrade(gun); rail.upgrade(gun,1)
        let intercepts = [240,220,195,175].enumerated().map {
            Ship(70+$0.offset,0,V(Float($0.element),0),10)
        }
        let focused = Ship(90,0,V(300,0),10)
        rail.start(); rail.orders = []; rail.focus = focused.id
        rail.enemies = intercepts+[focused]
        rail.step(1/120)
        XCTAssertEqual(intercepts.map { $0.hp < $0.maxHP },[false,true,true,true])
        XCTAssertEqual(focused.hp < focused.maxHP,true)

        let pointer = V(195,0)
        let capital = Ship(100,7,V(230,0),1,boss:0)
        let nearby = Ship(101,0,V(195,11),1)
        let cloaked = Ship(102,6,pointer,1)
        let destroyed = Ship(103,0,pointer,1); destroyed.hp = 0
        rail.enemies = [nearby,cloaked,destroyed,capital]
        XCTAssertEqual(rail.ship(at:pointer)?.id,capital.id)
        rail.enemies.removeLast()
        XCTAssertEqual(rail.ship(at:pointer)?.id,nearby.id)
    }

    func testPlacementAndUpgrades() {
        let g = Game(Mission(rich:true))
        XCTAssertNil(g.build(0,.zero))
        XCTAssertNil(g.build(7,V(160,0)))
        let t = g.build(0,V(150,0))!
        XCTAssertNil(g.build(0,V(153,0)))
        g.upgrade(t); g.upgrade(t)
        XCTAssertEqual(t.level,2)
        g.upgrade(t,1)
        XCTAssertEqual(t.path,1)
        g.sell(t)
        XCTAssertEqual(g.credits,970)
    }
    func testResume() throws {
        let g = Game(Mission(endless:true,seed:42))
        g.build(5,V(90,-180)); g.start()
        for _ in 0..<120 { g.step(1/60) }
        let h = try JSONDecoder().decode(Game.self,from:JSONEncoder().encode(g))
        for run in [g,h] { for _ in 0..<800 { run.step(1/60) } }
        XCTAssertEqual(g.hull,h.hull)
        XCTAssertEqual(g.credits,h.credits)
        XCTAssertEqual(g.kills,h.kills)
        XCTAssertEqual(g.vectors,h.vectors)
    }
    func testUndefendedStationFalls() {
        let g = Game(Mission())
        g.start()
        for _ in 0..<3000 { g.step(1/60) }
        XCTAssertEqual(g.phase,.defeat)
    }
    func testCustomisation() {
        let g = Game(Mission(frame:2,fullArsenal:true,rich:true))
        XCTAssertEqual(g.credits,1130)
        let t = g.build(7,V(170,40))!
        let normal = g.reach(t)
        t.tuning = 1
        XCTAssertEqual(g.reach(t),normal*1.22)
        t.tuning = 2
        XCTAssertEqual(g.reach(t),normal*0.86)
        g.choices = [0,1,5]
        g.start()
        XCTAssertEqual(g.phase,.prep)
        g.selectModule(5); g.selectModule(0)
        XCTAssertEqual(g.power,24)
        XCTAssertEqual(g.modules[0],0)
        g.points = 5
        g.research(13)
        XCTAssertEqual(g.points,5)
        g.research(12); g.research(13)
        XCTAssertEqual(g.points,0)
        XCTAssertEqual(g.power,32)
        g.divert(1)
        XCTAssertEqual(g.capacity(1),172.5)
        XCTAssertEqual(g.capacity(3),86.25)
    }
    func testAbilities() {
        let g = Game(Mission())
        let e = Ship(1,6,V(250,0),1)
        g.enemies.append(e)
        XCTAssertEqual(e.cloaked,true)
        g.ability(0,at:e.pos)
        XCTAssertEqual(e.cloaked,false)
        XCTAssertEqual(e.shield,0)
        g.ability(3)
        g.step(1/120)
        let delay = g.cooldowns[3]
        g.ability(3)
        XCTAssertEqual(g.cooldowns[3],delay)
        g.hull -= 200; g.ability(2)
        for _ in 0..<361 { g.step(1/120) }
        XCTAssertEqual(g.hull.rounded(),g.maxHull-45)
    }
    func testArchiveMigration() throws {
        let g = Game(Mission())
        g.build(1,V(150,0)); g.cooldowns = [3,4,5,6]
        let data = try JSONEncoder().encode(Archive(runs:["Campaign":g]))
        for early in [false,true] {
            var json = try JSONSerialization.jsonObject(with:data) as! [String:Any]
            if early {
                var run = (json["runs"] as! [String:[String:Any]])["Campaign"]!
                for group in ["towers","orders"] {
                    var rows = run[group] as! [[String:Any]]
                    for i in rows.indices {
                        rows[i]["tuning"] = nil; rows[i]["asteroid"] = nil
                    }
                    run[group] = rows
                }
                json["runs"] = ["Campaign":run]
            }
            let archive = try Archive.decode(JSONSerialization.data(withJSONObject:json))
            XCTAssertEqual(archive.runs["Campaign"]!.cooldowns,[3,4,5,6,0,0,0,0,0,0])
            XCTAssertEqual(archive.runs["Campaign"]!.towers[0].tuning,0)
            XCTAssertEqual(archive.prefs.renderPercent,115)
        }
    }
    func testFleet() throws {
        XCTAssertEqual(campaign.count,70)
        XCTAssertEqual(campaign.indices.filter { campaign[$0].boss != nil }.map { $0+1 },[10,20,35,50,55,62,70])
        XCTAssertEqual(campaign.compactMap(\.boss),[3,0,1,2,4,5,6])
        XCTAssertEqual(hullCodes.count,hulls.count)
        XCTAssertEqual(Set(campaign.flatMap(\.mix)),Set(hullCodes))
        let dt: Float = 1/120
        func battle(_ enemies:Ship...) -> Game {
            let g = Game(Mission())
            g.start(); g.orders = []; g.enemies = enemies
            for e in enemies { e.delay = 0 }
            return g
        }
        let skiff = Ship(100,8,V(400,0),1), jammed = Ship(101,8,V(-400,0),1)
        skiff.age = 1.545; jammed.age = skiff.age
        let jumps = battle(skiff,jammed)
        jumps.ability(0,at:jammed.pos)
        jumps.step(dt)
        XCTAssertEqual(skiff.pos.x < 256 && jammed.pos.x < -399,true)
        XCTAssertEqual(skiff.previous.x < 256,true)

        let escort = Ship(100,2,V(213,0),1)
        escort.hp = 1
        let support = battle(Ship(101,9,V(210,0),1),escort,Ship(102,10,V(230,0),1))
        let gun = support.build(0,V(184,0))!
        support.step(dt)
        XCTAssertEqual(escort.hp,89)
        XCTAssertEqual(gun.cooldown > 0.7,true)
        let ram = battle(Ship(100,11,V(60,0),1))
        ram.step(dt)
        XCTAssertEqual(ram.shields[1],14)
        XCTAssertEqual(ram.enemies.count,0)
        let prism = Ship(100,12,V(175,0),1)
        prism.hp = 10
        let split = battle(prism)
        split.ability(1,at:prism.pos); split.strikeDelay = 0
        split.step(dt)
        XCTAssertEqual(split.enemies.map(\.kind),[1,1])
        XCTAssertEqual(split.enemies.allSatisfy(\.elite),true)

        for wave in [10,20,35,50,55,62,70] {
            let g = Game(Mission())
            g.wave = wave; g.plan(); g.orders.removeAll { $0.boss == nil }
            g.start(); g.elapsed = 3; g.step(dt)
            XCTAssertEqual(g.enemies.count,5)
            let data = try JSONEncoder().encode(Archive(runs:["Campaign":g.snapshot()]))
            let saved = try Archive.decode(data).runs["Campaign"]!
            let flagship = saved.enemies[0]
            XCTAssertEqual(flagship.boss,campaign[wave-1].boss)
            flagship.pos = V(210,0); flagship.delay = 0; flagship.shield = 0
            for part in saved.enemies.dropFirst() { part.delay = 0 }
            saved.step(dt)
            switch wave {
            case 10: XCTAssertEqual(saved.enemies.filter(\.asteroid).count,4)
            case 55: XCTAssertEqual(flagship.shield > 0,true)
            case 70:
                XCTAssertEqual(saved.shields[1] < 150 && saved.shields[3] < 150,true)
                XCTAssertEqual(saved.enemies.filter { $0.kind == 8 }.count,4)
            default: break
            }
        }
    }
    func testDifficultyAndSectors() {
        var credits = Int.max, count = 0
        var health: Float = 0, damage: Float = 0
        for difficulty in difficultyOrder {
            let g = Game(Mission(difficulty:difficulty))
            g.wave = 40
            g.plan()
            XCTAssertEqual(g.credits < credits && g.orders.count > count,true)
            credits = g.credits
            count = g.orders.count
            g.start()
            g.orders = []
            let before = g.shields
            for sector in 0..<4 {
                let p = polar(60,Float(sector-1)*tau/4)
                g.spawn(Order(time:0,kind:0,p:p,elite:false))
            }
            XCTAssertEqual(g.enemies[0].hp > health,true)
            health = g.enemies[0].hp
            // Fire one ship at a time to catch inverted or swapped sectors.
            for sector in 0..<4 {
                for (i,e) in g.enemies.enumerated() { e.delay = i == sector ? 0 : 2 }
                let previous = g.shields
                g.step(1/120)
                for i in 0..<4 {
                    if i == sector { XCTAssertEqual(g.shields[i] < previous[i],true) }
                    else { XCTAssertEqual(g.shields[i],previous[i]) }
                }
            }
            let lost = before[0]-g.shields[0]
            XCTAssertEqual(lost > damage,true)
            damage = lost
        }
    }

    func testPainFlagships() throws {
        let dt: Float = 1/120
        XCTAssertEqual(Set(bosses).count,107)
        for endless in [false,true] {
            let g = Game(Mission(endless:endless,difficulty:3))
            var seen = Set<Int>()
            for wave in 15...(endless ? 125 : campaign.count) {
                g.wave = wave
                g.plan()
                let ids = g.orders.compactMap(\.boss)
                if wave == 15 {
                    XCTAssertEqual(ids,endless ? [0] : [])
                    continue
                }
                XCTAssertEqual(ids.count,1)
                let id = ids[0]
                if id >= firstPainBoss && seen.count < 100 {
                    XCTAssertEqual(seen.insert(id).inserted,true)
                }
                if !endless, let original = campaign[wave-1].boss { XCTAssertEqual(id,original) }
            }
            XCTAssertEqual(seen.count,endless ? 100 : 49)
        }
        let g = Game(Mission(endless:true,difficulty:3))
        g.wave = 122
        g.plan()
        g.orders.removeAll { $0.boss == nil }
        g.start()
        g.elapsed = 3
        g.step(dt)
        let data = try JSONEncoder().encode(Archive(runs:["Endless":g.snapshot()]))
        let saved = try Archive.decode(data).runs["Endless"]!
        XCTAssertEqual(saved.enemies.first?.boss,capitalTypes.count-1)
        XCTAssertEqual(saved.enemies.count,5)

        for id in firstPainBoss..<capitalTypes.count {
            let battle = Game(Mission(difficulty:3))
            battle.orders = []
            battle.start()
            battle.spawn(Order(time:0,kind:7,p:V(230,0),elite:true,boss:id))
            for ship in battle.enemies {
                ship.hp = ship.maxHP*0.25
                ship.delay = 0
            }
            battle.step(dt)
            XCTAssertEqual(battle.enemies[0].delay > 0,true)
        }
    }

    func testPain() {
        let g = Game(Mission(difficulty:3,fullArsenal:true,rich:true))
        XCTAssertEqual(difficultyOrder.map { difficulties[$0] },["Cadet","Commander","Nightmare","Agony","PAIN"])
        let agony = Game(Mission(difficulty:4))
        XCTAssertEqual(false,agony.mission.pain)
        XCTAssertEqual(agony.credits,380)
        agony.start()
        XCTAssertEqual(false,agony.orders.isEmpty)
        XCTAssertEqual(difficulties[3],"PAIN")
        XCTAssertEqual(g.credits,345)
        XCTAssertEqual(g.bonus,0)
        XCTAssertEqual(g.available(11),false)
        XCTAssertEqual(g.orders.filter(\.elite).count,2)
        XCTAssertEqual(g.orders.count,10)
        g.ability(4)
        XCTAssertEqual(g.cooldowns[4] > 60,true)
        for _ in 0..<2162 { g.step(1/120) }
        XCTAssertEqual(g.phase,.battle)
        for _ in 0..<2400 { g.step(1/120) }
        XCTAssertEqual(g.phase,.defeat)
        let run = Game(Mission(difficulty:3,frame:2))
        let a = run.vectors[0]
        run.build(1,polar(160,a)); run.build(1,polar(250,a))
        run.build(0,polar(214,a-0.22))
        run.start()
        for i in 0..<2000 where run.phase == .battle {
            if i == 190 { run.ability(5); run.ability(3) }
            if i == 435 { run.ability(1,at:polar(250,a)) }
            if i == 490 { run.ability(0,at:polar(260,a)) }
            run.step(1/120)
        }
        XCTAssertEqual(run.wave,2)
        XCTAssertEqual(run.prep,8)
    }
    func testExpansion() throws {
        XCTAssertEqual(weapons.count,16)
        XCTAssertEqual(powers.count,10)
        XCTAssertEqual(tech.count,40)
        let g = Game(Mission(endless:true))
        g.points = 100
        for i in tech.indices { g.research(i) }
        XCTAssertEqual(g.techs.count,40)
        XCTAssertEqual(g.points,0)
        let enemy = Ship(40,7,V(230,0),1)
        g.enemies.append(enemy)
        g.ability(4); g.ability(5); g.ability(7,at:enemy.pos); g.ability(6,at:enemy.pos)
        XCTAssertEqual(g.barrier,true); XCTAssertEqual(g.stasis,true)
        XCTAssertEqual(enemy.markUntil,12)
        XCTAssertEqual(enemy.pos.x,355)
        XCTAssertEqual(enemy.jam,2.5)
        let frozen = g.snapshot()
        let enc = JSONEncoder()
        enc.outputFormatting = .sortedKeys
        let bytes = try enc.encode(g)
        let copy = try enc.encode(frozen)
        XCTAssertEqual(copy,bytes)
        enemy.hp = 2
        XCTAssertEqual(frozen.enemies[0].hp > 2,true)
        for k in weapons.indices {
            for path in 0...1 {
                let h = Game(Mission(endless:true,rich:true))
                h.credits = 25000
                let t = h.build(k,V(150,0))!
                h.upgrade(t); h.upgrade(t,path)
                XCTAssertEqual(t.path,path)
                h.shields[1] = 0
                h.start()
                h.orders = []
                h.enemies = [Ship(42,7,V(250,0),2),Ship(43,7,V(245,8),2)]
                for _ in 0..<180 where t.damage == 0 { h.step(1/120) }
                XCTAssertEqual(t.damage > 0,true)
                if k == 8 { XCTAssertEqual(h.enemies[1].slow > 0,true) }
                if k == 9 { XCTAssertEqual(h.enemies.allSatisfy { $0.shield < $0.cap },true) }
                if k == 10 { XCTAssertEqual(h.shields[1] > 1,true) }
            }
        }
    }
    func testLateEndlessAndTerminus() throws {
        let g = Game(Mission(endless:true))
        g.wave = 70; g.plan()
        XCTAssertEqual(g.orders.filter { !$0.asteroid && $0.boss == nil }.count,147)
        g.wave = 71; g.plan()
        XCTAssertEqual(g.orders.filter { !$0.asteroid && $0.boss == nil }.count,745)
        g.wave = 150; g.plan()
        XCTAssertEqual(g.orders.filter { !$0.asteroid && $0.boss == nil }.count,1535)
        let benchmark = Game(Mission(endless:true,benchmarkFleet:true))
        benchmark.wave = 150; benchmark.plan()
        XCTAssertEqual(benchmark.orders.filter { !$0.asteroid && $0.boss == nil }.count,307)
        XCTAssertEqual(benchmark.scheduledHostileLimit,252)
        g.start(); g.elapsed = g.orders.last!.time
        g.step(1/120)
        XCTAssertEqual(g.enemies.count,1008)
        XCTAssertEqual(g.cursor < g.orders.count,true)

        let station = Game(Mission())
        station.reactor = 997; station.credits = 1_000_000
        XCTAssertEqual(station.power,4999)
        XCTAssertEqual(station.reactorGain,1)
        station.expand()
        XCTAssertEqual(station.power,5000)
        let remaining = station.credits
        station.expand()
        XCTAssertEqual(station.credits,remaining)

        let arsenal = Game(Mission())
        arsenal.credits = 5630
        for i in 0..<6 { arsenal.build(0,polar(145,Float(i)*tau/6)) }
        arsenal.build(terminusWeapon,V(0,260))
        arsenal.credits = 4999
        XCTAssertNil(arsenal.build(terminusWeapon,V(200,0)))
        arsenal.credits += 1
        let terminus = arsenal.build(terminusWeapon,V(200,0))!
        XCTAssertEqual(arsenal.credits,0)
        XCTAssertEqual(arsenal.used,arsenal.power)
        arsenal.systems?.buyReactors = false
        arsenal.credits = 150_000
        XCTAssertEqual(arsenal.upgradeAll(),14)
        XCTAssertEqual(terminus.level,platformLimit)
        XCTAssertEqual(terminus.power,1)
        XCTAssertEqual(arsenal.used,arsenal.power)
        let data = try JSONEncoder().encode(Archive(runs:["Campaign":arsenal]))
        let restored = try Archive.decode(data).runs["Campaign"]!
        let restoredWeapon = restored.towers.last!
        XCTAssertEqual(restoredWeapon.kind,terminusWeapon)
        XCTAssertEqual(restoredWeapon.power,1)
        restored.towers = [restoredWeapon]
        restored.start()
        restored.orders = []
        restored.enemies = [Ship(600,6,V(530,0),2),Ship(601,7,V(-530,0),2),Ship(602,14,V(0,530),2)]
        XCTAssertEqual(restored.enemies[0].cloaked,true)
        restored.step(1/120)
        XCTAssertEqual(restoredWeapon.kills,3)
    }
    func testAdaptiveScale() {
        var b = ResolutionBudget()
        b.reset(115)
        for _ in 0..<3 { b.presentation(p95MS:25,presentedFPS:60,targetFPS:60) }
        XCTAssertEqual(b.percent,115)
        b.presentation(p95MS:25,presentedFPS:51,targetFPS:60)
        XCTAssertEqual(b.percent,115)
        b.presentation(p95MS:25,presentedFPS:51,targetFPS:60)
        XCTAssertEqual(b.percent,105)
        for _ in 0..<150 { b.observe(0.2) }
        XCTAssertEqual(b.percent,105)
        for _ in 0..<5 { b.presentation(p95MS:16.7,presentedFPS:60,targetFPS:60) }
        b.observe(0.2)
        XCTAssertEqual(b.percent,110)
        b.reset(125); b.observe(1.2)
        XCTAssertEqual(b.percent,125)
        for _ in 0..<120 { b.observe(1.2) }
        XCTAssertEqual(b.percent,65)
        for _ in 0..<450 { b.observe(0.2) }
        XCTAssertEqual(b.percent,125)
    }
    func testCampaign() { play(false,70) }
    func testEndless() { play(true,30) }
    func play(_ endless: Bool,_ waves: Int) {
        let g = Game(Mission(endless:endless))
        for n in 1...waves {
            if let m = g.choices.first { g.selectModule(m) }
            for i in tech.indices { g.research(i) }
            if n == 1 {
                g.build(1,polar(132,g.vectors[0]))
                g.build(0,polar(240,g.vectors[0]-0.12))
                g.build(0,polar(215,g.vectors[0]+0.24))
            } else {
                for i in 0..<12 {
                    func buy(_ k:Int,_ r:Float,_ offset:Float) {
                        guard g.available(k) else { return }
                        if g.used+weapons[k].power > g.power && g.credits >= weapons[k].cost+g.reactorCost { g.expand() }
                        g.build(k,polar(r,(Float(i)+offset)*tau/12))
                    }
                    buy(i%2 == 1 ? 1 : 2,120,0)
                    if n >= 9 { buy(i%2 == 1 ? 1 : 2,189,0.25) }
                    if n >= 15 { buy(i%2 == 1 ? 3 : 1,252,0.12) }
                    if n >= 22 { buy(i%3 == 0 ? 6 : 5,298,0.37) }
                    if n >= 32 { buy(i%2 == 1 ? 7 : 4,220,0.5) }
                }
                for t in g.towers {
                    while t.level < (n < 8 ? 2 : n < 17 ? 3 : 5) {
                        if g.used == g.power && g.credits >= g.reactorCost+t.cost { g.expand() }
                        let old = t.level
                        g.upgrade(t,t.level == 2 ? 0 : -1)
                        if t.level == old { break }
                    }
                }
            }
            g.start()
            for tick in 0..<18000 {
                g.step(1/120)
                if g.phase != .battle { break }
                if tick%60 == 0 {
                    if let e = g.enemies.first(where: { $0.boss != nil }) ?? g.enemies.first, g.enemies.count >= 4 || e.boss != nil {
                        g.ability(0,at:e.pos); g.ability(1,at:e.pos*0.88); g.ability(3)
                    }
                    if g.hull < g.maxHull-130 { g.ability(2) }
                }
            }
            guard g.phase == (!endless && n == 70 ? .victory : .prep) else {
                return XCTFail("Wave \(n) phase \(g.phase) hull \(g.hull) towers \(g.towers.count) remaining \(g.remaining)")
            }
        }
        XCTAssertEqual(g.capitals,endless ? 2 : 7)
    }
}
