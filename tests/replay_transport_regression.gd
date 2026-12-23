extends SceneTree
## Real FlightDeck UI and exact captured frame data. No physical controller or mobile device required.
const Deck=preload("res://FlightDeck.tscn")
var g
var a
var view:SubViewport
var errors:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:
		push_error(msg);errors+=1
func input_key(key:Key):
	var ev:=InputEventKey.new()
	ev.keycode=key;ev.physical_keycode=key;ev.pressed=true
	view.push_input(ev,true)
	ev=ev.duplicate();ev.pressed=false;view.push_input(ev,true)
func pad(button:int):
	var e:=InputEventJoypadButton.new();e.device=7;e.button_index=button;e.pressed=true
	view.push_input(e,true);e=e.duplicate();e.pressed=false;view.push_input(e,true)
func pointer(pos:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	view.push_input(e,true)
func screen(id:int,pos:Vector2,pressed:bool):
	var e:=InputEventScreenTouch.new();e.index=id;e.position=pos;e.pressed=pressed
	view.push_input(e,true)
func click(b:Control):
	var at:=b.get_global_transform_with_canvas()*(b.size*.5)
	pointer(at,true);pointer(at,false)
func capture_png(name:String):
	if "--capture-recorder" not in OS.get_cmdline_user_args():return
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=view.get_texture().get_image()
	check(not img.is_empty() and img.save_png("res://.build/tactical-test/"+name+".png")==OK,"GPU snapshot")
func run():
	var disp=Deck.instantiate()
	g=disp.get_node("GameViewport/FlightGame")
	g.settings_path="user://recorder-transport-%d.cfg"%OS.get_process_id()
	g.online.profile_path=g.settings_path+".online"
	root.add_child(disp)
	view=disp.game_viewport
	g.set_process(false);g.set_physics_process(false);g.sound=false;g.music=false
	g.launch(2)
	a=g.archive
	var gap:=.25
	for i in 41:
		g.age=10.+gap*i;g.pilots[0].p=Vector2(500.+i,440)
		if i==12:g.pilots[0].hp-=1
		if i==20:g.pilots[0].hp+=1
		if i==32:
			g.pilots[0].hp-=1;g.pilots[1].hp+=1
		a.capture()
	check(a.recent.size()==33 and is_equal_approx(float(a.recent[0].time),12.),"Rolling capture is exactly eight seconds, with both pilots")
	input_key(KEY_F8)
	check(a.clips.size()==1 and a.clips[0].frames.back().ships[0][0]==Vector2(540,440),"F8 saves a deep snapshot of the latest movement")
	g.mobile_flight_buttons=true
	var pause_pos:Vector2=g.mobile_flight_button_rows()[0][2].get_center()
	screen(0,pause_pos,true);screen(0,pause_pos,false)
	check(g.state=="pause","Touch flight action opens Pause")
	var saves=g.buttons.filter(func(b): return b.has_meta("recorder_pause_save"))
	check(saves.size()==1,"Pause has one recorder action")
	if saves.is_empty():quit(1);return
	click(saves[0]);check(a.clips.size()==2 and saves[0].has_meta("clip_saved") and g.state=="pause","Touch-friendly pause save reports success without unpausing")
	click(saves[0]);check(a.clips.size()==2,"Repeated tap cannot evict another clip")
	a.show("Replays")
	a.open_replay(0,false)
	check(g.state=="replay" and a.replay_frame_index==0 and a.replay_play.has_focus(),"Replay opens focused on playback toggle")
	check(a.replay_time_label.text=="Time 0.00 s / 8.00 s" and a.replay_counter.text=="Frame 1 / 33","Replay opens with distinct elapsed/total and frame readouts")
	a.update_replay(.50)
	check(a.replay_frame_index==2 and g.replay_frame.ships[0][0]==Vector2(510,440),"Playback renders the precise recorded ship position at 0.5s")
	input_key(KEY_K)
	check(a.replay_paused and a.replay_play.text=="Play","Keyboard K and status agree")
	input_key(KEY_PERIOD)
	check(a.replay_frame_index==3 and is_equal_approx(a.replay_clock,.75),"Keyboard steps one real frame")
	check(a.replay_time_label.text=="Time 0.75 s / 8.00 s" and a.replay_counter.text=="Frame 4 / 33","Frame stepping updates both labels without rounding away quarter-second detail")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(a.replay_frame_index==2 and is_equal_approx(a.replay_clock,.5),"Shoulder button steps one real frame back")
	input_key(KEY_S);check(a.replay_speed==2,"Keyboard selects double-speed")
	input_key(KEY_K);a.update_replay(.75)
	check(is_equal_approx(a.replay_clock,2.),"Double-speed advances simulated time by exactly 2x")
	var bar:Control=a.replay_seek
	var markers:Array=bar.hull_markers
	check(markers.size()==3 and is_equal_approx(markers[0].fraction,.125) and markers[0].lost and not markers[0].gained,"Legacy sampled hull loss marks the second sample rather than guessing hit time")
	check(markers.size()==3 and is_equal_approx(markers[1].fraction,.375) and not markers[1].lost and markers[1].gained,"Hull increase marks only sampled gain")
	check(markers.size()==3 and is_equal_approx(markers[2].fraction,.75) and markers[2].lost and markers[2].gained,"Simultaneous different pilot hull changes preserve both directions")
	var saved_clips:Array=a.ClipStore.load_clips(a.clip_path())
	check(a.ClipStore.hull_markers(saved_clips[0])==markers,"Existing clip disk format reconstructs identical markers after reload")
	var invalid:Dictionary=saved_clips[0].duplicate(true)
	invalid.frames[4].ships[0][4]="unknown"
	check(a.ClipStore.hull_markers(invalid).size()==2,"Unknown sample cannot invent a loss marker")
	var still:Dictionary=saved_clips[0].duplicate(true)
	for f in still.frames:
		f.ships[0][4]=3;f.ships[1][4]=3
	check(a.ClipStore.hull_markers(still).is_empty(),"No hull change produces no markers")
	var at:Vector2=bar.position+Vector2(12+(bar.size.x-24)*.75,bar.size.y*.5)
	screen(6,at,true);screen(6,at,false)
	check(a.replay_paused and is_equal_approx(a.replay_clock,6.) and a.replay_frame_index==24,"Touch seek pauses at the selected timeline position")
	var at_end:Vector2=bar.position+Vector2(bar.size.x-12,bar.size.y*.5)
	screen(10,at,true)
	var drag:=InputEventScreenDrag.new();drag.index=10;drag.position=at_end;drag.relative=at_end-at;view.push_input(drag,true)
	screen(10,at_end,false)
	check(a.replay_frame_index==32 and is_equal_approx(a.replay_clock,8.),"Touch drags the same finger to final frame without looping")
	input_key(KEY_K);a.update_replay(100.)
	check(a.replay_paused and is_equal_approx(a.replay_clock,8.),"Natural end holds final frame")
	input_key(KEY_K);check(not a.replay_paused and is_zero_approx(a.replay_clock),"Play at end restarts the clip")
	var jump=g.buttons.filter(func(b):return b.get_meta("recorder","")=="next_second")[0]
	jump.grab_focus()
	pad(JOY_BUTTON_A);check(a.replay_paused and is_equal_approx(a.replay_clock,1.),"Controller can choose visible jump buttons")
	input_key(KEY_END)
	check(a.replay_paused and is_equal_approx(a.replay_clock,8.) and a.replay_frame_index==32,"End seeks and pauses on the exact final frame")
	check(a.replay_time_label.text=="Time 8.00 s / 8.00 s" and a.replay_counter.text=="Frame 33 / 33","End shows the full elapsed duration and final frame")
	pad(JOY_BUTTON_LEFT_STICK)
	check(a.replay_paused and is_zero_approx(a.replay_clock) and a.replay_frame_index==0,"Left stick click seeks to the first frame")
	pad(JOY_BUTTON_RIGHT_STICK)
	check(a.replay_paused and is_equal_approx(a.replay_clock,8.) and a.replay_frame_index==32,"Right stick click seeks to the final frame")
	bar.pad_allowed=func(_id):return false
	pad(JOY_BUTTON_LEFT_STICK)
	check(a.replay_frame_index==32,"An unassigned controller cannot seek")
	input_key(KEY_HOME)
	check(a.replay_paused and is_zero_approx(a.replay_clock),"Home still seeks to the start")
	var age_before:float=g.age
	var score_before:int=g.score
	var live_position:Vector2=g.pilots[0].p
	var half_rate:Button=a.replay_speed_buttons[0]
	half_rate.grab_focus()
	bar.pad_allowed=func(_id):return true
	pad(JOY_BUTTON_A)
	check(a.replay_speed==0 and half_rate.text=="[0.5x]" and half_rate.has_focus() and a.replay_paused,"Controller selects half speed, preserving focus and pause")
	a.update_replay(1.)
	check(is_zero_approx(a.replay_clock),"Speed selection cannot advance a paused replay")
	input_key(KEY_K);a.update_replay(1.5)
	check(is_equal_approx(a.replay_clock,.75) and a.replay_frame_index==3,"Half speed advances the recorded frame clock by exactly half")
	input_key(KEY_PERIOD)
	check(a.replay_paused and is_equal_approx(a.replay_clock,1.) and a.replay_frame_index==4,"Manual frame step is exact at half speed")
	click(a.replay_speed_buttons[2])
	check(a.replay_paused and a.replay_speed==2 and is_equal_approx(a.replay_clock,1.),"Mouse chooses double speed directly without seeking")
	check(g.age==age_before and g.score==score_before and g.pilots[0].p==live_position,"Playback rates never mutate the live flight")
	g.polish_nightmare=true
	a.open_replay(0,false);check(a.replay_speed==1 and a.replay_speed_buttons[1].text=="[1x]","Opening another replay resets visibly to normal speed");a.seek_fraction(.5)
	check(a.replay_counter.text.contains("Klatka") and a.replay_play.text=="Odtw\u00f3rz","Polish transport labels and frame readout")
	check(a.replay_time_label.text=="Czas 4.00 s / 8.00 s","Polish elapsed and total time show the exact scrub destination")
	await capture_png("flight-recorder-transport")
	a.close_replay()
	check(g.state=="archive" and a.replay_time_label==null,"Back returns to the archive and discards the readout reference")
	var original_clips:String=var_to_str(a.clips)
	a.open_replay(0,false)
	var prior:Button=g.buttons.filter(func(b):return b.get_meta("recorder","")=="previous_clip")[0]
	var upcoming:Button=g.buttons.filter(func(b):return b.get_meta("recorder","")=="next_clip")[0]
	check(prior.disabled and not upcoming.disabled,"First clip disables previous, without wrapping")
	a.update_replay(1.25)
	click(upcoming)
	check(a.replay_index==1 and a.replay_paused and is_zero_approx(a.replay_clock) and a.replay_frame_index==0,"Mouse changes clip at the first frame without autoplay")
	prior=g.buttons.filter(func(b):return b.get_meta("recorder","")=="previous_clip")[0]
	upcoming=g.buttons.filter(func(b):return b.get_meta("recorder","")=="next_clip")[0]
	check(upcoming.disabled and prior.has_focus(),"End of collection keeps controller focus on available direction")
	pad(JOY_BUTTON_A)
	check(a.replay_index==0 and a.replay_paused and var_to_str(a.clips)==original_clips,"Controller changes back without altering saved clip data")
	a.close_replay()
	check(g.state=="archive","Changing clips still returns to the archive")
	a.open_replay(0,true)
	a.switch_replay(1)
	check(a.return_to_results and a.replay_index==1,"Changing clips preserves a results origin")
	a.close_replay()
	check(g.state=="results","Changing clips still returns to results")
	for pg in 3:
		a.show("Wing Links",pg)
		var labels=g.ui.get_children().filter(func(n):return n is Label)
		for pet in g.Collection.PETS.keys().slice(pg*5,pg*5+5):
			var stat:String=g.Collection.PETS[pet][0]
			check(labels.any(func(n):return n.text==a.rt(g.Collection.WING_ABILITIES[stat])),"Exact translated wing power: "+pet)
	if "--capture-recorder" in OS.get_cmdline_user_args(): await capture_png("wing-link-handbook")
	print("Flight Recorder transport + Wing handbook: %s (%d failures)"%["PASS" if errors==0 else "FAIL",errors])
	quit(1 if errors else 0)
