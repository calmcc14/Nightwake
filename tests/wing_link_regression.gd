extends SceneTree
## Real FlightGame activation, fifteen linked effects, two-seat shop and regressions.
const Deck=preload("res://FlightDeck.tscn")
var g
var checks:=0
var failed:=0
var q: Dictionary
var ally: Dictionary

func _initialize(): call_deferred("run")

func ck(ok: bool, why: String):
	checks+=1
	if not ok:
		failed+=1
		push_error(why)

func shot(pos: Vector2) -> Dictionary: return {"p":pos,"v":Vector2.ZERO,"left":1.0,"gold":false}

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://wing-link-%d.cfg"%OS.get_process_id()
	root.add_child(deck)
	g.set_physics_process(false)
	g.sound=false
	g.music=false
	g.launch(2)
	q=g.pilots[0]
	ally=g.pilots[1]
	var C=g.Collection
	var pieces={}
	for key in g.GOODS:
		var cat: String=C.category(key,g.GOODS)
		if not pieces.has(cat): pieces[cat]=[]
		pieces[cat].append(key)
	g.stage_sites.clear()
	g.contract={}
	for name_key in C.PETS:
		var stat: String=C.PETS[name_key][0]
		var gear: Array=pieces[stat]
		ck(gear.size()>=2,name_key+" has at least two real catalog parts")
		q.pet=name_key
		q.cargo={gear[0]:2}
		g.refresh_fittings(q)
		var same: Dictionary=C.wing_link_progress(q,g.GOODS,gear[0])
		ck(not q.wing_link and same.preview_count==1 and not same.will_activate,"No duplicate exploit: "+name_key)
		var offer: Dictionary=C.wing_link_progress(q,g.GOODS,gear[1])
		ck(offer.will_activate and offer.preview_count==2 and not offer.ability.is_empty(),"Distinct offer previews "+name_key)
		q.cargo[gear[1]]=1
		g.refresh_fittings(q)
		ck(q.wing_link and C.wing_link_progress(q,g.GOODS).active,"Two stocked pieces activate "+name_key)
		q.hp=4.0
		q.maxhp=8.0
		q.p=Vector2(42,39)
		q.a=0.0
		q.shield=0.0
		q.cool=2.0
		q.wallet=5
		q.fire=1.0
		ally.maxhp=8.0
		ally.hp=1.0
		ally.p=q.p+Vector2(0,80)
		g.swarm.clear()
		g.ore_deposits.clear()
		g.salvage.clear()
		g.rounds.clear()
		g.threats.clear()
		g.weapon_traces.clear()
		var p: Vector2=q.p
		var buddy: Array=[name_key,stat,true,0]
		match stat:
			"dash_lance":
				q.cool=0.0
				g.dash(0)
				var beams: Array=g.weapon_traces.filter(func(v): return v.has("path"))
				ck(beams.size()>=2 and beams[1].path[-1].x<beams[1].path[0].x,"Streakfox rear beam faces away")
			"crystal_burst":
				q.pet_charge=3
				var gem={"p":p+Vector2(120,0),"used":false}
				var tx={"p":p+Vector2(130,0),"used":false,"transmission":1}
				g.salvage=[{"p":p,"used":false},gem,tx]
				g.collect(0.0)
				ck(q.pet_charge==0 and is_equal_approx(p.distance_to(gem.p),56) and is_equal_approx(p.distance_to(tx.p),130),"Geode Pup pulls only ordinary crystals on fourth pickup")
			"reprisal":
				g.threats=[shot(p),shot(p+Vector2(25,0)),shot(p+Vector2(80,0))]
				g.damage(q)
				ck(g.rounds.size()==10 and g.threats.filter(func(b): return b.left>0).size()==1 and g.threats[2].left>0,"Bristleback clears two nearest bullets on survivable hit")
				q.shield=0.0
				q.hp=4.0
				g.rounds.clear()
				g.threats=[shot(p),shot(p+Vector2(30,0)),shot(p+Vector2(54,0)),shot(p+Vector2(87,0))]
				g.move_ammo(.016)
				ck(q.hp<4.0 and g.threats.size()==1 and g.threats[0].p==p+Vector2(87,0),"Triggering impact does not consume either Bristleback clear")
			_:
				var e: Dictionary=g.spawn_enemy("drone")
				var e2: Dictionary=g.spawn_enemy("drone")
				e.p=p+Vector2(90,0)
				e2.p=p+Vector2(110,20)
				e.hp=100.0
				e2.hp=100.0
				g.threats=[shot(p+Vector2(25,0)),shot(p+Vector2(50,0))]
				g.salvage=[{"p":p+Vector2(265,0),"used":false}]
				ck(g.companion_action(q,0,buddy,p),"Actual linked activation: "+name_key)
				match stat:
					"power": ck(g.rounds.size()==2 and g.rounds[1].power==1.5 and g.rounds[1].v.y>0,"Emberling targets second enemy")
					"rate": ck(is_equal_approx(q.fire,.75),"Tickbird advances next rail")
					"reach": ck(is_equal_approx(q.pet_reach_until-g.age,3.4),"Farwatch window length")
					"pierce": ck(g.rounds.size()==1 and g.rounds[0].pierce==3,"Needlebug gets fourth potential target")
					"spread": ck(g.rounds.size()==5 and abs(g.rounds[0].v.angle())>.25,"Fanfin fires outer lanes")
					"hull":
						ck(ally.hp==2 and q.hp==4,"Mender prioritizes wounded ally")
						ally.hp=0
						g.companion_action(q,0,buddy,p)
						ck(q.hp==5.5 and ally.hp==0,"Mender solo alternative cannot revive")
					"pull": ck(p.distance_to(g.salvage[0].p)<120,"Magpie gathers outer ring")
					"speed": ck(is_equal_approx(q.shield,.35),"Comet Kit protects sprint")
					"recovery": ck(is_equal_approx(q.cool,.75),"Windup recharge")
					"blade": ck(e.hp<100.0,"Scissorling reaches the target outside old radius")
					"shield": ck(q.shield>=.8 and g.threats[0].left==0 and g.threats[1].left>0,"Shellback clears exactly nearest shot")
					"income":
						ck(q.wallet==7,"Coin Mite helps low wallet")
						q.wallet=8
						g.companion_action(q,0,buddy,p)
						ck(q.wallet==9,"Coin Mite stops bonus at cap")
		q.cargo.erase(gear[0])
		g.refresh_fittings(q)
		ck(not q.wing_link,"Selling an entire distinct part deactivates "+name_key)
	q.pet="Mender"
	q.cargo={"Ballast plate":1,"Ghost plating":1,"Patch drone":1}
	g.refresh_fittings(q)
	q.hp=4.0
	ally.hp=1.0
	g.companion_action(q,0,["Patch drone","hull",false,0],q.p)
	ck(q.hp==5.0 and ally.hp==1,"Matching category never powers a drone instead of the pet")
	for mode in ["Daily Flight","Seeded Flight","Bounty Board"]:
		g.run_mode=mode
		g.refresh_fittings(q)
		ck(not q.wing_link,"Wing Link disabled in "+mode)
	g.run_mode="Standard"
	q.pet=""
	q.cargo={"Ballast plate":1}
	q.pet_owned=[]
	q.unlocked_pets=["Mender","Tickbird"]
	q.wallet=100
	g.refresh_fittings(q)
	g.start_exchange()
	g.dock[0].stock=["Mender"]
	g.show_shop()
	var offer_btn=g.buttons.filter(func(b): return b.get_meta("dock_action",[])==[0,"buy","Mender"])[0]
	ck("Wing Link: 1/2" in offer_btn.tooltip_text,"Real normal shop pet offer previews links")
	g.buy("Mender",0)
	var paid:int=q.collection_stats.purchases
	ck(q.pet=="Mender" and q.wallet==88 and paid==1,"Real paid pet adoption counts")
	g.dock[0].stock=["Tickbird"]
	g.buy("Tickbird",0)
	g.dock[0].stock=["Mender"]
	g.buy("Mender",0)
	ck(q.wallet==80 and int(q.collection_stats.purchases)==paid+1,"Reequipping an owned pet is free and not another purchase")
	g.dock[0].stock=["Ghost plating"]
	q.collection_items=["Ghost plating"]
	g.show_shop()
	offer_btn=g.buttons.filter(func(b): return b.get_meta("dock_action",[])==[0,"buy","Ghost plating"])[0]
	ck("ACTIVATES WING LINK" in offer_btn.tooltip_text,"Real shop matching gear identifies activation")
	g.buy("Ghost plating")
	ck(q.wing_link,"Normal transaction refreshes Wing Link")
	g.trade_in("Ghost plating",0)
	ck(not q.wing_link,"Real trade disables the link")
	var mastery: String=""
	for key in g.GOODS:
		if g.GOODS[key].size()>3 and g.GOODS[key][3]=="Anvil citadel": mastery=key;break
	ally.blueprints=[]
	ally.collection_items=[]
	ally.cargo={}
	ally.wallet=200
	g.dock[0].stock=[mastery,"Sunspike","Glass lens"]
	g.dock[1].stock=[]
	var legal: Array=g.exchange_services.gift_choices(0,1)
	ck("Glass lens" in legal and mastery not in legal and "Sunspike" not in legal,"No gift of locked mastery OR Collection gear")
	g.dock[1].stock=[mastery,"Sunspike"]
	g.buy(mastery,1)
	g.buy("Sunspike",1)
	ck(ally.cargo.is_empty() and ally.wallet==200,"Restored/old gift stock cannot bypass recipient eligibility")
	ally.blueprints=["Anvil"]
	ally.collection_items=["Sunspike"]
	g.buy(mastery,1)
	g.buy("Sunspike",1)
	ck(ally.cargo.has(mastery) and ally.cargo.has("Sunspike"),"Earned gear still installs normally")
	g.FlightSave.remove(g.settings_path,false)
	print("Wing Link: ",checks-failed,"/",checks," checks passed")
	quit(1 if failed else 0)
