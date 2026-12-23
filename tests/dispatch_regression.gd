extends SceneTree
## Plays through the shipped FlightDeck, using a private settings file.
const DECK := preload("res://FlightDeck.tscn")
var errors := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, detail: String):
	if not ok:
		errors+=1
		push_error(detail)

func run():
	var display = DECK.instantiate()
	var g = display.get_node("GameViewport/FlightGame")
	g.settings_path="user://dispatch-%s.cfg"%OS.get_process_id()
	root.add_child(display)
	g.set_physics_process(false)
	g.sound=false
	g.music=false
	g.launch(2)
	g.age=29.99
	g.advance(.016)
	check(g.state=="shop" and g.planned_round()==2,"First wave reaches dispatch shop")
	g.flight_network.dock_action("contract","",0)
	check(g.dock[0].get("dispatch")=="circuit","Pilot 1 can select Slipstream Circuit")
	g.flight_network.dock_action("leave","",0)
	g.flight_network.dock_action("leave","",1)
	check(g.contract.get("kind")=="circuit","Dock choice starts the flight course")
	var gates: Array=g.contract.objects
	g.pilots[0].p=gates[1].p
	g.pilots[1].p=gates[1].p
	g.contract_director.tick(.01)
	check(g.contract.progress==0,"Skipping a gate never counts")
	for k in 4:
		g.pilots[k%2].p=gates[k].p
		g.contract_director.tick(.02)
		check(g.contract.progress==k+1,"Wingmates can alternate gates")
	var rolls: int = g.pilots[1].get("bonus_rerolls",0)
	g.settle_contract()
	g.settle_contract()
	check(g.pilots[1].bonus_rerolls==rolls+1,"Flight course pays out once")
	g.age=59.99
	g.advance(.02)
	check(g.state=="shop","Finishing the course returns to the shop")
	g.next_dock=150
	g.flight_network.dock_action("contract","",0)
	g.flight_network.dock_action("contract","",0)
	g.pilots[0].wallet=3
	g.pilots[1].hp=0
	g.flight_network.dock_action("service","rescue:1",0)
	check(g.pilots[1].hp==0 and g.pilots[0].wallet==3,"Tow service enforces price")
	g.pilots[0].wallet=10
	g.flight_network.dock_action("service","rescue:1",0)
	g.flight_network.dock_action("service","rescue:1",0)
	check(g.pilots[1].hp==2 and g.pilots[0].wallet==6,"One valid tow costs four, restores two hull, and cannot double-charge")
	g.flight_network.dock_action("leave","",0)
	g.flight_network.dock_action("leave","",1)
	check(g.contract.kind=="survey","Deep Survey starts from the second dispatch choice")
	var sites: Array=g.contract.objects
	g.pilots[0].p=sites[0].p
	g.pilots[1].p=sites[0].p
	g.contract_director.tick(.6)
	check(is_equal_approx(sites[0].charge,.6),"A stacked crew does not double-charge a field")
	g.pilots[0].p=sites[1].p
	g.pilots[1].p=sites[2].p
	g.pilots[1].hp=0
	g.contract_director.tick(.7)
	check(is_equal_approx(sites[0].charge,.6) and is_equal_approx(sites[1].charge,.7) and sites[2].charge==0,"Scans retain progress; downed ships cannot scan")
	g.save_flight()
	var data: Dictionary=g.FlightSave.read(g.settings_path,false)
	check(data.get("contract",{})==g.contract,"Checkpoint retains scan state")
	g.pilots[1].hp=2
	g.contract_director.tick(1.25)
	check(g.contract.progress==2,"Separate fields can complete simultaneously")
	g.pilots[0].p=sites[0].p
	g.contract_director.tick(.7)
	check(g.contract.progress==3,"Crew can return to finish an interrupted scan")
	# Finish survey and reach the next optional dispatch via the real dock.
	g.age=149.99
	g.advance(.02)
	check(g.state=="shop","Survey returns to the dock")
	g.next_dock=240
	for i in 3: g.flight_network.dock_action("contract","",0)
	check(g.dock[0].get("dispatch")=="capacitors","Third dispatch offers Capacitor Burst")
	g.flight_network.dock_action("leave","",0)
	g.flight_network.dock_action("leave","",1)
	check(g.contract.kind=="capacitors" and g.contract.goal==3,"Capacitor contract starts via dock")
	var caps: Array=g.contract.objects
	g.pilots[0].p=caps[0].p
	g.pilots[1].p=caps[0].p
	g.contract_director.tick(10)
	check(g.contract.progress==0,"Standing or stacking inside does not charge a capacitor")
	g.pilots[0].cool=1
	g.dash(0)
	check(g.contract.progress==0,"A cooldown-rejected dash never counts")
	g.pilots[0].cool=0
	g.dash(0)
	check(g.contract.progress==1 and caps[0].used,"Actual dash activates exactly one ring")
	g.pilots[1].cool=0
	g.dash(1)
	check(g.contract.progress==1,"Second pilot cannot charge used ring again")
	g.save_flight()
	var saved: Dictionary=g.FlightSave.read(g.settings_path,false)
	check(saved.contract==g.contract,"Checkpoint saves consumed capacitor")
	g.pilots[1].p=caps[1].p
	g.pilots[1].hp=0
	g.pilots[1].cool=0
	g.dash(1)
	check(g.contract.progress==1,"Downed pilot cannot fire capacitor")
	g.pilots[1].hp=2
	g.dash(1)
	g.pilots[0].p=caps[2].p
	g.pilots[0].cool=0
	g.dash(0)
	check(g.contract.progress==3,"Crew dash actions complete all three")
	var guest=DECK.instantiate()
	root.add_child(guest)
	var peer=guest.get_node("GameViewport/FlightGame")
	peer.set_physics_process(false)
	peer.flight_network._apply_frame(g.flight_network._capture_frame())
	check(peer.contract==g.contract,"Guest receives authoritative capacitor state")
	var before: int=g.pilots[0].get("bonus_rerolls",0)
	g.settle_contract()
	g.settle_contract()
	check(g.pilots[0].bonus_rerolls==before+1,"Completed capacitors earn one module reroll per pilot")
	g.run_mode="Bounty Board"
	check(not g.dispatch_available(2),"Dispatch never overrides special mode objectives")
	g.FlightSave.remove(g.settings_path,false)
	print("Dispatch regression: ", "PASS" if errors==0 else "FAIL")
	quit(0 if errors==0 else 1)
