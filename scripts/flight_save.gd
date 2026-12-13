extends RefCounted
## Saves the authoritative simulation. Weapon targets are indexed by swarm, then by ore deposit.

const VERSION = 3
const EXPANSION_FIELDS = {
	"run_remix":0,"encountered":[],"secret_key":false,"secret_encounter":false,
	"wave_delay":0,"contract_pick":"","last_call":false,"pilot_pings":[],"crew_stash":0,
	"run_mode":"Standard","endless_started":false,"circuit_step":0,"run_bounty":0,
	"run_seed":0,"launch_loadouts":[],"queued_route":0,"boss_started_at":-1.0,"boss_clear_seconds":-1.0,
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
	var targets = game.swarm + game.ore_deposits
	for shot in game.rounds:
		var saved = shot.duplicate()
		saved.hit = []
		for target in shot.get("hit", []):
			var index = target_index(targets, target)
			if index >= 0: saved.hit.append(index)
		data.rounds.append(saved)
	for missile in game.missiles:
		var saved = missile.duplicate()
		saved.target = target_index(targets, missile.target)
		data.missiles.append(saved)
	var path = path_for(game.settings_path, not game.run_crew.is_empty())
	var temp = path + ".tmp"
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	file.store_var(data)
	file.flush()
	var error = file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp, path)
	if error != OK:
		DirAccess.remove_absolute(temp)
	return error == OK

static func read(settings_path: String, online: bool) -> Dictionary:
	var file = FileAccess.open(path_for(settings_path, online), FileAccess.READ)
	if file == null: return {}
	var data = file.get_var()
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
	return data

static func restore(game, data: Dictionary):
	# Work from a copy so a UI callback holding the checkpoint never holds live state.
	var restored = data.duplicate(true)
	for field in FIELDS:
		game.set(field, restored[field])
	for pilot in game.pilots:
		pilot.gear_modifiers=game.Catalog.modifiers(pilot.cargo)
		game.refresh_fittings(pilot)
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
	var targets = game.swarm + game.ore_deposits
	for shot in game.rounds:
		shot.hit = shot.hit.map(func(index): return targets[index])
	for missile in game.missiles:
		missile.target = targets[missile.target] if missile.target >= 0 else {"hp": 0}

static func remove(settings_path: String, online: bool):
	var path = path_for(settings_path, online)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

static func target_index(targets: Array, target) -> int:
	for i in targets.size():
		if is_same(targets[i], target): return i
	return -1
