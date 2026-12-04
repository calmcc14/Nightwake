extends RefCounted

# Shop items are arranged in five-piece evolution sets.
const EFFECTS = {
  "power": [
    "+0.5 rail damage",
    {
      "power": 0.5
    }
  ],
  "rate": [
    "Fire 6% faster",
    {
      "rate": 0.94
    }
  ],
  "reach": [
    "+28 rail reach",
    {
      "reach": 28
    }
  ],
  "pierce": [
    "+1 rail pierce",
    {
      "pierce": 1
    }
  ],
  "spread": [
    "+1 rail projectile",
    {
      "spread": 1
    }
  ],
  "hull": [
    "+1 hull; repair 1",
    {
      "hull": 1
    }
  ],
  "pull": [
    "+30 pickup range",
    {
      "pull": 30
    }
  ],
  "speed": [
    "Move 5% faster",
    {
      "speed": 1.05
    }
  ],
  "recovery": [
    "Dash recharges 8% faster",
    {
      "recovery": 0.92
    }
  ],
  "blade": [
    "+1 orbit blade damage",
    {
      "blade": 1
    }
  ],
  "shield": [
    "+0.15s dash shield",
    {
      "shield": 0.15
    }
  ],
  "income": [
    "+25% crystal income (total bonus cap +100%)",
    {
      "income": 1
    }
  ],
  "dash_lance": ["Dash beam: +2 damage", {"dash_lance": 2}],
  "dash_lance_evolution": ["Dash beam: +4 damage", {"dash_lance": 4}],
  "crystal_burst": [
    "Every 4 crystals: shockwave for +2 damage",
    {"crystal_burst": 2}
  ],
  "crystal_burst_evolution": [
    "Every 4 crystals: shockwave for +4 damage",
    {"crystal_burst": 4}
  ],
  "reprisal": [
    "On taking damage: 10 shards, +2 damage each",
    {"reprisal": 2}
  ],
  "reprisal_evolution": [
    "On taking damage: 10 shards, +4 damage each",
    {"reprisal": 4}
  ]
}
const ORIGINAL_SETS = [
  [
    "Storm circuit",
    "Static spool",
    "Storm needle|Arc capacitor|Thunder relay|Lightning cage|Tempest coil",
    "power|rate|reach|pierce|spread",
    "rate|power|spread"
  ],
  [
    "Solar forge",
    "Glass lens",
    "Ember lens|Solar crucible|Flare nozzle|Sunspot mirror|Corona chamber",
    "power|reach|rate|blade|pierce",
    "power|reach|pierce"
  ],
  [
    "Glacier rig",
    "Ballast plate",
    "Frost plate|Rime reactor|Icebreaker prow|Cryo valve|Permafrost shell",
    "hull|power|reach|recovery|hull",
    "hull|recovery|power"
  ],
  [
    "Void navigator",
    "Long lens",
    "Void compass|Event lens|Dark sail|Horizon anchor|Singularity map",
    "reach|pull|speed|power|pierce",
    "reach|pull|pierce"
  ],
  [
    "Medic swarm",
    "Patch drone",
    "Suture bot|Triage beacon|Repair gel|Rescue harness|Phoenix cradle",
    "hull|shield|recovery|pull|hull",
    "hull|shield|blade"
  ],
  [
    "Scrapper guild",
    "Scrap prism",
    "Scrap scanner|Salvage claw|Wreck magnet|Recycler drum|Foundry token",
    "pull|income|reach|hull|income",
    "income|pull|power"
  ],
  [
    "Blade dancer",
    "Orbit blades",
    "Razor ring|Gyro bearing|Plasma edge|Dervish hub|Halo spindle",
    "blade|speed|rate|reach|blade",
    "blade|speed|blade"
  ],
  [
    "Comet engine",
    "Wake battery",
    "Comet nozzle|Meteor fuel|Ion sail|Afterglow vent|Starfall turbine",
    "speed|recovery|power|shield|speed",
    "recovery|speed|spread"
  ],
  [
    "Rail conductor",
    "Piercing rail",
    "Rail coupler|Bore magnet|Sabot rack|Linear driver|Mass accelerator",
    "pierce|reach|power|rate|pierce",
    "reach|power|pierce"
  ],
  [
    "Prism choir",
    "Split rail",
    "Prism splitter|Echo chamber|Refraction grid|Choir resonator|Spectrum crown",
    "spread|rate|reach|power|spread",
    "rate|power|spread"
  ],
  [
    "Bastion frame",
    "Ballast plate",
    "Bulkhead rib|Citadel brace|Rampart skin|Fortress core|Aegis keel",
    "hull|shield|hull|power|recovery",
    "shield|hull|blade"
  ],
  [
    "Rift runner",
    "Slip fins",
    "Rift skates|Phase rudder|Blink anchor|Ghost exhaust|Wormhole drive",
    "speed|recovery|shield|reach|speed",
    "recovery|shield|pierce"
  ],
  [
    "Hunter optics",
    "Glass lens",
    "Hunter scope|Target painter|Falcon reticle|Predator sensor|Deadeye optic",
    "reach|power|rate|reach|pierce",
    "reach|rate|power"
  ],
  [
    "Deep trawler",
    "Salvage tether",
    "Trawler hook|Cargo winch|Deep sonar|Drift net|Abyss dredge",
    "pull|hull|reach|income|pull",
    "pull|income|hull"
  ],
  [
    "Blood reactor",
    "Ion core",
    "Crimson cell|Pulse artery|Sanguine pump|Heart furnace|Scarlet dynamo",
    "power|hull|rate|shield|power",
    "hull|rate|power"
  ],
  [
    "Drone covenant",
    "Patch drone",
    "Worker drone|Escort drone|Guardian drone|Survey drone|Queen uplink",
    "blade|rate|hull|pull|spread",
    "blade|hull|spread"
  ],
  [
    "Chrono loom",
    "Afterburner",
    "Tick crystal|Delay spring|Second hand|Temporal spool|Epoch clock",
    "rate|recovery|shield|reach|rate",
    "recovery|rate|spread"
  ],
  [
    "Gravity well",
    "Tractor array",
    "Gravity puck|Dense core|Tidal lens|Orbit weight|Collapse engine",
    "pull|power|reach|blade|pierce",
    "pull|blade|power"
  ],
  [
    "Nova arsenal",
    "Pulse drive",
    "Nova primer|Burst chamber|Fusion wick|Supernova casing|Stellar detonator",
    "power|spread|rate|reach|power",
    "rate|pierce|spread"
  ],
  [
    "Nightwake relics",
    "Repair bay",
    "Dusk lantern|Midnight seal|Moon shard|Dawn fragment|Nightwake heart",
    "reach|shield|blade|income|hull",
    "shield|power|spread"
  ]
]

const PROTOTYPE_SETS = [
	[
		"Thunder express",
		"Afterburner",
		"Railway spike|Slipstream fins|Signal lens|Switchback vanes|Flashpoint coil",
		"dash_lance|speed|reach|recovery|shield",
		"recovery|shield|dash_lance_evolution"
	],
	[
		"Star eater",
		"Tractor array",
		"Hunger core|Orbit sieve|Glutton valve|Umbra knife|Event cage",
		"crystal_burst|pull|income|blade|hull",
		"pull|blade|crystal_burst_evolution"
	],
	[
		"Last light",
		"Repair bay",
		"Reprisal drum|Spark fuse|Grudge shield|Fallback keel|Halo magazine",
		"reprisal|power|shield|hull|rate",
		"hull|rate|reprisal_evolution"
	]
]
const MASTERY_SETS = [
	["Scout survey","Tractor array","Survey transponder|Survey beacon|Survey stabilizer|Survey winch|Survey uplink",
		"reach|pull|rate|income|reach","pull|reach|income"],
	["Interceptor wing","Afterburner","Pursuit fuse|Pursuit comb|Pursuit scope|Pursuit chamber|Pursuit coil",
		"speed|rate|reach|power|pierce","recovery|power|spread"],
	["Anvil citadel","Repair bay","Citadel mesh|Citadel spring|Citadel plate|Citadel baffle|Citadel halo",
		"hull|shield|rate|hull|shield","hull|shield|hull"],
	["Needle thread","Afterburner","Thread drive|Thread foil|Thread gauge|Thread lance|Thread helm",
		"speed|pierce|recovery|reach|shield","speed|recovery|pierce"],
	["Moth lantern","Orbit blades","Lantern socket|Lantern prism|Lantern vane|Lantern guard|Lantern filament",
		"blade|reach|blade|shield|power","shield|blade|blade"]
]
const MASTERY_HULLS = {
	"Scout survey":"Scout","Interceptor wing":"Interceptor","Anvil citadel":"Anvil",
	"Needle thread":"Needle","Moth lantern":"Moth"
}
const SETS = ORIGINAL_SETS + PROTOTYPE_SETS + MASTERY_SETS
const FEATURED_ITEMS = ["Railway spike", "Hunger core", "Reprisal drum", "Crimson cell", "Salvage claw", "Ghost exhaust", "Recycler drum"]

# Extra benefit, drawback, and modifiers per copy. Set links use EFFECTS alone.
const PIECE_TRADEOFFS = {
	"power": ["", "Rail cooldown +10%", {"rail_interval": 1.10}],
	"rate": ["", "Pickup range −18", {"pickup_range": -18}],
	"reach": ["", "Move 8% slower", {"move_speed": .92}],
	"pierce": ["", "Rail damage −18%", {"rail_damage": .82}],
	"spread": ["", "Rail damage −22%", {"rail_damage": .78}],
	"hull": ["", "Move 7% slower", {"move_speed": .93}],
	"pull": ["", "Rail cooldown +9%", {"rail_interval": 1.09}],
	"speed": ["", "Rail reach −24", {"rail_reach": -24}],
	"recovery": ["", "Dash shield −0.08s", {"dash_shield": -.08}],
	"blade": ["", "Secondary cooldown +14%", {"secondary_interval": 1.14}],
	"shield": ["", "Dash cooldown +12%", {"dash_interval": 1.12}],
	"income": ["", "Secondary cooldown +12%", {"secondary_interval": 1.12}]
}
const ITEM_TRADEOFFS = {
	"Static spool": ["", "Rail cooldown +8%", {"rail_interval": 1.08}],
	"Wake battery": ["", "Dash shield −0.08s", {"dash_shield": -.08}],
	"Scrap prism": ["", "Secondary cooldown +12%", {"secondary_interval": 1.12}],
	"Patch drone": ["", "Move 7% slower", {"move_speed": .93}],
	"Salvage tether": ["", "Rail reach −24", {"rail_reach": -24}],
	"Railway spike": ["", "Rail cooldown +14%", {"rail_interval": 1.14}],
	"Hunger core": ["", "Pickup range −20", {"pickup_range": -20}],
	"Reprisal drum": ["", "Dash shield −0.12s", {"dash_shield": -.12}],
	"Crimson cell": ["+40% rail damage at ≤50% hull", "Repairs restore 25% less", {"low_hull_damage": .40, "repairs": .75}],
	"Salvage claw": ["Crystals cut dash cooldown by 0.18s", "Move 9% slower", {"crystal_dash": .18, "move_speed": .91}],
	"Ghost exhaust": ["Rail cooldown −35% while dashing", "Secondary cooldown +20%", {"dash_rail_interval": .65, "secondary_interval": 1.20}],
	"Recycler drum": ["+1 scrap per survived wave", "Repairs restore 20% less", {"dock_scrap": 1, "repairs": .80}],
	"Grudge shield": ["", "Pickup range −22", {"pickup_range": -22}],
	"Umbra knife": ["", "Rail reach −35", {"rail_reach": -35}]
}
# All other modifiers are additive.
const FACTORS = ["rail_interval", "rail_damage", "secondary_interval", "move_speed", "dash_interval", "dash_rail_interval", "repairs"]

static func build():
	var result = {}
	for family in SETS:
		var names = family[2].split("|")
		var stats = family[3].split("|")
		for i in names.size():
			var effect = EFFECTS[stats[i]]
			var premium = 3 if stats[i] in ["spread","pierce","blade"] else 0
			result[names[i]] = [9 + i + premium, effect[0], effect[1], family[0], stats[i]]
	return result

static func tradeoff(key: String, item: Array) -> Array:
	if ITEM_TRADEOFFS.has(key): return ITEM_TRADEOFFS[key]
	return PIECE_TRADEOFFS.get(item[4], []) if item.size()>4 else []

static func modifiers(cargo: Dictionary, goods: Dictionary) -> Dictionary:
	var result := {}
	for key in cargo:
		if not goods.has(key): continue
		var rule := tradeoff(key, goods[key])
		if rule.is_empty(): continue
		for stat in rule[2]:
			var value = rule[2][stat]
			var copies: int = cargo[key]
			if stat in FACTORS:
				result[stat] = result.get(stat, 1.0) * pow(value, copies)
			else:
				result[stat] = result.get(stat, 0) + value * copies
	return result
