extends SceneTree
## Verify the actual shop/handbook controls and real GPU output, not a mocked layout.
const Deck=preload("res://FlightDeck.tscn")
var errors:=0
func check(ok:bool, msg:String):
	if not ok:
		push_error(msg)
		errors+=1
func _initialize(): call_deferred("run")
func texts(control:Node) -> Array:
	return control.find_children("*","Label",true,false).map(func(n):return n.text)
func png(display,name):
	if "--capture-expedition" not in OS.get_cmdline_user_args():return
	await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=display.game_viewport.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png("res://.build/tactical-test/%s.png"%name)==OK,"Rendered %s from actual viewport"%name)
func run():
	var display=Deck.instantiate()
	var g=display.get_node("GameViewport/FlightGame")
	g.settings_path="user://expedition-display-%d.cfg"%OS.get_process_id()
	g.online.profile_path="user://expedition-online-%d.cfg"%OS.get_process_id()
	root.add_child(display)
	g.set_process(false)
	g.set_physics_process(false)
	g.sound=false
	g.music=false
	for count in [1,2,4]:
		g.polish_nightmare=count==2
		g.selected_mode="Route Map"
		g.launch(count)
		g.age=float(g.next_dock)-.01
		g.advance(.02)
		check(g.state=="shop","Real expedition launch reaches dock")
		await process_frame
		var panel=g.ui.find_child("ExpeditionChart",true,false)
		check(panel!=null,"Chart exists for %d pilot(s)"%count)
		if panel==null: quit(1);return
		var cards=g.route_cards(g.planned_round())
		for i in 2:
			var b=panel.get_node("Branch%d"%i)
			var content=texts(b)
			check(content.has(g.localized(cards[i].map)) and content.has(g.localized(cards[i].objective)),"Objectives and map visible without tooltips")
			check(content.has(g.localized("PAYOUT: %s")%g.localized(cards[i].payout)),"Rewards visible on both branches")
			check(content.has(g.localized(cards[i].risk)+"  /  "+g.localized(cards[i].hazard)),"Actual traffic and terrain in card")
			check(b.get_meta("selected_route")==(i==0) and b.focus_mode==Control.FOCUS_NONE,"Default selection without stealing input focus")
			for label in b.find_children("*","Label",true,false):
				var width=ThemeDB.fallback_font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
				check(width<=label.size.x+1,"Label fits smallest card: "+label.text)
		var change: Button=null
		for b in g.buttons:
			if b.get_meta("dock_action",[])==[0,"route",""]: change=b
		check(change!=null,"Controller route selector still present")
		if change==null:quit(1);return
		if count==1:
			check(change.focus_mode!=Control.FOCUS_NONE,"Solo route button is focusable")
			change.grab_focus()
			g.confirm_menu_focus(-1)
		else:
			check(change in g.pilot_menu_buttons[0],"Route selector belongs to first pilot's dedicated controls")
			g.select_dock_button(0,change)
			g.confirm_pilot_row(0)
		await process_frame
		panel=g.ui.find_child("ExpeditionChart",true,false)
		check(g.queued_route==1 and panel.get_node("Branch1").get_meta("selected_route"),"Changing selection plots the indicated branch")
		if count==1:await png(display,"expedition-shop")
	g.polish_nightmare=false
	g.archive.show("Pets",0)
	await process_frame
	check(texts(g.ui).any(func(t):return "Cycle:" in t and "Unlock:" in t),"Locked pet explains trigger and achievement")
	var guide=g.buttons.filter(func(b):return b.text=="Drone guide")
	check(guide.size()==1,"Companion reference reachable")
	guide[0].pressed.emit()
	await process_frame
	var rows=texts(g.ui)
	for key in g.Collection.DRONES: check(rows.has(key),"Guide lists "+key)
	check(rows.any(func(t):return "4.4" in t),"Relay drone interval shown")
	await png(display,"drone-guide")
	g.archive.show("Pets",2)
	await process_frame
	rows=texts(g.ui)
	check(rows.any(func(t):return "Trigger: dash" in t) and rows.any(func(t):return "Trigger: 4 crystals" in t) and rows.any(func(t):return "Trigger: hull hit" in t),"Event-trigger pets not given imaginary timers")
	var pilot={"p":Vector2(200,300)}
	for reduce in [true,false]:
		g.reduced_motion=reduce
		check(g.companion_display_position(pilot,5,7.25).is_equal_approx(g.Collection.orbit_position(pilot,5,7.25)),"Rendered pet origin matches gameplay for either motion setting")
		check(not g.companion_display_position(pilot,5,7.25).is_equal_approx(g.companion_display_position(pilot,5,0)),"Authoritative position not frozen")
	display.free()
	await process_frame
	print("Expedition display and wing handbook: ", "PASS" if errors==0 else "FAIL")
	quit(errors)
