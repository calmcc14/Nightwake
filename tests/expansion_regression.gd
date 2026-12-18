extends SceneTree
## Tests the expanded world's rules and the connection between flight, dock, and local records.

const Deck = preload("res://FlightGame.tscn")
var game
var failures := 0

func _initialize():
	call_deferred("run_checks")

func check(condition: bool, message: String):
	if condition: return
	failures+=1
	push_error(message)

func flight(map_name := "Heliopause", count := 1, mode := "Standard"):
	game.selected_mode=mode
	game.selected_map=map_name
	game.selected_danger=0
	game.selected_remix=0
	game.rig="Scout"
	game.launch(count)

func target(kind: String, point: Vector2) -> Dictionary:
	var enemy: Dictionary = game.spawn_enemy(kind)
	enemy.p=point
	return enemy

func check_stages():
	check(game.MAPS.size()==10 and game.ARENA_SIZE==game.SIZE*4.0,"Ten maps use a world four times the viewport on both axes")
	for map_name in game.MAPS:
		flight(map_name)
		check(not game.stage_sites.is_empty(),"Selectable stage has a layout: "+map_name)
		var pilot: Dictionary = game.pilots[0]
		pilot.p=game.ARENA_SIZE-Vector2(43,39)
		game.move_pilot(0,.016)
		game.update_flight_camera()
		check(pilot.p.x>game.SIZE.x and pilot.p.y>game.SIZE.y,"Ship can reach the expanded world: "+map_name)
		check(game.combat_screen().has_point(game.world_to_screen(pilot.p)),"Camera follows the ship into the expanded world: "+map_name)
		for step in 60: game.advance(.016)
	flight("Heliopause")
	var rock: Dictionary = game.stage_sites[0]
	var position: Vector2 = game.StageLayout.position(rock,game.age)
	check(game.StageLayout.position(rock,game.age+3)!=position,"Debris drifts")
	var obstacle: Dictionary = game.stage_shot_contact(position-Vector2(110,0),position+Vector2(110,0))
	check(obstacle.get("kind")=="debris","Debris clips projectile travel")
	flight("Ember Reach")
	var q: Dictionary = game.pilots[0]
	q.p=game.stage_sites[0].p
	q.shield=0
	game.age=7.0
	var hp: float = q.hp
	game.apply_stage_contact(q,.016,true)
	check(q.hp<hp,"An erupting vent damages a pilot")
	flight("Graveyard Grid")
	check(game.StageLayout.solid(game.stage_sites[1],game.age),"Wrecks make solid passage walls")
	flight("Ring Station")
	var wall: Dictionary = game.stage_sites[1]
	check(game.StageLayout.solid(wall,0.0)!=game.StageLayout.solid(wall,1.1),"Ring Station doors rotate")
	flight("Darkside Array")
	q=game.pilots[0]
	q.p=game.stage_sites[0].p
	game.apply_stage_contact(q,.016,true)
	check(game.active_lamps.has(game.stage_sites[0].index),"A fly-through activates a Darkside light")
	flight("Glass Reef")
	position=game.stage_sites[0].p
	game.ore_deposits.clear()
	game.rounds=[{"p":position-Vector2(58,0),"v":Vector2(450,0),"left":1.0,"rail":true,"power":2.0,"color":game.ICE,"pierce":0}]
	game.move_ammo(.12)
	check(game.rounds.size()==2 and game.rounds[0].refracted and game.rounds[0].v.y!=game.rounds[1].v.y,"A prism splits a rail shot into two weaker angles")
	flight("Twin Gates")
	q=game.pilots[0]
	q.p=game.stage_sites[0].p
	game.apply_stage_contact(q,.016,true)
	check(q.p.distance_to(game.stage_sites[1].p)<55,"Twin Gates carry the ship to the corresponding gate")
	flight("Solar Tide")
	position=game.StageLayout.position(game.stage_sites[0],game.age)
	check(game.StageLayout.wind(game.stage_sites,position,game.age)!=Vector2.ZERO,"Solar wind pushes a ship in its band")
	flight("Broken Moon")
	check(game.StageLayout.layout(game.run_map,game.ARENA_SIZE,1)!=game.StageLayout.layout(game.run_map,game.ARENA_SIZE,2),"Broken Moon shifts its gaps each wave")
	flight("Aurora Veil")
	position=game.StageLayout.position(game.stage_sites[0],game.age)
	check(game.StageLayout.in_aurora(game.stage_sites,position,game.age),"The Aurora has active interference bands")

func check_combat_feedback():
	flight("Graveyard Grid",2)
	var lead: Dictionary = game.pilots[0]
	var wing: Dictionary = game.pilots[1]
	var origin: Vector2 = lead.p
	game.stage_sites=[{"kind":"wreck","p":origin+Vector2(55,0),"r":24.0}]
	game.barrier_age=-1.0
	game.ore_deposits.clear()
	target("sentinel",origin+Vector2(105,0))
	var exposed := target("sentinel",origin+Vector2(0,-170))
	exposed.velocity=Vector2(165,0)
	lead.fire=0.0
	game.move_pilot(0,.016)
	check(game.rounds.size()==1 and game.rounds[0].v.x>100 and game.rounds[0].v.y<0,
		"Auto Aim leads an exposed moving enemy past a closer enemy behind cover")
	if not game.rounds.is_empty():
		var hp: float = exposed.hp
		for frame in 23:
			exposed.p+=exposed.velocity*.016
			game.move_ammo(.016)
		check(exposed.hp<hp and game.weapon_traces.any(func(trace): return trace.has("path")),
			"The led rail hits the moving target and leaves a visible impact")
	game.swarm.erase(exposed)
	check(game.automatic_rail_aim(lead,game.rail_reach(lead),0)==Vector2.ZERO,
		"Auto Aim holds fire when every target is behind cover")
	game.ore_deposits=[{"p":origin+Vector2(0,100),"r":24.0,"hp":3}]
	check(game.automatic_rail_aim(lead,game.rail_reach(lead),0)==Vector2.DOWN,
		"Auto Aim falls back to exposed ore ahead of a blocked enemy")

	game.stage_sites.clear()
	game.rounds.clear()
	lead.shield=0.0
	game.dash(0)
	check(game.save_flight(),"Flight can checkpoint during a dash")
	game.restore_flight(game.FlightSave.read(game.settings_path,false))
	lead=game.pilots[0]
	wing=game.pilots[1]
	game.stage_sites.clear()
	var bolt := {"p":origin-Vector2(42,0),"v":Vector2(360,0),"left":1.0,"gold":false}
	var full_cooldown: float = lead.cool
	var wing_cooldown: float = wing.cool
	var lead_hull: float = lead.hp
	game.threats=[bolt.duplicate(),bolt.duplicate()]
	game.move_ammo(.15)
	check(lead.hp==lead_hull and is_equal_approx(lead.cool,full_cooldown*.7) and wing.cool==wing_cooldown,
		"Resuming mid-dash preserves one block reward for the pilot who dodges")
	lead.cool=0.0
	lead.shield=.5
	game.dash(0)
	game.threats=[bolt.duplicate()]
	game.move_ammo(.15)
	check(lead.cool==full_cooldown, "A pre-existing shield absorbs fire without a dodge reward")
	lead.cool=0.0
	lead.shield=0.0
	game.dash(0)
	lead.boost=0.0
	game.threats=[bolt.duplicate()]
	game.move_ammo(.15)
	check(lead.cool==full_cooldown, "Lingering dash protection absorbs fire after the boost reward window")

	var back_decoy := {"p":origin-Vector2(14,0),"left":1.2}
	var front_decoy := {"p":origin-Vector2(25,0),"left":1.2}
	lead.decoy=back_decoy
	wing.decoy=front_decoy
	game.threats=[bolt.duplicate()]
	game.move_ammo(.15)
	check(back_decoy.left==1.2 and is_equal_approx(front_decoy.left,.8),
		"Only the first decoy along the bolt's path intercepts it")

func check_edge_fog():
	flight("Heliopause",2)
	game.stage_sites.clear()
	var lead: Dictionary = game.pilots[0]
	var wing: Dictionary = game.pilots[1]
	var center: Vector2 = game.BATTLEFIELD.get_center()
	var edges := [Vector2(game.ARENA_MIN.x,center.y),Vector2(game.ARENA_MAX.x,center.y),
		Vector2(center.x,game.ARENA_MIN.y),Vector2(center.x,game.ARENA_MAX.y)]
	for edge in edges:
		lead.p=edge
		game.move_pilot(0,.016)
		check(ceili(lead.fog_left)==3,"Entering fog on each edge starts the countdown")
		lead.p=center
		game.move_pilot(0,.016)
		check(lead.fog_left==0.0 and lead.hp==lead.maxhp,"Returning to safety cancels the countdown")
	lead.p=edges[0]
	wing.p=edges[1]
	lead.shield=10.0
	game.move_pilot(0,1.0)
	game.move_pilot(1,.016)
	check(ceili(lead.fog_left)==2 and ceili(wing.fog_left)==3,"Each pilot has an independent countdown")
	game.move_pilot(0,1.0)
	check(ceili(lead.fog_left)==1 and lead.hp>0,"The final second gives the pilot time to return")
	game.move_pilot(0,1.0)
	check(lead.hp==0 and lead.last_hits.back().source=="Boundary fog" and wing.hp>0,
		"Three seconds in fog destroys a shielded ship and records the cause")
	game.update_flight_camera()
	for pilot in game.pilots:
		check(game.combat_screen().has_point(game.world_to_screen(pilot.p)),
			"The local co-op camera fits pilots far apart in the expanded arena")
	var frame: Array = game.flight_network._capture_frame()
	var guest = Deck.instantiate()
	guest.settings_path=game.settings_path.get_basename()+"-guest.cfg"
	guest.online.profile_path=game.online.profile_path.get_basename()+"-guest.cfg"
	root.add_child(guest)
	guest.set_physics_process(false)
	guest.flight_network._apply_frame(frame)
	check(guest.pilots[0].hp==0 and ceili(guest.pilots[1].fog_left)==3
		and guest.weapon_traces.any(func(trace): return trace.get("fog_blast",false)),
		"Guests receive the fog countdown, destroyed hull, and explosion")
	wing.p=center
	game.move_pilot(1,.016)
	guest.flight_network._apply_frame(game.flight_network._capture_frame())
	check(guest.pilots[1].fog_left==0.0,"Returning to safety clears the guest's countdown")
	guest.free()
	flight()
	game.stage_sites.clear()
	game.spawn_timer=100.0
	lead=game.pilots[0]
	lead.p=edges[0]
	lead.fog_left=.01
	game.advance(.016)
	check(lead.hp==0 and game.state=="flight","The last pilot's explosion plays before the results screen")
	for step in 45: game.advance(.016)
	check(game.state=="results" and not game.result_view.won,"Fog can end a solo run")

func check_flight_actions_and_weapons():
	flight()
	game.stage_sites.clear()
	game.ore_deposits.clear()
	var q: Dictionary = game.pilots[0]
	game.fit_module(q,"Afterimage Decoy")
	var start: Vector2 = q.p
	q.a=0.0
	game.dash(0)
	check(q.decoy.p==start and q.decoy.left>0,"Afterimage Decoy leaves a timed lure")
	game.use_flight_action(0,"brake")
	check(q.boost==0 and q.brake>0,"Brake Burst interrupts a dash")
	game.use_flight_action(0,"recall")
	q.p+=Vector2(155,0)
	game.use_flight_action(0,"recall")
	check(q.p==start and q.recall_cool>0,"Recall returns to the active beacon")
	var well: Vector2 = game.gravity_wells()[0]
	q.p=well+Vector2(85,0)
	q.a=PI*.5
	q.cool=0
	game.dash(0)
	check(q.get("sling",{}).get("well")==well and q.boost>.25,"A tangential dash engages a gravity well")
	q.p=start
	q.cool=0
	game.fit_module(q,"Redline")
	game.dash(0)
	check(q.redline>q.boost,"Redline keeps coasting after a faster dash")
	q.boost=0.0
	q.redline=0.0
	q.brake=0.0
	q.fire=0.0
	q.drift_left=.65
	game.fit_module(q,"Drift Shot")
	var fore := target("sentinel",start+Vector2(99,0))
	game.move_pilot(0,0.0)
	check(not game.rounds.is_empty() and game.rounds[0].pierce>=1,"Drift Shot primes a piercing rail")
	game.rounds.clear()
	game.fit_module(q,"Hot Chamber")
	q.heat=5
	q.brake_cool=0.0
	game.use_flight_action(0,"brake")
	check(q.heat==0 and not game.weapon_traces.is_empty(),"Brake can vent a charged Hot Chamber")
	var ore={"p":start+Vector2(39,0),"hp":4,"maxhp":4,"r":18.0}
	game.ore_deposits=[ore]
	game.rounds=[{"p":start,"v":Vector2(320,0),"left":.40,"press":1,"rail":true,"power":1.0,"color":game.ICE,"pierce":0}]
	game.move_ammo(.1)
	check(game.rounds.size()==5 and game.rounds[0].p.x>ore.p.x,"Shard Press sprays chips from the far side of ore")
	game.ore_deposits.clear()
	var far := target("sentinel",start+Vector2(149,15))
	for weapon in ["Magnet Launcher","Return Blade","Scrap Cannon","Cold Snap"]:
		q.hardpoint=weapon
		q.modules[weapon]=1
		q.secondary_clock=0.0
		game.rounds.clear()
		match weapon:
			"Magnet Launcher":
				game.fire_secondary(q,.016)
				check(fore.has("magnet") and far.magnet.p==fore.magnet.p,"Magnet Launcher pulls two enemies toward the same point")
			"Return Blade":
				var previous: float = fore.hp
				game.fire_secondary(q,.016)
				for i in 50: game.move_return_blades(.025)
				check(game.return_blades.is_empty() and fore.hp<previous,"Return Blade damages a target and returns to its pilot")
			"Scrap Cannon":
				var scrap: int = q.wallet
				game.use_flight_action(0,"cannon")
				check(q.wallet==scrap-1 and game.rounds[0].has("splash"),"Scrap Cannon pays once and launches an explosive shell")
			"Cold Snap":
				game.threats=[{"p":start+Vector2(38,0),"v":Vector2(-200,0),"left":2.0,"gold":false}]
				game.fire_secondary(q,.016)
				check(game.threats[0].ice>0,"Cold Snap freezes a nearby projectile")
				game.rounds=[{"p":start,"v":Vector2(320,0),"left":.4,"rail":true,"power":1.0,"color":game.ICE,"pierce":0}]
				game.move_ammo(.15)
				check(game.threats.is_empty() and game.rounds.size()==5,"Rail fire shatters the frozen shot into five shards")
	game.start_exchange()
	q.wallet=600
	for family in game.Catalog.PROTOTYPE_SETS:
		for key in family[2].split("|"):
			game.dock[0].stock=[key]
			game.buy(key)
	check(q.links.has_all(["Thunder Wake","Last Thunder","Last Star"]),"Completing compatible sets installs their signature fusions")

func check_encounters():
	flight()
	game.stage_sites.clear()
	var center: Vector2 = game.pilots[0].p
	for kind in game.Encounters.ELITES:
		game.swarm.clear()
		var boss: Dictionary = game.encounter_director.start(kind,center-Vector2(212,110))
		check(boss.kind==kind and boss.maxhp>0,"Elite can enter flight: "+kind)
		for step in 6: game.move_swarm(.12)
		game.enemy_volley(boss)
		check(boss.timer>0,"Elite completes its attack: "+kind)
	game.swarm.clear()
	var splitter: Dictionary = game.encounter_director.start("splitter",center+Vector2(122,0))
	splitter.hp=0
	game.resolve_hits()
	check(game.swarm.size()==2 and game.swarm[0].kind=="split_half","The Splitter divides on defeat")
	game.swarm[0].hp=0
	game.resolve_hits()
	check(game.swarm[0].fury=="ring","The surviving half changes its attack")
	game.swarm.clear()
	game.run_remix=2
	var warden := target("warden",center+Vector2(160,0))
	check(game.warden_attack(warden)==game.WardenAttack.CHARGE,"A remodeled Warden opens with the selected attack bank")
	game.secret_key=true
	warden.hp=0
	check(not game.resolve_hits() and game.swarm[0].kind=="black_box","The key opens the Black Box instead of ending the run")
	game.swarm[0].hp=0
	check(game.resolve_hits(),"Defeating the Black Box completes the flight")
	var runner: Dictionary = game.encounter_director.start("courier",center+Vector2(240,0))
	var wallet: int = game.pilots[0].wallet
	runner.hp=0
	game.resolve_hits()
	check(game.pilots[0].wallet==wallet+8,"Catching the courier pays the bounty")

func check_enemy_counters():
	flight()
	game.stage_sites.clear()
	var pilot: Dictionary = game.pilots[0]
	var center: Vector2 = pilot.p
	var director = game.encounter_director
	var guard: Dictionary = director.start("bulwark",center+Vector2(120,0))
	guard.face=0.0
	check(director.target_guard(guard,guard.p+Vector2(160,0))<director.target_guard(guard,guard.p-Vector2(160,0)),"The Bulwark is vulnerable from behind")
	var sheltered := target("drone",guard.p-Vector2(50,0))
	check(director.target_guard(sheltered,guard.p+Vector2(160,0))<1,"The Bulwark protects enemies behind it")
	game.swarm.clear()
	var thief := target("thief",center+Vector2(95,0))
	game.salvage=[{"p":thief.p,"used":false}]
	director.move_thief(thief,Vector2.LEFT,.016)
	check(game.salvage[0].used and thief.stolen==1,"Crystal Thief grabs XP it reaches")
	thief.hp=0
	game.resolve_hits()
	check(game.salvage.filter(func(pickup): return not pickup.used).size()==2,"Destroying a Crystal Thief recovers its haul")
	game.swarm.clear()
	var shepherd: Dictionary = director.start("shepherd",center+Vector2(124,0))
	var drone := target("drone",shepherd.p+Vector2(0,39))
	game.enemy_volley(shepherd)
	check(drone.has("magnet"),"The Shepherd directs nearby drones into the pilot's path")
	game.swarm.clear()
	var latch := target("latch",center+Vector2(15,0))
	game.move_swarm(.016)
	check(latch.get("attached_to",-1)==0,"Latch Drone attaches on contact")
	game.dash(0)
	check(not latch.has("attached_to"),"A dash dislodges the Latch Drone")
	game.swarm.clear()
	game.threats.clear()
	var mirror: Dictionary = director.start("mirror",center+Vector2(90,0))
	game.rounds=[{"p":center,"v":Vector2(500,0),"left":.5,"rail":true,"spread":3,"pierce":1,"power":1.0,"color":game.GOLD}]
	game.move_ammo(.19)
	game.enemy_volley(mirror)
	check(mirror.get("echo_spread",0)==3 and game.threats.size()==3,"Mirror Mite echoes the shape of the shot that hit it")
	game.swarm.clear()
	var anchor: Dictionary = director.start("anchor",center+Vector2(85,0))
	game.swarm[1].p=center-Vector2(85,0)
	pilot.shield=0.0
	var hull: float=pilot.hp
	game.move_swarm(.016)
	check(pilot.hp<hull,"The Anchor Pair tether damages a crossing pilot")
	anchor.hp=0
	game.resolve_hits()
	check(director.find_partner(game.swarm[0],"anchor").is_empty(),"Destroying an anchor breaks the tether")
	game.swarm.clear()
	for spot in [Vector2(100,80),Vector2(125,80),Vector2(116,104)]: target("assembler",center+spot)
	game.move_swarm(.016)
	game.resolve_hits()
	check(game.swarm.size()==1 and game.swarm[0].kind=="assembled","Three small Assemblers fuse into a larger attacker")
	game.swarm.clear()
	var pod: Dictionary = director.start("ambush",center+Vector2(125,0))
	game.enemy_volley(pod)
	check(game.swarm.filter(func(enemy): return enemy.kind=="drone").size()==4,"Ambush Pod releases a drone swarm")
	game.swarm.clear()
	var switchback: Dictionary = director.start("switchback",center+Vector2(130,0))
	game.age=switchback.birth+1.1
	game.move_swarm(.016)
	check(switchback.turn_soon,"Switchback announces its timed heading change")
	game.swarm.clear()
	director.start("flagship",center+Vector2(145,0))
	check(game.swarm.filter(func(enemy): return enemy.kind=="escort").size()==3,"Flagship brings three orbiting escorts")
	game.swarm.clear()
	var lighthouse: Dictionary = director.start("lighthouse",center+Vector2(134,0))
	game.enemy_volley(lighthouse)
	for child in game.swarm:
		if child.kind=="mirror_panel": child.hp=0
	director.sweep_light(lighthouse,.05)
	check(lighthouse.sweep>0 and not lighthouse.sweep_active,"Breaking reflectors disables the Lighthouse's sweep")
	game.swarm.clear()
	director.start("salvager",center+Vector2(155,0))
	check(game.swarm.filter(func(enemy): return enemy.kind=="wreck_panel").size()==3,"The Salvager tows destructible shield panels")
	game.swarm.clear()
	var furnace: Dictionary = director.start("furnace",center+Vector2(180,0))
	var closed: float=director.target_guard(furnace,center)
	furnace.p=furnace.vents[0]
	game.move_swarm(.016)
	check(director.target_guard(furnace,center)>closed,"A heat vent opens the Furnace's armor")
	game.swarm.clear()
	game.threats.clear()
	var horizon: Dictionary=director.start("horizon",center+Vector2(165,0))
	game.enemy_volley(horizon)
	check(game.threats.any(func(shot): return shot.v.y<0) and game.threats.any(func(shot): return shot.v.y>0),"The Horizon fires from both broadsides")
	game.swarm.clear()
	var beacon: Dictionary=director.start("false_dock",center+Vector2(165,0))
	var disguised: float=director.target_guard(beacon,center)
	game.age=beacon.open_after
	check(director.target_guard(beacon,center)>disguised,"The dock decoy opens into a vulnerable ship")
	game.swarm.clear()
	var weak: Dictionary=director.start("weak_point",center+Vector2(181,0))
	var outward: Vector2=Vector2(weak.p).direction_to(game.Encounters.weak_point(weak,game.age))*150
	check(director.target_guard(weak,weak.p+outward)>director.target_guard(weak,weak.p-outward),"The lit rotating weak point takes more damage")
	var courier: Dictionary=director.start("courier",center+Vector2(181,0))
	for i in 3: director.jump_courier(courier,Vector2.LEFT)
	check(courier.escaped and courier.jumps==3,"The Payday Courier escapes on its third jump")

func check_contracts_and_crew():
	flight("Heliopause",2)
	game.stage_sites.clear()
	var lead: Dictionary = game.pilots[0]
	var wing: Dictionary = game.pilots[1]
	game.start_contract(5)
	var tug: Dictionary = game.contract.objects[0]
	tug.p=tug.destination
	game.contract_director.tick(.016)
	check(game.contract.progress==1,"Tug Escort finishes when the tug reaches its destination")
	game.start_contract(6)
	game.contract_director.hit(game.contract.objects[1],1)
	check(game.contract.progress==0,"Out-of-order nodes reset the lock")
	for node in game.contract.objects: game.contract_director.hit(node,1)
	check(game.contract.progress==3,"Relay nodes respond to ordered hits")
	game.start_contract(7)
	wing.shield=0.0
	game.damage(wing,1.0,"Test shot")
	game.settle_contract()
	check(game.contract.failed and not game.contract.awarded,"Damage fails Clean Flight")
	game.start_contract(8)
	lead.p=game.contract.objects[0].p
	game.contract_director.tick(.016)
	lead.p=game.contract.objects[1].p
	game.contract_director.tick(.016)
	check(game.contract.progress==1,"Carrying the cargo to the drop point completes Jettison Job")
	game.start_contract(9)
	lead.p=game.BATTLEFIELD.end-Vector2.ONE*20
	wing.p=lead.p
	check(game.signal_strength()=="Radio signal: Faint","Signal Hunt gives a visual hint at long range")
	lead.p=game.contract.objects[0].p
	check(game.signal_strength()=="Radio signal: Very strong","Signal Hunt gives a stronger hint near the cache")
	game.contract_director.tick(.016)
	check(game.contract.progress==1,"The signal cache can be recovered")
	game.start_contract(10)
	var mark: Dictionary = game.swarm.back()
	game.hit_target(mark,mark.hp,.1,lead.p,game.contract.weapon,0)
	game.resolve_hits()
	check(game.contract.progress==1,"Bounty Mark checks the named weapon")
	game.start_contract(11)
	for pod in game.contract.objects:
		lead.p=pod.p
		game.contract_director.tick(0.0)
	check(game.contract.progress==3,"All three escape pods can be rescued")
	game.start_contract(12)
	game.contract_director.hit(game.contract.objects[0],9.0)
	game.settle_contract()
	check(game.contract.failed and not game.contract.awarded,"A destroyed antenna forfeits the contract")
	game.contract_pick="evac"
	game.start_contract(13)
	check(game.contract.kind=="evac" and game.contract.reward=="reroll","The second dock contract trades scrap for a module reroll")
	game.next_dock=420
	game.last_call=true
	game.begin_round()
	check(game.contract.kind=="last_call" and game.next_dock==430 and game.planned_round()==14,"Last Call extends its wave and preserves numbering")
	game.start_contract(16)
	lead.p=game.contract.objects[0].p
	wing.p=game.contract.objects[1].p
	game.contract_director.tick(4.0)
	check(game.contract.progress==4.0,"Split Relays requires both pilots in position")
	var center: Vector2 = game.ARENA_SIZE*.5
	lead.p=center+Vector2(-64,0)
	wing.p=center+Vector2(64,0)
	var cross_enemy := target("sentinel",center)
	cross_enemy.hp=20
	game.hit_target(cross_enemy,1.0,.11,lead.p,"Rail",0)
	game.hit_target(cross_enemy,1.0,.11,wing.p,"Rail",1)
	var crossed_health: float = cross_enemy.hp
	game.hit_target(cross_enemy,1.0,.11,lead.p,"Rail",0)
	check(crossed_health-cross_enemy.hp>1.5,"Opposite-side crossfire arms the next hit")
	game.use_flight_action(0,"ping")
	check(not game.pilot_pings.is_empty() or cross_enemy.has("ping"),"A pilot can signal a location or target")
	for keycode in [KEY_0,KEY_KP_0]:
		wing.ping_cool=0.0
		var ping_key := InputEventKey.new()
		ping_key.keycode=keycode
		ping_key.pressed=true
		game._input(ping_key)
		check(wing.ping_cool>0.0,"Both number-row and numpad zero signal as Pilot 2")
	lead.a=0.0
	wing.p=center+Vector2(0,-64)
	wing.a=PI*.5
	game.record_tandem_dash(lead,0)
	game.record_tandem_dash(wing,1)
	check(not lead.has("tandem") and not wing.has("tandem"),"Crossing dash paths trigger one tandem shockwave")
	wing.p=center
	lead.p=center+Vector2(-38,16)
	lead.shield=1.0
	wing.shield=0.0
	var covered_health: float = wing.hp
	game.threats=[{"p":center+Vector2(-75,0),"v":Vector2(280,0),"left":2.0,"gold":false}]
	game.move_ammo(.33)
	check(wing.hp==covered_health and game.threats.is_empty(),"Cover Formation intercepts incoming fire for the wingmate")
	game.fit_module(wing,"Wing Guard")
	lead.shield=0.0
	game.damage(lead,1.0)
	check(wing.shield>.35,"Wing Guard responds to damage on the other pilot")
	game.fit_module(wing,"Wing Salvage")
	var ore={"p":center+Vector2(90,0),"hp":1,"maxhp":1,"r":17.0}
	game.ore_deposits=[ore]
	var marked_health: float = cross_enemy.hp
	game.hit_target(ore,1.0,.11,lead.p,"Rail",0)
	game.resolve_hits()
	check(cross_enemy.hp<marked_health,"Wing Salvage pulses when the other pilot breaks ore")
	wing.hp=0
	wing.p=lead.p+Vector2(23,0)
	game.use_flight_action(0,"brake")
	check(lead.towing,"Brake can take a nearby downed wingmate in tow")
	var enemy := target("sentinel",wing.p+Vector2(30,0))
	var previous: Vector2 = enemy.p
	game.use_flight_action(1,"ping")
	check(enemy.p.distance_squared_to(wing.p)>previous.distance_squared_to(wing.p),"A downed pilot can clear space with a distress pulse")
	game.use_flight_action(0,"brake")
	check(not lead.towing,"The same control releases the tow")
	game.fit_module(wing,"Wing Rescue")
	var wing_wallet: int = wing.wallet
	wing.p=lead.p
	wing.revive=1.99
	game.move_pilot(1,.02)
	check(wing.hp>0 and wing.wallet>wing_wallet,"Wing Rescue rewards a completed revive")
	game.start_exchange()
	lead.wallet=40
	wing.wallet=40
	var recovery: float=lead.recovery
	game.exchange_services.update(0,"pledge","")
	game.exchange_services.update(1,"pledge","")
	check(game.crew_stash==0 and lead.recovery<recovery,"Two pledges fund a shared crew upgrade")
	game.dock[0].stock=["Glass lens"]
	game.dock[1].stock=[]
	game.exchange_services.update(0,"gift","Glass lens")
	check(game.dock[1].stock==["Glass lens"] and game.dock[0].stock.is_empty(),"The receiving pilot gets the gifted offer")
	game.buy("Glass lens",1)
	var power: float=wing.power
	game.exchange_services.update(1,"trade","Glass lens")
	check(not wing.cargo.has("Glass lens") and wing.power<power,"Trade-in removes the equipment and its effect")
	game.exchange_services.update(0,"loan","")
	check(lead.scrap_debt==6,"An Exchange loan increases the wallet and creates debt")
	game.exchange_services.update(0,"wish","Wake battery")
	check("Wake battery" in lead.wishlist,"Wishlist selections belong to their pilot")
	game.exchange_services.update(0,"order","Thunder express")
	game.next_dock+=game.wave_length()
	game.start_exchange()
	check(game.dock[0].stock.any(func(key):return game.GOODS.has(key) and game.GOODS[key].size()>3 and game.GOODS[key][3]=="Thunder express"),"A custom order appears at the following dock")
	wing.hp=1
	game.start_exchange()
	check(not game.dock[1].get("discount_item","").is_empty(),"A critically damaged pilot gets one discounted offer")

func check_objectives_near_fog():
	flight("Graveyard Grid")
	var point: Vector2=game.ARENA_MIN+Vector2.ONE*20
	game.pilots[0].p=point
	for number in [3,5,6,8,9,11,12]:
		game.start_contract(number)
		if game.contract.has("site"):
			check(game.BATTLEFIELD.has_point(game.contract.site),"The relay spawns inside the safe battlefield")
		for objective in game.contract.get("objects",[]):
			check(game.BATTLEFIELD.has_point(objective.p),"Contract objectives spawn inside the safe battlefield")
	game.start_contract(11)
	var pods: Array=game.contract.objects
	check(pods[0].p.distance_to(pods[1].p)>30.0 and pods[1].p.distance_to(pods[2].p)>30.0,
		"Escape pods have separate approach paths near the corner")
	game.contract_director.tick(5.0)
	check(not game.contract.get("failed",false),"Pods drift inward when the crew starts near the upper fog")
	game.spawn_ore_deposit()
	check(game.BATTLEFIELD.grow(-16).has_point(game.ore_deposits.back().p),"Ore starts far enough inside the fog for its drops")
	game.age=14.99
	game.advance(.02)
	check(game.salvage.any(func(pickup): return pickup.get("repair",false) and game.BATTLEFIELD.has_point(pickup.p)),
		"The repair cache spawns in reach of a pilot near the fog")

func check_modes_and_archive():
	flight()
	game.mode_screen(4,true)
	game.hangar()
	var quick_flight: Button = game.buttons.filter(func(button): return button.text=="Quick Flight")[0]
	quick_flight.pressed.emit()
	check(game.state=="crew" and game.selected_mode=="Quick Flight","The hangar opens solo Quick Flight setup directly")
	# Follow named player actions, not visual list indices; adding a Locker button must not choose Back.
	var choose=game.buttons.filter(func(b):return b.text=="Choose difficulty")
	check(choose.size()==1,"Outfit screen exposes the solo difficulty action")
	if choose.size()==1:choose[0].pressed.emit()
	check(game.state=="difficulty" and game.difficulty_crew==1,"The Quick Flight shortcut opens setup for one pilot")
	var launch=game.buttons.filter(func(b):return b.get_meta("launch_flight",false))
	check(launch.size()==1,"Quick Flight exposes the real danger launch action")
	if launch.size()==1:launch[0].pressed.emit()
	var protect=game.buttons.filter(func(b):return b.text=="Back to difficulty")
	var replace=game.buttons.filter(func(b):return b.text=="Start new flight")
	check(game.state=="difficulty" and protect.size()==1 and replace.size()==1,"Quick Flight protects an existing save")
	if replace.size()==1:replace[0].pressed.emit()
	check(game.next_dock==22 and game.boss_start_time()==176 and game.warden_max_hull()<game.warden_hull(),"Quick Flight shortens waves and the boss")
	flight("Heliopause",1,"Endless Wake")
	game.age=606.2
	game.boss_arrived=true
	game.start_endless()
	game.begin_round()
	check(game.active_round==20 and game.next_dock>game.age and game.endless_started,"Endless Wake starts new survival waves after the boss")
	game.spawn_timer=0
	game.advance(.016)
	check(not game.swarm.is_empty(),"Regular enemy spawns resume after the Endless Wake Warden")
	flight("Heliopause",1,"Boss Circuit")
	game.advance(.016)
	check(game.swarm.any(func(enemy): return enemy.kind=="lighthouse"),"Boss Circuit begins with its first encounter immediately")
	for enemy in game.swarm: enemy.hp=0
	game.advance(.016)
	check(game.state=="upgrade" and game.circuit_step==1,"Boss Circuit pauses for one module between fights")
	flight("Heliopause",1,"Daily Flight")
	var daily_map: String=game.run_map
	var daily_seed: int=game.run_seed
	game.next_dock=60
	game.start_exchange()
	var stock: Array=game.dock[0].stock.duplicate()
	game.rng.randi()
	flight("Ember Reach",1,"Daily Flight")
	game.next_dock=60
	game.start_exchange()
	check(game.run_map==daily_map and game.run_seed==daily_seed and game.dock[0].stock==stock,"The daily seed fixes the map and early offers")
	game.mode_screen(2,false)
	game.pick_mode("Draft Flight")
	game.launch(2)
	for q in game.pilots:
		check(q.rig in game.draft_pool[0] and q.track in game.draft_pool[1] and q.hardpoint in game.draft_pool[2],"Draft Flight limits all three loadout choices to its pool")
	flight("Heliopause",1,"Route Map")
	var routes: Array=game.route_options(2)
	game.queued_route=1
	game.next_dock=60
	game.begin_round()
	check(game.run_map==routes[1] and game.ore_deposits.size()==2,"The salvage branch changes the arena and puts a second ore deposit in play")
	flight("Heliopause",1,"Blackout Run")
	game.hazard_clock=0
	game.advance_environment(.02)
	check(not game.environment_warnings.is_empty(),"Blackout Run telegraphs hazards at ordinary danger")
	flight("Heliopause",1,"Bounty Board")
	check(game.pilots[0].rig=="Moth" and game.contract.kind=="tug","Bounty Board applies its preset ship and contract")
	flight("Heliopause",1,"Test Range")
	check(game.swarm.size()==3 and not game.save_flight(),"The Test Range spawns practice targets without using the active save")
	flight()
	var code: String=game.FlightModes.share_code(game.run_seed,game.run_map,game.run_danger,game.run_remix,game.launch_loadouts)
	var parsed: Dictionary=game.FlightModes.parse_code(code,game.MAPS,game.CREW,game.PATHS,game.HARDPOINTS)
	check(parsed.get("seed",-1)==game.run_seed and parsed.get("loadouts",[])==game.launch_loadouts,"A shared code preserves the seed and crew equipment")
	var lead: Dictionary=game.pilots[0]
	game.age=1.0
	game.archive.capture()
	game.age=1.5
	game.archive.capture()
	check(game.archive.save_clip(),"The flight recorder saves its recent frames")
	game.archive.open_replay(0,false)
	check(game.state=="replay" and game.replay_frame.ships.size()==1,"The saved clip can be played back")
	game.resume()
	game.archive.collect_transmission(0)
	lead.mastery=3
	lead.shield=0.0
	game.damage(lead,.5,"Test hazard","▲")
	game.finish(true)
	check(game.archive.profile.mastery.has("Scout") and game.archive.profile.trophies.has("First solo clear"),"A successful hull trial unlocks its blueprint and trophies")
	check(game.archive.result_record.last_hits[0].source=="Test hazard","Damage report preserves the source and order of hits")
	check(game.archive.profile.transmissions.has(0) and not game.archive.profile.log.is_empty(),"The archive persists messages and flight results")
	game.archive.choose_paint("paint","Copper")
	game.archive.choose_paint("trail","Tangerine")
	if not parsed.is_empty():
		game.seed_source=parsed
		flight("Heliopause",1,"Seeded Flight")
		check(game.ghost_route.size()>=2,"Repeating a seeded flight loads the previous best route")
		check(game.equipment_available("Survey beacon",0),"A learned hull blueprint enters the next Exchange pool")
		check(game.pilots[0].paint==game.PilotArchive.PAINTS.Copper[0] and game.pilots[0].trail==game.PilotArchive.TRAILS.Tangerine[0],"Milestone cosmetics apply to the next launch")

func run_checks():
	game=Deck.instantiate()
	game.settings_path="user://expansion-test-%d.cfg" % OS.get_process_id()
	game.online.profile_path="user://expansion-online-test-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.set_physics_process(false)
	game.sound=false
	game.music=false
	check_stages()
	check_combat_feedback()
	check_edge_fog()
	check_flight_actions_and_weapons()
	check_encounters()
	check_enemy_counters()
	check_contracts_and_crew()
	check_objectives_near_fog()
	check_modes_and_archive()
	for file in [game.settings_path,game.online.profile_path,game.archive.clip_path()]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	game.FlightSave.remove(game.settings_path,false)
	print("Expansion regression checks: ", "PASS" if failures==0 else "%d failed" % failures)
	quit(0 if failures==0 else 1)
