extends "res://tests/online_regression.gd"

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
	print("Invite regression complete")
	_done()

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
