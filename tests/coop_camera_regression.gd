extends SceneTree

const Deck := preload("res://FlightDeck.tscn")
var game
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures+=1
		push_error(reason)

func choose(prefix: String, metadata := "") -> void:
	for button in game.buttons:
		if button.disabled: continue
		if (button.has_meta(metadata) if not metadata.is_empty() else button.text.begins_with(prefix)):
			button.pressed.emit()
			return
	check(false,"Missing title/menu action: "+ (prefix if metadata.is_empty() else metadata))

func key(physical: int, active: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode=physical
	event.keycode=physical
	event.pressed=active
	Input.parse_input_event(event)

func step_until(expect_split: bool, ticks: int) -> void:
	for i in ticks:
		await physics_frame
		if game.coop_split_active==expect_split: break

func run() -> void:
	var view := Deck.instantiate()
	game=view.get_node("GameViewport/FlightGame")
	game.settings_path="user://coop-camera-test-%d.cfg" % OS.get_process_id()
	root.add_child(view)
	await process_frame
	game=view.game
	game.sound=false
	game.music=false
	game.options()
	check(not game.couch_arrow_long,"Fresh settings preserve normal tap distance")
	choose("", "couch_arrow_long")
	check(game.couch_arrow_long,"Settings toggles long local arrow taps")
	game.couch_arrow_long=false
	var settings := ConfigFile.new()
	check(settings.load(game.settings_path)==OK and settings.get_value("flight","couch_arrow_long",false)==true,"Long tap setting saves to the profile")
	game.hangar()
	choose("Launch local co-op")
	choose("Choose difficulty")
	choose("", "launch_flight")
	check(game.pilots.size()==2 and game.state=="flight","Co-op launches from the hangar")
	if failures>0:
		quit(1)
		return
	check(not game.coop_split_active,"Ships begin in the shared view")
	var sites_before: Array = game.stage_sites
	game.stage_sites=[]
	var before_p2: Vector2 = game.pilots[1].p
	var before_p1: Vector2 = game.pilots[0].p
	key(KEY_RIGHT,true)
	key(KEY_RIGHT,false)
	Input.flush_buffered_events()
	check(not Input.is_key_pressed(KEY_RIGHT),"A quick pair is released before the physics frame")
	check(game.keyboard_direction(1)==Vector2.RIGHT and game.keyboard_direction(0)==Vector2.ZERO,"A quick arrow tap is buffered only for the couch co-op wingmate")
	for frame in 5: await physics_frame
	check(game.pilots[1].p.x>before_p2.x+3 and game.pilots[0].p.distance_to(before_p1)<0.1 and game.pilots[1].boost<=0.0 and game.pilots[1].cool==0.0,"A short arrow moves Pilot 2 without moving Pilot 1 or dashing")
	key(KEY_LEFT,true)
	key(KEY_LEFT,false)
	Input.flush_buffered_events()
	check(game.keyboard_direction(1)==Vector2.LEFT,"Opposite tap takes effect without a stale opposing buffer")
	for frame in 10: await physics_frame
	check(game.keyboard_direction(1)==Vector2.ZERO,"Released short taps expire")
	game.couch_arrow_long=true
	key(KEY_RIGHT,true)
	key(KEY_RIGHT,false)
	Input.flush_buffered_events()
	for frame in 10: await physics_frame
	check(game.keyboard_direction(1)==Vector2.RIGHT and game.keyboard_direction(0)==Vector2.ZERO,"Long taps outlast normal taps without affecting Pilot 1")
	for frame in 9: await physics_frame
	check(game.keyboard_direction(1)==Vector2.ZERO,"Long taps still expire")
	key(KEY_RIGHT,true)
	key(KEY_RIGHT,false)
	Input.flush_buffered_events()
	game.pause_run()
	game.resume()
	check(game.keyboard_direction(1)==Vector2.ZERO,"Pause and resume discard buffered steering")
	game.stage_sites=sites_before
	var initial_gap: float = game.pilots[1].p.x-game.pilots[0].p.x
	key(KEY_A,true)
	key(KEY_RIGHT,true)
	await step_until(true,300)
	key(KEY_A,false)
	key(KEY_RIGHT,false)
	check(game.coop_split_active,"Two real player inputs trigger separate views")
	check(game.pilots[1].p.x-game.pilots[0].p.x>initial_gap,"Both controller lanes move apart")
	if failures>0:
		quit(1)
		return
	var first: Dictionary = game.coop_panes[0]
	var second: Dictionary = game.coop_panes[1]
	for slot in 2:
		var pane: Dictionary = game.coop_panes[slot]
		pane.renderer.update_flight_camera()
		var own: Vector2 = pane.renderer.world_to_screen(game.pilots[slot].p)
		var rival: Vector2 = pane.renderer.world_to_screen(game.pilots[1-slot].p)
		check(pane.renderer.combat_screen().has_point(own),"A camera contains its own pilot")
		check(not pane.renderer.combat_screen().has_point(rival),"Far wingmate does not enter the wrong view")
		check(pane.display.visible and is_same(game.swarm,pane.renderer.swarm),"Independent clipping, shared enemies")
		var distance := roundi(Vector2(game.pilots[slot].p).distance_to(game.pilots[1-slot].p))
		check(pane.renderer.pilot_navigation_marker(1-slot)=="P%d %du"%[2-slot,distance],"Each split pane reports world distance from its own pilot")
		var bounds: Rect2 = pane.renderer.combat_screen()
		for corner in [bounds.position,bounds.end]:
			var badge: Rect2 = pane.renderer.offscreen_badge_rect(corner,Vector2.RIGHT,100.0,bounds)
			check(bounds.encloses(badge),"Long marker labels stay inside the pane")
	var saved_hp: float = game.pilots[1].hp
	game.pilots[1].hp=0
	var separation := roundi(Vector2(game.pilots[0].p).distance_to(game.pilots[1].p))
	check(first.renderer.pilot_navigation_marker(1)=="SOS P2 %du"%separation,"Offscreen downed wingmate reports SOS and distance")
	game.pilots[1].hp=1
	var prior_contract: Dictionary=game.contract
	game.contract={"kind":"jettison","carrier":1,"progress":0,"goal":1,"failed":false}
	game.sync_coop_cameras(true)
	check(first.renderer.pilot_navigation_marker(1)=="P2 !LOW CARGO %du"%separation,"Split pane identifies critically damaged cargo carrier and range")
	game.contract.progress=1
	game.sync_coop_cameras(true)
	check(first.renderer.pilot_navigation_marker(1)=="P2 !LOW %du"%separation,"Delivered cargo clears its marker immediately")
	game.contract=prior_contract
	game.pilots[1].hp=saved_hp
	game.sync_coop_cameras(true)
	check(game.pilot_navigation_marker(1)=="P2","Shared camera retains a plain pilot ID")
	check(first.renderer.camera_origin.x<second.renderer.camera_origin.x,"Player 1 and 2 are independently framed")
	check(first.display.position.x+first.display.size.x<second.display.position.x,"A gutter separates real viewports")
	# The overlap band retains the previous topology rather than flickering.
	var center := Vector2(2200,1260)
	game.set_physics_process(false)
	game.pilots[0].p=center-Vector2(410,0)
	game.pilots[1].p=center+Vector2(410,0)
	game.sync_coop_cameras(true)
	check(game.coop_split_active,"Hysteresis keeps the split at an intermediate gap")
	game.pause_run()
	await process_frame
	check(game.state=="pause" and game.coop_split_active,"Pause retains the genuine split in the background")
	game.resume()
	game.set_physics_process(true)
	key(KEY_D,true)
	key(KEY_LEFT,true)
	await step_until(false,290)
	key(KEY_D,false)
	key(KEY_LEFT,false)
	check(not game.coop_split_active and not first.display.visible and not second.display.visible,"Pilots regroup using normal movement")
	check(first.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Merged views shut down spare render targets")
	game.set_physics_process(false)
	game.pilots[0].p=center
	game.pilots[1].p=center+Vector2(0,470)
	game.sync_coop_cameras(true)
	check(game.coop_split_active,"Vertical separation also enters split view")
	game.pilots[1].hp=0
	game.sync_coop_cameras(true)
	check(game.coop_split_active,"A downed pilot retains a view until the teammate comes back")
	game.pilots[1].p=center+Vector2(20,20)
	game.sync_coop_cameras(true)
	check(not game.coop_split_active,"Reunion near a downed pilot restores shared framing")

	game.polish_nightmare=false
	check(game.revive_marker_status(1)=="REVIVING 0%","A nearby living wingmate can start the revive")
	check(game.revive_assist_hint(1)=="P1 HOLD 2.0s","Badge identifies helper and full hold duration")
	game.move_pilot(1,1.0)
	check(game.revive_marker_status(1)=="REVIVING 50%","The live badge tracks earned rescue progress")
	check(game.revive_assist_hint(1)=="P1 HOLD 1.0s","Hint tracks actual remaining hold time")
	game.pilots[1].p=center+Vector2(game.REVIVE_RANGE,0)
	game.move_pilot(1,.25)
	check(game.revive_marker_status(1)=="FADING 37%","At the actual range boundary, stored progress is fading, not reviving")
	check(game.revive_assist_hint(1)=="P1 CLOSE 1u","Strict radius boundary still requires approach")
	game.pilots[1].p=center+Vector2(game.REVIVE_RANGE+20,0)
	check(game.revive_assist_hint(1)=="P1 CLOSE 21u","Outside range shows conservative additional distance")
	game.pilots[1].p=center+Vector2(20,0)
	game.pilots[0].towing=true
	game.pilots[0].tow_target=1
	check(game.revive_marker_status(1)=="BEING TOWED","Tow takes precedence even inside rescue range")
	check(game.pilot_navigation_marker(0)=="P1 TOW P2","A visible carrier's navigation marker identifies the disabled towed pilot")
	game.polish_nightmare=true
	check(game.pilot_navigation_marker(0)=="P1 HOL P2","Tow annotation uses localized wording")
	game.polish_nightmare=false
	check(game.revive_assist_hint(1)=="P1 RELEASE TOW","Tow hint reports the carrier and release action")
	game.polish_nightmare=true
	check(game.revive_assist_hint(1)=="P1 ZWOLNIJ HOL","Rescue helper label is localized")
	game.polish_nightmare=false
	game.move_pilot(1,.25)
	check(game.pilots[1].revive==0.0 and game.pilots[1].hp==0,"Tow does not accidentally revive the pilot")
	game.pilots[0].towing=false
	game.move_pilot(1,game.REVIVE_SECONDS)
	check(game.pilots[1].hp>0,"Releasing the tow allows a complete ordinary revive")

	for count in [3,4]:
		game.launch(count)
		game.pilots[0].p=center+Vector2(-510,-500)
		game.pilots[1].p=center+Vector2(510,500)
		game.sync_coop_cameras(true)
		check(game.coop_split_active and game.coop_panes.size()>=count,"Three/four pilots have independent panes")
		for i in count:
			var pane: Dictionary = game.coop_panes[i]
			check(pane.display.visible,"All occupied panes are visible")
			check(game.touch_pilot_at(game.coop_pane_bounds(i,count).get_center())==i,"Touch maps to the matching pilot pane")
		game.sync_coop_cameras(false)
		check(not game.coop_split_active,"Separately displayed online play does not gain local split")
	game.hangar()
	game.launch_versus()
	await process_frame
	check(game.state=="versus" and game.ui.get_node_or_null("ScoreRace")!=null and not game.coop_split_active,"Local Versus stays in its independent split arena")
	view.queue_free()
	await process_frame
	print("Co-op camera: %s (%d failures)"%["PASS" if failures==0 else "FAIL",failures])
	quit(1 if failures>0 else 0)
