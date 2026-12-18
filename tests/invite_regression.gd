extends "res://tests/online_regression.gd"

class TestGateway extends RefCounted:
	var released_port := 0
	var renewed_port := 0
	var lease_seconds := 0

	func add_port_mapping(port: int, _internal_port: int, _description: String, _protocol: String, duration: int) -> int:
		renewed_port = port
		lease_seconds = duration
		return OK

	func delete_port_mapping(port: int, _protocol: String) -> int:
		released_port = port
		return OK

class TestInternetSession extends "res://scripts/online_session.gd":
	var gateway := TestGateway.new()
	var allow_mapping := false

	func _discover_router(_port: int) -> Dictionary:
		return {"gateway": gateway, "endpoint": "127.0.0.1"} if allow_mapping else {}

func _run_checks():
	var host = make_deck("InviteHost")
	var guest = make_deck("InviteGuest")
	var port := 48000 + OS.get_process_id() % 1000
	check(host.online.host("127.0.0.1", port), "Private local host starts")
	var local_code: String = await host.online.share_short_invite()
	check(local_code.length() == 6, "Local sharing produces six characters")
	var repeated: String = await host.online.share_short_invite()
	check(repeated == local_code, "Copying again preserves the active code")
	await host.online_menu._copy_invite()
	check(host.online.note.contains(local_code), "The lobby copy button uses the six-character code")
	var public_lobbies: Dictionary = await guest.online._lan.search(self, host.online.PROTOCOL)
	check(not public_lobbies.get("rooms", []).any(func(room): return room.port == port), "Local invite keeps the private host out of discovery")
	var unknown := "AAAAAA" if local_code != "AAAAAA" else "BBBBBB"
	check(guest.online.join_invite(unknown), "A well-formed unknown code starts a lookup")
	check(await wait_for(func(): return not guest.online.is_searching()), "Unknown lookup completes")
	check(guest.online.mode == guest.online.OFFLINE, "An unknown code cannot join")
	check(guest.online.join_invite(" " + local_code.to_lower() + " "), "A short invite accepts lowercase and surrounding spaces")
	check(await wait_for(guest.online.has_partner), "Short code connects to a private host over LAN")
	guest.online.close()
	check(await wait_for(func(): return not host.online.has_partner()), "Host releases the departed guest")
	check(guest.online.join_invite(host.online.invite_code()), "A direct invite remains available")
	check(await wait_for(guest.online.has_partner), "A direct invite still connects")
	host.online.close()
	check(await wait_for(func(): return guest.online.mode == guest.online.OFFLINE), "Closing the host ends the session")

	var url := OS.get_environment("NIGHTWAKE_TEST_DIRECTORY")
	if not url.is_empty():
		await _check_directory(host, guest, port, url)
	await _check_internet_host(guest)
	print("Invite regression complete")
	_done()

func _check_internet_host(guest):
	var session := TestInternetSession.new()
	var host = make_deck("InternetHost", session)
	var host_button: Button = host.buttons[0]
	check(host_button.text == "Host internet game", "Internet hosting is on the first co-op screen")
	host_button.pressed.emit()
	check(session.is_searching(), "Internet setup starts in the background")
	check(await wait_for(func(): return not session.is_searching()), "Unavailable router setup finishes")
	check(session.mode == session.OFFLINE and session.note.contains("Manual hosting"), "Unavailable automatic hosting points to manual hosting")
	session.allow_mapping = true
	host.buttons[0].pressed.emit()
	var cancelled_port := session._router_port
	host.online_menu.back()
	check(await wait_for(func(): return session._router_thread == null), "Cancelling waits for router cleanup in the background")
	check(session.mode == session.OFFLINE and session.gateway.released_port == cancelled_port, "Cancelling removes the lease and keeps the lobby closed")
	session.gateway.released_port = 0
	var manual_address: String = session.address
	var manual_port: int = session.port
	host.buttons[0].pressed.emit()
	check(await wait_for(session.is_automatic_host), "Automatic hosting opens a private lobby")
	check(not session.public_lobby and not session.wifi_lobby, "The automatic lobby stays private")
	check(session.address == manual_address and session.port == manual_port, "Automatic hosting keeps the manual settings")
	await host.online_menu._copy_invite()
	check(session.note.contains("Invite copied"), "The lobby copies an invite without directory lookup")
	check(guest.online.join_invite(session.invite_code()), "Internet invite contains the playable address and port")
	check(await wait_for(guest.online.has_partner), "A guest joins the automatic lobby by invite")
	var game_port: int = session.host_game_port
	session._router_renew_at = Time.get_ticks_msec()
	check(await wait_for(func(): return session._router_thread == null and session._router_renew_at > Time.get_ticks_msec()), "The session renews its router lease in the background")
	check(session.gateway.renewed_port == game_port and session.gateway.lease_seconds > 0, "Router renewal uses the lobby's port and a temporary lease")
	session.close()
	check(await wait_for(func(): return session._router_thread == null and session._router_gateway == null), "Closing finishes router cleanup")
	check(session.gateway.released_port == game_port, "Closing deletes the lobby's UDP mapping")
	check(await wait_for(func(): return guest.online.mode == guest.online.OFFLINE), "Closing the host disconnects its guest")

func _check_directory(host, guest, port: int, url: String):
	host.online.directory_url = url
	guest.online.directory_url = url
	check(host.online.host("127.0.0.1", port), "Private internet host starts")
	var code: String = await host.online.share_short_invite()
	check(code.length() == 6 and not host.online.lan_available, "Directory issues a six-character code without LAN discovery")
	var listing: Dictionary = await guest.online.directory.search(url, host.online.PROTOCOL)
	check(listing.get("ok", false) and not listing.get("rooms", []).any(func(room): return room.port == port), "Directory invite keeps the private host out of the public list")
	check(guest.online.join_invite(code), "Guest starts a directory invite lookup")
	check(await wait_for(guest.online.has_partner, 6), "Directory lookup joins the private lobby")
	host.online.close()
	check(await wait_for(func(): return guest.online.mode == guest.online.OFFLINE), "Closing the directory host ends the session")
	var closed_invite: Dictionary = await guest.online.directory.resolve_invite(url, host.online.PROTOCOL, code)
	var deadline := Time.get_ticks_msec() + 1000
	while not closed_invite.is_empty() and Time.get_ticks_msec() < deadline:
		await create_timer(0.1).timeout
		closed_invite = await guest.online.directory.resolve_invite(url, host.online.PROTOCOL, code)
	check(closed_invite.is_empty(), "Closing the host retires the directory code")
