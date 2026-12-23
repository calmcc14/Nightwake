extends RefCounted
## Connects the existing combat, dock, and results screens to the lobby.

const FRAME_INTERVAL = 1.0 / 30.0
const HUD_FIELDS = ["age", "score", "kills", "best_chain", "xp", "level", "chain", "chain_left", "boss_arrived",
	"shake", "announcement", "announcement_left", "contract", "contracts_cleared",
	"active_round", "active_lamps", "wave_delay", "contract_pick", "last_call", "crew_stash",
	"run_map", "run_mode", "endless_started", "circuit_step", "run_bounty", "queued_route",
	"run_transmissions", "couriers_caught", "clean_contracts", "radio_line", "radio_left"]
const StageLayout = preload("res://scripts/stage_layout.gd")
const DRAW_FIELDS = {
	"pilots": ["p", "a", "hp", "maxhp", "wallet", "cool", "boost", "shield", "revive", "reach", "blade", "rig", "color",
		"impact_flash", "crystal_burst", "crystal_charge", "beacon", "beacon_left", "decoy", "towing", "tow_target", "paint", "trail", "fog_left", "fittings", "companions", "wing_link", "pet_reach_until"],
	"swarm": ["p", "face", "kind", "r", "flash", "warn", "phase", "pattern", "aim", "hp", "maxhp", "shift", "charge_to", "bounty",
		"remix", "birth", "encounter", "jumps", "open_after", "sweep", "sweep_angle", "sweep_active", "vents", "hot", "turn_soon", "ping",
		"clock", "phase_left", "hazards", "accepted", "phase_name"],
	"rounds": ["p", "v", "color"],
	"threats": ["p", "v", "gold", "ice"],
	"salvage": ["p", "scrap", "repair", "key", "transmission"],
	"dust": ["p", "v", "life", "maxlife", "color"],
	"missiles": ["p", "dir", "color"],
	"rift_mines": ["p", "arm"],
	"return_blades": ["p", "color"],
	"pilot_pings": ["p", "color", "life", "label", "pilot"],
	"weapon_traces": ["p", "path", "life", "radius", "color", "width", "fog_blast"],
	"environment_warnings": ["x", "y", "end"],
	"ore_deposits": ["p", "hp", "maxhp", "flash"]
}

var game
var session
var revision = 0
var _last_phase = []
var _frame_clock = 0.0
var _counts_clock := 0.0
var _sent_counts: Dictionary = {}
var _sounds = []
var _dash_pending = false
var _dock_pending = false
var _guest_dock_revision = 0
var _last_guest_dock = {}
var _dock_revisions = {}
var _won = false
var _guest_card_run:Dictionary={}

func _init(flight, online):
	game = flight
	session = online
	session.phase_received.connect(_receive_phase)
	session.frame_received.connect(_receive_frame)
	session.seat_counts_received.connect(_receive_seat_counts)
	session.pause_requested.connect(_remote_pause)
	session.dock_requested.connect(_remote_dock)
	session.dock_received.connect(_dock_receipt)

func start(crew: Array):
	session.start_flight(crew)
	reset()

func reset():
	_last_phase.clear()
	_frame_clock = 0
	_counts_clock=0
	_sent_counts.clear()
	_sounds.clear()
	_dash_pending = false
	_dock_pending = false
	_guest_dock_revision = 0
	_last_guest_dock.clear()
	_dock_revisions.clear()
	_won = false
	_guest_card_run.clear()
	session.reset_controls()

func to_lobby():
	session.end_flight()
	reset()
	game.online_pilot = -1
	if session.mode == session.HOST:
		revision += 1
		session.send_phase(revision, {"state": "online_lobby"})
		session.refresh_roster()
	game.online_menu.show()
	if session.mode == session.GUEST:
		game.online_refresh_loadout(false)

func record_cue(key: String, volume: float, pitch: float):
	if session.mode == session.HOST and session.running and _sounds.size() < 48:
		_sounds.append([key, volume, pitch])

func queue_dash():
	_dash_pending = true

func send_flight_action(action_name: String):
	session.send_flight_action(revision,action_name)

func tick(dt: float):
	if not session.running:
		return
	if session.mode == session.HOST:
		sync_phase()
		if game.state=="flight":
			_counts_clock-=dt
			if _counts_clock<=0.0:
				_counts_clock=.25
				_sync_seat_counts()
	_frame_clock += dt
	if _frame_clock < FRAME_INTERVAL or game.state != "flight":
		return
	_frame_clock = fmod(_frame_clock, FRAME_INTERVAL)
	if session.mode == session.GUEST:
		var focused = DisplayServer.window_is_focused() or DisplayServer.get_name() == "headless"
		var movement = game.local_direction(0) if focused else Vector2.ZERO
		var aim = game.local_aim(0) if focused else Vector2.ZERO
		session.send_input(revision, movement, aim, game.auto_aim and focused, _dash_pending and focused)
		_dash_pending = false
	else:
		session.send_frame(revision, _capture_frame())
		_sounds.clear()

# A device computes its pinned goal from its own bank, plus these five actions
# from its host-simulated ship. Do not send achievement names or saved totals.
func _sync_seat_counts():
	for peer in session.guests:
		var slot:int=session.pilot_slot(peer)
		if slot<1 or slot>=game.pilots.size():continue
		var stats:Dictionary=game.pilots[slot].get("collection_stats",{})
		var row:=PackedInt32Array()
		for key in session.ACTION_COUNTS: row.append(maxi(0,int(stats.get(key,0))))
		if _sent_counts.get(peer)!=row:
			_sent_counts[peer]=row
			session.send_seat_counts(peer,revision,row)

func _receive_seat_counts(at_revision:int,row:PackedInt32Array):
	var slot:int=game.online_pilot
	if at_revision!=revision or game.state!="flight" or slot<1 or slot>=game.pilots.size(): return
	var stats:Dictionary=game.pilots[slot].get("collection_stats",{})
	for i in row.size(): stats[session.ACTION_COUNTS[i]]=row[i]
	game.pilots[slot].collection_stats=stats

func remote_input_fresh(pilot := 1) -> bool:
	return session.has_fresh_controls(pilot)

func capture_result(won: bool):
	_won = won

func sync_phase():
	if session.mode != session.HOST or not session.running:
		return
	var phase = "pause" if game.state in ["pause", "pause_help", "manifest"] else str(game.state)
	if game.result_recorded and phase in ["damage_report","replay","reward_receipt"]: phase="results"
	var signature = [phase]
	var dock_pilots = []
	if phase=="flight":
		var warned_wardens: Array = []
		for enemy in game.swarm:
			if enemy.kind=="warden":
				warned_wardens.append([enemy.phase,enemy.get("shift",0.0)>0,enemy.warn>0,enemy.has("charge_to"),enemy.pattern])
		# Deliver the displayed countdown and its outcome even when combat frames drop.
		var fog_countdowns: Array = game.pilots.map(func(pilot): return ceili(pilot.get("fog_left",0.0)))
		signature.append_array([game.run_map,game.run_mode,game.active_round,warned_wardens,fog_countdowns])
		if game.run_mode=="Boss Circuit":
			signature.append_array([game.run_circuit, game.circuit_step, game.circuit_fight_start, game.circuit_splits.duplicate()])
	if phase in ["shop", "upgrade"]:
		dock_pilots = game.pilots.map(func(pilot): return [pilot.wallet, pilot.hp, pilot.get("locked_items", []).duplicate()])
		signature.append_array([game.level, game.next_dock, game.dock.duplicate(true), dock_pilots, game.contract_pick, game.last_call, game.queued_route])
	if signature == _last_phase:
		return
	_last_phase = signature
	revision += 1
	if phase in ["shop", "upgrade"]:
		for peer in session.guests:
			var slot: int = session.pilot_slot(peer)
			var guest_dock = [phase, game.level, game.next_dock, game.dock[slot].duplicate(true), dock_pilots[slot]]
			if guest_dock != _last_guest_dock.get(peer, []):
				_last_guest_dock[peer] = guest_dock
				_dock_revisions[peer] = revision
	else:
		_last_guest_dock.clear()
		_dock_revisions.clear()
	if phase != "flight":
		session.reset_controls()
	session.send_phase(revision, {
		"state": phase, "map": game.run_map, "danger": game.run_danger,
		"pilots": _private_pilot_rows(phase), "frame": _capture_frame(),
		"run_circuit":game.run_circuit, "circuit_splits":game.circuit_splits, "circuit_fight_start":game.circuit_fight_start,
		"resumed": game.archive.resumed, "seed": game.run_seed, "route_pool": game.run_route_pool, "loadouts": game.launch_loadouts, "remix": game.run_remix,
		"boss_started_at": game.boss_started_at, "boss_clear_seconds": game.boss_clear_seconds,
		"dock": game.dock,
		"next_dock": game.next_dock, "won": _won, "kills": game.kills, "best_chain": game.best_chain
	}, _dock_revisions, _public_pilot_rows(phase))
	_sounds.clear()

# Other devices need the public ship and its visible offers, not its owner's
# complete wishlist, lifetime unlock lists, private damage report or counters.
# Card receipts travel only in the recipient's PRIVATE pilot row of the existing
# authority-only reliable phase RPC. Public rows and combat frames never include
# these keys. No collection counts, ownership records, balances or badge history.
func _card_token(value:Variant)->bool:
	return value is String and value.length()==32 and value.is_valid_hex_number(false)

func _private_pilot_rows(phase:String)->Array:
	var rows:Array=game.pilots.duplicate(true)
	if not game.ship_card_run_allowed() or not _card_token(game.run_card_token):return rows
	if game.ShipCards.mission(game.run_mission_day).is_empty() or game.run_mission_day.is_empty():return rows
	var outcome:Dictionary=game.card_mission_result(_won) if phase=="results" else {}
	for peer in session.guests:
		var slot:int=session.pilot_slot(peer)
		if slot<1 or slot>=rows.size():continue
		var profile:String=session.guests[peer].get("profile","")
		if not _card_token(profile):continue
		var pilot:Dictionary=rows[slot]
		var binding:Dictionary={"run":game.run_card_token,"day":game.run_mission_day,"seat":slot,
			"profile":profile,"mode":game.run_mode,"hull":pilot.rig}
		pilot["_card_binding"]=binding
		if phase!="results" or not outcome.get("eligible",false):continue
		var cleared:bool=outcome.get("cleared",false)
		var defeat:bool=outcome.get("genuine_defeat",false)
		if not (cleared or defeat):continue
		var stats:Dictionary=pilot.get("collection_stats",{})
		pilot["_card_result"]={"binding":binding.duplicate(true),"cleared":cleared,"defeat":defeat,
			"score":int(game.score),"crystals":int(stats.get("crystals",0))}
	return rows

func _valid_card_binding(binding:Variant,slot:int,pilot:Dictionary)->bool:
	if not binding is Dictionary:return false
	if not _card_token(binding.get("run")) or binding.get("profile")!=session.profile_id:return false
	if not binding.get("seat") is int or binding.seat!=slot or slot!=game.online_pilot:return false
	if not binding.get("day") is String or binding.day.is_empty() or game.ShipCards.mission(binding.day).is_empty():return false
	if binding.get("mode")!=game.run_mode or game.run_mode not in game.SHIP_CARD_MODES:return false
	return binding.get("hull") is String and binding.hull==pilot.get("rig") and game.CREW.has(binding.hull)

func _guest_card_receipt(receipt:Variant,slot:int,won:bool)->Dictionary:
	var awards:Dictionary={"card":"","mission":false}
	if session.mode!=session.GUEST or not session.running or game.ship_cards==null:return awards
	if _guest_card_run.is_empty() or not receipt is Dictionary or receipt.get("binding")!=_guest_card_run:return awards
	if slot<1 or slot>=game.pilots.size() or not _valid_card_binding(receipt.binding,slot,game.pilots[slot]):return awards
	if not receipt.get("cleared") is bool or not receipt.get("defeat") is bool:return awards
	if receipt.cleared!=won or receipt.defeat==won or receipt.cleared==receipt.defeat:return awards
	if receipt.cleared and (not game.boss_arrived or game.swarm.any(func(e):return e.kind in ["warden","black_box"] and e.hp>0)):return awards
	if receipt.defeat and game.pilots.any(func(q):return q.hp>0):return awards
	if not receipt.get("score") is int or receipt.score<0 or receipt.score!=int(game.score):return awards
	var stats:Dictionary=game.pilots[slot].get("collection_stats",{})
	if not receipt.get("crystals") is int or receipt.crystals<0 or receipt.crystals!=int(stats.get("crystals",0)):return awards
	var token:String=_guest_card_run.run
	var day:String=_guest_card_run.day
	var hull:String=_guest_card_run.hull
	# Each online guest is its own device's local seat zero; never write the
	# host's numeric remote crew seat, or a ledger on another device.
	if receipt.cleared and game.ShipCards.CATALOG.has(hull) and game.ship_cards.award(0,token,hull):
		awards.card=hull
	if day==Time.get_date_string_from_system(true):
		if game.daily_missions!=null:game.daily_missions.latest[0]={"day":day,"score":receipt.score,"crystals":receipt.crystals,"won":receipt.cleared}
		awards.mission=game.ship_cards.complete_mission(0,token,day,receipt.score,receipt.crystals,receipt.cleared)
	return awards

func _present_guest_card_receipt(awards:Dictionary):
	if awards.card.is_empty() and not awards.mission:return
	if not awards.card.is_empty():
		var cards:Array=game.result_view.get("earned_ship_cards",[])
		cards.append("P1: "+awards.card);game.result_view.earned_ship_cards=cards
	if awards.mission:
		var missions:Array=game.result_view.get("mission_rewards",[])
		missions.append("P1");game.result_view.mission_rewards=missions
	game.show_results()


func _public_pilot_rows(phase:String) -> Array:
	var visible:Dictionary={}
	var visible_masteries:Dictionary={}
	if phase=="shop":
		for entry in game.dock:
			for key in entry.stock:
				visible[key]=true
				var item:Array=game.GOODS.get(key,[])
				if item.size()>3 and game.Catalog.MASTERY_HULLS.has(item[3]):
					visible_masteries[game.Catalog.MASTERY_HULLS[item[3]]]=true
	var rows:Array=[]
	for q in game.pilots:
		var row:Dictionary=q.duplicate()
		for field in ["unlocked_pets","collection_stats","mastery","revives_done","last_hits","damage_sources"]:
			row.erase(field)
		for field in ["wishlist","collection_items","pet_owned","blueprints"]:
			var needed:Dictionary=visible_masteries if field=="blueprints" else visible
			if phase=="shop" and q.has(field):
				row[field]=q[field].filter(func(k):return needed.has(k))
			else:row.erase(field)
		rows.append(row)
	return rows

func dock_action(action: String, item := "", pilot := 0):
	if session.running:
		if pilot != game.online_pilot:
			return
		if session.mode == session.GUEST:
			if not _dock_pending:
				_dock_pending = true
				session.send_dock(_guest_dock_revision, action, item)
			return
	_apply_dock(pilot, action, item)

func _remote_dock(peer: int, at_revision: int, action: String, item: String):
	if at_revision > 0 and at_revision == _dock_revisions.get(peer, 0):
		_apply_dock(session.pilot_slot(peer), action, item)
	session.acknowledge_dock(peer, at_revision)

func _dock_receipt(at_revision: int):
	if at_revision==_guest_dock_revision: _dock_pending=false

func _apply_dock(pilot: int, action: String, item: String):
	if game.state not in ["upgrade", "shop"] or pilot < 0 or pilot >= game.dock.size() or game.dock[pilot].ready:
		return
	match action:
		"module":
			game.install_module(item, pilot)
		"skip":
			if game.state == "upgrade" and game.dock[pilot].choices.is_empty():
				game.next_reward(pilot)
		"buy":
			game.buy(item, pilot)
		"lock":
			game.toggle_item_lock(item, pilot)
		"reroll":
			game.reroll(pilot)
		"repair":
			game.patch_hull(pilot)
		"contract":
			if pilot==0: game.dock_contract_choice()
		"route":
			if pilot==0: game.switch_route()
		"cash":
			if pilot==0 and game.endless_started: game.finish(true)
		"service","page","pledge","loan","gift","trade","order","wish":
			game.exchange_services.update(pilot,action,item)
		"leave":
			if game.state == "shop":
				game.leave_exchange(pilot)
	game.save_flight()
	sync_phase()

func _remote_pause():
	if game.state in ["flight", "pause", "pause_help", "manifest"]:
		if game.state == "flight":
			game.pause_run()
		else:
			game.resume()
		sync_phase()

func _capture_frame() -> Array:
	var data = []
	for field in HUD_FIELDS:
		data.append(game.get(field))
	for field in DRAW_FIELDS:
		var rows = []
		for entity in game.get(field):
			var row = []
			for key in DRAW_FIELDS[field]:
				row.append(entity.get(key))
			rows.append(row)
		data.append(rows)
	data.append(_sounds.duplicate())
	return data

func _apply_frame(data: Array):
	if data.size() != HUD_FIELDS.size() + DRAW_FIELDS.size() + 1:
		return
	var prior_round: int = game.active_round
	var prior_map: String = game.run_map
	var cursor = 0
	for field in HUD_FIELDS:
		game.set(field, data[cursor])
		cursor += 1
	if game.active_round!=prior_round or game.run_map!=prior_map or game.stage_sites.is_empty():
		game.stage_sites=StageLayout.layout(game.run_map,game.ARENA_SIZE,game.active_round)
	for field in DRAW_FIELDS:
		var keys = DRAW_FIELDS[field]
		var entities = []
		for row in data[cursor]:
			if not row is Array or row.size() != keys.size():
				continue
			var entity = {}
			for index in keys.size():
				if row[index] != null:
					entity[keys[index]] = row[index]
			entities.append(entity)
		if field == "pilots" and entities.size() == game.pilots.size():
			for index in entities.size():
				game.pilots[index].merge(entities[index], true)
		else:
			game.set(field, entities)
		cursor += 1
	for effect in data[cursor]:
		game.cue(effect[0], effect[1], effect[2])
	if session.mode==session.GUEST:
		for number in game.run_transmissions: game.archive.collect_transmission(number)

func _receive_frame(at_revision: int, data: Array):
	if revision == at_revision and game.state == "flight":
		_apply_frame(data)

func _receive_phase(at_revision: int, data: Dictionary):
	if at_revision <= revision:
		return
	revision = at_revision
	var phase = data.get("state", "")
	if phase == "online_lobby":
		to_lobby()
		return
	if phase not in ["flight", "pause", "upgrade", "shop", "results"]:
		return
	if not data.get("pilots") is Array or not data.get("pilot") is int:
		return
	var count: int = data.pilots.size()
	var slot: int = data.pilot
	if count < 2 or count > session.MAX_PILOTS or slot < 1 or slot >= count:
		return
	game.squad = count
	var new_flight: bool = not session.running or (game.result_recorded and phase!="results")
	if new_flight:
		_guest_card_run.clear()
		session.running = true
		game.assign_online_pad(slot)
		game.result_recorded = false
		game.audio.stop_music()
		game.beat = 0
		game.beat_timer = 0
	if _guest_dock_revision != data.guest_dock_revision:
		_dock_pending = false
	_guest_dock_revision = data.guest_dock_revision
	if new_flight or phase != "flight" or game.state != "flight": _dash_pending = false
	if game.run_map != data.map: game.stage_sites.clear()
	game.run_map = data.map
	game.run_danger = data.danger
	game.run_circuit = clampi(data.get("run_circuit",0),0,game.FlightModes.CIRCUIT_NAMES.size()-1)
	game.circuit_splits = data.get("circuit_splits",[]).duplicate()
	game.circuit_fight_start = data.get("circuit_fight_start",-1.0)
	game.run_seed = data.get("seed",0)
	game.run_route_pool = data.get("route_pool",[]).duplicate()
	game.launch_loadouts = data.get("loadouts",[])
	game.run_remix = data.get("remix",0)
	game.boss_started_at = data.get("boss_started_at",-1.0)
	game.boss_clear_seconds = data.get("boss_clear_seconds",-1.0)
	var private_row:Dictionary=data.pilots[slot] if data.pilots[slot] is Dictionary else {}
	var binding:Variant=private_row.get("_card_binding",{})
	var receipt:Variant=private_row.get("_card_result",{})
	game.pilots = data.pilots.duplicate(true)
	for row in game.pilots:
		if row is Dictionary:row.erase("_card_binding");row.erase("_card_result")
	game.dock = data.dock
	game.next_dock = data.next_dock
	game.kills = data.kills
	game.best_chain = data.best_chain
	_apply_frame(data.frame)
	if new_flight and phase!="results" and _valid_card_binding(binding,slot,game.pilots[slot]):
		_guest_card_run=binding.duplicate(true)
	# A short restored flight is still resumed. Never infer device-local recorder/ghost
	# eligibility from the age of the first snapshot or transmit a device's clips.
	if new_flight: game.archive.start_flight(data.get("resumed",false))
	if phase=="shop": game.remember_wishlist(slot,game.pilots[slot].get("wishlist",[]))
	match phase:
		"flight":
			game.state = "flight"
			game.clear_ui()
		"pause":
			game.active_pilot = slot
			game.show_pause()
		"upgrade":
			game.show_upgrade()
		"shop":
			game.show_shop()
		"results":
			var awards:Dictionary=_guest_card_receipt(receipt,slot,data.won)
			game.finish(data.won, slot)
			_present_guest_card_receipt(awards)
