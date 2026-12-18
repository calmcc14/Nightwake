extends SceneTree
## Commit a fork through real UI, restart the deck with different unlocks, validate disk data and fallback.
const Deck = preload("res://FlightDeck.tscn")
const Save = preload("res://scripts/flight_save.gd")
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func make_game(cfg):
	var deck=Deck.instantiate()
	var game=deck.get_node("GameViewport/FlightGame")
	game.settings_path=cfg
	game.polish_nightmare=false
	root.add_child(deck)
	game.set_physics_process(false)
	game.music=false
	game.sound=false
	return game

func press(game, name: String, is_action: bool=false) -> bool:
	for button in game.buttons:
		var tag=button.get_meta("dock_action",[])
		if not button.disabled and ((is_action and tag.size()==3 and tag[1]==name) or (not is_action and button.text.to_lower()==name.to_lower())):
			button.pressed.emit()
			return true
	return false

func write_legacy(cfg: String, data: Dictionary):
	var f=FileAccess.open(Save.path_for(cfg,false),FileAccess.WRITE)
	f.store_var(data)
	f.close()

func run():
	var cfg := "user://expedition-save-%d.cfg"%OS.get_process_id()
	var legacy_cfg := "user://expedition-old-%d.cfg"%OS.get_process_id()
	var game=make_game(cfg)
	# Establish an eligible launch bonus world, then choose a seed where that world is actually offered.
	game.archive.profile.unlocks[game.Collection.reward_key("map","Frostline")]=true
	game.selected_mode="Route Map"
	game.launch(1)
	var roster: Array=game.run_route_pool.duplicate()
	for candidate in 2048:
		game.run_seed=candidate
		if game.route_cards(2)[1].map=="Frostline": break
	check("Frostline" in roster and "Cinder Vault" not in roster and game.route_cards(2)[1].map=="Frostline","The saved branch is an earned bonus map, not a default")
	game.age=game.next_dock-.001
	game.advance(.002)
	check(game.state=="shop" and game.planned_round()==2,"Reached the wave-two Route Map exchange")
	var cards: Array=game.route_cards(2).duplicate(true)
	check(press(game,"route",true) and game.queued_route==1,"Actual route button selects branch B")
	var rng_before: int=game.rng.state
	game.suspend_flight()
	var disk: Dictionary=Save.read(cfg,false)
	check(game.state=="hangar" and disk.get("phase")=="shop" and disk.get("run_route_pool")==roster and disk.get("queued_route")==1,"Suspend seals the selected branch and exact launch roster")
	if disk.is_empty(): quit(1); return
	var first_deck=game.get_parent().get_parent()
	first_deck.free()
	var fresh=make_game(cfg)
	# Simulate a different unlock roster at restart, without modifying saved flight bytes.
	fresh.archive.profile.unlocks.erase(fresh.Collection.reward_key("map","Frostline"))
	fresh.archive.profile.unlocks[fresh.Collection.reward_key("map","Cinder Vault")]=true
	check(fresh.available_maps()!=roster and "Frostline" not in fresh.available_maps(),"A fresh deck has a different available roster")
	check(press(fresh,"Resume flight"),"The fresh hangar finds the checkpoint on disk")
	check(fresh.state=="shop" and fresh.run_route_pool==roster and fresh.run_seed==disk.run_seed and fresh.queued_route==1,"Resume restores the exact run configuration and selected branch")
	check(fresh.route_cards(2)==cards and fresh.rng.state==rng_before,"All displayed fork details and combat RNG survive relaunch")
	check(press(fresh,"leave",true),"Actual launch button commits the selected expedition")
	var promised: Dictionary=cards[1]
	check(fresh.state=="flight" and fresh.run_map=="Frostline" and fresh.contract.kind==promised.contract and fresh.contract.reward==promised.reward and fresh.contract.reward_scrap==promised.reward_scrap and fresh.ore_deposits.size()==2,"Resumed B destination, live contract, reward and bonus ore match the preview")
	check(fresh.save_flight(),"Post-fork flight checkpoint succeeds")
	var after: Dictionary=Save.read(cfg,false)
	var ore_before: Array=fresh.ore_deposits.duplicate(true)
	var wallet: int=fresh.pilots[0].wallet
	fresh.restore_flight(after)
	fresh.begin_round()
	check(fresh.run_map==promised.map and fresh.ore_deposits==ore_before and fresh.pilots[0].wallet==wallet and fresh.active_round==2,"Resuming a committed fork cannot respawn ore or mint progress")
	var old: Dictionary=disk.duplicate(true)
	old.erase("integrity_sha256")
	old.erase("run_route_pool")
	write_legacy(legacy_cfg,old)
	var old_disk: Dictionary=Save.read(legacy_cfg,false)
	check(not old_disk.is_empty(),"An authentic pre-roster v3 format checkpoint still decodes")
	if not old_disk.is_empty():
		fresh.restore_flight(old_disk)
		var baseline: Array=fresh.FlightModes.expedition(fresh.run_seed,fresh.run_map,2,fresh.MAPS,false)
		check(fresh.run_route_pool.is_empty() and fresh.queued_route==1 and fresh.route_cards(2)==baseline,"Legacy runs use only base destinations, preserving the stored branch")
	for invalid in [1,["Frostline",17],["Cinder Vault","Cinder Vault"],[""]]:
		old.run_route_pool=invalid
		write_legacy(legacy_cfg,old)
		check(Save.read(legacy_cfg,false).is_empty(),"Invalid expedition roster rejected")
	old.run_route_pool=[]
	for invalid in [-1,2,"1"]:
		old.queued_route=invalid
		write_legacy(legacy_cfg,old)
		check(Save.read(legacy_cfg,false).is_empty(),"Invalid expedition branch rejected before indexing")
	fresh.selected_mode="Standard"
	fresh.launch(1)
	check(fresh.run_route_pool.is_empty(),"A new ordinary flight cannot inherit a restored route roster")
	Save.remove(cfg,false)
	Save.remove(legacy_cfg,false)
	var final_deck=fresh.get_parent().get_parent()
	final_deck.free()
	print("Expedition checkpoint: %s (%d checks, %d failures)"%["PASS" if failures==0 else "FAIL",checks,failures])
	quit(1 if failures else 0)
