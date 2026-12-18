extends "res://tests/online_regression.gd"
## Uses real ENet sockets and, when configured, the bundled HTTP directory.

func _run_checks():
	var host = make_deck("FourHost")
	var wing = make_deck("FourWing")
	var third = make_deck("FourThird")
	var fourth = make_deck("FourFourth")
	var observer = make_deck("FourObserver")
	var crew := [wing,third,fourth]
	var pilot_names := ["Lead","Wing","Aster","Nova"]
	host.online_menu.display_name=pilot_names[0]
	for i in crew.size():
		crew[i].online.save_profile(pilot_names[i+1],"127.0.0.1",crew[i].online.PORT)
		crew[i].online_menu.display_name=pilot_names[i+1]
	var dir_url := OS.get_environment("NIGHTWAKE_TEST_DIRECTORY")
	var port := 49000 + OS.get_process_id() % 10000
	host.online_menu.host_address = "127.0.0.1"
	host.online_menu.host_port = str(port)
	host.online_menu.directory_url = dir_url
	await check_wifi(host, wing, observer, dir_url, port)
	host.online_menu._host()
	var private_invite: String = host.online.invite_code()
	check(host.online.mode == host.online.HOST, "A private lobby opens")
	wing.online.join_address("127.0.0.1",port)
	check(await wait_for(func(): return wing.online.mode==wing.online.OFFLINE), "Address joining requires a public lobby")
	check(host.online.guests.is_empty(), "A rejected guest cannot enter the private lobby")
	wing.online.join_invite(private_invite)
	check(await wait_for(func(): return wing.online.has_partner()), "Private invites still work")
	host.online.close()
	check(await wait_for(func(): return wing.online.mode==wing.online.OFFLINE), "Closing the host returns the guest to the connect screen")
	host.online_menu._host(true)
	observer.online_menu._search(false)
	check(await wait_for(func(): return not observer.online.is_searching()), "Local discovery completes with no directory URL")
	check(observer.online.directory.rooms.any(func(room): return room.port==port and room.pilots==1), "Local discovery sees the public host")
	if not dir_url.is_empty():
		check(await wait_for(func(): return host.online.directory.status=="Listed in public servers."), "The directory accepts a public lobby heartbeat")
		wing.online_menu.directory_url = dir_url
		wing.online_menu._search(false)
		check(await wait_for(func(): return wing.online.directory.rooms.size()==1), "Refresh finds the public host with one pilot")
		if wing.online.directory.rooms.size()==1:
			check(wing.online.directory.rooms[0].pilots==1, "The browser reports the lobby population")
			wing.online_menu._join_public()
	else:
		wing.online_menu._search(true)
	check(await wait_for(func(): return wing.online.has_partner()), "The selected public server accepts the first guest")
	if not dir_url.is_empty():
		third.online_menu.directory_url = dir_url
		third.online_menu._search(true)
	else:
		third.online.join_address("127.0.0.1",port)
	check(await wait_for(func(): return third.online.has_partner()), "Quick join reaches an open public server")
	fourth.online.join_invite(host.online.invite_code())
	var full := await wait_for(func(): return host.online.guests.size()==3 and crew.all(func(deck): return deck.online.roster.size()==4))
	check(full, "Three guests and the host see a four-pilot roster")
	if not full:
		_done()
		return
	if not dir_url.is_empty():
		observer.online_menu.directory_url = dir_url
		await check_unlisted(observer,"A full lobby is absent from the public list")
	wing.online_refresh_loadout(true)
	third.online_refresh_loadout(true)
	await create_timer(.12).timeout
	check(not host.online_can_launch(),"Every guest must ready up")
	fourth.rig = "Moth"
	fourth.online_refresh_loadout(true)
	check(await wait_for(host.online_can_launch), "A full ready crew can launch")
	host.selected_mode="Route Map"
	host.difficulty_screen(4)
	check(await wait_for(func(): return crew.all(func(deck): return deck.online.roster[0].get("destination",{}).get("mode")=="Route Map")),
		"Every guest receives the host's planned flight mode")
	host.launch(4)
	var flying := await wait_for(func(): return crew.all(func(deck): return deck.state=="flight" and deck.pilots.size()==4))
	check(flying, "All guests receive the four-pilot flight")
	if not flying:
		_done()
		return
	check([wing.online_pilot,third.online_pilot,fourth.online_pilot]==[1,2,3], "Guests receive distinct ship slots")
	for deck in [host]+crew:
		check(deck.pilots.map(func(pilot): return pilot.get("display_name","")) == pilot_names, "Every flight HUD receives all four lobby names in ship order")
	check(host.pilots[3].rig=="Moth", "The fourth pilot's loadout reaches the host")
	third.online_dash()
	fourth.online_dash()
	check(await wait_for(func(): return host.pilots[2].cool>0 and host.pilots[3].cool>0), "Both later guests can dash")
	check(host.pilots[0].cool<=0 and host.pilots[1].cool<=0, "A guest dash only affects its own ship")
	host.suspend_flight()
	check(await wait_for(func(): return crew.all(func(deck): return deck.state=="online_lobby")), "The host can suspend all four pilots")
	fourth.online.close()
	third.online.close()
	check(await wait_for(func(): return host.online.guests.size()==1), "Departing guests free both seats")
	check(host.online_checkpoint().is_empty(), "A partial crew cannot restore the four-pilot checkpoint")
	fourth.online.join_address("127.0.0.1",port)
	check(await wait_for(func(): return fourth.online.has_partner()), "The fourth pilot can rejoin in a different order")
	third.online.join_address("127.0.0.1",port)
	check(await wait_for(func(): return third.online.has_partner()), "The whole crew reconnects")
	for deck in crew:
		deck.online_refresh_loadout(true)
	check(await wait_for(host.online_can_launch), "The returning crew readies again")
	var saved: Dictionary = host.online_checkpoint()
	check(not saved.is_empty(), "A matching crew can restore the checkpoint")
	if saved.is_empty():
		_done()
		return
	host.restore_flight(saved)
	check(await wait_for(func(): return fourth.state=="flight" and third.state=="flight"), "Restored flight reaches both returning guests")
	check(fourth.online_pilot==3 and third.online_pilot==2,"Reconnecting in another order preserves ship ownership")
	check(fourth.pilot_display_name(3)=="Nova" and fourth.pilot_display_name(2)=="Aster","Pilot names follow the original ships after reconnecting")
	host.xp=host.xp_cost()
	host.settle_rewards()
	check(await wait_for(func(): return crew.all(func(deck): return deck.state=="upgrade")), "All four pilots receive upgrade choices")
	for deck in [host]+crew:
		var slot: int = deck.online_pilot
		deck.flight_network.dock_action("module",deck.dock[slot].choices[0],slot)
	var shopping := await wait_for(func(): return crew.all(func(deck): return deck.state=="shop"))
	check(shopping, "Concurrent upgrade picks advance all four pilots to the Exchange")
	if not shopping:
		_done()
		return
	check(fourth.buttons.any(func(b): return b.get_meta("dock_action",[])==[3,"leave",""] and not b.disabled), "Pilot four has an actionable Exchange panel")
	var spare: String = host.GOODS.keys().filter(func(key): return key not in host.dock[2].stock)[0]
	host.dock[3].stock = [spare]
	host.show_shop()
	host.flight_network.sync_phase()
	check(await wait_for(func(): return fourth.dock[3].stock==[spare]), "The gift offer reaches pilot four")
	var gift: Array = host.exchange_services.gift_choices(3,2)
	check(not gift.is_empty(), "Pilot four has an offer they can gift to pilot three")
	if not gift.is_empty():
		fourth.flight_network.dock_action("service","gift:2",3)
		check(await wait_for(func(): return fourth.dock[3].get("gift_recipient",-1)==2), "Pilot four selects pilot three as the gift recipient")
		fourth.flight_network.dock_action("gift",gift[0],3)
		check(await wait_for(func(): return gift[0] in third.dock[2].stock and gift[0] not in fourth.dock[3].stock), "A gift changes only the selected recipient's inventory")
	host.next_dock=host.boss_start_time()+host.wave_length()
	var destinations: Array = host.route_options(host.planned_round())
	host.flight_network.dock_action("route")
	check(await wait_for(func(): return crew.all(func(deck): return deck.dock_map==destinations[1])),
		"Every guest sees the host's revised destination even at the final Exchange")
	for deck in [host,wing,third]:
		deck.flight_network.dock_action("leave","",deck.online_pilot)
	check(await wait_for(func(): return host.dock[0].ready and host.dock[1].ready and host.dock[2].ready), "The first three pilots can ready independently")
	check(host.state=="shop", "The next wave waits for pilot four")
	fourth.flight_network.dock_action("leave","",3)
	check(await wait_for(func(): return crew.all(func(deck): return deck.state=="flight")), "All four pilots launch the next wave")
	check(([host]+crew).all(func(deck): return deck.run_map==destinations[1]), "The entire crew enters the stage shown at the Exchange")
	host.score = 1500
	fourth.online.close()
	check(await wait_for(func(): return host.state=="online_lobby" and wing.state=="online_lobby" and third.state=="online_lobby"), "A disconnect brings the surviving squad back to the lobby")
	var checkpoint: Dictionary = host.FlightSave.read(host.settings_path,true)
	check(checkpoint.get("score")==1500 and checkpoint.get("squad")==4,"The host saves the full flight on disconnect")
	host.online.close()
	if not dir_url.is_empty():
		await check_unlisted(observer,"Closing a public lobby removes its listing")
	_done()

func check_wifi(host, guest, observer, dir_url: String, custom_port: int):
	var occupied := ENetMultiplayerPeer.new()
	check(occupied.create_server(host.online.PORT, 1) == OK, "The default port can be occupied for the Wi-Fi test")
	check(host.online_menu.connect_tab == "invite", "Invite entry is the default co-op tab")
	var wifi_buttons: Array = host.buttons.filter(func(button): return button.text == "Host Wi-Fi game")
	check(wifi_buttons.size() == 1, "Wi-Fi hosting is available on the first co-op screen")
	if wifi_buttons.is_empty():
		occupied.close()
		return
	wifi_buttons[0].pressed.emit()
	occupied.close()
	check(host.online.wifi_lobby and host.online.lan_available, "The Wi-Fi host button opens a discoverable lobby")
	check(host.online.port == custom_port and host.online.host_game_port != custom_port, "Wi-Fi hosting preserves the manual port setting")
	check(host.online.host_game_port != host.online.PORT, "Wi-Fi hosting picks an available port when the default is occupied")
	if not dir_url.is_empty():
		observer.online_menu.directory_url = dir_url
		await check_unlisted(observer, "A Wi-Fi lobby stays out of the internet directory")
		observer.online_menu.directory_url = ""
	var guest_directory_url: String = guest.online_menu.directory_url
	guest.online_menu.directory_url = "http://127.0.0.1:1"
	guest.online_menu._open_tab("wifi")
	check(guest.online.is_searching(), "Opening the Wi-Fi tab automatically scans once")
	check(await wait_for(func(): return not guest.online.is_searching()), "Wi-Fi discovery completes with a directory URL configured")
	var rooms: Array = guest.online.wifi_rooms
	var advertised_port: int = host.online.host_game_port
	guest.online_menu.selected_server = -1
	for i in rooms.size():
		if rooms[i].port == advertised_port and rooms[i].pilots == 1:
			guest.online_menu.selected_server = i
			break
	check(guest.online_menu.selected_server >= 0, "The Wi-Fi browser shows the lobby and its seat count")
	guest.online_menu._join_public(true)
	check(await wait_for(func(): return guest.online.has_partner()), "The selected Wi-Fi lobby accepts a guest without an invite")
	guest.online.close()
	check(await wait_for(func(): return not host.online.has_partner()), "Leaving clears the Wi-Fi lobby seat")
	guest.online.join_invite(host.online.invite_code())
	check(await wait_for(func(): return guest.online.has_partner()), "An invite also works for a Wi-Fi lobby")
	host.online.close()
	check(await wait_for(func(): return guest.online.mode == guest.online.OFFLINE), "Closing a Wi-Fi lobby disconnects the guest")
	guest.online_menu.directory_url = guest_directory_url

func check_unlisted(observer, message: String):
	var deadline := Time.get_ticks_msec()+6000
	while Time.get_ticks_msec()<deadline:
		observer.online_menu._search(false)
		if not await wait_for(func(): return not observer.online.is_searching()):
			break
		if observer.online.directory.rooms.is_empty() and observer.online.note=="No public servers have open seats right now.":
			return
		await create_timer(.2).timeout
	check(false,message)

func _done():
	for file in test_files:
		DirAccess.remove_absolute(file)
	print("Four-player regression checks: %s (%d failures)" % ["PASS" if failures==0 else "FAIL",failures])
	quit(0 if failures==0 else 1)
