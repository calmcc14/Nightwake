extends RefCounted
## Run formats and deterministic launch configurations.

const FORMATS := {
	"Standard": [19,30,"The full survival flight and Warden encounter."],
	"Quick Flight": [8,22,"Eight short waves and a less durable Warden."],
	"Endless Wake": [19,30,"Continue after the Warden and cash out when ready."],
	"Boss Circuit": [0,30,"Four encounters with one module between each fight."],
	"Daily Flight": [19,30,"Today's shared map, roster and starting conditions."],
	"Draft Flight": [19,30,"Choose from a fresh pool of hulls, builds and weapons."],
	"Route Map": [19,30,"Choose a different stage and reward at each dock."],
	"Blackout Run": [19,30,"Fly through darkness with hazard lights and audio warnings."],
	"Bounty Board": [1,38,"Attempt a short contract with a preset ship."],
	"Test Range": [0,30,"Practice with your loadout and replaceable targets."],
	"Challenge Cards": [8,22,"Fly a fixed solo route and beat its score target."],
	"Seeded Flight": [19,30,"Use a shared flight code to repeat a starting lineup."]
}
const CIRCUIT := ["lighthouse","splitter","furnace","warden"]
const CIRCUIT_NAMES := ["Classic","Breach","Crosswind"]
const CIRCUIT_ROSTERS := [CIRCUIT,["flagship","salvager","anchor","warden"],["switchback","weak_point","horizon","warden"]]
const CIRCUIT_BOSS_NAMES := {"lighthouse":"Lighthouse","splitter":"Splitter","furnace":"Furnace","warden":"Warden",
	"flagship":"Flagship","salvager":"Salvager","anchor":"Anchor Pair","switchback":"Switchback","weak_point":"Rotating Sentinel","horizon":"Horizon"}
const CIRCUIT_TELLS := {"lighthouse":"Break reflectors to open gaps in the sweep.","splitter":"The core splits in two. The last half changes attack.",
	"furnace":"Lure the armored hull over a vent to expose it.","warden":"Watch the marked charge lanes and gaps in its rings.",
	"flagship":"Clear the orbiting escorts to open a firing lane.","salvager":"Break a wreck panel to shoot through the gap.",
	"anchor":"Fly around the tether. Break either anchor to sever it.","switchback":"The warning ring marks the next turn.",
	"weak_point":"Attack from the side of the rotating lit panel.","horizon":"Move out of its broadside as it passes."}

static func circuit_lineup(index: int) -> Array:
	return CIRCUIT_ROSTERS[clampi(index,0,CIRCUIT_ROSTERS.size()-1)]

static func circuit_tell(kind: String) -> String:
	return CIRCUIT_TELLS.get(kind,"")

const BOUNTIES := [
	["Tug Guard","Moth","Skirmisher","Return Blade","Graveyard Grid","tug"],
	["Needle Trial","Needle","Railgunner","Cold Snap","Ring Station","clean"],
	["Pod Recovery","Scout","Guardian","Magnet Launcher","Solar Tide","evac"]
]

# A fork always pairs a calmer objective with a richer, busier salvage sector.
# Objectives cycle without replacement within each six-stop block. Previewing never
# advances the combat RNG; the map deck is the host's launch-time unlock snapshot.
const PATROL_WORK := ["relay","survey","tug","evac","circuit","lock"]
const SALVAGE_WORK := ["ore","jettison","antenna","chain","crystals","bounty"]
const WORK_LABEL := {"relay":"Hold the relay", "survey":"Scan three fields", "tug":"Escort the tug",
	"evac":"Recover three pods","circuit":"Fly four gates in order","lock":"Hit nodes in order",
	"ore":"Mine the ore","jettison":"Deliver the cargo","antenna":"Defend the antenna",
	"chain":"Chain five targets","crystals":"Gather crystals","bounty":"Defeat the mark"}
const TERRAIN_HINT := {"Heliopause":"Drifting cover","Ember Reach":"Erupting vents","Graveyard Grid":"Wreck corridors",
	"Ring Station":"Rotating gates","Darkside Array":"Dark sectors","Glass Reef":"Shot-splitting prisms",
	"Twin Gates":"Paired portals","Solar Tide":"Crosswinds","Broken Moon":"Shifting passages",
	"Aurora Veil":"Targeting interference","Frostline":"Ice prisms and wind","Cinder Vault":"Vents and wreck walls"}
const SALVAGE_PAYOUT := 5

static func expedition(run_seed: int, origin: String, wave: int, map_pool: Array, finale: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed=hash("Nightwake expedition/maps/%s/%s/%s"%[run_seed,origin,wave])
	var maps := map_pool.filter(func(k): return k!=origin and TERRAIN_HINT.has(k))
	if maps.size()<2: maps=TERRAIN_HINT.keys().filter(func(k): return k!=origin and k not in ["Frostline","Cinder Vault"])
	var destinations := sample(rng,maps,2)
	var cards: Array=[]
	for branch in 2:
		rng.seed=hash("Nightwake expedition/work/%s/%s/%s"%[run_seed,branch,floori(float(maxi(0,wave-2))/6.0)])
		var jobs := sample(rng,PATROL_WORK if branch==0 else SALVAGE_WORK,6)
		var kind: String="" if finale else jobs[posmod(wave-2,6)]
		var map_name: String=destinations[branch]
		cards.append({"map":map_name,"label":"Patrol" if branch==0 else "Salvage",
			"objective":"Defeat the Warden" if finale else WORK_LABEL[kind],
			"hazard":TERRAIN_HINT[map_name],"risk":"Standard traffic" if branch==0 else "Heavy traffic",
			"payout":"No contract" if finale else "1 module reroll" if branch==0 else "5 scrap each",
			"contract":kind,"reward":"" if finale else "reroll" if branch==0 else "scrap",
			"reward_scrap":SALVAGE_PAYOUT if not finale and branch==1 else 0})
	return cards

static func daily(date: String, maps: Array, hulls: Array, builds: Array, weapons: Array) -> Dictionary:
	var deterministic := RandomNumberGenerator.new()
	deterministic.seed=hash("Nightwake daily "+date)
	return {"seed":deterministic.seed,"map":maps[deterministic.randi_range(0,maps.size()-1)],
		"loadout":draft(deterministic.seed,hulls,builds,weapons),"danger":0,"remix":0}

static func draft(run_seed: int, hulls: Array, builds: Array, weapons: Array) -> Array:
	var deterministic := RandomNumberGenerator.new()
	deterministic.seed=run_seed
	return [sample(deterministic,hulls,3),sample(deterministic,builds,2),sample(deterministic,weapons,4)]

static func sample(deterministic: RandomNumberGenerator, options: Array, count: int) -> Array:
	var pool := options.duplicate()
	var chosen: Array = []
	for i in mini(options.size(),count):
		chosen.append(pool.pop_at(deterministic.randi_range(0,pool.size()-1)))
	return chosen

static func share_code(run_seed: int, map_name: String, danger: int, remix: int, loadouts: Array) -> String:
	return "NW1."+Marshalls.utf8_to_base64(JSON.stringify([str(run_seed),map_name,danger,remix,loadouts]))

static func parse_code(source: String, maps: Array, hulls: Dictionary, builds: Dictionary, weapons: Dictionary) -> Dictionary:
	var code := source.strip_edges()
	if not code.begins_with("NW1.") or code.length()>512: return {}
	var encoded := code.substr(4)
	if encoded.is_empty() or encoded.length()%4!=0: return {}
	for character in encoded:
		if character not in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=": return {}
	var document := JSON.new()
	if document.parse(Marshalls.base64_to_utf8(encoded))!=OK: return {}
	var values = document.data
	if not values is Array or values.size()!=5 or not values[0] is String or not values[0].is_valid_int(): return {}
	if values[1] not in maps or not whole_number(values[2],6) or not whole_number(values[3],2): return {}
	var loadouts = values[4]
	if not loadouts is Array or loadouts.size() not in [1,2,3,4]: return {}
	for loadout in loadouts:
		if not loadout is Array or loadout.size()!=3: return {}
		if not hulls.has(loadout[0]) or not builds.has(loadout[1]) or not weapons.has(loadout[2]): return {}
	return {"seed":int(values[0]),"map":values[1],"danger":int(values[2]),"remix":int(values[3]),"loadouts":loadouts}

static func whole_number(value, limit: int) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and value==floorf(value) and value>=0 and value<=limit
