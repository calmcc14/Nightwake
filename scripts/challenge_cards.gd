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
		"loadout":["Needle","Railgunner","Cold Snap"],"score":4000,"clear":true}
}

static func config(key: String) -> Dictionary:
	if not CARDS.has(key): return {}
	var card: Dictionary=CARDS[key]
	return {"seed":card.seed,"map":card.map,"danger":0,"remix":card.remix,"loadouts":[card.loadout.duplicate()]}

static func complete(key: String, score: int, won: bool) -> bool:
	if not CARDS.has(key): return false
	var card: Dictionary=CARDS[key]
	return score>=card.score and (won or not card.clear)

static func valid_checkpoint(data: Dictionary, online: bool) -> bool:
	var key = data.get("run_challenge","")
	if not key is String: return false
	if data.get("run_mode")!=MODE: return key.is_empty()
	var start := config(key)
	return not online and not start.is_empty() and data.squad==1 and data.run_danger==start.danger \
		and data.get("run_map")==start.map and data.get("run_seed")==start.seed \
		and data.get("run_remix")==start.remix and data.get("launch_loadouts")==start.loadouts
