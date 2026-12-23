extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const Controls=preload("res://scripts/touch_wingman.gd")
var g
var disp
var view: SubViewport
var errors:=0
func _initialize(): call_deferred("run")
func check(ok:bool,why:String):
	if not ok:
		errors+=1
		push_error(why)
func find_row(id:String, slot:int) -> Array:
	for row in g.mobile_flight_button_rows():
		if row[0]==id and (row.size()==3 or row[3]==slot): return row
	return []
func event(id:int, pos:Vector2, down:bool, canceled:=false):
	var e:=InputEventScreenTouch.new()
	e.index=id;e.position=pos;e.pressed=down;e.canceled=canceled
	view.push_input(e,true)
func drag(id:int,pos:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id;e.position=pos
	view.push_input(e,true)
func hit(id:String,slot:int,finger:=19):
	var row:=find_row(id,slot)
	check(not row.is_empty(),"Control present: %s P%d"%[id,slot+1])
	if row.is_empty():return
	var pos:Vector2=(row[2] as Rect2).get_center()
	event(finger,pos,true);event(finger,pos,false)
func pad(device:int,b:int):
	var ev:=InputEventJoypadButton.new();ev.device=device;ev.button_index=b;ev.pressed=true
	view.push_input(ev,true);ev=ev.duplicate();ev.pressed=false;view.push_input(ev,true)
func bounds():
	var rows:Array=g.mobile_flight_button_rows()
	for i in rows.size():
		var r:Rect2=rows[i][2]
		check(Rect2(Vector2.ZERO,g.SIZE).encloses(r) and r.size.y>=44.0,"Local touch target size and bounds")
		if rows[i][3]>=0:check(g.coop_pane_bounds(rows[i][3],g.squad).encloses(r),"Action stays in its own seat")
		for j in range(i+1,rows.size()):check(not r.intersects(rows[j][2]),"Local buttons do not overlap")
func capture(file:String):
	if "--capture-wingman" not in OS.get_cmdline_user_args(): return
	g.ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=view.get_texture().get_image()
	check(img!=null and not img.is_empty(),"GPU flight surface")
	if img==null or img.is_empty():return
	for row in g.mobile_flight_button_rows():
		if row.size()<4 or row[3]<0 or row[0]!="tray":continue
		# Check inside the opaque per-pilot identity rail, not the text or playfield.
		var pt:Vector2=(row[2].position+Vector2(1,14))*Vector2(img.get_size())/Vector2(g.SIZE)
		var color:=img.get_pixelv(Vector2i(pt))
		var expected:Color=Controls.ACCENTS[int(row[3])]
		check(absf(color.r-expected.r)+absf(color.g-expected.g)+absf(color.b-expected.b)<.20,"GPU drew correct seat-colored action bar: "+str(color))
	check(img.save_png("res://.build/tactical-test/%s.png"%file)==OK,"Screenshot saved")
func check_outer_window(size_px:Vector2i):
	root.size=size_px
	await process_frame
	await process_frame
	var u:=Controls.unit(g)
	var screen_scale:float = root.get_final_transform().get_scale().y
	var btn:=find_row("dash",1)
	check((btn[2] as Rect2).size.y*screen_scale>=43.0,"Local dash remains at least 43 screen pixels at "+str(size_px))
	check(u>=1.0,"No undersized targets")
	for i in g.squad:g.wingman_trays[i]=true
	bounds()
	# Use the outer CRT mapper as a real touch enters it; account for the
	# existing glass warp to target the visual center of a rendered button.
	var logical:Vector2=(btn[2] as Rect2).get_center()
	var point:Vector2=logical*Vector2(disp.size)/Vector2(g.SIZE)
	var target:=point
	for i in 5: point+=target-disp.source_position(point)
	var e:=InputEventScreenTouch.new();e.index=25;e.pressed=true
	e.position=disp.get_global_transform_with_canvas()*point
	g.pilots[1].cool=0.;g.pilots[1].boost=0.
	root.push_input(e,true)
	e=e.duplicate();e.pressed=false;root.push_input(e,true)
	check(g.pilots[1].boost>0,"Root touchscreen hits P2 through glass at "+str(size_px))

func run():
	disp=Deck.instantiate()
	g=disp.get_node("GameViewport/FlightGame")
	g.settings_path="user://touch-wingman-%d.cfg"%OS.get_process_id()
	g.online.profile_path="user://touch-wingman-online-%d.cfg"%OS.get_process_id()
	root.add_child(disp)
	g.set_physics_process(false)
	g.sound=false;g.music=false
	view=disp.game_viewport
	g.mobile_flight_buttons=true;g.touch_joystick_enabled=true
	check(not g.touch_short_drag,"Normal touch travel remains the default")
	g.options()
	var short_button: Button
	for button in g.buttons:
		if button.has_meta("touch_short_drag"): short_button=button
	check(short_button!=null,"Touch drag option is available in Settings")
	if short_button!=null: short_button.pressed.emit()
	var saved:=ConfigFile.new()
	check(saved.load(g.settings_path)==OK and saved.get_value("flight","touch_short_drag",false)==true,"Short touch drag saved to profile")
	check(g.touch_short_drag and g.touch_travel()==28.0,"Option switches to reduced thumb travel")
	g.launch(2);await process_frame
	event(1,Vector2(140,415),true);drag(1,Vector2(168,415))
	event(2,Vector2(770,400),true);drag(2,Vector2(766,400))
	check(g.touch_direction(0)==Vector2.RIGHT and g.touch_direction(1)==Vector2.ZERO,"Short drag reaches full speed and retains a deadzone per pilot")
	drag(2,Vector2(754,400))
	check(is_equal_approx(g.touch_direction(1).x,-0.5),"Short drag preserves proportional analog input")
	hit("pause",-1)
	check(g.touch_sticks.is_empty(),"Pause clears short-travel touches")
	g.options()
	for button in g.buttons:
		if button.has_meta("touch_short_drag"):
			button.pressed.emit()
			break
	check(not g.touch_short_drag and g.touch_travel()==44.0,"Toggle resets original travel")
	g.launch(2);await process_frame
	event(1,Vector2(140,415),true);drag(1,Vector2(168,415))
	check(is_equal_approx(g.touch_direction(0).x,22.0/38.0),"Same drag is proportional at the original travel")
	event(1,Vector2(168,415),false)
	check(g.mobile_flight_button_rows().size()==5,"Shared Pause and two flight controls per seat")
	event(1,Vector2(140,415),true);drag(1,Vector2(230,415))
	event(2,Vector2(770,400),true);drag(2,Vector2(680,400))
	hit("dash",1)
	check(g.pilots[1].boost>0 and g.pilots[0].boost==0,"P2 dash affects only P2")
	hit("tray",0);hit("tray",1)
	check(g.touch_direction(0)==Vector2.RIGHT and g.touch_direction(1)==Vector2.LEFT,"Both thumbs stay on their original sticks while opening trays")
	hit("brake",0);check(g.pilots[0].brake>0 and g.pilots[1].get("brake",0.0)==0,"P1 brake stays local")
	check(not g.wingman_trays.has(0) and g.wingman_trays.get(1,false),"Using one tray leaves the other open")
	hit("recall",1);check(g.pilots[1].beacon_left>0 and not g.pilots[0].get("beacon_left",0.0),"P2 beacon belongs to P2")
	hit("tray",1);hit("ping",1)
	check(g.pilots[1].get("ping_cool",0.0)>0 and g.pilots[0].get("ping_cool",0.0)==0,"P2 ping targets the correct ship")
	hit("tray",1); g.pilots[1].hardpoint="Arc coil"
	hit("cannon",1);check(g.wingman_trays.get(1,false),"Unavailable cannon keeps tools open")
	g.pilots[1].hardpoint="Scrap Cannon";g.pilots[1].modules["Scrap Cannon"]=1;g.pilots[1].wallet=0
	check(find_row("cannon",1)[1]=="Need scrap","Empty cannon explains the failing condition")
	g.pilots[1].wallet=3
	hit("cannon",1);check(g.pilots[1].wallet==2 and not g.rounds.is_empty(),"Touch fires a paid shot from the chosen pilot")
	var before:Vector2=g.pilots[0].p
	g.pilots[1].p=before+Vector2(1000,0)
	g.sync_coop_cameras(true)
	check(g.coop_split_active and g.touch_direction(0)==Vector2.RIGHT and g.touch_direction(1)==Vector2.LEFT,"Input ownership survives the split")
	drag(1,Vector2(800,415));check(g.touch_sticks[0].finger==1,"Crossing the gutter does not switch steering pilots")
	g.pilots[1].p=before+Vector2(10,0);g.sync_coop_cameras(true)
	check(not g.coop_split_active and g.touch_sticks[0].finger==1,"Rejoin does not release held input")
	g.pilot_pads[0]=31
	for split in [false,true,false]:
		g.pilots[1].p=before+Vector2(1000 if split else 10,0)
		g.sync_coop_cameras(true)
		check(g.coop_split_active==split,"Mixed input follows the expected camera topology")
		g.pilots[0].cool=0.0
		g.pilots[0].boost=0.0
		g.pilots[1].cool=0.0
		g.pilots[1].boost=0.0
		pad(31,JOY_BUTTON_A)
		check(g.pilots[0].boost>0 and g.pilots[1].boost==0,"Controller dash stays assigned to P1 across split and rejoin")
		check(g.touch_direction(1)==Vector2.LEFT and g.touch_sticks[1].finger==2,"P2 keeps its held touch direction during P1's dash")
		g.pilots[0].boost=0.0
		hit("dash",1)
		check(g.pilots[1].boost>0 and g.pilots[0].boost==0,"Current P2 touch dash bounds never act on P1")
		check(g.touch_sticks[1].finger==2,"P2 dash does not release held touch steering")
	event(2,Vector2(680,400),false,true)
	check(not g.touch_sticks.has(1) and g.touch_sticks.has(0),"Canceled touch releases only that pilot")
	hit("tray",1);hit("pause",-1)
	check(g.state=="pause" and g.touch_sticks.is_empty() and g.wingman_trays.is_empty(),"Pause clears sticks and trays")
	for n in [3,4]:
		g.launch(n)
		for layout in [0,2]:
			g.hud_layout=layout
			for i in n: g.wingman_trays[i]=true
			bounds()
		if n==3:check(g.touch_pilot_at(Vector2(900,110))==2,"Three pilots: P3 owns the whole upper row")
		for i in n: g.pilots[i].p+=Vector2(i*650,0)
		g.sync_coop_cameras(true);check(g.coop_split_active,"Real pane switch")
		if n==4:
			g.polish_nightmare=true
			await capture("wingman-four-panes")
		if n==3:check(g.touch_pilot_at(Vector2(900,110))==2,"Split P3 also owns upper right")
	g.pilots[1].hp=0
	Controls.refresh(g)
	check(not g.wingman_trays.has(1) and find_row("dash",1).is_empty(),"Downed pilot is not offered impossible actions")
	hit("ping",1);check(g.pilots[1].distress_cool>0,"Downed pilot's one-touch SOS sends distress")
	g.launch(2);g.polish_nightmare=false;g.hud_layout=0;hit("tray",0);hit("tray",1)
	await capture("wingman-two-trays")
	if "--capture-wingman" in OS.get_cmdline_user_args():
		for dims in [Vector2i(844,390),Vector2i(1024,768)]:
			await check_outer_window(dims)
		root.size=Vector2i(1152,648);await process_frame;await process_frame
	# A guest must not control remote seats or see local split-screen widgets.
	g.online.running=true;g.online.mode=g.online.GUEST;g.online_pilot=1
	g.sync_coop_cameras(false)
	check(not g.coop_split_active and g.mobile_flight_button_rows().size()==6 and find_row("dash",0).size()==3,"Guest sees just one full-screen action column")
	g.pilots[0].cool=0;g.pilots[0].boost=0
	hit("dash",0)
	check(g.flight_network._dash_pending and g.pilots[0].boost==0,"Guest dash queues an authoritatively routed command; no local P1 mutation")
	g.online.running=false;g.online.mode=g.online.OFFLINE;g.online_pilot=-1
	print("Touch Wingman actual FlightDeck: %s (%d failures)"%["PASS" if errors==0 else "FAIL",errors])
	quit(1 if errors else 0)
