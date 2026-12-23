extends SceneTree
const Scene = preload("res://FlightGame.tscn")
var game
var failed := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, name_key: String):
	if not ok:
		push_error(name_key)
		failed+=1

# Use the real restock path with a deterministic stream, independent of the
# random flight seed. Of four offer slots, preferred gear can occupy several.
func ordinary_roll_has(key: String) -> bool:
	var saved_seed: int=game.rng.seed
	var saved_state: int=game.rng.state
	var offered := false
	game.rng.seed=20261223
	for roll in 2048:
		game.restock(0)
		if key in game.dock[0].stock:
			offered=true
			break
	game.rng.seed=saved_seed
	game.rng.state=saved_state
	return offered

func run():
	game=Scene.instantiate()
	game.settings_path="user://collection-qa.cfg"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var C = game.Collection
	check(C.PETS.size()==C.STATS.size() and C.ACHIEVEMENTS.size()==36,"Collection has a pet for each category and 36 achievements")
	var represented: Array = []
	var rewards: Dictionary = {}
	for pet in C.PETS:
		represented.append(C.PETS[pet][0])
	for category in C.STATS:
		check(represented.count(category)==1,"Exactly one pet for "+category)
	for row in C.ACHIEVEMENTS:
		var key: String = C.reward_key(row[4],row[5])
		check(not rewards.has(key),"Each achievement gives a distinct reward")
		rewards[key]=true
	check(game.available_maps().size()==10 and not "Firefly" in game.cart_hulls(),"Preserve ten existing maps and gate new hulls")
	game.launch(1)
	var q: Dictionary = game.pilots[0]
	check(not game.equipment_available("Relay drone",0),"Achievement item locked before earning")
	for gear in game.GOODS:
		var fitted: Array = C.fittings({gear:1},game.GOODS)
		check(fitted.size()==1,"A visible ship fitting exists for "+gear)
		check(C.fittings({gear:2},game.GOODS)!=fitted,"Second copy adds to the fitting "+gear)
	game.start_exchange()
	q.wallet=105
	game.dock[0].stock=["Patch drone","Suture bot","Escort drone","Guardian drone","Survey drone","Queen uplink","Relay drone","Glass lens"]
	game.buy("Relay drone")
	check(not q.cargo.has("Relay drone"), "Cannot buy locked gear, even in restored stock")
	for key in ["Patch drone","Suture bot","Escort drone","Guardian drone","Survey drone","Queen uplink","Glass lens"]:
		game.buy(key)
	check(q.cargo.size()==7 and q.fittings.size()==7 and q.companions.size()==6,"Real purchases install fittings and six independent companions")
	var point: Vector2 = q.p
	var target: Dictionary = game.spawn_enemy("drone")
	target.p=point+Vector2(65,0)
	target.hp=100.0
	game.salvage=[{"p":point+Vector2(140,0),"used":false}]
	q.hp=1
	game.age=20
	game.update_companions(0)
	check(q.hp>=3 and q.shield>=.8 and q.pet_rate_until>game.age,"Repair and defense drones work")
	check(game.rounds.size()==3 and game.salvage[0].p.distance_to(point)<18,"Queen fires a fan; Survey retrieves crystals")
	game.trade_in("Patch drone",0)
	check(q.companions.size()==5 and q.fittings.size()==6 and not q.companion_due.has("Patch drone:0"),"Selling removes art and drone")
	check(game.save_flight(),"Checkpoint saved")
	var checkpoint: Dictionary = game.FlightSave.read(game.settings_path,false)
	check(not checkpoint.is_empty(),"Read saved checkpoint")
	game.restore_flight(checkpoint)
	q=game.pilots[0]
	check(q.companions.size()==5 and q.fittings.size()==6,"Save restores fittings and drone state")
	# A normal Exchange offer installs an optical support drone and its visible fitting.
	game.start_exchange()
	q.wallet=100
	check(ordinary_roll_has("Lens drone"),"Lens drone appears in the ordinary roll")
	game.dock[0].stock=["Lens drone"]
	game.show_shop()
	var lens_button: Button=game.buttons.filter(func(b): return b.get_meta("dock_action",[])==[0,"buy","Lens drone"])[0]
	check(lens_button.icon!=null,"Lens drone uses optical artwork")
	var before_wallet:int=q.wallet
	var price:int=game.price_for("Lens drone",0)
	var before_reach:float=game.rail_reach(q)
	lens_button.pressed.emit()
	check(q.wallet==before_wallet-price and q.cargo.get("Lens drone",0)==1 and q.companions.any(func(b):return b[0]=="Lens drone"),"Buying deploys real optical companion")
	game.age=float(q.companion_due["Lens drone:0"])
	game.update_companions(0)
	check(is_equal_approx(game.rail_reach(q),before_reach+55.0),"Drone boosts rail reach by 55")
	q.pet_reach_until=game.age+3.4
	q.companion_due["Lens drone:0"]=game.age
	game.update_companions(0)
	check(is_equal_approx(q.pet_reach_until,game.age+3.4),"Drone does not truncate a longer pet boost")
	game.dock[0].stock=["Lens drone"]
	game.buy("Lens drone")
	check(not is_equal_approx(q.companion_due["Lens drone:0"],q.companion_due["Lens drone:1"]),"Paired drones stagger their pulses")
	check(game.save_flight(),"New drone checkpoint writes")
	game.restore_flight(game.FlightSave.read(game.settings_path,false))
	q=game.pilots[0]
	check(q.cargo.get("Lens drone",0)==2 and q.companions.filter(func(b):return b[0]=="Lens drone").size()==2,"Drone copies survive checkpoint")
	game.trade_in("Lens drone",0)
	game.trade_in("Lens drone",0)
	check(not q.cargo.has("Lens drone") and not q.companion_due.has("Lens drone:0") and not q.companion_due.has("Lens drone:1"),"Trade removes both companions")
	# A slower but safer dash build changes real movement speed and dash protection.
	check(ordinary_roll_has("Anchor plating"),"Anchor plating rolls normally")
	q.wallet=100
	game.dock[0].stock=["Anchor plating"]
	game.show_shop()
	var anchor_button: Button=game.buttons.filter(func(b):return b.get_meta("dock_action",[])==[0,"buy","Anchor plating"])[0]
	check(anchor_button.icon!=null and C.category("Anchor plating",game.GOODS)=="shield","Anchor has shield artwork/fitting")
	var base_speed: float=q.speed
	var base_shield: float=q.get("dash_shield",0.0)
	var anchor_price: int=game.price_for("Anchor plating",0)
	anchor_button.pressed.emit()
	check(q.wallet==100-anchor_price and q.cargo.get("Anchor plating",0)==1 and is_equal_approx(q.speed,base_speed*.94) and is_equal_approx(q.get("dash_shield",0.0),base_shield+.30),"Anchor purchase changes both stats and charges once")
	game.dock[0].stock=["Anchor plating"]
	game.buy("Anchor plating")
	game.dock[0].stock=["Anchor plating"]
	game.buy("Anchor plating")
	check(q.cargo.get("Anchor plating",0)==2 and is_equal_approx(q.speed,base_speed*.94*.94) and is_equal_approx(q.get("dash_shield",0.0),base_shield+.60),"Two copies stack, third is rejected")
	check(game.save_flight(),"Anchor checkpoint writes")
	var cold=Scene.instantiate()
	cold.settings_path=game.settings_path
	root.add_child(cold)
	cold.set_process(false)
	cold.set_physics_process(false)
	cold.restore_flight(cold.FlightSave.read(cold.settings_path,false))
	var restored: Dictionary=cold.pilots[0]
	check(restored.cargo.get("Anchor plating",0)==2 and is_equal_approx(restored.speed,base_speed*.94*.94) and is_equal_approx(restored.get("dash_shield",0.0),base_shield+.60),"Fresh scene restores exact Anchor tradeoff")
	cold.queue_free()
	game.leave_exchange(0)
	q.cool=0.0
	q.shield=0.0
	game.dash(0)
	check(game.state=="flight" and is_equal_approx(q.shield,.38+base_shield+.60),"Actual flight dash gains extra protection")
	game.start_exchange()
	game.trade_in("Anchor plating",0)
	game.trade_in("Anchor plating",0)
	check(not q.cargo.has("Anchor plating") and is_equal_approx(q.speed,base_speed) and is_equal_approx(q.get("dash_shield",0.0),base_shield),"Trade-in reverses both benefits and penalty")
	# Siphon coil makes a harvesting build earn more in exchange for slower rail fire.
	check(ordinary_roll_has("Siphon coil"),"Siphon coil rolls in ordinary shops")
	q.wallet=100
	game.dock[0].stock=["Siphon coil"]
	game.show_shop()
	var siphon_button: Button=game.buttons.filter(func(b):return b.get_meta("dock_action",[])==[0,"buy","Siphon coil"])[0]
	check(siphon_button.icon!=null and C.category("Siphon coil",game.GOODS)=="income","Siphon has income art and fitting")
	var base_rate: float=q.rate
	var base_income: int=q.income
	var siphon_price: int=game.price_for("Siphon coil",0)
	siphon_button.pressed.emit()
	check(q.wallet==100-siphon_price and q.cargo.get("Siphon coil",0)==1 and is_equal_approx(q.rate,base_rate*1.15) and q.income==base_income+2,"Purchase changes both income and fire interval")
	game.dock[0].stock=["Siphon coil"]
	game.buy("Siphon coil")
	game.dock[0].stock=["Siphon coil"]
	game.buy("Siphon coil")
	check(q.cargo.get("Siphon coil",0)==2 and is_equal_approx(q.rate,base_rate*1.15*1.15) and q.income==base_income+4,"Two copies stack and a third is rejected")
	check(game.save_flight(),"Siphon checkpoint writes")
	var siphon_cold=Scene.instantiate()
	siphon_cold.settings_path=game.settings_path
	root.add_child(siphon_cold)
	siphon_cold.set_process(false)
	siphon_cold.set_physics_process(false)
	siphon_cold.restore_flight(siphon_cold.FlightSave.read(siphon_cold.settings_path,false))
	var restored_siphon: Dictionary=siphon_cold.pilots[0]
	check(restored_siphon.cargo.get("Siphon coil",0)==2 and is_equal_approx(restored_siphon.rate,base_rate*1.15*1.15) and restored_siphon.income==base_income+4,"Fresh scene restores both Siphon effects")
	siphon_cold.queue_free()
	game.leave_exchange(0)
	q.fraction=0
	var earned_before: int=q.wallet
	game.salvage=[{"p":q.p,"used":false},{"p":q.p,"used":false},{"p":q.p,"used":false},{"p":q.p,"used":false}]
	game.collect(0.016)
	check(game.state=="flight" and q.wallet==earned_before+4 and q.fraction==0,"Four collected crystals pay four scrap at the existing income cap")
	game.start_exchange()
	game.trade_in("Siphon coil",0)
	game.trade_in("Siphon coil",0)
	check(not q.cargo.has("Siphon coil") and is_equal_approx(q.rate,base_rate) and q.income==base_income,"Selling both copies restores income and rail interval")
	# Concentric iris focuses short rail lanes; two copies punch through two additional ships.
	check(ordinary_roll_has("Focusing iris"),"Focusing iris rolls in the ordinary Exchange")
	q.wallet=100
	game.dock[0].stock=["Focusing iris"]
	game.show_shop()
	var iris_button: Button=game.buttons.filter(func(b):return b.get_meta("dock_action",[])==[0,"buy","Focusing iris"])[0]
	check(iris_button.icon!=null and C.category("Focusing iris",game.GOODS)=="pierce","Iris has piercing artwork and a visible fitting category")
	var base_pierce:int=q.get("pierce",0)
	var iris_reach:float=q.reach
	var iris_price:int=game.price_for("Focusing iris",0)
	var iris_fit:int=q.fittings.size()
	iris_button.pressed.emit()
	check(q.wallet==100-iris_price and q.cargo.get("Focusing iris",0)==1 and q.pierce==base_pierce+1 and is_equal_approx(q.reach,iris_reach-30) and q.fittings.size()==iris_fit+1,"Iris purchase charges once, fits and applies both effects")
	for copy in 2:
		game.dock[0].stock=["Focusing iris"]
		game.buy("Focusing iris")
	check(q.cargo.get("Focusing iris",0)==2 and q.pierce==base_pierce+2 and is_equal_approx(q.reach,iris_reach-60),"Two copies stack, third rejected")
	check(game.save_flight(),"Iris checkpoint writes")
	var iris_cold=Scene.instantiate()
	iris_cold.settings_path=game.settings_path
	root.add_child(iris_cold)
	iris_cold.set_process(false)
	iris_cold.set_physics_process(false)
	iris_cold.restore_flight(iris_cold.FlightSave.read(iris_cold.settings_path,false))
	var restored_iris:Dictionary=iris_cold.pilots[0]
	check(restored_iris.cargo.get("Focusing iris",0)==2 and restored_iris.pierce==base_pierce+2 and is_equal_approx(restored_iris.reach,iris_reach-60),"Fresh scene restores exact iris tradeoff")
	iris_cold.queue_free()
	game.leave_exchange(0)
	game.swarm.clear()
	game.ore_deposits.clear()
	game.rounds.clear()
	game.stage_sites=[]
	game.contract={}
	game.auto_aim=true
	q.p=Vector2(600,600)
	q.a=0.0
	q.fire=0.0
	q.pet_reach_until=0.0
	var iris_target:Dictionary=game.spawn_enemy("drone")
	iris_target.p=q.p+Vector2(65,0)
	iris_target.velocity=Vector2.ZERO
	game.move_pilot(0,0.016)
	var rails:Array=game.rounds.filter(func(shot):return shot.get("rail",false))
	check(not rails.is_empty() and rails[0].pierce==base_pierce+2 and is_equal_approx(rails[0].left,(game.rail_reach(q)-game.RAIL_MUZZLE)/game.RAIL_SPEED),"Actual fired rail gains pierce and loses range")
	game.start_exchange()
	game.trade_in("Focusing iris",0)
	game.trade_in("Focusing iris",0)
	check(not q.cargo.has("Focusing iris") and q.pierce==base_pierce and is_equal_approx(q.reach,iris_reach),"Trading both copies restores pierce and reach")
	# The interceptor reacts only to live threats near the actual owning craft.
	check(ordinary_roll_has("Interdictor drone"),"Interdictor is offered in ordinary stock")
	q.wallet=100
	game.dock[0].stock=["Interdictor drone"]
	game.show_shop()
	var intercept_button: Button=game.buttons.filter(func(b): return b.get_meta("dock_action",[])==[0,"buy","Interdictor drone"])[0]
	var intercept_price:int=game.price_for("Interdictor drone",0)
	check(intercept_button.icon!=null and C.category("Interdictor drone",game.GOODS)=="shield","Interdictor has defensive icon and fitting")
	intercept_button.pressed.emit()
	check(q.wallet==100-intercept_price and q.cargo.get("Interdictor drone",0)==1 and q.companions.any(func(b):return b[0]=="Interdictor drone" and b[1]=="intercept"),"Real purchase deploys interceptor only")
	game.age=float(q.companion_due["Interdictor drone:0"])
	for key in q.companion_due:
		if key!="Interdictor drone:0":q.companion_due[key]=game.age+100
	game.threats=[{"p":q.p+Vector2(140,0),"left":3.0},{"p":q.p,"left":0.0}]
	var ready_at:float=q.companion_due["Interdictor drone:0"]
	game.update_companions(0)
	check(q.companion_due["Interdictor drone:0"]==ready_at and game.threats[0].left==3.0,"No live nearby threat does not waste charge")
	game.threats.append_array([{"p":q.p+Vector2(30,0),"left":3.0},{"p":q.p+Vector2(50,0),"left":3.0},{"p":q.p+Vector2(90,0),"left":3.0}])
	var shield_before:float=q.shield
	game.update_companions(0)
	check(game.threats[2].left==0 and game.threats[3].left==0 and game.threats[4].left==3 and game.threats[0].left==3,"Only two nearest live enemy shots are intercepted within owner radius")
	check(q.shield==shield_before and is_equal_approx(q.companion_due["Interdictor drone:0"],game.age+7.5),"Interception adds no shield and starts 7.5 second recharge")
	game.update_companions(0)
	check(game.threats[4].left==3,"Recharge prevents repeated same-frame interception")
	game.threats.clear()
	game.dock[0].stock=["Interdictor drone"]
	game.buy("Interdictor drone")
	check(q.cargo.get("Interdictor drone",0)==2 and not is_equal_approx(q.companion_due["Interdictor drone:0"],q.companion_due["Interdictor drone:1"]),"Two interceptors stagger their cooldowns")
	game.save_flight()
	game.restore_flight(game.FlightSave.read(game.settings_path,false))
	q=game.pilots[0]
	check(q.cargo.get("Interdictor drone",0)==2 and q.companions.filter(func(b):return b[0]=="Interdictor drone").size()==2 and q.companion_due.has("Interdictor drone:1"),"Checkpoint restores both interceptors and cooldown keys")
	game.trade_in("Interdictor drone",0)
	game.trade_in("Interdictor drone",0)
	check(not q.cargo.has("Interdictor drone") and not q.companions.any(func(b):return b[0]=="Interdictor drone") and not q.companion_due.has("Interdictor drone:0"),"Selling removes interceptor and cooldown")
	# Cryo drone freezes instead of erasing shots; spent and already frozen bullets are ignored.
	check(ordinary_roll_has("Cryo drone"),"Cryo drone appears in ordinary stock")
	q.wallet=100
	game.dock[0].stock=["Cryo drone"]
	game.show_shop()
	var cryo: Button=game.buttons.filter(func(b):return b.get_meta("dock_action",[])==[0,"buy","Cryo drone"])[0]
	check(cryo.icon!=null and C.category("Cryo drone",game.GOODS)=="shield","Cryo drone has icon and Shield fitting")
	var cryo_price:int=game.price_for("Cryo drone",0)
	cryo.pressed.emit()
	check(q.wallet==100-cryo_price and q.cargo.get("Cryo drone",0)==1 and q.companions.any(func(b):return b[0]=="Cryo drone"),"Cryo purchase deploys companion")
	game.age=float(q.companion_due["Cryo drone:0"])
	for key in q.companion_due:
		if key!="Cryo drone:0":q.companion_due[key]=game.age+100
	game.threats=[{"p":q.p+Vector2(140,0),"left":3.0},{"p":q.p,"left":0.0},{"p":q.p+Vector2(5,0),"left":3.0,"ice":1.0}]
	game.update_companions(0)
	check(is_equal_approx(q.companion_due["Cryo drone:0"],game.age),"No eligible threat does not consume charge")
	for n in [20,40,60,100]:
		game.threats.append({"p":q.p+Vector2(n,0),"left":3.0})
	game.update_companions(0)
	check(game.threats[3].ice==2.0 and game.threats[4].ice==2.0 and game.threats[5].ice==2.0 and not game.threats[6].has("ice"),"Three nearest live shots freeze; fourth remains active")
	check(game.threats[2].ice==1.0 and game.threats[3].left==3.0 and is_equal_approx(q.companion_due["Cryo drone:0"],game.age+8.0),"Existing ice preserved; shot lifetime unchanged; recharge 8s")
	game.threats.clear()
	game.dock[0].stock=["Cryo drone"]
	game.buy("Cryo drone")
	check(q.cargo.get("Cryo drone",0)==2 and not is_equal_approx(q.companion_due["Cryo drone:0"],q.companion_due["Cryo drone:1"]),"Cryo drones stagger pulses")
	game.save_flight()
	game.restore_flight(game.FlightSave.read(game.settings_path,false))
	q=game.pilots[0]
	check(q.cargo.get("Cryo drone",0)==2 and q.companion_due.has("Cryo drone:1"),"Cryo drones and cooldowns survive checkpoint")
	game.trade_in("Cryo drone",0)
	game.trade_in("Cryo drone",0)
	check(not q.cargo.has("Cryo drone") and not q.companion_due.has("Cryo drone:0"),"Selling clears Cryo drone")
	game.kills=350
	game.score=3400
	game.best_chain=25
	game.active_round=20
	game.age=610
	game.contracts_cleared=5
	game.clean_contracts=1
	q.collection_stats={"purchases":25,"dashes":150,"crystals":250,"hits":20,"revives":0}
	game.finish(true)
	check(game.archive.has_unlock("pet","Mender") and game.archive.has_unlock("hull","Firefly"),"First completed run unlocks a pet and earned hull")
	check("Frostline" in game.available_maps() and "Cinder Vault" in game.available_maps(),"Both maps can be earned and selected")
	check(game.archive.has_unlock("item","Relay drone") and game.archive.has_unlock("paint","Deep Space"),"Achievement rewards include usable gear and paint")
	var progress: int = game.archive.profile.totals.kills
	game.finish(true)
	check(game.archive.profile.totals.kills==progress,"Result cannot award progress twice")
	for page in 5: game.archive.show("Achievements",page)
	for page in 3: game.archive.show("Pets",page)
	for page in 3: game.archive.show("Paint shop",page)
	game.archive.show("Legacy trophies")
	game.archive.pet_pilot=1
	game.archive.equip_pet("Coin Mite",1)
	game.archive.pet_pilot=2
	game.archive.equip_pet("Shellback",2)
	game.archive.pet_pilot=3
	game.archive.equip_pet("Mender",0)
	game.archive.pet_pilot=0
	game.archive.equip_pet("Emberling",0)
	game.archive.equip_pet("Bristleback",0)
	check(game.archive.equipped_pet(0)=="Bristleback","Per-pilot selection can change to a different earned pet")
	game.archive.equip_pet("Never unlocked",0)
	check(game.archive.equipped_pet(0)=="Bristleback","Unknown pet cannot be equipped")
	game.selected_map="Frostline"
	game.set_local_hull(0,"Firefly")
	game.launch(4)
	check(game.pilots[0].rig=="Firefly" and game.pilots[0].get("pet")=="Bristleback" and game.pilots[3].get("pet")=="Mender","Four-player loadouts get their own pets and new hull")
	check(game.equipment_available("Relay drone",0),"Unlocked item joins the shop pool")
	game.start_exchange()
	var trader: Dictionary = game.pilots[0]
	var wing_pet: String = game.pilots[1].get("pet","")
	var other_wallet: int = game.pilots[1].wallet
	trader.wallet=1
	var pet_offers: Array = game.dock[0].stock.filter(func(key): return C.PETS.has(key))
	check(pet_offers.size()==1 and game.dock[0].stock.size()==4,"The first eligible roll mixes a pet into the four normal offers")
	check(not game.buttons.any(func(b): return b.get_meta("dock_action",[])==[0,"service","pets"]),"There is no separate Pets shelf")
	trader.unlocked_pets.erase("Shellback")
	game.dock[0].stock=["Glass lens","Emberling","Shellback"]
	game.show_shop()
	game.flight_network.dock_action("buy","Emberling",0)
	check(trader.wallet==1 and trader.pet=="Bristleback","Insufficient funds cannot buy pets")
	trader.wallet=30
	game.flight_network.dock_action("buy","Shellback",0)
	check(trader.wallet==30 and trader.pet=="Bristleback","Locked pets cannot be bought by bypassing the UI")
	game.dock[0].stock.erase("Shellback")
	game.flight_network.dock_action("buy","Scissorling",0)
	check(trader.wallet==30 and trader.pet=="Bristleback","Unlocked pets cannot be bought when absent from this roll")
	game.show_shop()
	var buy_button: Button = game.buttons.filter(func(b): return b.get_meta("dock_action",[])==[0,"buy","Emberling"])[0]
	check(buy_button.icon!=null and buy_button.text.contains("PET"),"Mixed offer uses an icon and the normal stock button")
	buy_button.pressed.emit()
	check(trader.wallet==22 and trader.pet=="Emberling" and trader.companions[0][0]=="Emberling","Buying through regular stock spends scrap and equips immediately")
	check("Emberling" not in game.dock[0].stock and "Glass lens" in game.dock[0].stock,"Pet purchase removes only its stock offer")
	check(game.pilots[1].get("pet","")==wing_pet and game.pilots[1].wallet==other_wallet,"Another pilot's pet and wallet are unaffected")
	game.dock[0].stock.append("Bristleback")
	game.flight_network.dock_action("buy","Bristleback",0)
	game.dock[0].stock.append("Emberling")
	game.flight_network.dock_action("buy","Emberling",0)
	check(trader.wallet==22 and trader.pet=="Emberling","Owned pets appearing as stock can be re-equipped free")
	var shop_save: Dictionary = game.FlightSave.read(game.settings_path,false)
	shop_save.dock[0].service="pets"
	game.restore_flight(shop_save)
	check(not game.dock[0].has("service"),"Old pet shelf checkpoints reopen in regular stock")
	check(game.pilots[0].pet=="Emberling" and game.pet_price("Bristleback",0)==0,"Shop purchases persist on resume")
	check(game.archive.equipped_pet(0)=="Bristleback","Shop purchases do not replace the archive choice")
	game.dock[0].stock.append("Bristleback")
	game.dock[0].ready=true
	game.flight_network.dock_action("buy","Bristleback",0)
	check(game.pilots[0].pet=="Emberling","Readied pilots cannot change pets")
	check(game.stage_sites.any(func(site): return site.kind=="prism") and game.stage_sites.any(func(site): return site.kind=="tide"),"Frostline combines prisms and wind bands")
	game.selected_map="Cinder Vault"
	game.launch(1)
	check(game.stage_sites.any(func(site): return site.kind=="wreck") and game.stage_sites.any(func(site): return site.kind=="vent"),"Cinder Vault has walls and lava vents")
	q=game.pilots[0]
	q.shield=0
	game.damage(q,.5)
	check(game.rounds.size()>=10,"Reprisal pet fires after hull damage")
	game.archive.equip_pet("Geode Pup",0)
	game.hangar()
	game.launch(1)
	q=game.pilots[0]
	for i in 4: game.salvage.append({"p":q.p,"used":false})
	check(game.collect(.016) and q.pet_charge==0 and q.collection_stats.crystals==4,"Crystal pet pulses on the fourth real pickup")
	game.archive.equip_pet("Streakfox",0)
	game.hangar()
	game.launch(1)
	game.weapon_traces.clear()
	game.dash(0)
	check(game.weapon_traces.any(func(trace):return trace.has("path")), "Dash pet fires a lance on a real dash")
	game.selected_mode="Daily Flight"
	game.launch(1)
	check(not game.pilots[0].has("pet") and not game.equipment_available("Relay drone",0),"Daily competition ignores account boosts")
	game.start_exchange()
	check(not game.dock[0].stock.any(func(key): return C.PETS.has(key)), "Daily flight stock contains no pets")
	check(not game.equipment_available("Lens drone",0) and not game.equipment_available("Anchor plating",0) and not game.equipment_available("Siphon coil",0) and not game.equipment_available("Focusing iris",0),"Legacy fixed daily pool unchanged")
	for fixed_mode in ["Daily Flight","Seeded Flight","Bounty Board",game.ChallengeCards.MODE]:
		game.run_mode=fixed_mode
		check(not game.equipment_available("Focusing iris",0),"Fixed competition excludes Focusing iris: "+fixed_mode)
		check(not game.equipment_available("Interdictor drone",0),"Fixed competition excludes Interdictor: "+fixed_mode)
		check(not game.equipment_available("Cryo drone",0),"Fixed competition excludes Cryo drone: "+fixed_mode)
	game.run_mode="Daily Flight"
	var reloaded = Scene.instantiate()
	reloaded.settings_path=game.settings_path
	root.add_child(reloaded)
	check(reloaded.archive.equipped_pet(0)=="Streakfox" and reloaded.archive.has_unlock("map","Frostline") and reloaded.archive.profile.totals.kills==progress,"Achievements, map rewards and equipment persist after restart")
	game.queue_free()
	reloaded.queue_free()
	await process_frame
	print("Collection regression: %d failures"%failed)
	quit(failed)
