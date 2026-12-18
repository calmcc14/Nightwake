extends "res://tests/online_regression.gd"
## Actual ENet host and guest, each with its own viewport and input queue.
func peer_view(label: String):
	var screen := SubViewport.new()
	screen.name=label
	screen.size=Vector2i(1152,648)
	root.add_child(screen)
	set_multiplayer(SceneMultiplayer.new(),screen.get_path())
	var g=Deck.instantiate()
	g.settings_path="user://circuit-net-%d-%s.cfg"%[OS.get_process_id(),label]
	g.online.profile_path="user://circuit-net-profile-%d-%s.cfg"%[OS.get_process_id(),label]
	test_files.append_array([g.settings_path,g.online.profile_path,g.FlightSave.path_for(g.settings_path,true)])
	screen.add_child(g)
	g.sound=false
	g.music=false
	g.open_online()
	return g

func tap(g,id: int,point: Vector2,down: bool):
	var e:=InputEventScreenTouch.new()
	e.index=id;e.pressed=down;e.position=point
	g.get_viewport().push_input(e,true)

func drag(g,id: int,point:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id;e.position=point
	g.get_viewport().push_input(e,true)

func _run_checks():
	var host=peer_view("CircuitHost")
	var guest=peer_view("CircuitGuest")
	guest.polish_nightmare=true
	host.online_menu.host_address="127.0.0.1"
	host.online_menu.host_port=str(42000+OS.get_process_id()%7000)
	host.online_menu._host()
	guest.online.join_invite(host.online.invite_code())
	if not await wait_for(func():return host.online.has_partner() and guest.online.has_partner()):
		check(false,"Both local peers joined");_done();return
	guest.online_refresh_loadout(true)
	check(await wait_for(host.online_can_launch),"Guest ready")
	host.selected_mode="Boss Circuit"
	host.difficulty_screen(2)
	var cards=host.buttons.filter(func(b):return b.get_meta("circuit_card",-1)==2)
	check(cards.size()==1,"Host sees the Crosswind boss route")
	if cards.is_empty():_done();return
	cards[0].pressed.emit()
	check(await wait_for(func():return guest.online.roster[0].get("destination",{}).get("circuit",-1)==2 and guest.ui.get_children().any(func(l):return l is Label and l.text.contains(guest.localized("Crosswind")))),"Guest sees the selected circuit in the localized lobby")
	host.launch(2)
	if not await wait_for(func():return guest.state=="flight" and guest.boss_arrived):
		check(false,"Both devices launched into the circuit");_done();return
	check(guest.run_circuit==2 and guest.circuit_fight_start==host.circuit_fight_start and guest.radio_line==host.radio_line,"Circuit, start time and first boss tell are host-authoritative")
	host.pilot_pads=[7,-1]
	guest.pilot_pads=[-1,-1]
	guest.mobile_flight_buttons=true;guest.touch_joystick_enabled=true
	var start:Vector2=host.pilots[1].p
	tap(guest,11,Vector2(260,410),true)
	drag(guest,11,Vector2(339,410))
	check(await wait_for(func():return host.pilots[1].p.x>start.x+12),"Guest touch-stick drives the host's guest pilot")
	var host_before:Vector2=host.pilots[0].p
	tap(guest,12,Vector2(1084,597),true);tap(guest,12,Vector2(1084,597),false)
	check(await wait_for(func():return guest.pilots[1].cool>0 and host.pilots[0].cool<=0),"Guest second finger dashes only its ship")
	check(guest.touch_direction(0).x>.9,"Touch steering continues while another finger taps")
	check(host.pilots[0].p.distance_to(host_before)<4,"Guest steering does not move the host's ship")
	press_pad(host,JOY_BUTTON_X,7)
	check(await wait_for(func():return guest.pilots[0].get("beacon_left",0)>0),"The host's controller independently sets its own beacon")
	tap(guest,11,Vector2(339,410),false)
	var before_warning:int=guest.flight_network.revision
	host.pilots[0].fog_left=1.9;host.flight_network.sync_phase()
	guest.online.send_flight_action(before_warning,"recall")
	check(await wait_for(func():return guest.pilots[1].get("beacon_left",0)>0),"An in-flight action survives a newer warning revision")
	check(not guest.coop_split_active and guest.mobile_flight_button_rows().size()==6 and guest.combat_screen().size.x==guest.SIZE.x,"Network touchscreen always has six local controls and one full viewport")
	tap(guest,13,Vector2(1084,119),true);tap(guest,13,Vector2(1084,119),false)
	check(await wait_for(func():return guest.state=="pause" and host.state=="pause"),"Guest touch pause stops both peers")
	press_pad(host,JOY_BUTTON_START,7)
	check(await wait_for(func():return guest.state=="flight"),"Host pad resumes both peers")
	guest.online.send_flight_action(before_warning,"ping")
	await create_timer(.16).timeout
	check(not host.online.current_flight_input(before_warning) and host.pilot_pings.is_empty(),"Pre-pause action cannot leak into a resumed fight")
	for i in 4:
		if not await wait_for(func():return host.state=="flight" and guest.state=="flight" and host.boss_arrived and guest.boss_arrived and not host.swarm.is_empty()):
			check(false,"Boss %d arrived on both devices"%i);break
		check(host.circuit_step==i and guest.circuit_step==i,"Both peers share circuit stop %d"%i)
		for enemy in host.swarm: enemy.hp=0
		host.advance(.016)
		if i<3:
			if not await wait_for(func():return guest.state=="upgrade"):
				check(false,"Guest receives intermission %d"%i);break
			check(guest.circuit_splits==host.circuit_splits and guest.circuit_splits.size()==i+1,"Both devices see the same completed split")
			if i==0:
				host.suspend_flight()
				check(await wait_for(func():return guest.state=="online_lobby"),"Timed circuit can be suspended")
				guest.online_refresh_loadout(true)
				check(await wait_for(host.online_can_launch),"Crew can ready again")
				host.restore_flight(host.online_checkpoint())
				check(await wait_for(func():return guest.state=="upgrade" and guest.circuit_splits==host.circuit_splits),"Same crew restores the authoritative split")
			host.flight_network.dock_action("module",host.dock[0].choices[0],0)
			guest.flight_network.dock_action("module",guest.dock[1].choices[0],1)
	check(await wait_for(func():return guest.state=="results" and host.state=="results"),"Both peers finish the fourth boss")
	if guest.state=="results":
		var a:Dictionary=host.archive.result_record;var b:Dictionary=guest.archive.result_record
		check(a.get("circuit")==2 and b.get("circuit")==2 and a.get("circuit_splits",[]).size()==4 and a.circuit_splits==b.get("circuit_splits"),"Both archives contain the four real fight splits")
		check(a.get("circuit_total",-1)>=0 and a.circuit_total==b.get("circuit_total",-2) and host.archive.profile.circuit_bests==guest.archive.profile.circuit_bests,"Both devices record the same qualified total and local personal best")
	host.online.close()
	_done()
