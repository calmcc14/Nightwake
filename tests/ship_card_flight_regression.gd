extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const FS=preload("res://scripts/flight_save.gd")
var g
var checks:=0
var failed:=0

func ck(ok:bool,msg:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(msg)

func _initialize(): call_deferred("run")

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://ship-cards-flight-%d.cfg"%OS.get_process_id()
	root.add_child(deck)
	await process_frame
	g.set_physics_process(false);g.set_process(false)
	for card in ["Scout","Anvil","Needle","Moth"]:
		ck(g.ship_cards.award(0,"setup0-"+card,card),"Fixture awards real owned card")
		ck(g.ship_cards.award(1,"setup1-"+card,card),"Fixture awards seat 2 real owned card")
	ck(g.ship_cards.redeem(1),"Complete set exchanges into permanent badge")
	ck(g.ship_cards.award(1,"moth-again","Moth") and g.ship_cards.equip(1,["Moth"]),"Seat 2 re-earns and equips Moth")
	ck(g.ship_cards.equip(0,["Scout","Anvil","Needle"]),"Seat 1 equips three cards")
	g.rig="Scout";g.wing_rig="Moth";g.tracks[0]="Railgunner";g.tracks[1]="Skirmisher"
	g.selected_mode="Quick Flight";g.launch(2)
	var a: Dictionary=g.pilots[0];var b: Dictionary=g.pilots[1]
	ck(a.reach==g.CREW.Scout[1]+65+20 and a.hp==g.CREW.Scout[0]+1 and a.maxhp==a.hp and a.speed==g.CREW.Scout[2]+10,"Three equipped cards change actual rails, hull, speed")
	ck(b.pull==g.CREW.Moth[6]+20+10 and b.hp==g.CREW.Moth[0],"Only seat 2 benefits from Moth and badge")
	ck(not g.run_card_token.is_empty() and g.run_mission_day==Time.get_date_string_from_system(true),"Fresh eligible run has unique token and UTC day")
	var original: Dictionary=FS.read(g.settings_path,false)
	var token: String=g.run_card_token
	ck(original.run_card_token==token and original.run_mission_day==g.run_mission_day,"Atomic checkpoint includes mission date and token")
	ck(g.ship_cards.equip(0,[]) and g.ship_cards.equip(1,[]),"Menu binder changed independently for fixture")
	g.restore_flight(original)
	ck(g.pilots[0].hp==a.hp and g.pilots[0].reach==a.reach and g.pilots[1].pull==b.pull,"Resume retains original run perks without stacking or recalculation")
	ck(g.run_card_token==token,"Resume preserves original award identity")
	g.score=600
	for seat in g.pilots.size():
		for i in 20: g.salvage.append({"p":g.pilots[seat].p,"used":false})
	g.collect(.016)
	g.finish(false)
	ck(g.ship_cards.snapshot(0).credits==0 and g.ship_cards.snapshot(1).credits==0,"Abandoned flight cannot award mission credits even if progress met")
	ck(g.ship_cards.snapshot(0).counts.Scout==1 and not g.result_view.get("earned_ship_cards",[]).size(),"Aborted run with crew alive earns no card")
	g.restore_flight(original)
	g.score=600
	for seat in g.pilots.size():
		for i in 20: g.salvage.append({"p":g.pilots[seat].p,"used":false})
	g.collect(.016)
	g.age=175.99;g.next_dock=198.0
	g.advance(.02)
	ck(g.boss_arrived and g.swarm.any(func(e):return e.kind=="warden"),"Actual Quick Flight timetable spawns Warden")
	for e in g.swarm:
		if e.kind=="warden": e.hp=0
	g.advance(.016)
	ck(g.state=="results" and g.result_view.won,"Actual Warden defeat finishes the flight")
	ck(g.ship_cards.snapshot(0).counts.Scout==2 and g.ship_cards.snapshot(1).counts.Moth==2,"Both local seats receive their flown card once")
	ck(g.result_view.earned_ship_cards==["P1: Scout","P2: Moth"],"Results identify real successful card grants")
	ck(g.ship_cards.snapshot(0).credits==3 and g.ship_cards.snapshot(1).credits==3,"Real qualifying flight completes today's per-seat mission once")
	ck(g.result_view.mission_rewards==["P1","P2"],"Result identifies both daily mission credits")
	g.finish(true)
	ck(g.ship_cards.snapshot(0).counts.Scout==2,"Repeated finish cannot mint duplicate")
	g.restore_flight(original)
	g.age=175.99;g.next_dock=198.0
	g.advance(.02)
	for e in g.swarm:
		if e.kind=="warden":e.hp=0
	g.advance(.016)
	ck(g.ship_cards.snapshot(0).counts.Scout==2 and g.ship_cards.snapshot(1).counts.Moth==2 and g.result_view.earned_ship_cards.is_empty(),"Replayed checkpoint cannot mint a duplicate")
	ck(g.ship_cards.snapshot(0).credits==3 and g.ship_cards.snapshot(1).credits==3,"Replayed checkpoint cannot repeat mission credits")
	ck(g.ship_cards.equip(0,["Scout","Anvil","Needle"]),"Re-equip seat 1 for fixed-mode checks")
	g.selected_mode="Test Range";g.launch(1)
	ck(g.run_card_token.is_empty() and g.pilots[0].hp==g.CREW.Scout[0] and g.pilots[0].reach==g.CREW.Scout[1]+65,"Practice is unaffected by earned perks")
	g.selected_mode="Challenge Cards";g.selected_challenge="slipstream";g.launch(1)
	ck(g.run_card_token.is_empty() and g.pilots[0].hp==g.CREW.Scout[0] and g.pilots[0].reach==g.CREW.Scout[1]+65,"Fixed Challenge Card is unaffected by collection perks")
	g.selected_mode="Quick Flight";g.launch(1)
	ck(g.run_card_token!=token and not g.run_card_token.is_empty(),"Another legitimate flight gets fresh unique award identity")
	var legacy: Dictionary=FS.read(g.settings_path,false)
	legacy.erase("run_card_token");legacy.erase("run_mission_day")
	g.restore_flight(legacy)
	ck(g.run_card_token.is_empty() and g.run_mission_day.is_empty(),"Legacy checkpoint without new fields restores with safe empty entitlement")
	# Both badge sets remain independent, and new effects apply to real run mechanics.
	ck(g.ship_cards.redeem(0),"Founder set can still be redeemed independently")
	for key in ["Interceptor","Firefly","Bastion"]:
		ck(g.ship_cards.award(0,"new-set-"+key,key),"Fixture owns Veteran hull card")
	ck(g.ship_cards.redeem(0,"veteran"),"Veteran set redeems separately")
	for key in ["Interceptor","Firefly","Bastion"]:
		ck(g.ship_cards.award(0,"new-equip-"+key,key),"New hull card can be collected again")
	ck(g.ship_cards.equip(0,["Interceptor","Firefly","Bastion"]),"Equip all three Veteran cards, both badges remain passive")
	g.best=1000
	for key in ["Firefly","Bastion"]: g.archive.profile.unlocks[g.Collection.reward_key("hull",key)]=true
	g.rig="Interceptor";g.wing_rig="Firefly";g.extra_rigs[0]="Bastion"
	g.selected_mode="Quick Flight";g.launch(3)
	var veteran: Dictionary=g.pilots[0]
	ck(veteran.rig=="Interceptor" and g.pilots[1].rig=="Firefly" and g.pilots[2].rig=="Bastion","All three new hulls launch with actual selected kits")
	ck(veteran.ship_card_badge and veteran.ship_card_veteran_badge and veteran.pull==g.CREW.Interceptor[6]+10 and is_equal_approx(veteran.power,g.CREW.Interceptor[4]+.5),"Both permanent badges modify actual stats independently")
	ck(is_equal_approx(g.rail_interval(veteran),g.CREW.Interceptor[3]*.92),"Interceptor card affects actual rail firing interval")
	veteran.shield=0;veteran.cool=0;g.dash(0)
	ck(is_equal_approx(veteran.cool,g.CREW.Interceptor[7]-.20) and is_equal_approx(veteran.shield,.58),"Firefly and Bastion cards affect actual dash cooldown and protection")
	veteran.boost=0;veteran.fire=0;g.rounds.clear()
	var enemy: Dictionary=g.spawn_enemy("training_dummy")
	enemy.p=veteran.p+Vector2(100,0);enemy.hp=20.0;enemy.maxhp=20.0
	g.move_pilot(0,.016)
	var shots: Array=g.rounds.filter(func(shot):return shot.get("rail",false) and shot.pilot==0)
	ck(not shots.is_empty() and is_equal_approx(float(shots[0].power),1.5),"Veteran badge sends fractional damage through actual rail projectile")
	g.move_ammo(.25)
	ck(is_equal_approx(float(enemy.hp),18.5),"Actual rail impact removes 1.5 hull without integer truncation")
	ck(g.save_flight(),"Save Veteran flight checkpoint")
	var new_checkpoint: Dictionary=FS.read(g.settings_path,false)
	ck(g.ship_cards.equip(0,[]),"Change binder while flight is saved")
	g.restore_flight(new_checkpoint)
	var restored: Dictionary=g.pilots[0]
	ck(restored.ship_cards_equipped==["Interceptor","Firefly","Bastion"] and restored.ship_card_veteran_badge and is_equal_approx(restored.power,1.5) and is_equal_approx(restored.dash_shield,.2),"Restored Veteran checkpoint retains exact perks without reapplying")
	var before_veteran: Dictionary=g.ship_cards.snapshot(0).counts
	var before_firefly: Dictionary=g.ship_cards.snapshot(1).counts
	var before_bastion: Dictionary=g.ship_cards.snapshot(2).counts
	g.age=175.99;g.next_dock=198.0
	g.advance(.02)
	for e in g.swarm:
		if e.kind=="warden": e.hp=0
	g.advance(.016)
	ck(g.state=="results" and g.result_view.won,"New hull flight genuinely wins Warden encounter")
	ck(g.ship_cards.snapshot(0).counts.Interceptor==before_veteran.Interceptor+1 and g.ship_cards.snapshot(1).counts.Firefly==before_firefly.Firefly+1 and g.ship_cards.snapshot(2).counts.Bastion==before_bastion.Bastion+1,"Every new flown hull awards matching card only to its local seat")
	g.rig="Scout";g.selected_mode="Test Range";g.launch(1)
	ck(g.run_card_token.is_empty() and g.pilots[0].power==g.CREW.Scout[4] and g.pilots[0].pull==g.CREW.Scout[6],"Both permanent badges excluded in practice")
	deck.queue_free()
	await process_frame
	print("Ship card flight effects: ",checks-failed,"/",checks," passed")
	quit(1 if failed else 0)
