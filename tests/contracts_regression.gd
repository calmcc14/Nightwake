extends SceneTree

const Deck = preload("res://FlightGame.tscn")
var failures = 0

func _initialize():
	call_deferred("run_checks")

func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)

func run_checks():
	var game = Deck.instantiate()
	game.settings_path = "user://contract-test-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.set_physics_process(false)
	game.sound = false
	game.music = false
	game.launch(2)
	check(game.contract.kind == "ore", "The first wave offers an ore contract")
	var lead = game.pilots[0]
	lead.cool = .08
	game.dash(0)
	game.move_pilot(0, .09)
	check(lead.boost > 0 and game.pilots[1].boost == 0, "A buffered dash fires as soon as its own pilot is ready")

	game.salvage.append({"p":lead.p, "used":false, "scrap":true, "source_round":0})
	game.collect(0)
	check(game.contract.progress == 0, "Leftover ore does not count toward this wave's contract")
	game.ore_deposits[0].hp = 0
	game.resolve_hits()
	lead.p = game.salvage[0].p
	game.collect(0)
	check(game.contract.progress == 1, "Collecting a current-wave piece advances the team contract")

	game.suspend_flight()
	game.buttons[0].pressed.emit()
	check(game.contract.progress == 1 and game.salvage.size() == 1, "Resume retains contract progress and the remaining pickup")
	game.pilots[1].p = game.salvage[0].p
	game.collect(0)
	check(game.contract.progress == 2 and game.contracts_cleared == 0, "Either pilot can complete the contract before docking")
	var wallets = game.pilots.map(func(pilot): return pilot.wallet)
	game.age = 29.99
	game.advance(.016)
	check(game.state == "shop" and game.contract.awarded and game.contracts_cleared == 1, "A completed contract pays out on arrival at the dock")
	for i in 2:
		check(game.pilots[i].wallet == wallets[i] + 6, "Each pilot receives both the wave and contract payout")
	game.suspend_flight()
	game.buttons[0].pressed.emit()
	game.settle_contract()
	check(game.score == 75 and game.contracts_cleared == 1, "Restoring the dock cannot pay a contract twice")

	game.leave_exchange(0)
	game.leave_exchange(1)
	game.advance(.016)
	check(game.contract.kind == "crystals" and game.contract.goal == 12, "The next wave offers a squad-scaled crystal contract")
	game.salvage.append({"p":game.pilots[1].p, "used":false})
	game.collect(0)
	check(game.contract.progress == 1 and game.xp == 1, "Crystal collection advances both the contract and XP")
	wallets = game.pilots.map(func(pilot): return pilot.wallet)
	game.age = 59.99
	game.advance(.016)
	check(game.contracts_cleared == 1 and game.pilots[0].wallet == wallets[0] + 4, "An incomplete contract leaves ordinary dock income intact")

	game.leave_exchange(0)
	game.leave_exchange(1)
	game.begin_round()
	check(game.contract.kind == "relay", "The third wave marks a relay site")
	game.spawn_timer = 10
	for pilot in game.pilots: pilot.p = game.contract.site
	game.advance(1)
	check(game.contract.progress == 1, "Two pilots inside the relay charge it at the normal rate")
	game.pilots[0].p = Vector2(20,100)
	game.pilots[1].p = Vector2(80,100)
	game.advance(1)
	check(game.contract.progress == 1, "Relay progress is retained while the site is empty")
	game.pilots[0].p = game.contract.site
	game.advance(3)
	check(game.contract.progress == game.contract.goal, "One pilot can finish charging the relay")

	game.start_contract(4)
	for i in 5:
		game.spawn_enemy("drone")
		game.swarm.back().hp = 0
	game.resolve_hits()
	check(game.contract.kind == "chain" and game.contract.progress == 5, "The chain contract uses the live squad kill streak")

	game.start_contract(5,{"contract":"tug","reward":"scrap","reward_scrap":7})
	var tug = game.contract.objects[0]
	tug.destination = tug.p + Vector2(62,0)
	check(game.contract_guidance()=="Tug HP 8/8 | ETA 2s" and game.contract_reward_text()=="+7 SCRAP EACH AT DOCK", "Escort shows ETA, health and actual route payout")
	game.contract_director.hit(tug,3)
	check(game.contract_guidance()=="Tug HP 5/8 | ETA 2s", "Escort guidance reacts to damage")
	game.contract_director.tick(1)
	check(game.contract_guidance()=="Tug HP 5/8 | ETA 1s", "Escort ETA follows moving tug")
	game.contract_director.hit(tug,5)
	check(game.contract_reward_text()=="NO BONUS", "Destroyed tug does not advertise a bonus")
	game.start_contract(8)
	game.pilots[1].hp=game.pilots[1].maxhp
	check(game.contract_guidance()=="Pick up cargo, then reach DROP", "Cargo pickup phase is explicit")
	game.pilots[1].p=game.contract.objects[0].p
	game.pilots[0].p=game.contract.objects[0].p+Vector2(100,0)
	game.contract_director.tick(0)
	check(game.contract.carrier==1 and game.contract_guidance()=="P2 carries cargo: reach DROP", "Guidance identifies the carrying pilot")
	game.pilots[1].p=game.contract.objects[1].p
	game.contract_director.tick(0)
	check(game.contract_guidance()=="Bonus secured at next dock", "Delivery guidance stops when completed")
	game.start_contract(12)
	check(game.contract_guidance()=="Protect antenna | HP 9/9", "Antenna health shown")
	game.contract_director.hit(game.contract.objects[0],4)
	check(game.contract_guidance()=="Protect antenna | HP 5/9", "Antenna health updated")
	game.start_contract(4)
	game.update_contract("chain",5)

	var guest = Deck.instantiate()
	root.add_child(guest)
	guest.set_physics_process(false)
	guest.flight_network._apply_frame(game.flight_network._capture_frame())
	check(guest.contract == game.contract and guest.contracts_cleared == 1, "Online snapshots deliver contract state and totals to the guest")
	var old_checkpoint = game.FlightSave.read(game.settings_path,false)
	old_checkpoint.erase("contract")
	old_checkpoint.erase("contracts_cleared")
	game.FlightSave.restore(game,old_checkpoint)
	check(game.contract.is_empty() and game.contracts_cleared == 0, "Older checkpoints load with no outstanding contract")
	game.start_contract(20)
	check(game.contract.is_empty(), "The Warden fight has no survival contract")
	game.FlightSave.remove(game.settings_path,false)
	print("Contract regression checks: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
