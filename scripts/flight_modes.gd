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
	"Seeded Flight": [19,30,"Use a shared flight code to repeat a starting lineup."]
}
const CIRCUIT := ["lighthouse","splitter","furnace","warden"]
const BOUNTIES := [
	["Tug Guard","Moth","Skirmisher","Return Blade","Graveyard Grid","tug"],
	["Needle Trial","Needle","Railgunner","Cold Snap","Ring Station","clean"],
	["Pod Recovery","Scout","Guardian","Magnet Launcher","Solar Tide","evac"]
]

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
