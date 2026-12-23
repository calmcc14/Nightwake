extends SceneTree
## Runs two independent multiplayer APIs over real loopback UDP sockets.

const Deck = preload("res://FlightGame.tscn")
var failures = 0
var test_files = []

func _initialize():
	call_deferred("_run_checks")

func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)

func wait_for(condition: Callable, seconds := 3.0) -> bool:
	var deadline = Time.get_ticks_msec() + int(seconds * 1000)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()

func make_deck(name: String, online_session: Node = null):
	var branch = Node.new()
	branch.name = name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var deck = Deck.instantiate()
	if online_session != null:
		deck.online.directory.free()
		deck.online.free()
		deck.online = online_session
	deck.polish_nightmare = name == "Guest"
	deck.settings_path = "user://online-test-%d-%s-flight.cfg" % [OS.get_process_id(), name]
	deck.online.profile_path = "user://online-test-%d-%s-profile.cfg" % [OS.get_process_id(), name]
	for file in [deck.settings_path, deck.online.profile_path, deck.FlightSave.path_for(deck.settings_path, true)]:
		if file not in test_files:
			test_files.append(file)
	branch.add_child(deck)
	deck.sound = false
	deck.music = false
	deck.open_online()
	return deck

func press_pad(deck, control: int, device := 9):
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = control
	event.pressed = true
	deck._input(event)

func check_chunk_delivery():
	var session = preload("res://scripts/online_session.gd").new()
	session.mode = session.GUEST
	session.running = true
	var seen := []
	session.frame_received.connect(func(at, data): seen.append([at,data]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31911
	var entropy := PackedByteArray()
	for index in 4300: entropy.append(rng.randi() & 255)
	var data := ["sample",entropy]
	var source := var_to_bytes(data)
	var payload := source.compress(session.FRAME_COMPRESSION)
	var offsets := range(0,payload.size(),session.FRAME_CHUNK_BYTES)
	check(offsets.size() >= 3, "Chunk fixture spans several packets")
	var send := func(serial: int, index: int):
		var offset: int = offsets[index]
		session._frame(7,serial,source.size(),payload.size(),offset,payload.slice(offset,offset+session.FRAME_CHUNK_BYTES))
	# The first frame loses a chunk, another overlaps it, and the newest arrives backwards.
	send.call(40,0)
	send.call(41,1)
	for i in range(offsets.size()-1, -1, -1):
		send.call(42,i)
		send.call(42,i)
	check(seen.size()==1 and seen[0]==[7,data], "Reordered and duplicate chunks emit one exact, newest complete snapshot")
	for i in offsets.size(): send.call(41,i)
	check(seen.size()==1, "Late completion cannot rewind a displayed frame")
	for id in range(50,70): send.call(id,0)
	check(session._frame_window.size()==2 and seen.size()==1, "Loss is bounded to two incomplete frames")
	for i in range(1,offsets.size()): send.call(69,i)
	check(seen.size()==2 and session._frame_window.is_empty(), "The next complete snapshot recovers without waiting for lost chunks")
	session.directory.free()
	session.free()

func _run_checks():
	check_chunk_delivery()
	var host = make_deck("Host")
	var guest = make_deck("Guest")
	host.online_menu.display_name = "Lead"
	host.online_menu.host_address = "127.0.0.1"
	guest.online_menu.display_name = "Wing"
	host.online_menu.host_port = str(37000 + OS.get_process_id() % 12000)
	host.online_menu._host()
	check(host.state == "online_lobby", "Host opens a lobby from the online screen")
	if host.state != "online_lobby":
		_done()
		return
	var invite: String = host.online.invite_code()
	check(invite.length() == 47, "An IPv4 invite with a custom port is 47 characters")
	check(not guest.online.join_invite(invite.replace(host.online.PROTOCOL + "-", "NW20-")) and guest.online.mode == guest.online.OFFLINE, "Older builds cannot join a flight with incompatible encounter snapshots")
	var custom_port: int = host.online.host_game_port
	host.online.host_game_port = host.online.PORT
	var default_invite: String = host.online.invite_code()
	check(default_invite.length() == 44, "An IPv4 invite with the default port is 44 characters")
	var long_hostname := ("a".repeat(63) + ".").repeat(3) + "b".repeat(61)
	for endpoint in ["localhost", "::1", long_hostname]:
		host.online.host_endpoint = endpoint
		var endpoint_code: String = host.online.invite_code()
		check(endpoint_code.length() <= guest.online.MAX_INVITE_LENGTH, "Text endpoints fit in the invite field")
		var decoded: Dictionary = guest.online._decode_invite(endpoint_code.substr(host.online.PROTOCOL.length() + 1))
		check(decoded.get("address") == endpoint and decoded.get("port") == host.online.PORT, "Text endpoints and the default port round-trip")
	host.online.host_endpoint = "127.0.0.1"
	host.online.host_game_port = custom_port
	check(not guest.online.join_invite(invite.left(10)), "Truncated invites are rejected before connecting")
	var key_character := invite.length() - 4
	var invalid := invite.left(key_character) + ("B" if invite[key_character] == "A" else "A") + invite.substr(key_character + 1)
	guest.online_menu.invite = invalid
	guest.online_menu._join()
	check(guest.online.mode == guest.online.GUEST, "A well-formed invite with the wrong key reaches the lobby check")
	check(await wait_for(func(): return guest.online.mode == guest.online.OFFLINE), "Incorrect invites are rejected")
	check(not host.online.has_partner() and guest.online.last_host_name().is_empty(), "A rejected invite never enters or replaces the remembered lobby")
	check(await wait_for(func(): return host.online.partner_id == 0), "A rejected connection releases the guest slot")
	guest.online_menu.invite = invite
	guest.online_menu._join()
	var connected = await wait_for(func(): return host.online.has_partner() and guest.online.has_partner())
	check(connected, "A valid invite connects both peers")
	if not connected:
		_done()
		return
	check(guest.state == "online_lobby" and host.online.partner_name == "Wing", "Lobby receives the guest's display name")
	check(guest.buttons[3].text == "Gotowość do startu" and host.buttons[3].text == "Choose map and danger", "Each pilot sees their own language in the same lobby")

	host.online.request_friend()
	check(await wait_for(func(): return guest.online.friend_request == "incoming"), "Guest receives a friend request")
	guest.online.answer_friend(false)
	check(await wait_for(func(): return host.online.friend_request.is_empty()), "Declining clears the request")
	guest.online.request_friend()
	check(await wait_for(func(): return host.online.friend_request == "incoming"), "Friend requests work in either direction")
	host.online.answer_friend(true)
	check(await wait_for(func(): return guest.online.is_friend()), "Accepting saves the friendship on both ends")
	check(host.online.is_friend() and guest.online.friends[host.online.profile_id].address == "127.0.0.1", "Saved friend includes the working host endpoint")

	guest.rig = "Moth"
	guest.tracks[0] = "Skirmisher"
	guest.hardpoints[0] = "Rift mine"
	guest.auto_aim = false
	host.buttons[3].pressed.emit()
	check(host.state == "difficulty" and host.buttons.filter(func(b): return b.has_meta("launch_flight"))[0].disabled,
		"The host can choose a destination before the guest is ready")
	host.cycle_map()
	var stage_label: String = guest.localized("Planned stage  /  %s") % guest.localized(host.selected_map)
	check(await wait_for(func(): return guest.ui.get_children().any(func(control): return control is Label and control.text == stage_label)),
		"The guest sees the host's live stage selection in their own language")
	guest.archive.profile.unlocks["pet/Emberling"]=true
	guest.buttons[3].grab_focus()
	press_pad(guest, JOY_BUTTON_A)
	check(await wait_for(host.online_can_launch), "Host can launch once the guest has a valid ready loadout")
	check(not host.buttons.filter(func(b): return b.has_meta("launch_flight"))[0].disabled,
		"Readiness enables launch while the host is selecting the stage")
	host.selected_map = "Heliopause"
	host.difficulty_screen(2)
	host.auto_aim = false
	host.buttons.filter(func(b): return b.has_meta("launch_flight"))[0].pressed.emit()
	check(await wait_for(func(): return guest.state == "flight"), "Guest enters the host's run")
	check(guest.pilots.size() == 2 and guest.pilots[1].rig == "Moth" and guest.pilots[1].hardpoint == "Rift mine", "Guest loadout is used in the shared arena")
	check(guest.stage_sites == host.stage_sites, "The guest renders the host's stage layout")
	# Unlike couch co-op, separate devices always retain their own full frame.
	var home: Vector2 = host.pilots[1].p
	host.pilots[1].p = home + Vector2(1100, 0)
	check(await wait_for(func(): return guest.pilots[1].p.distance_to(guest.pilots[0].p)>950), "The separated pilots reach both real peers")
	for peer in [host, guest]:
		peer.update_flight_camera()
		check(not peer.coop_split_active and peer.coop_panes.is_empty(), "Network co-op does not create local split panes")
		check(peer.combat_screen().size.x==peer.SIZE.x and peer.camera_zoom==1.0, "Network co-op keeps one full-width view")
		check(peer.combat_screen().has_point(peer.world_to_screen(peer.pilots[peer.online_pilot].p)), "Each peer frames its own ship")
		check(not peer.combat_screen().has_point(peer.world_to_screen(peer.pilots[1-peer.online_pilot].p)), "The remote ship can fly off-screen independently")
		var distance := roundi(Vector2(peer.pilots[peer.online_pilot].p).distance_to(peer.pilots[1-peer.online_pilot].p))
		check(peer.pilot_navigation_marker(1-peer.online_pilot)=="P%d %du"%[2-peer.online_pilot,distance],"Each real network peer reports distance to the other pilot")
	var saved_hp=host.pilots[1].hp
	host.pilots[1].hp=1
	check(await wait_for(func(): return guest.pilots[1].hp==1),"Guest receives critical hull snapshot")
	for peer in [host,guest]:
		var marker: String=peer.pilot_navigation_marker(1)
		check(marker.contains("!ALARM" if peer.polish_nightmare else "!LOW"),"Critical wingmate marker uses replicated health and local language")
	var previous_contract: Dictionary=host.contract
	host.contract={"kind":"jettison","goal":1.0,"progress":0.0,"awarded":false}
	host.contract_director.configure("jettison",host.crew_center())
	host.contract.objects[0].p=host.pilots[1].p
	host.contract.objects[1].p=host.pilots[0].p
	host.contract_director.tick(0.0)
	check(host.contract.carrier==1,"Actual cargo pickup assigns the distant wingmate")
	check(await wait_for(func(): return guest.contract.get("carrier",-1)==1 and guest.contract.get("kind","")=="jettison"),"Guest receives cargo ownership")
	check(guest.pilot_navigation_marker(1).contains("LAD" if guest.polish_nightmare else "CARGO") and host.pilot_navigation_marker(1).contains("CARGO"),"Both peers use real cargo ownership")
	host.contract=previous_contract
	host.pilots[1].hp=0
	check(await wait_for(func(): return guest.pilots[1].hp<=0),"Real guest receives a downed pilot snapshot")
	for peer in [host,guest]:
		var required:=floori(Vector2(peer.pilots[0].p).distance_to(peer.pilots[1].p)-peer.REVIVE_RANGE)+1
		check(peer.revive_assist_hint(1)=="P1 %s %du"%["ZBLIZ SIE" if peer.polish_nightmare else "CLOSE",required],"Peer uses its replicated rescue positions and actual range")
	host.pilots[1].p=host.pilots[0].p+Vector2(40,0)
	check(host.toggle_tow(0),"Nearby disabled wingmate is attached by ordinary tow action")
	check(await wait_for(func(): return guest.pilots[0].get("towing",false)),"Guest receives tow state")
	check(guest.pilot_navigation_marker(0).contains("HOL P2" if guest.polish_nightmare else "TOW P2"),"Guest identifies actual tow carrier and target")
	host.toggle_tow(0)
	host.pilots[1].hp=saved_hp
	check(await wait_for(func(): return guest.pilots[1].hp>0),"Guest receives restored pilot snapshot")
	host.pilots[1].p = home
	check(await wait_for(func(): return guest.pilots[1].p.distance_to(home)<10), "Both peers agree after regrouping")
	guest.pilot_pads = [-1, 9]
	press_pad(guest, JOY_BUTTON_X)
	check(await wait_for(func(): return guest.pilots[1].get("beacon_left",0.0)>0), "Guest flight actions run on the host and appear in snapshots")
	check(guest.ore_deposits.size() == 1 and host.ore_deposits.size() == 1 and guest.ore_deposits[0].p == host.ore_deposits[0].p, "The guest sees the same ore deposit")
	if host.ore_deposits.size() == 1:
		host.radial_hit(host.ore_deposits[0].p, 1, 3, host.GOLD)
		host.resolve_hits()
	check(await wait_for(func(): return guest.ore_deposits.is_empty() and guest.salvage.filter(func(g): return g.get("scrap", false)).size() == 2), "The guest sees broken ore turn into scrap pickups")
	host.auto_aim = true
	var mine_origin = host.pilots[1].p
	host.spawn_enemy("sentinel")
	var sentinel = host.swarm.back()
	sentinel.p = mine_origin + Vector2(0, 90)
	sentinel.speed = 0
	# A display-only enemy snapshot carries encounter telegraphs but never the host recovery snapshot.
	sentinel.clock=.25
	sentinel.phase_left=1.5
	sentinel.hazards=[{"p":Vector2(200,300),"v":Vector2(15,20)}]
	sentinel.accepted=2
	sentinel.phase_name="wingbeat"
	sentinel.cargo_hold={"private_fixture":true}
	check(await wait_for(func(): return guest.swarm.any(func(e): return e.get("phase_name","")=="wingbeat" and e.get("hazards",[])==sentinel.hazards and e.has("clock") and e.get("phase_left",0)==1.5 and e.get("accepted",0)==2 and not e.has("cargo_hold"))), "Guest receives animated encounter tells and bounded hazards, without private held cargo")
	check(await wait_for(func(): return host.flight_network.remote_input_fresh() and host.rounds.any(func(shot): return shot.color == host.pilots[0].color)), "The host can auto-aim while receiving guest controls")
	check(not host.rounds.any(func(shot): return shot.color == host.pilots[1].color), "The guest's Auto Aim Off applies even when the host's setting is on")
	guest.auto_aim = true
	check(await wait_for(func(): return host.rounds.any(func(shot): return shot.color == host.pilots[1].color)), "The guest's Auto Aim On reaches the host simulation")
	host.pilots[1].secondary_clock = 0
	check(await wait_for(func(): return guest.rift_mines.any(func(mine): return mine.p == mine_origin and mine.arm <= 0)), "The guest sees their mine deploy and arm")
	var start = host.pilots[1].p
	var move = InputEventJoypadMotion.new()
	move.device = 9
	move.axis = JOY_AXIS_LEFT_X
	move.axis_value = 0.85
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	check(await wait_for(func(): return guest.pilots[1].p.x > start.x + 12), "Guest stick movement updates the authoritative pilot and remote snapshot")
	press_pad(guest, JOY_BUTTON_A)
	check(await wait_for(func(): return guest.pilots[1].cool > 0), "Guest dash is simulated and replicated")
	move.axis_value = 0
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	press_pad(guest, JOY_BUTTON_START)
	check(await wait_for(func(): return host.state == "pause" and guest.state == "pause"), "Guest can pause both pilots")
	guest.manifest()
	check(guest.state == "manifest", "Guest can open a synced cargo manifest")
	host.resume()
	check(await wait_for(func(): return guest.state == "flight"), "Host resume closes the guest's pause subview")

	host.xp = host.xp_cost()
	host.settle_rewards()
	check(await wait_for(func(): return guest.state == "upgrade" and guest.dock.size() == 2), "Both peers see both pilots' reward offers")
	var initial_modules = guest.dock[1].choices.duplicate()
	press_pad(guest, JOY_BUTTON_Y)
	check(await wait_for(func(): return guest.dock[1].get("module_rerolled", false)), "The guest can use their free module reroll")
	check(guest.dock[1].choices.any(func(key): return key not in initial_modules), "A guest reroll shows a fresh module choice")
	host.dock[1].choices = ["Split rail"]
	host.show_upgrade()
	check(await wait_for(func(): return guest.dock[1].choices == ["Split rail"]), "Updated module offers sync to the guest")
	var wing_reward = guest.buttons.filter(func(b): return b.position.x > 580)[0]
	var lead_reward = host.buttons[0]
	check(guest.buttons[0].disabled and host.buttons.filter(func(b): return b.position.x > 580)[0].disabled, "Each peer can only choose in their own column")
	var module = guest.dock[1].choices[0]
	check(wing_reward.text == guest.localized(module), "The guest's reward button displays the Polish name for the shared module ID")
	var rank = guest.pilots[1].modules.get(module, 0)
	lead_reward.pressed.emit()
	wing_reward.pressed.emit()
	check(await wait_for(func(): return guest.state == "shop"), "Concurrent choices both resolve and open the exchange")
	check(host.pilots[1].modules.get(module, 0) == rank + 1, "Guest reward updates the authoritative guest loadout")
	var reservation = guest.dock[1].stock.filter(func(key): return not guest.Collection.PETS.has(key))[1]
	var wing_lock = guest.buttons.filter(func(b): return b.get_meta("shop_lock", []) == [1, reservation])[0]
	var lead_lock = guest.buttons.filter(func(b): return b.get_meta("shop_lock", []).size() > 0)[0]
	var scrap = guest.pilots[1].wallet
	check(not wing_lock.disabled and lead_lock.disabled, "The guest can reserve offers only in their own column")
	wing_lock.pressed.emit()
	check(await wait_for(func(): return guest.pilots[1].locked_items == [reservation]), "The guest can lock an unaffordable offer through the exchange UI")
	check(host.pilots[1].locked_items == [reservation] and guest.pilots[1].wallet == scrap and host.pilots[0].locked_items.is_empty(), "The host applies the guest's reservation to the guest only and at no cost")
	host.pilots[1].wallet = 100
	host.pilots[1].hp = 1
	check(guest.dock[0].stock == host.dock[0].stock and guest.dock[1].stock == host.dock[1].stock, "Both exchange inventories are visible to both pilots")
	host.flight_network.dock_action("leave")
	check(await wait_for(func(): return guest.state == "shop" and guest.dock[0].ready and not guest.dock[1].ready), "The exchange waits for both pilots")
	for hull in [3, 5]:
		var patch = guest.buttons.filter(func(b): return b.get_meta("dock_action", []) == [1, "repair", ""])[0]
		check(not patch.disabled, "The injured guest can repair at the Exchange")
		patch.pressed.emit()
		check(await wait_for(func(): return guest.pilots[1].hp == hull), "Each guest repair updates the guest's hull")
	check(guest.pilots[1].wallet == 94, "Two guest repairs sync their full scrap cost")
	var item = guest.dock[1].stock.filter(func(key): return not guest.Collection.PETS.has(key))[0]
	var wallet = guest.pilots[1].wallet
	var price = guest.price_for(item, 1)
	guest.buttons.filter(func(b): return b.get_meta("dock_action",[])==[1,"buy",item])[0].pressed.emit()
	check(await wait_for(func(): return guest.pilots[1].cargo.has(item)), "Guest can purchase equipment through the exchange UI")
	check(guest.pilots[1].wallet == wallet - price and not host.pilots[0].cargo.has(item), "The purchase updates only the guest's wallet and hold")
	guest.flight_network.dock_action("reroll", "", 1)
	check(await wait_for(func(): return guest.dock[1].cost == 6), "Guest can reroll synchronized stock")
	check(guest.dock[1].stock.count(reservation) == 1, "The guest's reservation survives an online reroll")
	host.suspend_flight()
	check(await wait_for(func(): return guest.state == "online_lobby"), "Suspending returns both pilots to the lobby")
	check(await wait_for(func(): return guest.online.roster[0].get("destination",{}).get("resume",{}).get("map")==host.run_map),
		"The guest gets the saved flight's destination while readying to resume")
	guest.online_refresh_loadout(true)
	check(await wait_for(func(): return host.online.partner_ready), "The guest can ready up for the saved flight")
	var resume_button = host.buttons.filter(func(b): return b.text.begins_with("Resume flight"))
	check(resume_button.size() == 1 and not resume_button[0].disabled, "The matching wingmate can resume from the lobby")
	host.restore_flight(host.online_checkpoint())
	check(await wait_for(func(): return guest.state == "shop" and guest.dock[0].ready and guest.dock[1].cost == 6), "Online resume restores both exchange states")
	check(guest.pilots[1].locked_items == [reservation], "Online resume restores the guest's reservation")
	var buyer_scrap: int = guest.pilots[1].wallet
	var lead_scrap: int = host.pilots[0].wallet
	host.pilots[1].pet_stock_seen=false
	host.restock(1)
	host.show_shop()
	host.flight_network.sync_phase()
	var guest_dock_revision: int=host.flight_network._dock_revisions.get(host.online.flight_peers[1],0)
	check(await wait_for(func(): return guest.flight_network._guest_dock_revision==guest_dock_revision and "Emberling" in guest.dock[1].stock),"Guest sees the earned pet in synchronized regular stock")
	guest.flight_network.dock_action("buy","Emberling",1)
	check(await wait_for(func(): return guest.pilots[1].get("pet","")=="Emberling"),"Guest pet purchase syncs from the host")
	check(host.pilots[1].get("pet","")=="Emberling" and guest.pilots[1].wallet==buyer_scrap-8 and host.pilots[0].wallet==lead_scrap,"Only the guest pays and the host equips their pet")
	guest.flight_network.dock_action("leave", "", 1)
	check(await wait_for(func(): return guest.state == "flight"), "Leaving the exchange resumes flight on both peers")
	host.rift_mines.clear()
	host.swarm.clear()
	host.spawn_enemy("sentinel")
	host.swarm.back().p = host.pilots[1].p + Vector2(0, 90)
	host.swarm.back().speed = 0
	host.pilots[1].secondary_clock = 0
	check(await wait_for(func(): return guest.rift_mines.size() == 2 and guest.rift_mines[0].p != guest.rift_mines[1].p), "The guest sees Split Rail deploy two separate mines after resuming")
	host.rift_mines.clear()

	host.run_danger = 5
	host.boss_arrived = true
	host.swarm.clear()
	host.spawn_enemy("warden")
	var warden = host.swarm.back()
	host.hit_target(warden, warden.maxhp, 0)
	check(await wait_for(func(): return guest.swarm.any(func(e): return e.kind == "warden" and e.phase == 1 and e.get("shift", 0.0) > 0)), "Guest sees the Warden's phase transition and shield")
	check(await wait_for(func(): return guest.swarm.any(func(e): return e.kind == "warden" and e.phase == 1 and e.warn > 0 and guest.warden_attack(e) == guest.WardenAttack.CHARGE)), "Guest sees the charge warning")
	check(await wait_for(func(): return guest.swarm.any(func(e): return e.kind == "warden" and e.has("charge_to"))), "Guest sees the charge in progress")
	host.swarm.clear()
	host.score = 1000
	host.finish(true)
	check(await wait_for(func(): return guest.state == "results"), "Flight results are shared")
	check(guest.best == 1000 and guest.danger5_clears.has("Moth|Heliopause"), "Guest saves its own progress and hull clear")
	check(host.danger5_clears.has("Scout|Heliopause"), "Host saves its own hull clear")
	host.flight_network.to_lobby()
	check(await wait_for(func(): return guest.state == "online_lobby"), "Both pilots can return to the online lobby")

	var guest_id = guest.online.profile_id
	var host_id = host.online.profile_id
	host.online.close()
	check(await wait_for(func(): return guest.online.mode == guest.online.OFFLINE), "Host disconnect returns the guest to the online screen")
	for deck in [host, guest]:
		var branch = deck.get_parent()
		set_multiplayer(null, branch.get_path())
		branch.queue_free()
	await process_frame
	await process_frame
	host = make_deck("Host")
	guest = make_deck("Guest")
	check(guest.online.last_host_name().is_empty(), "Room keys and rejoin history are not restored from the profile")
	check(host.online.profile_id == host_id and guest.online.profile_id == guest_id, "Pilot identities survive a reload")
	check(host.online.friends.has(guest_id) and guest.online.friends.has(host_id), "Friends survive a reload")
	host.online_menu._host()
	guest.online_menu.selected_friend = host_id
	guest.online_menu._join_saved()
	check(await wait_for(func(): return host.online.is_friend() and guest.online.is_friend()), "Saved friend can join a new lobby without a fresh invite")
	guest.online.close()
	check(await wait_for(func(): return not host.online.has_partner()), "A disconnected friend releases the lobby slot")
	guest.online_menu.invite = host.online.invite_code()
	guest.online_menu._join()
	check(await wait_for(func(): return host.online.is_friend() and guest.online.is_friend()), "A short invite still authenticates saved friends")
	guest.online_menu._remove_saved()
	check(await wait_for(func(): return host.online.friends.is_empty() and guest.online.friends.is_empty()), "Removing a connected friend revokes both saved entries")
	guest.online_refresh_loadout(true)
	check(await wait_for(host.online_can_launch), "The rejoined wingmate can ready up")
	guest.archive.profile.unlocks.erase("map/Cinder Vault")
	host.archive.profile.unlocks["map/Cinder Vault"] = true
	host.selected_mode = "Route Map"
	host.launch(2)
	check(await wait_for(func(): return guest.state == "flight"), "The new lobby can launch a separate run")
	check(not guest.available_maps().has("Cinder Vault") and host.run_route_pool.has("Cinder Vault"), "The host actually owns an expedition map the guest lacks")
	check(guest.run_route_pool==host.run_route_pool and guest.run_seed==host.run_seed, "Private local unlocks do not change the guest's frozen expedition pool or seed")
	host.next_dock = 2 * host.wave_length() + host.wave_delay
	host.start_exchange()
	check(await wait_for(func(): return guest.state == "shop"), "The expedition enters the shared Exchange")
	check(guest.route_cards(2)==host.route_cards(2), "Both devices preview identical route names, contracts and rewards")
	var route_button=host.buttons.filter(func(b): return b.get_meta("dock_action",[])==[0,"route",""])
	var guest_route=guest.buttons.filter(func(b): return b.get_meta("dock_action",[])==[0,"route",""])
	check(route_button.size()==1 and guest_route.size()==1 and guest_route[0].disabled, "Only the local host may decide the crew's branch")
	if route_button.size()==1: route_button[0].pressed.emit()
	check(await wait_for(func(): return guest.queued_route==1 and guest.dock_map==host.dock_map), "Host branch choice reaches the guest preview")
	host.flight_network.dock_action("leave","",0)
	guest.flight_network.dock_action("leave","",1)
	check(await wait_for(func(): return guest.state=="flight" and guest.run_map==host.run_map), "Both crews depart on the selected stage")
	host.score = 4321
	guest.online.close()
	check(await wait_for(func(): return host.state == "online_lobby" and not host.online.has_partner()), "Guest departure during flight releases the lobby for a new wingmate")
	check(host.online_checkpoint().is_empty(), "A checkpoint requires the same wingmate")
	guest.online_menu.invite = "%s|%s|%d|%s|%s" % [host.online.PROTOCOL, host.online.host_endpoint, host.online.host_game_port, host.online.profile_id, host.online._room_key]
	guest.online_menu._join()
	check(await wait_for(func(): return host.online.has_partner() and guest.online.has_partner()), "The wingmate can reconnect using an older invite format")
	guest.online.close()
	check(await wait_for(func(): return not host.online.has_partner()), "First reconnection releases its seat")
	var rejoin=guest.buttons.filter(func(b): return b.get_meta("rejoin_lobby",false))
	check(rejoin.size()==1 and rejoin[0].text.contains(host.online.pilot_name), "Disconnected guest is offered the named lobby, without needing their invite again")
	if rejoin.size()==1: rejoin[0].pressed.emit()
	check(await wait_for(func(): return host.online.has_partner() and guest.online.has_partner()), "One-click rejoins the same private host without a saved friendship")
	guest.online_refresh_loadout(true)
	check(await wait_for(func(): return host.online.partner_ready and not host.online_checkpoint().is_empty()), "The returning wingmate can resume the saved flight")
	host.restore_flight(host.online_checkpoint())
	check(await wait_for(func(): return guest.state == "flight" and guest.score == 4321), "Resume restores the run after a network disconnect")
	# Stop this guest's input stream without ending the real ENet session.
	guest.set_physics_process(false)
	var wing_id: int = guest.online.multiplayer.get_unique_id()
	var stream: Dictionary = host.online.guests[wing_id].controls
	guest.online.send_input(guest.flight_network.revision, Vector2.RIGHT, Vector2.UP, true, false)
	check(await wait_for(func(): return stream.get("auto_aim",false)), "A real guest input packet arms flight auto-aim")
	check(host.online.has_fresh_controls(1) and host.online.controls(1).get("move")==Vector2.RIGHT, "Recently received Wi-Fi movement remains active")
	stream.at = Time.get_ticks_msec() - host.online.INPUT_TIMEOUT_MS
	check(not host.online.has_fresh_controls(1) and not host.online.controls(1).has("auto_aim") and not host.online.controls(1).has("move"), "Stale Wi-Fi controls release movement and auto-fire together")
	guest.online.send_input(guest.flight_network.revision, Vector2.LEFT, Vector2.ZERO, true, false)
	check(await wait_for(func(): return host.online.controls(1).get("move")==Vector2.LEFT and host.online.has_fresh_controls(1)), "Fresh Wi-Fi input restores control without a rejoin")
	guest.set_physics_process(true)
	host.finish(false)
	host.online.close()
	check(await wait_for(func(): return guest.online.mode==guest.online.OFFLINE), "Unplanned host disconnection returns to the connection screen")
	check(host.online.host("127.0.0.1",custom_port,true), "Host can reopen an address-join lobby")
	guest.online.join_address("127.0.0.1",custom_port)
	check(await wait_for(func(): return guest.online.has_partner()), "Address joins can be remembered too")
	host.online.close()
	check(await wait_for(func(): return guest.online.mode==guest.online.OFFLINE), "A lost address-join lobby can be retried")
	var alternate=make_deck("AnotherHost")
	check(alternate.online.host("127.0.0.1",custom_port,true), "A different host can reuse the address")
	guest.online.rejoin_last_lobby()
	check(await wait_for(func(): return guest.online.mode==guest.online.OFFLINE), "Rejoin never silently admits a different host at the same address")
	check(guest.online.last_host_name()==host.online.pilot_name and not guest.online.has_partner(), "A failed retry does not replace the remembered host")
	guest.online.forget_last_lobby()
	check(guest.online.last_host_name().is_empty() and not guest.online.rejoin_last_lobby() and guest.buttons.all(func(b):return not b.has_meta("rejoin_lobby")), "Forgetting removes the rejoin control and clears the room key")
	alternate.online.close()
	_done()

func _done():
	for file in test_files:
		DirAccess.remove_absolute(file)
	print("Online regression checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
