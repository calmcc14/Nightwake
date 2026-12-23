extends RefCounted
## Unlockable gear, pets, and cosmetic ship fittings.

const STATS := ["power","rate","reach","pierce","spread","hull","pull","speed","recovery","blade","shield","income","dash_lance","crystal_burst","reprisal"]
const COLORS := [
	Color("#ff786f"),Color("#ffe487"),Color("#71dfff"),Color("#a096ff"),Color("#fd91d3"),
	Color("#aec8e2"),Color("#54efd1"),Color("#97ff77"),Color("#ffad67"),Color("#ffa1e4"),
	Color("#7ca5ff"),Color("#ffcc63"),Color("#fb855e"),Color("#be82ff"),Color("#ff697f")
]
# Pet name, category, action shown in the Collection, interval (0 = on an event).
const PETS := {
	"Emberling": ["power","Blasts a nearby target for 3 damage.",3.4],
	"Tickbird": ["rate","Briefly speeds up your rail fire.",6.5],
	"Farwatch": ["reach","Briefly extends your rail range by 55.",6.0],
	"Needlebug": ["pierce","Piercing shot hits up to three targets in a lane.",3.7],
	"Fanfin": ["spread","Fires a three-shot fan.",4.0],
	"Mender": ["hull","Repairs 1 hull when damaged.",14.0],
	"Magpie": ["pull","Pulls nearby crystals directly toward you.",4.2],
	"Comet Kit": ["speed","Briefly boosts your movement speed.",6.0],
	"Windup": ["recovery","Takes 0.75 seconds off a charging dash.",5.0],
	"Scissorling": ["blade","Sweeps through enemies close to your ship.",3.8],
	"Shellback": ["shield","Grants a brief shield.",10.0],
	"Coin Mite": ["income","Earns 1 scrap every 28 seconds in flight.",28.0],
	"Streakfox": ["dash_lance","Fires a piercing beam when you dash.",0.0],
	"Geode Pup": ["crystal_burst","Pulses after every four crystals you collect.",0.0],
	"Bristleback": ["reprisal","Fires a retaliatory burst when you take damage.",0.0]
}
# Source item, behavior, cooldown. Each installed copy gets a flying companion.
const DRONES := {
	"Patch drone": ["hull",14.0],
	"Suture bot": ["hull",17.0],
	"Worker drone": ["blade",4.6],
	"Escort drone": ["rate",6.0],
	"Guardian drone": ["shield",11.0],
	"Survey drone": ["pull",4.8],
	"Queen uplink": ["spread",5.0],
	"Relay drone": ["pierce",4.4],
	"Lens drone": ["reach",7.0],
	"Interdictor drone": ["intercept",7.5],
	"Cryo drone": ["cryo",8.0]
}
const DRONE_NOTES := {
	"Suture bot":"Deploys a repair bot (1 hull every 17s).",
	"Worker drone":"Deploys a drone that cuts nearby enemies.",
	"Escort drone":"Deploys a drone that periodically overclocks your rail.",
	"Guardian drone":"Deploys a drone that periodically shields you.",
	"Survey drone":"Deploys a drone that gathers nearby crystals.",
	"Queen uplink":"Deploys a drone that fires a spread.",
	"Relay drone":"Deploys a drone that fires a piercing shot.",
	"Interdictor drone":"Charged drone waits for live shots within 115 units of its pilot.",
	"Cryo drone":"Freezes three live unfrozen shots within 135 units of its pilot; frozen shots resume afterward."
}
const BASE_STATS := {"Ballast plate":"hull","Glass lens":"power","Slip fins":"speed","Static spool":"rate",
	"Wake battery":"recovery","Scrap prism":"income","Patch drone":"hull","Salvage tether":"pull","Lens drone":"reach","Anchor plating":"shield","Siphon coil":"income","Focusing iris":"pierce","Interdictor drone":"shield","Cryo drone":"shield"}
# Additional reward items start locked. Older gear remains available.
const GOODS := {
	"Sunspike": [14,"+1.25 rail damage",{"power":1.25},"Collection","power"],
	"Doubletap": [16,"+1 rail projectile",{"spread":1},"Collection","spread"],
	"Ghost plating": [14,"+2 hull; repair 2",{"hull":2},"Collection","hull"],
	"Harvest net": [12,"+65 pickup range",{"pull":65},"Collection","pull"],
	"Slipstream vane": [13,"Move 12% faster",{"speed":1.12},"Collection","speed"],
	"Pulse jewel": [15,"Every 4 crystals: +3 damage shockwave",{"crystal_burst":3},"Collection","crystal_burst"],
	"Relay drone": [17,"+1 rail pierce",{"pierce":1},"Collection","pierce"],
	"Ember reactor": [17,"Dash beam: +4 damage",{"dash_lance":4},"Collection","dash_lance"],
	"Jackpot spool": [15,"+50% crystal income (total cap +100%)",{"income":2},"Collection","income"],
	"Thorn engine": [16,"On taking damage: 10 shards, +3 damage each",{"reprisal":3},"Collection","reprisal"]
}
const MAPS := ["Frostline","Cinder Vault"]
const RIGS := ["Firefly","Bastion"]
# Stable key, metric, threshold, instructions, reward type, reward name.
const ACHIEVEMENTS := [
	["First sparks","kills",10,"Destroy 10 targets across flights.","pet","Emberling"],
	["Quick draw","chain",5,"Reach a 5-target chain.","pet","Tickbird"],
	["Long look","wave",3,"Complete wave 3 in a survival flight.","pet","Farwatch"],
	["Through the line","kills",60,"Destroy 60 targets across flights.","pet","Needlebug"],
	["Wide wake","chain",12,"Reach a 12-target chain.","pet","Fanfin"],
	["Scratched paint","runs",1,"Finish a flight, win or lose.","pet","Mender"],
	["Shiny things","crystals",45,"Collect 45 crystals across flights.","pet","Magpie"],
	["Breakaway","dashes",20,"Dash 20 times across flights.","pet","Comet Kit"],
	["Second wind","dashes",65,"Dash 65 times across flights.","pet","Windup"],
	["Close shave","kills",120,"Destroy 120 targets across flights.","pet","Scissorling"],
	["Safe passage","wave",6,"Complete wave 6 in a survival flight.","pet","Shellback"],
	["Paid in scrap","purchases",6,"Buy 6 shop items across flights.","pet","Coin Mite"],
	["Leave a mark","dashes",120,"Dash 120 times across flights.","pet","Streakfox"],
	["Crystal collector","crystals",220,"Collect 220 crystals across flights.","pet","Geode Pup"],
	["Not done yet","hits",14,"Take 14 hull hits across flights.","pet","Bristleback"],
	["Bright fuse","score",1250,"Score 1,250 in one flight.","hull","Firefly"],
	["Wall of steel","wins",3,"Win 3 flights.","hull","Bastion"],
	["Cold front","contracts",3,"Complete 3 contracts across flights.","map","Frostline"],
	["Into the oven","wins",1,"Win a flight.","map","Cinder Vault"],
	["Hot load","kills",250,"Destroy 250 targets across flights.","item","Sunspike"],
	["Double or nothing","chain",20,"Reach a 20-target chain.","item","Doubletap"],
	["Armored up","hits",40,"Take 40 hull hits across flights.","item","Ghost plating"],
	["Full net","crystals",450,"Collect 450 crystals across flights.","item","Harvest net"],
	["Never coast","dashes",240,"Dash 240 times across flights.","item","Slipstream vane"],
	["Crystal storm","crystals",800,"Collect 800 crystals across flights.","item","Pulse jewel"],
	["Fleet mechanic","purchases",22,"Buy 22 shop items across flights.","item","Relay drone"],
	["Last one out","wave",12,"Complete wave 12 in a survival flight.","item","Ember reactor"],
	["Shop regular","purchases",48,"Buy 48 shop items across flights.","item","Jackpot spool"],
	["Back in the saddle","revives",2,"Revive a wingmate twice across flights.","item","Thorn engine"],
	["Long haul","wave",19,"Complete wave 19 in a survival flight.","paint","Deep Space"],
	["Icebreaker","wins_Frostline",1,"Win a flight in Frostline.","paint","Frostfire"],
	["Still standing","wins_Cinder Vault",1,"Win a flight in Cinder Vault.","paint","Molten Copper"],
	["Power in numbers","coop_wins",1,"Win a co-op flight.","trail","Winglight"],
	["Clean sheet","clean",8,"Complete 8 clean contracts across flights.","trail","Prism Wake"],
	["Warden hunter","wins",8,"Win 8 flights.","trail","Sunflare"],
	["Beyond the veil","nightmare",1,"Win a Nightmare flight after its boss arrives.","paint","Event Horizon"]
]

static func category(key: String, goods: Dictionary) -> String:
	var entry: Array = goods.get(key,[])
	return entry[4] if entry.size()>4 else BASE_STATS.get(key,"")

# Two different owned parts of the equipped pet's category activate its Wing Link.
# Derived entirely from real cargo. Multiple copies, ordinary stat bonuses, and drones'
# own actions do not stack or grant a second pet.
const WING_ABILITIES := {
	"power":"Also fires a 1.5-damage ember at a second target.",
	"rate":"Each overclock advances the next rail shot by 0.25s.",
	"reach":"Long-range rail windows last 3.4s instead of 2.2s.",
	"pierce":"The needle can pierce one additional target.",
	"spread":"The fan gains two wider flank shots.",
	"hull":"Repair the most wounded nearby pilot; self-repairs gain 0.5 hull.",
	"pull":"Gather crystals from 285 units instead of 205.",
	"speed":"Each sprint gives 0.35s of shield.",
	"recovery":"Each recharge removes 1.25s instead of 0.75s.",
	"blade":"The sweep reaches 112 units instead of 82.",
	"shield":"Each shield also clears one nearby incoming shot.",
	"income":"When carrying under 8 scrap, earn 2 instead of 1.",
	"dash_lance":"Each dash also fires a short rear-facing beam.",
	"crystal_burst":"Crystal pulses also pull nearby loose crystals.",
	"reprisal":"After a surviving hit, clear up to two nearby incoming shots."
}

static func wing_link_progress(q: Dictionary, goods: Dictionary, candidate := "") -> Dictionary:
	var pet: String=q.get("pet","")
	if PETS.has(candidate): pet=candidate
	var stat: String=PETS[pet][0] if PETS.has(pet) else ""
	var items: Array[String]=[]
	var cargo: Dictionary=q.get("cargo",{})
	if not stat.is_empty():
		for key in cargo:
			if int(cargo[key])>0 and category(key,goods)==stat: items.append(key)
	items.sort()
	var preview:=items.duplicate()
	if not stat.is_empty() and goods.has(candidate) and candidate not in items and category(candidate,goods)==stat:
		preview.append(candidate)
		preview.sort()
	return {"pet":pet,"category":stat,"items":items,"count":items.size(),"active":items.size()>=2,
		"preview_items":preview,"preview_count":preview.size(),"will_activate":preview.size()>=2 and (items.size()<2 or (PETS.has(candidate) and pet!=q.get("pet",""))),
		"ability":WING_ABILITIES.get(stat,"")}

static func loose_crystal(pickup: Dictionary) -> bool:
	return not pickup.get("used",false) and not pickup.get("key",false) and not pickup.get("repair",false) and not pickup.get("scrap",false) and not pickup.has("transmission")

static func tint(stat: String) -> Color:
	if stat=="intercept": return Color("#71ffd5")
	if stat=="cryo": return Color("#a7efff")
	var index := STATS.find(stat)
	return COLORS[index] if index>=0 else Color.WHITE

static func fittings(cargo: Dictionary, goods: Dictionary, mounts: Dictionary = {}) -> Array:
	var result: Array = []
	var names := cargo.keys()
	names.sort()
	for key in names:
		var stat := category(key,goods)
		if stat.is_empty(): continue
		var entry := [STATS.find(stat),int(hash(key)%997),int(clampi(cargo[key],1,2))]
		if mounts.has(key): entry.append(mounts[key])
		result.append(entry)
	return result

static func companion_slots(cargo: Dictionary, pet: String) -> Array:
	var result: Array = []
	if PETS.has(pet): result.append([pet,PETS[pet][0],true,0])
	for key in DRONES:
		for copy in clampi(cargo.get(key,0),0,2):
			result.append([key,DRONES[key][0],false,copy])
	return result

static func orbit_position(pilot: Dictionary, index: int, at: float) -> Vector2:
	var ring_index := index/4
	var angle := (index%4)*TAU/4.0+ring_index*.78+at*(.9 if ring_index%2==0 else -.7)
	return Vector2(pilot.p)+Vector2.from_angle(angle)*(37.0+ring_index*14.0)

static func pet_price(pet: String) -> int:
	if not PETS.has(pet): return 0
	var category: String = PETS[pet][0]
	if category in ["pierce","spread","hull","shield","income","dash_lance","crystal_burst","reprisal"]: return 12
	return 8

static func reward_key(kind: String, name_key: String) -> String:
	return kind+"/"+name_key
