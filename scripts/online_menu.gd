extends RefCounted
const CardTrade=preload("res://scripts/card_trade.gd")
var trade
var trade_open:=false

var game
var session
var display_name = ""
var host_address = ""
var host_port = ""
var invite = ""
var selected_friend = ""
var selected_pilot = 0
var connect_tab = "invite"
var selected_server = 0
var join_endpoint = ""
var join_port = str(30741)
var directory_url = ""
var manual_hosting := false
var _copying_invite = false
var _fields_and_lists: Array[Control] = []
var _refresh_pending := false

func _init(flight, online):
	game = flight
	session = online
	trade=CardTrade.new(game,session)
	trade.changed.connect(_trade_changed,CONNECT_DEFERRED)
	display_name = session.pilot_name
	host_address = session.address
	host_port = str(session.port)
	directory_url = session.directory_url
	# A guest can browse favorites while a host changes the destination or leaves.
	# A stale local overlay must not continue to look like a live lobby.
	session.changed.connect(_locker_session_changed,CONNECT_DEFERRED)

func _locker_session_changed():
	if game.state not in ["loadout_locker","locker_confirm"] or not game.locker.network_local or session.running: return
	if session.mode==session.OFFLINE or (session.mode==session.GUEST and not session.has_partner()) or not game.locker.allowed(0):
		game.locker.leave()

func show():
	_refresh_pending = false
	if session.mode == session.HOST or session.has_partner():
		if trade_open and not session.running and trade.valid_peer(trade.selected_peer):trade.draw(trade.selected_peer,_trade_back)
		else:
			trade_open=false
			_show_lobby()
	else:
		trade_open=false
		_show_connect()

func _trade_changed():
	if game.state=="online_lobby" and not session.running:refresh()

func open_card_trade():
	if session.running or not session.has_partner():return
	var id:int=selected_pilot if trade.valid_peer(selected_pilot) else session.partner_id
	if not trade.valid_peer(id):return
	trade_open=true
	trade.selected_peer=id
	trade.journal_open=false
	trade.journal_page=0
	trade.sync_lobby(true)
	trade.draw(id,_trade_back)

func _trade_back():
	if trade.journal_open:
		trade.show_journal(false)
		return
	trade_open=false
	show()

func refresh():
	if game.controller_keyboard != null:
		_refresh_pending = true
		return
	var state: String = game.state
	var focused := game.get_viewport().gui_get_focus_owner() as Control
	var position := focused.position if focused != null else Vector2.INF
	show()
	if game.state == state: game.focus_spatial_menu_at(position)

func finish_edit():
	if _refresh_pending: refresh()

func _browser_only() -> bool:
	return OS.has_feature("web")

func _ws_available() -> bool:
	return session.has_method("host_websocket")

func _show_connect():
	game.state = "online"
	_background("Online co-op", "Host or join a crew of up to four pilots.")
	game.menu_card(Rect2(40,156,502,382),game.ICE)
	game.menu_card(Rect2(599,156,512,382),game.GOLD)
	var connecting = session.mode == session.GUEST or session.is_searching()
	_field("Pilot name", display_name, Vector2(56, 172), 470, 24, func(value): display_name = value, connecting)
	if _browser_only():
		connect_tab = "invite"
		game.wrapped_caption("Browser clients join a private browser-compatible lobby. Ask a native host for their full invite.", Vector2(56,248), 470, 17, game.MUTED)
		game.wrapped_caption("HTTPS pages need a trusted WSS endpoint. Local HTTP pages may use WS. Wi-Fi discovery and automatic hosting are unavailable in browsers.", Vector2(56,350), 470, 15, game.MUTED)
	elif manual_hosting:
		_field("Host address to share", host_address, Vector2(56, 248), 338, 253, func(value): host_address = value, connecting)
		_field("Port", host_port, Vector2(414, 248), 112, 5, func(value): host_port = value, connecting)
		game.button("Host private", Vector2(56, 320), 228, _host, true).disabled = connecting
		game.button("Host public", Vector2(296, 320), 230, _host.bind(true)).disabled = connecting
		game.wrapped_caption("Internet hosts may need to forward the UDP port.", Vector2(56, 370), 470, 15, game.MUTED)
		if _ws_available():
			var ws_button: Button = game.button("Host browser-compatible game", Vector2(56,410), 470, _host_browser)
			ws_button.disabled = connecting
			ws_button.set_meta("browser_host", true)
			ws_button.tooltip_text = "Private WebSocket lobby. Enter a local IP and TCP port above."
	else:
		game.button("Host internet game", Vector2(56, 248), 470, _host_internet, true).disabled = connecting
		game.wrapped_caption("Internet hosting tries to open a temporary UDP port on your router.", Vector2(56, 299), 470, 15, game.MUTED)
		game.button("Host Wi-Fi game", Vector2(56, 367), 470, _host_wifi).disabled = connecting
		game.wrapped_caption("Players on your local network can find and join this lobby.", Vector2(56, 416), 470, 15, game.MUTED)
	if not _browser_only():
		var manual: Button = game.button("Quick hosting" if manual_hosting else "Manual hosting", Vector2(56, 480), 470, _toggle_manual_hosting)
		manual.set_meta("manual_hosting", true)
		manual.disabled = connecting
	var tabs := [["Invite", "invite", 98], ["Wi-Fi", "wifi", 62], ["Public servers", "public", 127], ["By address", "address", 90], ["Friends", "friends", 79]]
	if _browser_only(): tabs = [["Invite", "invite", 98]]
	var tab_x := 615
	for tab in tabs:
		var tab_button: Button = game.button(tab[0], Vector2(tab_x, 170), tab[2], _open_tab.bind(tab[1]), connect_tab == tab[1])
		tab_button.set_meta("online_tab", tab[1])
		tab_button.add_theme_font_size_override("font_size", 15)
		tab_button.disabled = connecting
		tab_x += int(tab[2]) + 6
	match connect_tab:
		"invite": _join_by_invite(connecting)
		"wifi": _wifi_games(connecting)
		"public": _public_servers(connecting)
		"address": _join_by_address(connecting)
		"friends": _friends(connecting)
	var back_button: Button = game.button("Cancel connection" if connecting else "Return to hangar", Vector2(56, 580), 280, back)
	if not session.last_host_name().is_empty():
		var rejoin: Button = game.button("Rejoin last lobby", Vector2(369, 580), 400, _rejoin, true)
		rejoin.text += "  /  " + session.last_host_name()
		rejoin.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rejoin.set_meta("rejoin_lobby", true)
		rejoin.tooltip_text = game.localized("Last host: %s") % session.last_host_name()
		rejoin.disabled = connecting
		var forget: Button = game.button("Forget lobby", Vector2(789, 580), 306, session.forget_last_lobby)
		forget.disabled = connecting
	var compatibility: Button = game.button("Cross-platform help", Vector2(810,93), 285, _show_compatibility)
	compatibility.disabled = session.mode != session.OFFLINE or session.is_searching()
	compatibility.set_meta("crossplay_help", true)
	game.setup_spatial_menu(_fields_and_lists)
	if connecting:
		back_button.grab_focus()
	_status()

func _join_by_invite(connecting: bool):
	game.wrapped_caption("Paste the full browser-compatible invite from your host." if _browser_only() else "Ask the host for an invite code from their lobby.", Vector2(615, 237), 480, 16, game.MUTED)
	var input = _field("Invite code", invite, Vector2(615, 286), 480, session.MAX_INVITE_LENGTH, func(value): invite = value, connecting)
	if not connecting:
		input.text_submitted.connect(func(_value): _join())
	game.button("Join by invite", Vector2(615, 365), 230, _join, true).disabled = connecting
	var paste: Button = game.button("Paste and join", Vector2(863, 365), 232, _paste_and_join)
	paste.disabled = connecting or not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)

func _show_compatibility():
	game.state = "online"
	_background("Cross-platform help", "Use the same Nightwake release and online protocol on both devices.")
	game.menu_card(Rect2(40,156,1071,383),game.ICE)
	game.caption("Native co-op  /  UDP",Vector2(56,172),22,game.ICE)
	game.wrapped_caption("Compatible desktop and mobile builds use the same online protocol. Join by invite or use the same Wi-Fi network. Internet hosts may need UDP forwarding.",Vector2(56,208),1035,17,game.WHITE)
	game.caption("Browser-compatible co-op  /  WebSocket",Vector2(56,279),22,game.GOLD)
	game.wrapped_caption(("A native host uses Manual hosting and shares a full private browser-compatible invite. WebSocket and UDP lobbies are separate. HTTPS requires a trusted WSS endpoint; there is no automatic browser discovery." if _ws_available() else "Browser cross-play is not available in this build. Use native desktop or mobile builds for online co-op."),Vector2(56,315),1035,17,game.WHITE)
	game.caption("Compatibility limits",Vector2(56,394),22,game.ICE)
	game.wrapped_caption("Older revisions, retro cartridge ports and licensed console builds are not automatically compatible with modern online lobbies. If an invite is rejected, update both players and ask for a fresh invite using the correct transport.",Vector2(56,430),1035,17,game.WHITE)
	game.button("Back to online co-op",Vector2(56,580),420,show,true)
	game.setup_spatial_menu()

func _host_browser():
	if not _ws_available() or _browser_only():return
	if not host_port.is_valid_int() or host_port.to_int()<1024 or host_port.to_int()>65535:
		session.note = "Enter a TCP port from 1024 to 65535."
		show()
		return
	_save_draft()
	session.host_websocket(host_address.strip_edges(), host_port.to_int())

func _toggle_manual_hosting():
	manual_hosting = not manual_hosting
	show()
	game.focus_menu_control("manual_hosting", true)

func _open_tab(tab: String):
	connect_tab = tab
	selected_server = 0
	show()
	game.focus_menu_control("online_tab", tab)
	if tab == "wifi" and session.mode == session.OFFLINE and not session.is_searching():
		_search(false, true)

func _wifi_games(connecting: bool):
	game.caption("Use the same Wi-Fi network on both devices.", Vector2(615, 230), 16, game.MUTED)
	_server_list(session.wifi_rooms, Vector2(615, 269), Vector2(480, 149), connecting, true)
	game.button("Find Wi-Fi games", Vector2(615, 454), 230, _search.bind(false, true), true).disabled = connecting
	var join_button: Button = game.button("Join selected game", Vector2(863, 454), 232, _join_public.bind(true), true)
	join_button.disabled = connecting or session.wifi_rooms.is_empty()
	if not join_button.disabled:
		join_button.grab_focus()

func _public_servers(connecting: bool):
	_field("Public directory URL (blank for LAN)", directory_url, Vector2(615,222), 480, 253, func(value): directory_url = value, connecting)
	_server_list(session.directory.rooms, Vector2(615,293), Vector2(480,126), connecting)
	game.button("Refresh servers", Vector2(615, 430), 230, _search.bind(false)).disabled = connecting
	game.button("Quick join", Vector2(863, 430), 232, _search.bind(true), true).disabled = connecting
	game.button("Join selected server", Vector2(615, 481), 480, _join_public).disabled = connecting or session.directory.rooms.is_empty()

func _server_list(rooms: Array, position: Vector2, size: Vector2, connecting: bool, wifi := false):
	var list := _list(position, size, connecting)
	for room in rooms:
		list.add_item("%s   /   %d/%d" % [room.name, room.pilots, session.MAX_PILOTS])
		list.set_item_tooltip(list.item_count-1, _endpoint_label(room.address,room.port))
	if list.item_count > 0:
		selected_server = clampi(selected_server,0,list.item_count-1)
		list.select(selected_server)
		list.item_selected.connect(func(index): selected_server = index)
		list.item_activated.connect(func(index):
			selected_server = index
			if not connecting: _join_public(wifi))
	else:
		list.add_item(game.localized("Wi-Fi games will appear here." if wifi else "Refresh to find open lobbies."))
		list.set_item_disabled(0,true)
		list.focus_mode = Control.FOCUS_NONE

func _join_by_address(connecting: bool):
	_field("Server IP or hostname", join_endpoint, Vector2(615,235), 345, 253, func(value): join_endpoint = value, connecting)
	var port_input = _field("UDP port", join_port, Vector2(975,235), 120, 5, func(value): join_port = value, connecting)
	if not connecting:
		port_input.text_submitted.connect(func(_value): _join_direct())
	game.button("Join server", Vector2(615, 330), 480, _join_direct, true).disabled = connecting
	game.wrapped_caption("Enter the host’s address and UDP port for a Wi-Fi or public lobby. Private games need an invite.", Vector2(615,397), 468, 17, game.MUTED)

func _list(position: Vector2, size: Vector2, connecting: bool) -> ItemList:
	var list := ItemList.new()
	list.position = position
	list.size = size
	list.add_theme_font_size_override("font_size", 17)
	list.add_theme_constant_override("v_separation", 7)
	list.focus_mode = Control.FOCUS_NONE if connecting else Control.FOCUS_ALL
	game.ui.add_child(list)
	_fields_and_lists.append(list)
	return list

func _endpoint_label(endpoint: String, port: int) -> String:
	return "%s  /  UDP %d" % [endpoint,port]

func _friends(connecting: bool):
	if session.friends.is_empty():
		game.caption("Send or accept a friend request in a lobby.", Vector2(615, 242), 17, game.MUTED)
		return
	var list := _list(Vector2(615,222),Vector2(480,242),connecting)
	var ids = session.friends.keys()
	ids.sort_custom(func(a, b): return session.friends[a].name.naturalnocasecmp_to(session.friends[b].name) < 0)
	if not session.friends.has(selected_friend):
		selected_friend = ids[0]
	for id in ids:
		var friend = session.friends[id]
		list.add_item(friend.name)
		list.set_item_tooltip(list.item_count - 1, friend.address if not friend.address.is_empty() else game.localized("Join by invite the first time this friend hosts."))
	list.select(ids.find(selected_friend))
	list.item_selected.connect(func(index): selected_friend = ids[index])
	list.item_activated.connect(func(index):
		selected_friend = ids[index]
		if not connecting: _join_saved())
	list.focus_mode = Control.FOCUS_NONE if connecting else Control.FOCUS_ALL
	game.button("Join selected friend", Vector2(615, 476), 228, _join_saved)
	game.buttons.back().disabled = connecting
	game.button("Remove selected friend", Vector2(853, 476), 242, _remove_saved)
	game.buttons.back().disabled = connecting
	game.caption("Your friend needs to have a lobby open.", Vector2(615, 524), 15, game.MUTED)

func _show_lobby():
	var hosting = session.mode == session.HOST
	game.state = "online_lobby"
	_background("Co-op lobby", "Outfit your pilot before launch.")
	game.menu_card(Rect2(40,156,508,386),game.ICE)
	game.menu_card(Rect2(599,156,512,386),game.GOLD)
	_single_line(game.localized("YOUR LOADOUT  /  ") + session.pilot_name, Vector2(56, 170), 476, 17, game.ICE)
	var stats = game.CREW[game.rig]
	game.button(game.localized("%s    /    %d hull    /    %d rail range") % [game.localized(game.rig), stats[0], stats[1]], Vector2(56, 209), 476, _cycle.bind(0))
	game.caption(stats[8], Vector2(68, 251), 15, game.MUTED)
	game.button(game.localized(game.tracks[0]) + "    /    " + game.localized(game.PATHS[game.tracks[0]][0]), Vector2(56, 291), 476, _cycle.bind(1))
	game.button(game.hardpoints[0], Vector2(56, 347), 476, _cycle.bind(2))
	game.buttons.back().icon = game.icons[game.hardpoints[0]]
	game.caption(game.HARDPOINTS[game.hardpoints[0]], Vector2(68, 390), 15, game.MUTED)
	if hosting:
		game.button("Choose map and danger", Vector2(56, 449), 476, game.difficulty_screen.bind(session.guests.size()+1), true)
		var checkpoint = game.online_checkpoint()
		session.set_destination(game.selected_destination(), checkpoint)
		if not checkpoint.is_empty():
			game.button(game.localized("Resume flight  /  %s") % game.localized(checkpoint.run_map), Vector2(56, 496), 476, game.restore_flight.bind(checkpoint), true)
			game.buttons.back().disabled = not game.online_can_launch()
			if game.online_can_launch(): game.buttons.back().grab_focus()
	else:
		game.button("Cancel ready" if session.local_ready else "Ready for launch", Vector2(56, 449), 476, _ready_up, true)
	_partner(hosting)
	game.button("Close lobby" if hosting else "Leave lobby", Vector2(56, 580), 244, back)
	# This device owns one actual pilot. Host inspection of a guest on the right
	# must never change whose local favorites the button opens.
	if game.locker.allowed(0):
		var locker_button: Button = game.button(game.locker.msg("Loadout Locker"), Vector2(312,580), 244, _open_locker)
		locker_button.set_meta("online_locker",true)
	var cards_button:Button=game.button("Card Collection",Vector2(568,580),244,_open_card_collection)
	cards_button.set_meta("online_card_collection",true)
	if trade.valid_peer(selected_pilot):
		var has_offer:bool=not trade.offer_for(selected_pilot).is_empty()
		var card_button:Button=game.button("Ship Cards / OFFER" if has_offer else "Ship Cards trade",Vector2(824,580),272,open_card_trade,has_offer)
		card_button.set_meta("card_trade",true)
	game.setup_spatial_menu()
	_status()

func _open_card_collection():
	if game.state!="online_lobby" or session.running:return
	game.cards_ui.open_lobby()

func _open_locker():
	if game.state != "online_lobby" or session.running or (session.mode!=session.HOST and not session.has_partner()) or not game.locker.allowed(0): return
	game.locker.show(0,_locker_return,true)

func _locker_return():
	if session.running: return
	show()
	if game.state=="online_lobby": game.focus_menu_control("online_locker",true)

func _partner(hosting: bool):
	game.caption(game.localized("CREW  /  %d of %d") % [session.roster.size(),session.MAX_PILOTS], Vector2(615, 170), 17, game.GOLD)
	var targets: Array = session.guests.keys() if hosting else [session.SERVER]
	if selected_pilot not in targets:
		selected_pilot = targets[0] if not targets.is_empty() else 0
	for i in session.MAX_PILOTS:
		var position := Vector2(615,199+i*44)
		if i >= session.roster.size():
			_single_line(game.localized("Open seat"), position+Vector2(8,8), 460, 16, game.MUTED, false)
			continue
		var pilot: Dictionary = session.roster[i]
		var label := "P%d   %s   /   %s" % [i+1,pilot.name,game.localized("Host" if i==0 else ("Ready" if pilot.ready else "Choosing a loadout"))]
		var card_keys:Array=pilot.get("ship_cards",[])
		var badge_keys:Array=pilot.get("ship_card_badges",[])
		var card_note:String="Cards: "+(", ".join(card_keys) if not card_keys.is_empty() else "None")
		if not badge_keys.is_empty():card_note+=" / "+", ".join(badge_keys)
		var local_id: int = session.SERVER if hosting else session.multiplayer.get_unique_id()
		if pilot.id==local_id: label+=game.localized("  /  You")
		if not card_keys.is_empty():label+="  /  %d cards"%card_keys.size()
		if hosting and i>0:
			var choose: Button = game.button(label, position, 480, _select_pilot.bind(pilot.id), selected_pilot==pilot.id)
			choose.add_theme_font_size_override("font_size", 16)
			choose.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			choose.tooltip_text = "  /  ".join(pilot.loadout.map(game.localized))+"\n"+card_note
		else:
			var roster_label:Label=_single_line(label, position+Vector2(8,8), 460, 16, game.WHITE, false)
			roster_label.tooltip_text=label+"\n"+card_note
	if session.has_partner():
		var pilot: Dictionary = session.member(selected_pilot)
		var request: String = pilot.get("friend_request","")
		if session.is_friend(selected_pilot):
			game.caption("Saved friend",Vector2(615,387),17,game.ICE)
		elif request == "incoming":
			game.button("Accept friend request",Vector2(615,379),232,session.answer_friend.bind(true,selected_pilot),true)
			game.button("Decline",Vector2(861,379),160,session.answer_friend.bind(false,selected_pilot))
		elif request == "outgoing":
			game.caption("Friend request sent",Vector2(615,387),17,game.MUTED)
		else:
			game.button("Send friend request",Vector2(615,379),280,session.request_friend.bind(selected_pilot))
	if hosting:
		if session.has_method("is_websocket") and session.is_websocket():
			game.button("Copy browser-compatible invite",Vector2(615,427),480,_copy_direct_invite,true)
			_single_line("Sharing %s  /  TCP %d" % [session.host_endpoint,session.host_game_port],Vector2(615,472),480,15,game.MUTED,false)
			_single_line("Private WebSocket lobby",Vector2(615,500),480,15,game.GOLD,false)
			return
		var automatic: bool = session.is_automatic_host()
		game.button("Copy invite code",Vector2(615,427),480 if automatic else 228,_copy_invite,true).disabled = _copying_invite
		if not automatic:
			game.button("Copy direct invite",Vector2(855,427),240,_copy_direct_invite)
		_single_line(game.localized("Sharing %s  /  UDP %d") % [session.host_endpoint,session.host_game_port],Vector2(615,472),480,15,game.MUTED)
		var visibility := "Private internet lobby" if automatic else "Private lobby"
		if session.wifi_lobby:
			visibility = "Visible to Wi-Fi players" if session.lan_available else "Wi-Fi discovery unavailable"
		elif session.public_lobby:
			visibility = "Public on the local network" if session.lan_available else "Public by address"
			if not session.directory.status.is_empty(): visibility = session.directory.status
		_single_line(visibility,Vector2(615,500),480,15,game.GOLD)
	elif not session.roster.is_empty():
		var plan: Dictionary = session.roster[0].get("destination", {})
		if not plan.is_empty():
			_single_line(game.localized("Planned stage  /  %s") % game.localized(plan.map), Vector2(615,427),480,18,game.ICE,false)
			_single_line(game.localized("Danger %d  /  %s") % [plan.danger,_format_label(plan)], Vector2(615,456),480,15,game.MUTED,false)
			if plan.has("resume"):
				var saved: String = game.localized("Saved flight  /  %s  /  Danger %d") % [game.localized(plan.resume.map), plan.resume.danger]
				if plan.resume.get("mode","") == "Boss Circuit": saved += "  /  " + _circuit_label(plan.resume)
				_single_line(saved,Vector2(615,489),480,15,game.GOLD,false)

func _circuit_label(plan: Dictionary) -> String:
	var route: int = clampi(plan.get("circuit",0),0,game.FlightModes.CIRCUIT_NAMES.size()-1)
	return game.localized(game.FlightModes.CIRCUIT_NAMES[route])

func _format_label(plan: Dictionary) -> String:
	var mode: String = plan.get("mode","Standard")
	return game.localized(mode) + ("  /  "+_circuit_label(plan) if mode=="Boss Circuit" else "")

func _select_pilot(id: int):
	selected_pilot = id
	refresh()

func _background(title: String, subtitle: String):
	_fields_and_lists.clear()
	game.draw_menu_background(.93)
	game.caption(title, Vector2(53, 35), 49)
	game.caption(subtitle, Vector2(56, 110), 18, game.MUTED)

func _status():
	var message:String=session.note
	if trade.model()!=null and not trade.model().pending_trades(0).is_empty():
		if not message.is_empty():message+=" / "
		message+="Cards reserved: reconnect to your friend to finish the trade."
	_single_line(message, Vector2(56, 548), 1040, 17, game.GOLD)

func _single_line(value: String, position: Vector2, width: int, font_size: int, tint: Color, translate := true):
	var label = game.caption(value, position, font_size, tint, translate)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.set_deferred("size", Vector2(width,label.size.y))
	label.tooltip_text = label.text
	return label

func _field(label: String, value: String, position: Vector2, width: int, limit: int, update: Callable, locked: bool) -> LineEdit:
	game.caption(label, position, 15, game.MUTED)
	var input = LineEdit.new()
	input.text = value
	input.max_length = limit
	input.position = position + Vector2(0, 25)
	input.size = Vector2(width, 38)
	input.editable = not locked
	input.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	input.set_meta("field_label", game.localized(label))
	input.add_theme_stylebox_override("normal", game.box(game.INK, game.MUTED))
	input.add_theme_font_size_override("font_size", 16)
	input.text_changed.connect(update)
	game.ui.add_child(input)
	_fields_and_lists.append(input)
	if game.polish_nightmare:
		game.PolishNightmare.translate_popup(input.get_menu())
	return input

func back():
	if trade_open:
		_trade_back()
		return
	if session.mode == session.OFFLINE and not session.is_searching():
		_save_draft()
		game.hangar()
	else:
		session.close()

func _save_draft():
	var number = host_port.to_int()
	session.directory_url = directory_url.strip_edges()
	var valid = host_port.is_valid_int() and number >= 1024 and number <= 65535
	session.save_profile(display_name, host_address.strip_edges() if valid else session.address, number if valid else session.port)

func _host(listed := false):
	if not host_port.is_valid_int():
		session.note = game.localized("Enter a UDP port from 1024 to 65535.")
		show()
		return
	_save_draft()
	session.host(host_address.strip_edges(), host_port.to_int(), listed)

func _host_wifi():
	_save_draft()
	session.host_wifi()

func _host_internet():
	_save_draft()
	session.host_internet()

func _join():
	_save_draft()
	session.join_invite(invite)

func _paste_and_join():
	var code := DisplayServer.clipboard_get().strip_edges()
	if code.length() <= session.MAX_INVITE_LENGTH:
		invite = code
	_save_draft()
	session.join_invite(code)

func _rejoin():
	_save_draft()
	session.rejoin_last_lobby()

func _join_direct():
	_save_draft()
	session.join_address(join_endpoint.strip_edges(),join_port.to_int() if join_port.is_valid_int() else 0)

func _search(random: bool, wifi := false):
	_save_draft()
	selected_server = 0
	session.find_public(random, wifi)

func _join_public(wifi := false):
	var rooms: Array = session.wifi_rooms if wifi else session.directory.rooms
	if selected_server < 0 or selected_server >= rooms.size():
		return
	_save_draft()
	var room: Dictionary = rooms[selected_server]
	session.join_address(room.address,room.port)

func _join_saved():
	_save_draft()
	session.join_friend(selected_friend)

func _remove_saved():
	_save_draft()
	session.remove_friend(selected_friend)

func _copy_invite():
	if _copying_invite:
		return
	if session.is_automatic_host():
		_copy_direct_invite()
		return
	_copying_invite = true
	var direct: String = session.invite_code()
	session.note = game.localized("Preparing invite code…")
	show()
	var code: String = await session.share_short_invite()
	_copying_invite = false
	if game.state != "online_lobby" or direct != session.invite_code():
		return
	if code.is_empty():
		_copy_direct_invite()
		return
	DisplayServer.clipboard_set(code)
	session.note = game.localized("Invite code %s copied.") % code
	show()

func _copy_direct_invite():
	DisplayServer.clipboard_set(session.invite_code())
	session.note = game.localized("Invite copied. Send it to your wingmate.")
	refresh()

func _ready_up():
	game.online_refresh_loadout(not session.local_ready)

func _cycle(part: int):
	match part:
		0: game.rig = game.next_rig(game.rig)
		1:
			var builds = game.PATHS.keys()
			game.tracks[0] = builds[(builds.find(game.tracks[0]) + 1) % builds.size()]
		2:
			var weapons = game.HARDPOINTS.keys()
			game.hardpoints[0] = weapons[(weapons.find(game.hardpoints[0]) + 1) % weapons.size()]
	if game.locker.allowed(0): game.locker.remember(0)
	game.save_settings()
	game.online_refresh_loadout(false)
	game.buttons[part].grab_focus()
