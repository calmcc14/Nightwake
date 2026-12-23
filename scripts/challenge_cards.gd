extends RefCounted
## Curated score contracts. NW1 codes still describe only a starting lineup,
## not a score objective or proof that somebody completed one.

const MODE := "Challenge Cards"
const CARDS := {
	"slipstream": {"title":"Slipstream Sprint","seed":710301,"map":"Heliopause","remix":0,
		"loadout":["Scout","Railgunner","Magnet Launcher"],"score":450,"clear":false},
	"graveyard": {"title":"Graveyard Haul","seed":710302,"map":"Graveyard Grid","remix":1,
		"loadout":["Moth","Skirmisher","Return Blade"],"score":900,"clear":false},
	"ring": {"title":"Ringbreaker","seed":710303,"map":"Ring Station","remix":2,
		"loadout":["Needle","Railgunner","Cold Snap"],"score":4000,"clear":true},
	"furnace": {"title":"Furnace Stand","seed":710304,"map":"Ember Reach","remix":1,
		"loadout":["Anvil","Guardian","Rift mine"],"score":2600,"clear":true},
	"relay": {"title":"Relay Rush","seed":710305,"map":"Darkside Array","remix":0,
		"loadout":["Scout","Skirmisher","Magnet Launcher"],"score":600,"clear":false,"chain":5},
	"reef": {"title":"Reef Harvest","seed":710306,"map":"Glass Reef","remix":0,
		"loadout":["Moth","Skirmisher","Magnet Launcher"],"score":550,"clear":false,"crystals":40},
	"precision": {"title":"Precision Patrol","seed":710307,"map":"Heliopause","remix":0,
		"loadout":["Anvil","Guardian","Cold Snap"],"score":1800,"clear":true,"max_hits":2}
}

static func config(key: String) -> Dictionary:
	if not CARDS.has(key): return {}
	var card: Dictionary=CARDS[key]
	return {"seed":card.seed,"map":card.map,"danger":0,"remix":card.remix,"loadouts":[card.loadout.duplicate()]}

static func complete(key: String, score: int, won: bool, best_chain: int = 0, crystals: int = 0, hits: int = 0) -> bool:
	if not CARDS.has(key): return false
	var card: Dictionary=CARDS[key]
	return score>=card.score and (won or not card.clear) and best_chain>=int(card.get("chain",0)) and crystals>=int(card.get("crystals",0)) and hits>=0 and hits<=int(card.get("max_hits",2147483647))

static func valid_checkpoint(data: Dictionary, online: bool) -> bool:
	var key = data.get("run_challenge","")
	if not key is String: return false
	if data.get("run_mode")!=MODE: return key.is_empty()
	var start := config(key)
	return not online and not start.is_empty() and data.squad==1 and data.run_danger==start.danger \
		and data.get("run_map")==start.map and data.get("run_seed")==start.seed \
		and data.get("run_remix")==start.remix and data.get("launch_loadouts")==start.loadouts

# Increment when fixed rules or loadouts change so unlike runs are not compared.
const RECORD_VERSION := 1
const MAX_RECORD := 2147483647

static func record_path(profile: String, key: String) -> String:
	return "%s.card-v%d-%s.cfg"%[profile,RECORD_VERSION,key]

static func best_score(profile: String, key: String) -> int:
	if not CARDS.has(key): return -1
	var f := ConfigFile.new()
	if f.load(record_path(profile,key))!=OK: return -1
	var version = f.get_value("record","version",null)
	var points = f.get_value("record","score",null)
	if not version is int or version!=RECORD_VERSION or not points is int: return -1
	return points if points>=0 and points<=MAX_RECORD else -1

static func try_record(profile: String, key: String, points: int) -> bool:
	if not CARDS.has(key) or points<0 or points>MAX_RECORD or points<=best_score(profile,key): return false
	var path := record_path(profile,key)
	var temp := path+".tmp"
	var f := ConfigFile.new()
	f.set_value("record","version",RECORD_VERSION)
	f.set_value("record","score",points)
	if f.save(temp)!=OK: return false
	var moved := DirAccess.rename_absolute(temp,path)
	if moved!=OK: DirAccess.remove_absolute(temp)
	return moved==OK
