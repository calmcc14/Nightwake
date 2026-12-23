extends RefCounted
## Local-only earned cards. No payment, marketplace, or network authority lives here.
## Each complete transaction writes one verified replacement of the profile sidecar.
const FOUNDER_KEYS := ["Scout","Anvil","Needle","Moth"]
const VETERAN_KEYS := ["Interceptor","Firefly","Bastion"]
const KEYS := ["Scout","Anvil","Needle","Moth","Interceptor","Firefly","Bastion"]
const CATALOG := {
	"Scout":{"description":"+20 rail reach","stat":"reach","amount":20},
	"Anvil":{"description":"+1 hull","stat":"hull","amount":1},
	"Needle":{"description":"+10 movement speed","stat":"speed","amount":10},
	"Moth":{"description":"+20 crystal pickup range","stat":"pull","amount":20},
	"Interceptor":{"description":"-8% rail firing interval","stat":"rate","amount":0.92},
	"Firefly":{"description":"-0.20s dash cooldown","stat":"dash_cooldown","amount":-0.20},
	"Bastion":{"description":"+0.20s dash shield","stat":"shield","amount":0.20}
}
const BADGE := {"name":"Founder's Badge","description":"+10 crystal pickup range","stat":"pull","amount":10}
const VETERAN_BADGE := {"name":"Veteran's Badge","description":"+0.5 rail damage","stat":"power","amount":0.5}
const CARD_PRICE := 3
const MISSION_STAMP := "Aurora Crest"
const MISSION_STAMP_PRICE := 3
const MISSION_STAMP_PRICES := {"Aurora Crest":3,"Constellation":3}
const MISSION_REWARD := 3
const MILESTONE_REWARDS := {3:3,7:6,15:9,30:12}
const MAX_CREDITS := 999999
const MAX_COUNT := 9999
const MAX_RECORDS := 50000
const MAX_FILE_BYTES := 32*1024*1024
const VERSION := 2
var path: String
var read_only := false
var _data: Dictionary

func _init(settings_path: String):
	path=settings_path+".shipcards"
	_data=_empty()
	if FileAccess.file_exists(path):
		var saved=_read_one(path)
		if saved==null:
			read_only=true
		else:
			_data=saved

static func _new_seat() -> Dictionary:
	return {"counts":{"Scout":0,"Anvil":0,"Needle":0,"Moth":0,"Interceptor":0,"Firefly":0,"Bastion":0},"equipped":[],"badge":false,"veteran_badge":false,"awards":{},"credits":0,"missions":{},"mission_stamp":false,"mission_stamps":{},"mission_milestones":{}}

static func _empty() -> Dictionary:
	return {"version":VERSION,"seats":[_new_seat(),_new_seat(),_new_seat(),_new_seat()],"trades":{}}

static func _seat_ok(seat: int) -> bool:
	return seat>=0 and seat<4

static func _token_ok(token) -> bool:
	if not token is String or token.is_empty() or token.length()>128 or token.strip_edges()!=token:return false
	for i in token.length():
		if token.unicode_at(i)<32:return false
	return true

static func _valid(value, version: int=VERSION) -> bool:
	if version not in [1,VERSION] or not value is Dictionary or value.get("version",-1)!=version: return false
	var valid_keys: Array=FOUNDER_KEYS if version==1 else KEYS
	if not value.get("seats") is Array or value.seats.size()!=4 or not value.get("trades") is Dictionary or value.trades.size()>MAX_RECORDS: return false
	for seat in value.seats:
		if not seat is Dictionary or not seat.get("credits") is int or seat.credits<0 or seat.credits>MAX_CREDITS or not seat.get("missions") is Dictionary or seat.missions.size()>MAX_RECORDS or not seat.get("counts") is Dictionary or seat.counts.size()!=valid_keys.size() or not seat.get("equipped") is Array or seat.equipped.size()>3 or not seat.get("badge") is bool or not seat.get("awards") is Dictionary or seat.awards.size()>MAX_RECORDS: return false
		if version==VERSION and not seat.get("veteran_badge") is bool:return false
		if version==1 and (seat.has("veteran_badge") or seat.has("mission_stamp") or seat.has("mission_stamps")):return false
		if seat.has("mission_stamp") and not seat.mission_stamp is bool:return false
		if seat.has("mission_milestones"):
			if version==1 or not seat.mission_milestones is Dictionary or seat.mission_milestones.size()>MILESTONE_REWARDS.size():return false
			for goal in seat.mission_milestones:
				if not goal is int or goal not in MILESTONE_REWARDS or goal>seat.missions.size() or seat.mission_milestones[goal]!=true or not seat.mission_milestones[goal] is bool:return false
		if seat.has("mission_stamps"):
			if not seat.mission_stamps is Dictionary or seat.mission_stamps.size()>MISSION_STAMP_PRICES.size():return false
			for stamp in seat.mission_stamps:
				if stamp not in MISSION_STAMP_PRICES or not seat.mission_stamps[stamp] is bool or not seat.mission_stamps[stamp]:return false
			if seat.mission_stamps.has(MISSION_STAMP)!=seat.get("mission_stamp",false):return false
		for key in valid_keys:
			var count=seat.counts.get(key)
			if not count is int or count<0 or count>MAX_COUNT: return false
		var seen: Array=[]
		for key in seat.equipped:
			if not key is String or key not in valid_keys or key in seen or seat.counts[key]<=0:return false
			seen.append(key)
		var mission_runs: Dictionary={}
		for day in seat.missions:
			if not _day_ok(day) or not _token_ok(seat.missions[day]) or seat.missions[day] in mission_runs:return false
			mission_runs[seat.missions[day]]=true
		for token in seat.awards:
			if not _token_ok(token) or seat.awards[token] not in valid_keys:return false
	for token in value.trades:
		var t=value.trades[token]
		if not _token_ok(token) or not t is Dictionary or t.get("token")!=token or not t.get("seat") is int or not _seat_ok(t.seat):return false
		if t.get("give") not in valid_keys or t.get("receive") not in valid_keys or t.give==t.receive or t.get("state") not in ["prepared","committed","aborted"]: return false
		if not t.get("peer_profile") is String or (not t.peer_profile.is_empty() and not _token_ok(t.peer_profile)) or not t.get("proposer") is bool:return false
	# Reserve capacity on both possible exits from a prepared exchange.
	var reserved: Array=[{}, {}, {}, {}]
	for t in value.trades.values():
		if t.state!="prepared":continue
		for key in [t.give,t.receive]:
			reserved[t.seat][key]=int(reserved[t.seat].get(key,0))+1
	for seat in 4:
		for key in valid_keys:
			if value.seats[seat].counts[key]+int(reserved[seat].get(key,0))>MAX_COUNT:return false
	return true

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish()

static func _read_one(file_path: String):
	var f:=FileAccess.open(file_path,FileAccess.READ)
	if f==null:return null
	var n:=f.get_length()
	if n<=32 or n>MAX_FILE_BYTES:return null
	var payload:=f.get_buffer(n-32)
	var digest:=f.get_buffer(32)
	if payload.size()!=n-32 or digest.size()!=32 or digest!=_digest(payload):return null
	# No object decoding from untrusted disk. Reject the entire invalid ledger.
	var value=bytes_to_var(payload)
	if _valid(value):
		# Previous v2 profiles lack this optional cosmetic field; preserve all
		# existing ownership and normalize only in memory until a real commit.
		for seat in value.seats:
			if not seat.has("mission_stamp"):seat.mission_stamp=false
			if not seat.has("mission_stamps"):seat.mission_stamps={MISSION_STAMP:true} if seat.mission_stamp else {}
			if not seat.has("mission_milestones"):seat.mission_milestones={}
		return value
	if not _valid(value,1):return null
	# Validate the exact legacy ownership/journals before migrating. Normalizing
	# on read also permits stale-writer comparisons against v1 disk bytes.
	var migrated: Dictionary=value.duplicate(true)
	migrated.version=VERSION
	for seat in migrated.seats:
		for key in VETERAN_KEYS:seat.counts[key]=0
		seat.veteran_badge=false
		seat.mission_stamp=false
		seat.mission_stamps={}
		seat.mission_milestones={}
	return migrated if _valid(migrated) else null

func _commit(next: Dictionary) -> bool:
	if read_only or not _valid(next):return false
	# Refuse stale independent in-memory instances rather than overwrite changes.
	if FileAccess.file_exists(path):
		var disk=_read_one(path)
		if disk==null:
			read_only=true
			return false
		if disk!=_data:return false
	elif _data!=_empty():
		read_only=true
		return false
	if next==_data:return true
	var pending:=path+".pending"
	# An incomplete pending replacement is never interpreted as a commit.
	var payload:=var_to_bytes(next)
	if payload.size()+32>MAX_FILE_BYTES:return false
	var file:=FileAccess.open(pending,FileAccess.WRITE)
	if file==null:return false
	file.store_buffer(payload)
	file.store_buffer(_digest(payload))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok or _read_one(pending)!=next:return false
	# Same-directory rename is the commit point. No stale backup recovery that
	# could roll back a committed exchange and duplicate cards after a crash.
	if DirAccess.rename_absolute(pending,path)!=OK:return false
	_data=next
	return true

func snapshot(seat: int) -> Dictionary:
	if not _seat_ok(seat):return {"counts":_new_seat().counts,"equipped":[],"badge":false,"veteran_badge":false,"credits":0,"mission_stamp":false,"mission_stamps":{}}
	var record: Dictionary=_data.seats[seat]
	return {"counts":record.counts.duplicate(true),"equipped":record.equipped.duplicate(true),"badge":record.badge,"veteran_badge":record.veteran_badge,"credits":record.credits,"mission_stamp":record.mission_stamp,"mission_stamps":record.mission_stamps.duplicate(true)}

func award(seat: int, run_id: String, key: String) -> bool:
	if read_only or not _seat_ok(seat) or not _token_ok(run_id) or key not in KEYS:return false
	var current: Dictionary=_data.seats[seat]
	if current.awards.has(run_id) or current.awards.size()>=MAX_RECORDS or current.counts[key]>=MAX_COUNT:return false
	var next:=_data.duplicate(true)
	next.seats[seat].counts[key]+=1
	next.seats[seat].awards[run_id]=key
	return _commit(next)

func equip(seat: int, keys: Array) -> bool:
	if read_only or not _seat_ok(seat) or keys.size()>3:return false
	var current: Dictionary=_data.seats[seat]
	var seen: Array=[]
	for key in keys:
		if not key is String or key not in KEYS or key in seen or current.counts[key]<=0:return false
		seen.append(key)
	var next:=_data.duplicate(true)
	next.seats[seat].equipped=seen
	return _commit(next)

func redeem(seat: int, set_name: String="founder") -> bool:
	if read_only or not _seat_ok(seat) or set_name not in ["founder","veteran"]:return false
	var current: Dictionary=_data.seats[seat]
	var badge_key: String="badge" if set_name=="founder" else "veteran_badge"
	var set_keys: Array=FOUNDER_KEYS if set_name=="founder" else VETERAN_KEYS
	if current[badge_key]:return false
	for key in set_keys:
		if current.counts[key]<=0:return false
	var next:=_data.duplicate(true)
	var record: Dictionary=next.seats[seat]
	for key in set_keys:
		record.counts[key]-=1
		if record.counts[key]==0:record.equipped.erase(key)
	record[badge_key]=true
	return _commit(next)

static func _day_ok(value) -> bool:
	if not value is String or value.length()!=10:return false
	var parts: PackedStringArray=value.split("-")
	if parts.size()!=3 or parts[0].length()!=4 or parts[1].length()!=2 or parts[2].length()!=2:return false
	for part in parts:
		for i in part.length():
			if part.unicode_at(i)<48 or part.unicode_at(i)>57:return false
	var year:=int(parts[0])
	var month:=int(parts[1])
	var day:=int(parts[2])
	if year<1970 or year>9999 or month<1 or month>12 or day<1:return false
	var days: Array=[31,28,31,30,31,30,31,31,30,31,30,31]
	if year%4==0 and (year%100!=0 or year%400==0):days[1]=29
	return day<=days[month-1]

static func mission(day: String="") -> Dictionary:
	if day.is_empty():day=Time.get_date_string_from_system(true)
	if not _day_ok(day):return {}
	var utc_day:=int(Time.get_unix_time_from_datetime_string(day+"T00:00:00")/86400.0)
	var templates: Array=[
		{"description":"Flight Score: finish with 600 points","score_goal":600,"crystals_goal":0,"require_win":false},
		{"description":"Crystal Sweep: collect 20 crystals in a flight","score_goal":0,"crystals_goal":20,"require_win":false},
		{"description":"Victory Run: win with 500 points","score_goal":500,"crystals_goal":0,"require_win":true}
	]
	var rotation:=posmod(utc_day,templates.size())
	# Select the expanded schedule by the UTC date itself, never the build or
	# save's version. Historical receipts and ongoing flights retain exactly
	# the objective they launched with; host/guest resolve the same day.
	var expansion_day:=int(Time.get_unix_time_from_datetime_string("2026-12-24T00:00:00")/86400.0)
	if utc_day>=expansion_day:
		templates=[
			{"description":"Salvage Run: finish with 300 points and 10 crystals","score_goal":300,"crystals_goal":10,"require_win":false},
			templates[0],
			{"description":"Victory Harvest: win after collecting 12 crystals","score_goal":0,"crystals_goal":12,"require_win":true},
			templates[1],
			{"description":"Crystal Runner: finish with 450 points and 15 crystals","score_goal":450,"crystals_goal":15,"require_win":false},
			templates[2],
			{"description":"All-Round Ace: win with 600 points and 20 crystals","score_goal":600,"crystals_goal":20,"require_win":true}
		]
		rotation=posmod(utc_day-expansion_day,templates.size())
	var out: Dictionary=templates[rotation].duplicate(true)
	out.day=day
	out.reward=MISSION_REWARD
	return out

static func _mission_met(objective: Dictionary, score: int, crystals: int, won: bool) -> bool:
	return not objective.is_empty() and score>=objective.score_goal and crystals>=objective.crystals_goal and (not objective.require_win or won)

func mission_claimed(seat: int, day: String="") -> bool:
	if not _seat_ok(seat):return false
	if day.is_empty():day=Time.get_date_string_from_system(true)
	return _data.seats[seat].missions.has(day)

func complete_mission(seat: int, run_id: String, day: String, score: int, crystals: int, won: bool) -> bool:
	if read_only or not _seat_ok(seat) or not _token_ok(run_id) or day!=Time.get_date_string_from_system(true) or score<0 or crystals<0:return false
	var objective:=mission(day)
	var record: Dictionary=_data.seats[seat]
	if not _mission_met(objective,score,crystals,won):return false
	if record.missions.has(day) or run_id in record.missions.values() or record.missions.size()>=MAX_RECORDS or record.credits+MISSION_REWARD>MAX_CREDITS:return false
	var next:=_data.duplicate(true)
	next.seats[seat].credits+=MISSION_REWARD
	next.seats[seat].missions[day]=run_id
	return _commit(next)

# Lifetime goals derive solely from the durable, already validated daily ledger.
# No consecutive-day requirement or expiring claim window.
func mission_milestones(seat: int) -> Dictionary:
	if not _seat_ok(seat):return {"completed":0,"claimed":{}}
	var record:Dictionary=_data.seats[seat]
	return {"completed":record.missions.size(),"claimed":record.mission_milestones.duplicate(true)}

func claim_mission_milestone(seat:int, goal:int) -> bool:
	if read_only or not _seat_ok(seat) or goal not in MILESTONE_REWARDS:return false
	var record:Dictionary=_data.seats[seat]
	var reward:int=MILESTONE_REWARDS[goal]
	if record.missions.size()<goal or record.mission_milestones.has(goal) or record.credits+reward>MAX_CREDITS:return false
	var next:=_data.duplicate(true)
	next.seats[seat].credits+=reward
	next.seats[seat].mission_milestones[goal]=true
	return _commit(next)

func buy(seat: int, key: String) -> bool:
	if read_only or not _seat_ok(seat) or key not in KEYS:return false
	var record: Dictionary=_data.seats[seat]
	if record.credits<CARD_PRICE or record.counts[key]>=MAX_COUNT:return false
	var next:=_data.duplicate(true)
	next.seats[seat].credits-=CARD_PRICE
	next.seats[seat].counts[key]+=1
	return _commit(next)

func buy_mission_stamp(seat: int, stamp: String=MISSION_STAMP) -> bool:
	if read_only or not _seat_ok(seat) or not MISSION_STAMP_PRICES.has(stamp):return false
	var record: Dictionary=_data.seats[seat]
	var price: int=MISSION_STAMP_PRICES[stamp]
	if record.mission_stamps.has(stamp) or record.credits<price:return false
	var next:=_data.duplicate(true)
	next.seats[seat].credits-=price
	next.seats[seat].mission_stamps[stamp]=true
	if stamp==MISSION_STAMP:next.seats[seat].mission_stamp=true
	return _commit(next)

func trade_state(token: String) -> String:
	return _data.trades.get(token,{}).get("state","")

func trade_record(token: String) -> Dictionary:
	return _data.trades.get(token,{}).duplicate(true)

func pending_trades(seat: int=0) -> Array:
	var out: Array=[]
	for t in _data.trades.values():
		if t.seat==seat and t.state=="prepared":out.append(t.duplicate(true))
	return out

func records_for_peer(seat: int, peer_profile: String) -> Array:
	var out: Array=[]
	for t in _data.trades.values():
		if t.seat==seat and t.peer_profile==peer_profile:out.append(t.duplicate(true))
	return out

func prepare_trade(seat: int, token: String, give: String, receive: String, peer_profile: String="", proposer: bool=false) -> bool:
	if read_only or not _seat_ok(seat) or not _token_ok(token) or give not in KEYS or receive not in KEYS or give==receive or (not peer_profile.is_empty() and not _token_ok(peer_profile)):return false
	var old:=trade_record(token)
	if not old.is_empty():
		return old.seat==seat and old.give==give and old.receive==receive and old.peer_profile==peer_profile and old.proposer==proposer and old.state in ["prepared","committed"]
	if _data.trades.size()>=MAX_RECORDS or _data.seats[seat].counts[give]<=0:return false
	var next:=_data.duplicate(true)
	var record: Dictionary=next.seats[seat]
	record.counts[give]-=1
	if record.counts[give]==0:record.equipped.erase(give)
	next.trades[token]={"token":token,"seat":seat,"give":give,"receive":receive,"peer_profile":peer_profile,"proposer":proposer,"state":"prepared"}
	return _commit(next)

func commit_trade(token: String) -> bool:
	if read_only:return false
	var t:=trade_record(token)
	if t.is_empty():return false
	if t.state=="committed":return true
	if t.state!="prepared":return false
	var next:=_data.duplicate(true)
	next.seats[t.seat].counts[t.receive]+=1
	next.trades[token].state="committed"
	return _commit(next)

func abort_trade(token: String) -> bool:
	if read_only:return false
	var t:=trade_record(token)
	if t.is_empty():return false
	if t.state=="aborted":return true
	if t.state!="prepared":return false
	var next:=_data.duplicate(true)
	next.seats[t.seat].counts[t.give]+=1
	next.trades[token].state="aborted"
	return _commit(next)
