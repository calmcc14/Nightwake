extends SceneTree
## Real deck + dock; private save. Deterministic route, reward, hazard and accessibility regressions.
const Deck = preload("res://FlightDeck.tscn")
var failures := 0
var cases := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, note: String):
	cases+=1
	if not ok:
		failures+=1
		push_error(note)

func run():
	var deck=Deck.instantiate()
	var g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://expedition-test-%s.cfg"%OS.get_process_id()
	root.add_child(deck)
	g.set_physics_process(false)
	g.music=false
	g.sound=false
	g.selected_mode="Route Map"
	g.launch(2)
	g.run_seed=73
	check(g.run_route_pool==g.MAPS,"Launch freezes only the host's unlocked map pool")
	var holes := false
	var duplicates := false
	var patrol: Array=[]
	var salvage: Array=[]
	var rng_before: int=g.rng.state
	for wave in range(2,8):
		var pair: Array=g.route_cards(wave)
		patrol.append(pair[0].contract)
		salvage.append(pair[1].contract)
		for card in pair:
			if card.map not in g.MAPS or card.map==g.run_map or card.objective.is_empty() or card.hazard.is_empty(): holes=true
		if pair[0].map==pair[1].map or pair!=g.route_cards(wave): duplicates=true
	check(not holes and not duplicates and g.rng.state==rng_before,"Cards have unique eligible destinations; repeated preview never advances combat RNG")
	check(patrol.all(func(k): return patrol.count(k)==1) and salvage.all(func(k): return salvage.count(k)==1),"Each lane rotates six distinct contracts before repeating")
	g.archive.profile.unlocks[g.Collection.reward_key("map","Frostline")]=true
	check("Frostline" not in g.run_route_pool,"An unlock cannot silently reroll the active flight's destinations")
	g.launch(2)
	check("Frostline" in g.run_route_pool and "Cinder Vault" not in g.run_route_pool,"Next launch includes the new unlock, but not locked maps")
	g.run_seed=73
	var seen: Array=[]
	for wave in range(2,80):
		for card in g.route_cards(wave):
			if card.map not in seen: seen.append(card.map)
	check("Frostline" in seen and "Cinder Vault" not in seen,"Earned world actually appears in expedition draws")
	var boss: Array=g.route_cards(20)
	check(boss.all(func(c): return c.contract=="" and c.payout=="No contract" and c.objective=="Defeat the Warden"),"Final forks promise no impossible side contract")
	# Play both branches through actual dock actions and resolve their advertised reward.
	for lane in 2:
		g.selected_mode="Route Map"
		g.launch(2)
		for seed_value in range(2000):
			g.run_seed=seed_value
			if g.route_cards(2)[lane].contract==("survey" if lane==0 else "ore"): break
		g.age=29.99
		g.advance(.02)
		check(g.state=="shop" and g.planned_round()==2,"Wave one enters the actual Exchange")
		if lane==1: g.flight_network.dock_action("route","",0)
		var offered: Dictionary=g.route_cards(2)[g.queued_route]
		g.flight_network.dock_action("leave","",0)
		g.flight_network.dock_action("leave","",1)
		check(g.run_map==offered.map and g.contract.kind==offered.contract and g.contract.reward==offered.reward,"Committed destination, job and payout match preview")
		if lane==0:
			var before: int=g.pilots[1].get("bonus_rerolls",0)
			for site in g.contract.objects:
				g.pilots[0].p=site.p
				g.contract_director.tick(1.26)
			g.settle_contract()
			g.settle_contract()
			check(g.contract.awarded and g.pilots[1].bonus_rerolls==before+1,"Patrol survey pays exactly one module reroll per pilot")
		else:
			check(g.ore_deposits.size()==2,"The heavy salvage lane really has extra ore")
			g.salvage.clear()
			for n in 2: g.salvage.append({"p":g.pilots[0].p,"used":false,"scrap":true,"source_round":2})
			g.collect(.016)
			var before: int=g.pilots[1].wallet
			g.settle_contract()
			g.settle_contract()
			check(g.contract.awarded and g.pilots[1].wallet==before+5,"Recovering ore pays the quoted five scrap once to each wingmate")
	g.selected_mode="Standard"
	g.launch(1)
	g.run_map="Cinder Vault"
	g.stage_sites=g.StageLayout.layout(g.run_map,g.ARENA_SIZE,3)
	var vent: Dictionary=g.stage_sites.filter(func(s): return s.kind=="vent")[0]
	g.pilots[0].p=vent.p
	g.pilots[0].shield=0
	var hp: float=g.pilots[0].hp
	g.age=fposmod(6.25-vent.index*1.51,8.0)
	g.apply_stage_contact(g.pilots[0],.1,true)
	check(g.pilots[0].hp==hp,"Cinder vent gives warning without damage")
	g.age+=.8
	g.apply_stage_contact(g.pilots[0],.1,true)
	check(g.pilots[0].hp<hp and g.pilots[0].last_hits.back().source=="Heat vent","The active Cinder eruption damages the pilot")
	var e: Dictionary=g.spawn_enemy("drone")
	e.p=vent.p
	var enemy_hp: float=e.hp
	g.apply_stage_contact(e,.02,false)
	check(e.hp<enemy_hp,"The same eruption can damage a foe")
	var q: Dictionary=g.pilots[0]
	q.pet="Emberling"
	q.cargo={}
	g.refresh_fittings(q)
	g.age=9.75
	var at: Vector2=g.Collection.orbit_position(q,0,g.age)
	e.p=at+Vector2(295,0)
	var origins: Array=[]
	for motion in [false,true]:
		g.reduced_motion=motion
		q.companion_due["Emberling:0"]=0.0
		g.rounds.clear()
		g.update_companions(0)
		if not g.rounds.is_empty(): origins.append(g.rounds[0].p)
	check(origins==[at,at],"Reduced Motion cannot move pet shots or change who is in range")
	q.pet=""
	q.cargo={"Guardian drone":2,"Escort drone":2}
	g.refresh_fittings(q)
	check(is_equal_approx(absf(q.companion_due["Guardian drone:1"]-q.companion_due["Guardian drone:0"]),5.5),"Duplicate guardian drones alternate shields")
	check(is_equal_approx(absf(q.companion_due["Escort drone:1"]-q.companion_due["Escort drone:0"]),3.0),"Duplicate escorts alternate overclocks")
	q.companion_due["Escort drone:0"]=0.0
	q.companion_due["Escort drone:1"]=0.0
	g.update_companions(0)
	check(is_equal_approx(q.companion_due["Escort drone:0"]-q.companion_due["Escort drone:1"],3.0),"Legacy synchronized timers repair themselves after resume or a revive")
	g.FlightSave.remove(g.settings_path,false)
	print("Expedition route gameplay: ",cases-failures,"/",cases," checks passed.")
	quit(1 if failures else 0)
