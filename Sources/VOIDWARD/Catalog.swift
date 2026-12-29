import Foundation

struct Weapon {
    let name, short: String
    let color, cost, power, unlock: Int
    let range, damage, interval, penetration: Float
    let info: String
    let paths: [String]
}

struct Hull {
    let name: String
    let hp, shield, armour, speed, size, range, damage, interval: Float
    let bounty, color: Int
    let info: String
}

struct Tech {
    let name, info: String
}

struct Fleet {
    let name, mix: String
    let count, directions: Int
    let spacing: Float
    let note: String
    let hazard: String?
    let boss: Int?
}

let terminusWeapon = 15
let weapons = [
    Weapon(name: "Pulse Cannon", short: "Pulse", color: 0xc297ff, cost: 105, power: 2, unlock: 1, range: 190, damage: 20, interval: 0.39, penetration: 0.08, info: "Rapid kinetic fire for the first line of defence.", paths: ["Overclocked Repeater", "Piercing Autocannon"]),
    Weapon(name: "Railgun", short: "Railgun", color: 0x8be4fc, cost: 190, power: 3, unlock: 1, range: 345, damage: 86, interval: 1.45, penetration: 0.66, info: "Fires an instant, long-range shot that pierces heavy armour.", paths: ["Mass Accelerator", "Linear Annihilator"]),
    Weapon(name: "Plasma Launcher", short: "Plasma", color: 0xffb86b, cost: 160, power: 3, unlock: 3, range: 240, damage: 67, interval: 1.38, penetration: 0.1, info: "Explodes on impact, damaging every ship near the target.", paths: ["Thermonuclear Plasma", "Residual Inferno"]),
    Weapon(name: "Tesla Array", short: "Tesla", color: 0x65e6ed, cost: 220, power: 4, unlock: 11, range: 218, damage: 45, interval: 0.88, penetration: 0.35, info: "Chaining arcs strip shields, interrupt weapons, and reveal cloaked ships.", paths: ["Arc Network", "Neural Disruptor"]),
    Weapon(name: "Gravity Well", short: "Gravity", color: 0xbb87ff, cost: 195, power: 3, unlock: 12, range: 210, damage: 11, interval: 1.15, penetration: 1, info: "Pulls ships into a compact cluster and reveals Phantoms inside its core.", paths: ["Gravitational Anchor", "Compression Field"]),
    Weapon(name: "Missile Battery", short: "Missile", color: 0xff916e, cost: 270, power: 5, unlock: 21, range: 358, damage: 111, interval: 1.85, penetration: 0.27, info: "Homing missiles chase distant targets and explode on impact.", paths: ["Swarm Arsenal", "Siege Warhead"]),
    Weapon(name: "Drone Hangar", short: "Hangar", color: 0x8de3ba, cost: 275, power: 5, unlock: 22, range: 279, damage: 24, interval: 0.58, penetration: 0.22, info: "Deploys a drone that fires on nearby ships between recharge cycles.", paths: ["Interceptor Wing", "Assault Squadron"]),
    Weapon(name: "Singularity Cannon", short: "Singularity", color: 0xe4a7ff, cost: 675, power: 10, unlock: 31, range: 336, damage: 64, interval: 12, penetration: 1, info: "Deploys a short-lived black hole that draws in and crushes enemy ships.", paths: ["Event Horizon", "Hawking Cascade"]),
    Weapon(name: "Cryo Lance", short: "Cryo", color: 0x91faff, cost: 145, power: 3, unlock: 2, range: 226, damage: 27, interval: 0.72, penetration: 0.28, info: "Chills and reveals a target, slowing its approach.", paths: ["Flash Freeze","Ice Shards"]),
    Weapon(name: "Scatter Battery", short: "Scatter", color: 0xffce68, cost: 175, power: 3, unlock: 5, range: 172, damage: 49, interval: 0.93, penetration: 0.15, info: "Hits every ship in a forward cone. Strong against swarms.", paths: ["Wide Choke","Sabot Barrage"]),
    Weapon(name: "Siphon Array", short: "Siphon", color: 0x77ffaf, cost: 260, power: 4, unlock: 9, range: 245, damage: 42, interval: 0.94, penetration: 0.32, info: "Drains enemy shields and replenishes the weakest station arc.", paths: ["Power Tap","Feedback Loop"]),
    Weapon(name: "Executioner", short: "Reaper", color: 0xff77c4, cost: 420, power: 7, unlock: 18, range: 370, damage: 118, interval: 2.1, penetration: 0.7, info: "A long-range cannon dealing bonus damage based on missing hull.", paths: ["Coup de Grâce","Hull Breaker"]),
    Weapon(name:"Helios Lance",short:"Helios",color:0xffd67b,cost:345,power:6,unlock:14,range:258,damage:13,interval:0.15,penetration:0.45,info:"A sustained laser heats up as it keeps hitting the same ship.",paths:["Solar Furnace","Twin Focus"]),
    Weapon(name:"Ricochet Disc",short:"Disc",color:0x82ffd7,cost:365,power:6,unlock:24,range:281,damage:88,interval:1.28,penetration:0.43,info:"A spinning blade skips between nearby ships, cutting through armour.",paths:["Bank Shot","Razor Edge"]),
    Weapon(name:"Resonance Mortar",short:"Mortar",color:0xff94ca,cost:510,power:8,unlock:38,range:357,damage:165,interval:3.3,penetration:0.58,info:"A seismic shell leaves a second detonation at the impact point.",paths:["Triple Echo","Shock Lock"]),
    Weapon(name:"Terminus Array",short:"Terminus",color:0xffed97,cost:5000,power:1,unlock:1,range:1100,damage:25000,interval:0.4,penetration:1,info:"Hits every hostile in range at once, including cloaked ships. Uses one power at every upgrade level.",paths:["Rapid Collapse","Total Erasure"]),
]

let hulls = [
    Hull(name: "Scout", hp: 47, shield: 0, armour: 0.04, speed: 104, size: 9, range: 70, damage: 13, interval: 1.45, bounty: 22, color: 0xff596d, info: "Fast vanguard craft that close to point-blank range."),
    Hull(name: "Swarmer", hp: 25, shield: 0, armour: 0, speed: 125, size: 6, range: 64, damage: 8, interval: 1.1, bounty: 12, color: 0xff9a77, info: "Compact formation fighters with fragile hulls."),
    Hull(name: "Frigate", hp: 143, shield: 30, armour: 0.19, speed: 64, size: 14, range: 141, damage: 22, interval: 1.95, bounty: 42, color: 0xff667f, info: "An armoured warship with a short-range blaster."),
    Hull(name: "Interceptor", hp: 68, shield: 14, armour: 0.08, speed: 156, size: 9, range: 102, damage: 18, interval: 1.18, bounty: 33, color: 0xff7c61, info: "A fast flanker that makes periodic lateral jinks."),
    Hull(name: "Armoured Cruiser", hp: 420, shield: 42, armour: 0.54, speed: 45, size: 21, range: 174, damage: 39, interval: 2.7, bounty: 84, color: 0xe88571, info: "Layered armour deflects conventional kinetics."),
    Hull(name: "Shield Carrier", hp: 235, shield: 184, armour: 0.21, speed: 51, size: 18, range: 198, damage: 14, interval: 2.5, bounty: 82, color: 0xfa6f96, info: "Restores shields on nearby fleet hulls."),
    Hull(name: "Phantom", hp: 119, shield: 34, armour: 0.15, speed: 119, size: 11, range: 116, damage: 28, interval: 1.6, bounty: 55, color: 0xff71b0, info: "Cycles through cloak. EMP, Tesla, splash, and gravity reveal it."),
    Hull(name: "Siege Dreadnought", hp: 1150, shield: 240, armour: 0.56, speed: 34, size: 28, range: 289, damage: 81, interval: 4.6, bounty: 164, color: 0xff533d, info: "Telegraphs heavy siege fire from inside the long-range defence ring."),
    Hull(name: "Blink Skiff", hp: 88, shield: 12, armour: 0.05, speed: 89, size: 11, range: 90, damage: 19, interval: 1.3, bounty: 31, color: 0x80caff, info: "Jumps through the outer ring once. EMP or slow it before the jump."),
    Hull(name: "Mender", hp: 265, shield: 105, armour: 0.13, speed: 53, size: 17, range: 220, damage: 11, interval: 2.3, bounty: 79, color: 0x85ffbd, info: "Repairs nearby escorts. Focus it before attacking the heavy ships."),
    Hull(name: "Scrambler", hp: 380, shield: 120, armour: 0.2, speed: 58, size: 18, range: 245, damage: 16, interval: 2.7, bounty: 92, color: 0xbc94ff, info: "Delays nearby platforms with each volley. Use EMP or attack from range."),
    Hull(name: "Battering Ram", hp: 630, shield: 60, armour: 0.43, speed: 79, size: 20, range: 65, damage: 136, interval: 1, bounty: 94, color: 0xffa14a, info: "Accelerates into the station for one heavy hit. Slow it or use Repulse."),
    Hull(name: "Prism", hp: 510, shield: 265, armour: 0.22, speed: 62, size: 19, range: 171, damage: 33, interval: 2.1, bounty: 96, color: 0xf590ef, info: "Splits into two elite Swarmers on destruction. Keep splash damage nearby."),
    Hull(name: "Veil Tender", hp: 295, shield: 145, armour: 0.17, speed: 60, size: 18, range: 280, damage: 10, interval: 3.6, bounty: 110, color: 0xad8aff, info: "Cloaks nearby escorts briefly. Mark, EMP and Tesla expose them."),
    Hull(name: "Bulwark", hp: 720, shield: 140, armour: 0.31, speed: 43, size: 23, range: 207, damage: 44, interval: 3.1, bounty: 123, color: 0xffca81, info: "The bow deflects 58% of hull damage. Fire from the flanks or use EMP."),
    Hull(name: "Nova Bomber", hp: 350, shield: 120, armour: 0.12, speed: 73, size: 16, range: 207, damage: 86, interval: 4.6, bounty: 109, color: 0xff735e, info: "Charges a blast against two shield arcs. Jam its gun or destroy it before impact."),
]

// IDs are save data. New hulls and capital ships must be appended.
let hullCodes = Array("swficapdbmjrxvuo")
struct Capital {
    let name: String
    let hp, shield, damage: Float
    let bounty, color: Int
    let info: String
}
let campaignBosses = [
    Capital(name:"The Harbinger",hp:5100,shield:750,damage:69,bounty:550,color:0xff6750,info:"Two armour plates halve incoming damage. Destroy them first."),
    Capital(name:"The Hive Sovereign",hp:10000,shield:1850,damage:88,bounty:910,color:0xff82ba,info:"Launch bays release elite Swarmers. Target the bays to halt reinforcements."),
    Capital(name:"The Event Horizon",hp:22400,shield:4500,damage:107,bounty:1400,color:0xdf9aff,info:"Gravity pylons delay nearby platforms. Disable the pylons to keep firing."),
    Capital(name:"Cinder Ark",hp:1850,shield:280,damage:42,bounty:320,color:0xff9c53,info:"Bomb racks launch asteroids. Break the racks or intercept the debris."),
    Capital(name:"Glass Regent",hp:24200,shield:5500,damage:115,bounty:1750,color:0x83edff,info:"Shield nodes recharge the Regent. Break the nodes or drain it with Siphon."),
    Capital(name:"The Choir",hp:28600,shield:5600,damage:126,bounty:2140,color:0xb0ff84,info:"Resonators heal escorts and delay weapons. Silence them with EMP."),
    Capital(name:"Null Crown",hp:36000,shield:7200,damage:149,bounty:3000,color:0xff578b,info:"Crown nodes launch Skiffs, then Rams. Its main gun hits opposite arcs.")
]
// Keep the campaign IDs stable in archived orders and live ships.
let firstPainBoss = campaignBosses.count
enum Battery: String, CaseIterable {
    case cannon = "arc cannons"
    case swarm = "elite Swarmer bays"
    case jam = "platform jammers"
    case rock = "asteroid launchers"
    case recharge = "shield regenerators"
    case heal = "escort repair beams"
    case blink = "Skiff bays"
    case ram = "Ram bays"
    case cloak = "escort cloaks"
    case flak = "flanking guns"
}

enum HullPower: Int {
    case rapid, mirror, armour, veil, disrupt, broadside, repair, debris, siphon, eclipse
}

struct Warship {
    let power: HullPower
    let span: Float
    let name: String
    let fins: Int
    let sweep: Float
    let color: Int
    let ability: String
    let primary, secondary: Battery
}

// Each column uses a different pair of batteries. Opposite pods share a role.
let warships: [Warship] = {
    let hulls: [(String,Int,Float,Int,String)] = [
        ("Spear",3,0.18,0xff785a,"Fires faster each phase."),
        ("Mirror",6,-0.45,0x66edff,"Hits opposite arcs."),
        ("Bastion",4,0,0xffce71,"Front pods halve hull damage."),
        ("Moth",2,0.72,0xb4ff90,"Cloaks escorts on firing."),
        ("Spire",5,0.56,0xcc98ff,"Jams nearby platforms on firing."),
        ("Scythe",3,-0.81,0xff5886,"Hits adjacent arcs."),
        ("Lantern",8,0.12,0x76ffcf,"Repairs escorts on firing."),
        ("Tempest",7,-0.32,0x80acff,"Launches debris on firing."),
        ("Lotus",6,0.85,0xff93c8,"Restores shields on firing."),
        ("Eclipse",9,-0.67,0xffaa66,"Hits opposite arcs in phase three with double force.")
    ]
    let names = [
        "Ashfall Nightjar Redshift Tantalus Helix Sundog Vesper Wildfire Kepler Thorn",
        "Echo Parallax Narcissus Glaze Mirage Mercury Doublesight Shiver Rime Halo",
        "Rampart Ironclad Garrison Keep Gibraltar Redoubt Citadel Bulwark Keystone Anvil",
        "Silk Wisp Dustwing Cocoon Luna Mourning Ghostlight Sootwing Velvet Pollen",
        "Needle Zenith Obelisk Beacon Steeple Tower Pinnacle Thornwall Monument Babel",
        "Harvest Reaper Gleaner Morrow Severance Crescent Furrow Talon Sickle Autumn",
        "Wick Beaconfall Firefly Ember Vigil Kindling Hearth Flare Solstice Dawn",
        "Thunder Squall Monsoon Hurricane Hail Cyclone Typhoon Gale Maelstrom Downpour",
        "Petal Blossom Orchid Lily Dahlia Briar Marigold Jasmine Poppy Iris",
        "Umbra Totality Dusk Penumbra Corona Midnight Blackout Gloaming Sundown Occultation"
    ]
    let guns = Battery.allCases
    return (0..<100).map { index in
        let row = index%10, column = (index/10 + row*3)%10
        let (title,fins,sweep,color,ability) = hulls[row]
        let name = String(names[row].split(separator:" ")[column])
        return Warship(power:HullPower(rawValue:row)!,span:0.14+Float(column)*0.034,name:"\(name) \(title)",fins:fins,sweep:sweep + Float(column-5)*0.025,
                       color:color,ability:ability,primary:guns[column],secondary:guns[(column+3)%10])
    }
}()

let capitalTypes = campaignBosses + warships.enumerated().map { index, ship in
    let strength = Float(min(index,54))
    let plating = Float(index%10)
    return Capital(name:ship.name,hp:3200+strength*340+plating*110,
                   shield:580+strength*66+Float(index/10)*90,damage:49+strength*1.15,
                   bounty:180+Int(strength)*6,color:ship.color,
                   info:"\(ship.ability) Pods carry \(ship.primary.rawValue) and \(ship.secondary.rawValue).")
}
let bosses = capitalTypes.map(\.name)
let endlessBossOrder = [0,1,2,4,5,6,3]

let tech = [
    Tech(name: "Phase Rifling", info: "Pulse and Railgun rounds bypass 18% more armour."),
    Tech(name: "Firing Line", info: "Pulse, Railgun and Plasma range increases by 36."),
    Tech(name: "Resonance Lattice", info: "Tesla shield damage rises by 25%."),
    Tech(name: "Counterphase Inversion", info: "EMP affects a wider radius and disables enemy weapons for 50% longer."),
    Tech(name: "Predictive Guidance", info: "Missile steering is 45% faster."),
    Tech(name: "Fragmenting Payload", info: "Missile blast radius grows 30%."),
    Tech(name: "Tidal Ballast", info: "Gravity Well pulls 30% harder without changing the movement floor."),
    Tech(name: "Horizon Lattice", info: "Singularity fields persist for 1.4 additional seconds."),
    Tech(name: "Extended Sortie", info: "Drones fly for 3 more seconds before docking."),
    Tech(name: "Vector Link", info: "Drones fire at enemies up to 35 units farther away."),
    Tech(name: "Distributed Emitters", info: "Add 26 capacity to each directional shield."),
    Tech(name: "Rapid Recharge", info: "Shields begin recharging after 3 seconds."),
    Tech(name: "Cascade Capacitors", info: "Increase reactor capacity by 8."),
    Tech(name: "Regenerative Flux", info: "Overdrive recharges 8 seconds sooner."),
    Tech(name: "Ablative Keel", info: "Increase maximum hull by 120 and repair that amount immediately."),
    Tech(name: "Auxiliary Repair Grid", info: "Emergency Repair restores up to 230 hull."),
    Tech(name: "Cold Front", info: "Cryo slow lasts 1.2 seconds longer."),
    Tech(name: "Brittle Hull", info: "All platforms deal 20% more damage to slowed ships."),
    Tech(name: "Extended Barrel", info: "Scatter gains 45 range."),
    Tech(name: "Shrapnel", info: "Scatter deals 45% more damage against agile ships."),
    Tech(name: "Induction", info: "Siphon restores twice as much shield charge."),
    Tech(name: "Capacitive Drain", info: "Siphon gains 60% damage against shielded ships."),
    Tech(name: "Far Sight", info: "Executioner gains 55 range."),
    Tech(name: "Heartseeker", info: "Executioner deals 40% more damage to elites and boss parts."),
    Tech(name: "Recoil Control", info: "Pulse Cannons fire 20% faster."),
    Tech(name: "Superconductors", info: "Railguns deal 30% more damage to armoured targets."),
    Tech(name: "Volatile Core", info: "Plasma blasts reach 20 units farther."),
    Tech(name: "Arc Welding", info: "Tesla chains retain 96% of damage at each jump."),
    Tech(name: "Capacitor Bank", info: "Barrier lasts 2 seconds longer."),
    Tech(name: "Aegis", info: "Barrier instantly recharges 55 points per arc."),
    Tech(name: "Time Lens", info: "Stasis lasts 2 seconds longer."),
    Tech(name: "Deep Freeze", info: "Stasis slows the fleet by 80% instead of 60%."),
    Tech(name: "Shock Front", info: "Repulse radius increases by 60."),
    Tech(name: "Concussion", info: "Repulse jams weapons for 2.5 seconds."),
    Tech(name: "Long Exposure", info: "Marked ships stay vulnerable for 4 more seconds."),
    Tech(name: "Weak Points", info: "Mark increases incoming platform damage by 75% instead of 45%."),
    Tech(name: "Rapid Response", info: "Orbital Strike lands after 0.55 seconds."),
    Tech(name: "Crater", info: "Orbital Strike radius increases by 44."),
    Tech(name: "Reverse Engineering", info: "Collect 35 extra credits on every wave clear."),
    Tech(name: "Efficient Reactors", info: "Reactor expansions cost 15% less."),
]

let campaign = [
    Fleet(name: "First Contact", mix: "s", count: 7, directions: 1, spacing: 0.49, note: "Contacts inbound. Build on the approach vector and hold the line.", hazard: nil, boss: nil),
    Fleet(name: "Crossfire", mix: "ssw", count: 9, directions: 2, spacing: 0.49, note: "Two vectors. Watch the directional shields.", hazard: nil, boss: nil),
    Fleet(name: "Breakwater", mix: "sswf", count: 11, directions: 3, spacing: 0.49, note: "Frigates incoming. Keep a clean firing line for your railguns.", hazard: nil, boss: nil),
    Fleet(name: "Ash Sweep", mix: "wws", count: 15, directions: 1, spacing: 0.25, note: "Tight clusters inbound. Plasma platforms can clear a whole formation.", hazard: nil, boss: nil),
    Fleet(name: "Pincer", mix: "sfwsw", count: 16, directions: 2, spacing: 0.4, note: "", hazard: nil, boss: nil),
    Fleet(name: "Spearpoint", mix: "fsswfb", count: 18, directions: 2, spacing: 0.36, note: "Blink Skiffs jump past the outer ring. Catch them with Cryo.", hazard: nil, boss: nil),
    Fleet(name: "Crosswinds", mix: "sswwwf", count: 20, directions: 3, spacing: 0.28, note: "", hazard: nil, boss: nil),
    Fleet(name: "Tripwire", mix: "fwwfss", count: 21, directions: 3, spacing: 0.34, note: "", hazard: nil, boss: nil),
    Fleet(name: "Blindside", mix: "wswfs", count: 23, directions: 3, spacing: 0.25, note: "", hazard: nil, boss: nil),
    Fleet(name: "Cinder Ark", mix: "fwsfwb", count: 26, directions: 4, spacing: 0.30, note: capitalTypes[3].info, hazard: nil, boss: 3),
    Fleet(name: "Afterburn", mix: "ifwsis", count: 26, directions: 2, spacing: 0.28, note: "Interceptors can outrun conventional fire. Tesla arrays are cleared for deployment.", hazard: nil, boss: nil),
    Fleet(name: "Holding Pattern", mix: "iwwf", count: 31, directions: 3, spacing: 0.25, note: "Gravity fields can group ships for plasma fire.", hazard: nil, boss: nil),
    Fleet(name: "Iron Weather", mix: "csffw", count: 32, directions: 2, spacing: 0.35, note: "", hazard: nil, boss: nil),
    Fleet(name: "Shattered Wing", mix: "wiwibf", count: 34, directions: 3, spacing: 0.22, note: "", hazard: nil, boss: nil),
    Fleet(name: "Aegis Convoy", mix: "aficww", count: 35, directions: 3, spacing: 0.32, note: "Shield carriers are protecting the formation. Mark them for focus fire.", hazard: nil, boss: nil),
    Fleet(name: "Grindstone", mix: "cwfciam", count: 36, directions: 2, spacing: 0.3, note: "Menders repair other ships. Switch target priority to Support.", hazard: nil, boss: nil),
    Fleet(name: "False Retreat", mix: "iwfaiw", count: 39, directions: 4, spacing: 0.28, note: "", hazard: nil, boss: nil),
    Fleet(name: "Lattice Break", mix: "accwmff", count: 40, directions: 3, spacing: 0.28, note: "", hazard: nil, boss: nil),
    Fleet(name: "Siege Line", mix: "cfiwacf", count: 44, directions: 3, spacing: 0.3, note: "", hazard: nil, boss: nil),
    Fleet(name: "The Harbinger", mix: "cawfi", count: 36, directions: 3, spacing: 0.28, note: "Capital ship inbound. Target its armour plates before burning down the core.", hazard: nil, boss: 0),
    Fleet(name: "Broken Orbit", mix: "wipcf", count: 42, directions: 3, spacing: 0.24, note: "Fragment traffic detected. Missile batteries now available.", hazard: "asteroids", boss: nil),
    Fleet(name: "Wake Signature", mix: "pwiwap", count: 46, directions: 4, spacing: 0.24, note: "Phantoms on approach. Tesla, EMP, and gravity can reveal them.", hazard: nil, boss: nil),
    Fleet(name: "Hot Front", mix: "iawpcf", count: 49, directions: 3, spacing: 0.25, note: "Flare front inbound. Energy fire benefits while shield recovery slows.", hazard: "flare", boss: nil),
    Fleet(name: "Debris Wake", mix: "fpcicw", count: 52, directions: 3, spacing: 0.25, note: "", hazard: "asteroids", boss: nil),
    Fleet(name: "Lens Crossing", mix: "wppiaci", count: 56, directions: 4, spacing: 0.23, note: "Gravitational anomaly detected outside the station.", hazard: "anomaly", boss: nil),
    Fleet(name: "Cold Relay", mix: "pcfaipj", count: 60, directions: 3, spacing: 0.25, note: "Scramblers delay nearby towers. Keep long-range coverage.", hazard: nil, boss: nil),
    Fleet(name: "Needle Storm", mix: "iwwpwiwp", count: 69, directions: 4, spacing: 0.16, note: "", hazard: "flare", boss: nil),
    Fleet(name: "Graveyard Shift", mix: "ccfajpw", count: 65, directions: 4, spacing: 0.24, note: "", hazard: nil, boss: nil),
    Fleet(name: "Line of Shadow", mix: "ppaccif", count: 70, directions: 4, spacing: 0.21, note: "", hazard: "anomaly", boss: nil),
    Fleet(name: "The Dark Passage", mix: "fpiwcaac", count: 76, directions: 4, spacing: 0.22, note: "", hazard: "asteroids", boss: nil),
    Fleet(name: "Into the Abyss", mix: "dawcwp", count: 72, directions: 3, spacing: 0.24, note: "Siege batteries are charging. Singularity weapons are now authorised.", hazard: nil, boss: nil),
    Fleet(name: "Long Knives", mix: "piiwcda", count: 76, directions: 4, spacing: 0.22, note: "", hazard: "flare", boss: nil),
    Fleet(name: "Outer Bombardment", mix: "dccaiwp", count: 80, directions: 3, spacing: 0.24, note: "", hazard: "anomaly", boss: nil),
    Fleet(name: "Hive Screen", mix: "aawiwpc", count: 83, directions: 4, spacing: 0.19, note: "", hazard: nil, boss: nil),
    Fleet(name: "The Hive Sovereign", mix: "wwiaipc", count: 78, directions: 3, spacing: 0.21, note: "Destroy launch bays to stop the Sovereign flooding the grid.", hazard: "asteroids", boss: 1),
    Fleet(name: "Crown of Shards", mix: "dfpwair", count: 88, directions: 4, spacing: 0.21, note: "Rams accelerate inside the ring. Keep Repulse ready.", hazard: nil, boss: nil),
    Fleet(name: "Solar Knell", mix: "daiwdpc", count: 92, directions: 4, spacing: 0.22, note: "", hazard: "flare", boss: nil),
    Fleet(name: "Full Encirclement", mix: "spcfiwad", count: 99, directions: 5, spacing: 0.2, note: "", hazard: "anomaly", boss: nil),
    Fleet(name: "Sable Transit", mix: "pcddiavr", count: 95, directions: 4, spacing: 0.2, note: "Veil Tenders cloak nearby ships. Use EMP or Mark to reveal them.", hazard: nil, boss: nil),
    Fleet(name: "Black Banner", mix: "cdadcwpi", count: 108, directions: 4, spacing: 0.18, note: "", hazard: "asteroids", boss: nil),
    Fleet(name: "The Last Light", mix: "dpcwafii", count: 105, directions: 4, spacing: 0.19, note: "Station to all platforms. Hold the grid. We are the last signal left.", hazard: nil, boss: nil),
    Fleet(name: "Needle and Hammer", mix: "diwipcad", count: 111, directions: 4, spacing: 0.19, note: "", hazard: "anomaly", boss: nil),
    Fleet(name: "Red Orbit", mix: "cdaippwa", count: 116, directions: 5, spacing: 0.19, note: "", hazard: "flare", boss: nil),
    Fleet(name: "Riven Sky", mix: "ddcfapwi", count: 120, directions: 4, spacing: 0.21, note: "", hazard: nil, boss: nil),
    Fleet(name: "The Narrow Ring", mix: "paadduwi", count: 124, directions: 5, spacing: 0.17, note: "Bulwarks deflect frontal fire. Set up overlapping fire from adjacent rings.", hazard: "asteroids", boss: nil),
    Fleet(name: "Heavy Silence", mix: "dcdaawpi", count: 128, directions: 4, spacing: 0.21, note: "", hazard: "anomaly", boss: nil),
    Fleet(name: "Blind Arc", mix: "bpwmjcro", count: 134, directions: 5, spacing: 0.16, note: "Focus Nova Bombers when their warning rings start to close.", hazard: nil, boss: nil),
    Fleet(name: "The Final Approach", mix: "ddddcaipw", count: 135, directions: 4, spacing: 0.21, note: "", hazard: "flare", boss: nil),
    Fleet(name: "Terminal Front", mix: "adpdiwca", count: 148, directions: 5, spacing: 0.18, note: "", hazard: "asteroids", boss: nil),
    Fleet(name: "The Event Horizon", mix: "dcaipdww", count: 145, directions: 5, spacing: 0.17, note: "Its gravity pylons are destabilising the grid. Focus them before the final pulse.", hazard: "anomaly", boss: 2),
    Fleet(name: "Afterimage", mix: "xwiapcx", count: 148, directions: 4, spacing: 0.17, note: "Prisms split on destruction. Pair Plasma with Gravity Wells.", hazard: nil, boss: nil),
    Fleet(name: "Skipping Stones", mix: "bbrixwfp", count: 166, directions: 6, spacing: 0.14, note: "Blink Skiffs and Rams race the debris. Keep the inner ring covered.", hazard: "asteroids", boss: nil),
    Fleet(name: "The Hospital Fleet", mix: "mdcmaxvj", count: 149, directions: 3, spacing: 0.19, note: "Menders and Carriers sustain the siege line. Prioritise Support.", hazard: nil, boss: nil),
    Fleet(name: "Radio Silence", mix: "jppibxaj", count: 169, directions: 5, spacing: 0.15, note: "Scramblers screen cloaked ships. Mark the formation.", hazard: "flare", boss: nil),
    Fleet(name: "Glass Regent", mix: "xamcdxbb", count: 150, directions: 4, spacing: 0.18, note: capitalTypes[4].info, hazard: "anomaly", boss: 4),
    Fleet(name: "Fault Lines", mix: "xxrruocj", count: 174, directions: 2, spacing: 0.13, note: "Two concentrated attack lanes. Move splash weapons into position.", hazard: nil, boss: nil),
    Fleet(name: "Far Side", mix: "dbmpiadx", count: 164, directions: 6, spacing: 0.16, note: "Engage Dreadnoughts beyond the inner ring.", hazard: "asteroids", boss: nil),
    Fleet(name: "Solar Choir", mix: "jvmofxbp", count: 180, directions: 5, spacing: 0.14, note: "Solar radiation boosts Tesla damage and slows shield recovery.", hazard: "flare", boss: nil),
    Fleet(name: "Interference", mix: "ppjbdmri", count: 178, directions: 4, spacing: 0.14, note: "Cloaked ships hide among the jammers. Sweep with EMP.", hazard: "anomaly", boss: nil),
    Fleet(name: "Hammerfall", mix: "rrcddaxm", count: 172, directions: 3, spacing: 0.16, note: "Break heavy armour with Railguns and Executioners.", hazard: "asteroids", boss: nil),
    Fleet(name: "Quiet Before", mix: "bwwxbipx", count: 209, directions: 6, spacing: 0.11, note: "Keep Scatter Batteries close to the station.", hazard: nil, boss: nil),
    Fleet(name: "The Choir", mix: "mdjpxari", count: 177, directions: 5, spacing: 0.16, note: capitalTypes[5].info, hazard: "flare", boss: 5),
    Fleet(name: "Broken Chord", mix: "jrbjxcmw", count: 191, directions: 4, spacing: 0.13, note: "Jam the Scramblers before the Rams arrive.", hazard: "anomaly", boss: nil),
    Fleet(name: "The Iron Tide", mix: "ddarmcfx", count: 181, directions: 6, spacing: 0.16, note: "Watch the outer ring for siege warnings.", hazard: nil, boss: nil),
    Fleet(name: "Scatterlight", mix: "xpixxbjr", count: 206, directions: 5, spacing: 0.12, note: "Shatter Prisms inside a Singularity field.", hazard: "asteroids", boss: nil),
    Fleet(name: "Throat of Fire", mix: "rrbbiwap", count: 220, directions: 3, spacing: 0.11, note: "Hold Repulse for the inner ring.", hazard: "flare", boss: nil),
    Fleet(name: "Black Ice", mix: "cmpxjddr", count: 193, directions: 6, spacing: 0.14, note: "The anomaly compresses one attack lane. Trap it with splash fire.", hazard: "anomaly", boss: nil),
    Fleet(name: "Eclipse", mix: "pvbirdox", count: 211, directions: 5, spacing: 0.13, note: "Alternate Mark and EMP to keep Phantoms visible.", hazard: "flare", boss: nil),
    Fleet(name: "Coronation", mix: "djxmrabp", count: 219, directions: 6, spacing: 0.13, note: "Break the vanguard. The Crown is approaching.", hazard: "asteroids", boss: nil),
    Fleet(name: "Null Crown", mix: "drmxjvbouic", count: 225, directions: 6, spacing: 0.13, note: capitalTypes[6].info, hazard: "anomaly", boss: 6),
]

let campaignBossOrder = campaign.compactMap(\.boss)
