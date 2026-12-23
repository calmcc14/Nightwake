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
	deck.queue_free()
	await process_frame
	print("Ship card flight effects: ",checks-failed,"/",checks," passed")
	quit(1 if failed else 0)
