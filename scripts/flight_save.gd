extends RefCounted
## Saves the authoritative simulation; weapon references are reattached to live target arrays on resume.

const VERSION = 3
const ChallengeCards=preload("res://scripts/challenge_cards.gd")
const EXPANSION_FIELDS = {
	"run_remix":0,"encountered":[],"secret_key":false,"secret_encounter":false,
	"wave_delay":0,"contract_pick":"","last_call":false,"pilot_pings":[],"crew_stash":0,
	"run_mode":"Standard","endless_started":false,"circuit_step":0,"run_bounty":0,
	"run_circuit":0,"circuit_splits":[],"circuit_fight_start":-1.0,
	"run_seed":0,"run_challenge":"","run_card_token":"","run_mission_day":"","launch_loadouts":[],"queued_route":0,"run_route_pool":[],"boss_started_at":-1.0,"boss_clear_seconds":-1.0,
	"run_transmissions":[],"couriers_caught":0,"clean_contracts":0,"radio_line":"","radio_left":0.0
}
const FIELDS = [
	"squad", "run_danger", "run_map", "pilots", "swarm", "threats", "salvage", "dust",
	"weapon_traces", "environment_warnings", "event_rounds", "active_round", "round_event",
	"age", "score", "xp", "level", "kills", "chain", "chain_left", "best_chain", "boss_arrived",
	"next_dock", "spawn_timer", "pressure_at", "repair_clock", "hazard_clock", "shake",
	"announcement", "announcement_left", "beat", "beat_timer", "dock"
]

static func path_for(settings_path: String, online: bool) -> String:
	return settings_path.get_basename() + (".online-run" if online else ".run")

static func write(game, phase: String) -> bool:
	var data = {
		"version": VERSION, "phase": phase, "crew": game.run_crew,
		"rng_seed": game.rng.seed, "rng_state": game.rng.state, "rounds": [], "missiles": [],
		"rift_mines": game.rift_mines, "ore_deposits": game.ore_deposits,
		"return_blades": game.return_blades,
		"contract": game.contract, "contracts_cleared": game.contracts_cleared, "active_lamps": game.active_lamps
	}
	for field in FIELDS:
		data[field] = game.get(field)
	for field in EXPANSION_FIELDS:
		data[field] = game.get(field)
	_store_projectile_refs(game,data)
	var path = path_for(game.settings_path, not game.run_crew.is_empty())
	var temp = path + ".tmp"
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	# Keep the v3 payload readable by older builds. The trailer detects incomplete
	# writes and bit flips before we decode or offer a checkpoint in the hangar.
	data["integrity_sha256"] = true
	var payload := var_to_bytes(data)
	file.store_32(payload.size())
	file.store_buffer(payload)
	file.store_buffer(digest(payload))
	file.flush()
	var error = file.get_error()
	file.close()
	var previous := {}
	var online: bool = not game.run_crew.is_empty()
	if error == OK and FileAccess.file_exists(path):
		previous = _read_one(path, online)
	# Never let a corrupt primary displace the last usable backup. Keep a
	# previous checkpoint only from this crew and flight; a confirmed fresh
	# launch (age zero) intentionally retires the preceding expedition.
	var fresh: bool = game.age == 0 or (not previous.is_empty() and (
		previous.get("run_seed", 0) != game.run_seed or previous.crew != game.run_crew))
	if error == OK and not previous.is_empty() and not fresh:
		error = DirAccess.rename_absolute(path, path + ".bak")
	if error == OK:
		error = DirAccess.rename_absolute(temp, path)
	if error != OK:
		DirAccess.remove_absolute(temp)
	elif fresh and FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")
	return error == OK

static func digest(payload: PackedByteArray) -> PackedByteArray:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(payload)
	return hasher.finish()

static func read(settings_path: String, online: bool) -> Dictionary:
	var path := path_for(settings_path, online)
	var saved := _read_one(path, online)
	if saved.is_empty():
		saved = _read_one(path + ".bak", online)
	return saved

static func _read_one(path: String, online: bool) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {}
	var length := file.get_length()
	if length < 8 or length > 64 * 1024 * 1024: return {}
	var size := file.get_32()
	var trailer := length - size - 4
	if size < 4 or trailer not in [0, 32]: return {}
	var payload := file.get_buffer(size)
	if payload.size() != size: return {}
	if trailer == 32 and file.get_buffer(32) != digest(payload): return {}
	var data = bytes_to_var(payload)
	if data is Dictionary and data.get("integrity_sha256",false) and trailer != 32: return {}
	if not data is Dictionary or data.get("version") not in [1, 2, VERSION]: return {}
	if data.get("phase") not in ["flight", "upgrade", "shop"]: return {}
	if data.version<3:
		var partner = data.get("partner")
		if not partner is String: return {}
		data.crew=[] if partner.is_empty() else [partner]
	if data.get("squad") not in ([2,3,4] if online else [1,2,3,4]) or not data.get("crew") is Array: return {}
	if data.crew.size()!=(data.squad-1 if online else 0): return {}
	var profiles := {}
	for profile in data.crew:
		if not profile is String or profile.is_empty() or profiles.has(profile): return {}
		profiles[profile]=true
	if not data.has_all(FIELDS) or not data.has_all(["rng_seed", "rng_state", "rounds", "missiles"]): return {}
	if not data.pilots is Array or data.pilots.size() != data.squad: return {}
	if not data.dock is Array or (data.phase != "flight" and data.dock.size() != data.squad): return {}
	if not data.rng_state is int or not data.rng_seed is int: return {}
	if not data.run_danger is int or data.run_danger < 0 or data.run_danger > 6: return {}
	if not data.get("run_mode","Standard") in preload("res://scripts/flight_modes.gd").FORMATS: return {}
	if not ChallengeCards.valid_checkpoint(data,online): return {}
	var card_token=data.get("run_card_token","")
	if not card_token is String or not data.get("run_mission_day","") is String: return {}
	if not card_token.is_empty() and (online or card_token.length()!=32 or not card_token.is_valid_hex_number(false) or data.get("run_mode","Standard") not in ["Standard","Quick Flight","Endless Wake","Draft Flight","Route Map","Blackout Run"]): return {}
	# No Warden course or split times were stored before v4.7. An unknown legacy split (-1)
	# may be displayed, but NaN, infinity or malformed values must never become a record.
	var course = data.get("run_circuit",0)
	var step = data.get("circuit_step",0)
	var splits = data.get("circuit_splits",[])
	if not course is int or course not in [0,1,2] or not step is int or step<0 or step>4: return {}
	if not splits is Array or splits.size()>4: return {}
	if not _circuit_time_ok(data.get("circuit_fight_start",-1.0)): return {}
	for split in splits:
		if not _circuit_time_ok(split): return {}
	# Older Route Map runs have no frozen roster: the empty fallback is deliberately valid.
	var branch = data.get("queued_route",0)
	var route_pool = data.get("run_route_pool",[])
	if not branch is int or branch not in [0,1] or not route_pool is Array: return {}
	var seen_maps := {}
	for destination in route_pool:
		if not destination is String or destination.is_empty() or seen_maps.has(destination): return {}
		seen_maps[destination]=true
	for field in ["rounds","missiles","swarm","salvage","threats","dust","weapon_traces","environment_warnings","ore_deposits","rift_mines","return_blades"]:
		if not data.get(field, []) is Array: return {}
	for pilot in data.pilots:
		if not pilot is Dictionary or not pilot.get("cargo") is Dictionary or not pilot.get("modules") is Dictionary: return {}
		if not pilot.get("p") is Vector2 or not pilot.has_all(["hp","maxhp","rig","hardpoint"]): return {}
	for slot in data.dock:
		if not slot is Dictionary or not slot.get("stock") is Array or not slot.get("choices") is Array: return {}
	if not data.get("contract",{}) is Dictionary: return {}
	var objectives = data.get("contract",{}).get("objects",[])
	if not objectives is Array: return {}
	for site in objectives:
		if not site is Dictionary or not site.has("objective"): return {}
	for blade in data.get("return_blades",[]):
		if not blade is Dictionary or not blade.get("pilot") is int or blade.pilot<0 or blade.pilot>=data.squad: return {}
	var targets: int = data.swarm.size() + data.get("ore_deposits",[]).size()
	for shot in data.rounds:
		if not shot is Dictionary or not shot.get("hit") is Array: return {}
		for idx in shot.hit:
			if not idx is int or idx < 0 or idx >= targets: return {}
		if not shot.get("contract_hits",[]) is Array: return {}
		for idx in shot.get("contract_hits",[]):
			if not idx is int or idx<0 or idx>=objectives.size(): return {}
	for missile in data.missiles:
		if not missile is Dictionary or not missile.get("target") is int: return {}
		if missile.target < -1 or missile.target >= targets: return {}
	return data

static func _circuit_time_ok(value: Variant) -> bool:
	if not (value is int or value is float): return false
	return is_finite(float(value)) and (value==-1.0 or value>=0.0)

static func restore(game, data: Dictionary):
	# Work from a copy so a UI callback holding the checkpoint never holds live state.
	var restored = data.duplicate(true)
	for field in FIELDS:
		game.set(field, restored[field])
	for field in EXPANSION_FIELDS:
		if restored.has(field):
			game.set(field,restored[field])
		else:
			var fallback = EXPANSION_FIELDS[field]
			game.set(field,fallback.duplicate() if fallback is Array or fallback is Dictionary else fallback)
	if game.pets_allowed():
		var online: bool = not restored.get("crew",[]).is_empty()
		var local_slots: Array = [0] if online else range(game.pilots.size())
		for slot in local_slots:
			var pilot: Dictionary = game.pilots[slot]
			if not pilot.has("unlocked_pets"): pilot.unlocked_pets=game.archive.unlocked_pets()
			if not pilot.has("pet_owned"):
				var pet: String = pilot.get("pet","")
				pilot.pet_owned=[pet] if not pet.is_empty() else []
		if online:
			for slot in range(1,game.pilots.size()):
				var pilot: Dictionary = game.pilots[slot]
				var remote: Dictionary=game.online.member(game.online.flight_peers[slot])
				if not pilot.has("unlocked_pets"): pilot.unlocked_pets=remote.get("preferences",{}).get("unlocked_pets",[])
				if not pilot.has("pet_owned"):
					var pet: String=pilot.get("pet","")
					pilot.pet_owned=[pet] if not pet.is_empty() else []
	# Derived equipment and Wing Link belong to the restored pilot, never the menu loadout.
	# Rebuild only after run rules, ownership and age are restored; keep each live cooldown.
	for slot in game.pilots.size():
		var pilot: Dictionary=game.pilots[slot]
		game.apply_ship_livery(pilot,slot,restored.get("crew",[]).is_empty())
		pilot.gear_modifiers=game.Catalog.modifiers(pilot.cargo)
		game.refresh_fittings(pilot)
	game.rng.seed = restored.rng_seed
	game.rng.state = restored.rng_state
	game.rounds = restored.rounds
	game.missiles = restored.missiles
	game.rift_mines = restored.get("rift_mines", [])
	game.return_blades = restored.get("return_blades", [])
	game.ore_deposits = restored.get("ore_deposits", [])
	game.contract = restored.get("contract", {})
	game.contracts_cleared = restored.get("contracts_cleared", 0)
	game.active_lamps = restored.get("active_lamps", {})
	_restore_projectile_refs(game)

# The optional side encounter keeps its campaign in separate, deeply copied arrays.
# Encode live identity before that boundary and resolve it after withdrawing or winning.
static func capture_held_targets(game, hold: Dictionary):
	hold["projectile_refs_v1"]=true
	_store_projectile_refs(game,hold)

static func restore_held_targets(game, hold: Dictionary):
	if hold.get("projectile_refs_v1",false): _restore_projectile_refs(game)

static func _store_projectile_refs(game, data: Dictionary):
	data.rounds=[]
	data.missiles=[]
	var targets = game.swarm + game.ore_deposits
	# Keep optional contract indices separate so older readers still understand enemy/ore references.
	var objectives: Array = game.contract.get("objects",[])
	var buckets := target_buckets(targets) if not game.rounds.is_empty() or not game.missiles.is_empty() else {}
	for shot in game.rounds:
		var saved = shot.duplicate()
		saved.hit = []
		for target in shot.get("hit", []):
			var index := indexed_target(targets,buckets,target)
			if index>=0:
				saved.hit.append(index)
			else:
				var site := target_index(objectives,target)
				if site>=0:
					if not saved.has("contract_hits"): saved.contract_hits=[]
					saved.contract_hits.append(site)
		data.rounds.append(saved)
	for missile in game.missiles:
		var saved = missile.duplicate()
		saved.target = indexed_target(targets,buckets,missile.target)
		data.missiles.append(saved)

static func _restore_projectile_refs(game):
	var targets = game.swarm + game.ore_deposits
	for shot in game.rounds:
		shot.hit = shot.hit.map(func(index): return targets[index])
		for i in shot.get("contract_hits",[]): shot.hit.append(game.contract.objects[i])
		shot.erase("contract_hits")
	for missile in game.missiles:
		missile.target = targets[missile.target] if missile.target >= 0 else {"hp": 0}

static func remove(settings_path: String, online: bool):
	var path = path_for(settings_path, online)
	for candidate in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)

# Position is just a lookup bucket; even identical-looking collocated enemies
# must remain separate targets. Use identity for the final decision.
static func target_buckets(targets: Array) -> Dictionary:
	var buckets := {}
	for i in targets.size():
		var position = targets[i].get("p")
		if not buckets.has(position): buckets[position]=i
		elif buckets[position] is int: buckets[position]=[buckets[position],i]
		else: buckets[position].append(i)
	return buckets

static func indexed_target(targets: Array, buckets: Dictionary, target) -> int:
	if not target is Dictionary: return -1
	var entry = buckets.get(target.get("p"),-1)
	if entry is int: return entry if entry>=0 and is_same(targets[entry],target) else -1
	for index in entry:
		if is_same(targets[index],target): return index
	return -1

static func target_index(targets: Array, target) -> int:
	for i in targets.size():
		if is_same(targets[i], target): return i
	return -1
