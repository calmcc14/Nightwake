extends SceneTree
## Exercise the actual FlightDeck controls and focus routing with isolated pilot settings.
const Deck=preload("res://FlightDeck.tscn")
var g
var a
var view:SubViewport
var errors:=0
var checks:=0
func _initialize():run.call_deferred()
func check(ok:bool,description:String):
	checks+=1
	if not ok:push_error(description);errors+=1
func marked(key:String,value=true)->Button:
	for b in g.buttons:
		if b.has_meta(key) and b.get_meta(key)==value:return b
	return null
func pad(id:int):
	var e:=InputEventJoypadButton.new();e.device=7;e.button_index=id;e.pressed=true;view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func key(id:Key):
	var e:=InputEventKey.new();e.keycode=id;e.physical_keycode=id;e.pressed=true;view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func tap(b:Button):
	# GUI pointer delivered by Godot after platform touch-to-mouse emulation.
	var p:=b.get_global_transform_with_canvas()*(b.size*.5)
	var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true
	view.push_input(e,true);e=e.duplicate();e.pressed=false;view.push_input(e,true)
func snap(name:String):
	if "--capture-unlock" not in OS.get_cmdline_user_args():return
	await process_frame;await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	check(not image.is_empty() and image.save_png("res://.build/tactical-test/unlock-"+name+".png")==OK,"GPU screenshot")
func run():
	var disp=Deck.instantiate();g=disp.get_node("GameViewport/FlightGame")
	g.settings_path="user://goals-ui-%d.cfg"%OS.get_process_id();g.online.profile_path=g.settings_path+".online"
	root.add_child(disp);view=disp.game_viewport;a=g.archive
	g.set_process(false);g.set_physics_process(false);g.sound=false;g.music=false
	a.show("Achievements",0);await process_frame
	var goal:=marked("track_achievement","First sparks")
	check(goal!=null,"Trackable goal has a button")
	if goal==null:quit(1);return
	goal.grab_focus();pad(JOY_BUTTON_A)
	check(a.tracked_goal()=="First sparks" and marked("track_achievement","First sparks").has_focus(),"Controller pin restores exact goal focus")
	tap(marked("track_achievement","Quick draw"))
	check(a.tracked_goal()=="Quick draw","Touch-friendly adjacent goal replaces first")
	var btn:=marked("track_achievement","Quick draw");btn.grab_focus();key(KEY_ENTER);await process_frame
	check(a.tracked_goal()=="","Keyboard confirm untracks without losing archive")
	a.show("Achievements",2);tap(marked("track_achievement","Hot load"))
	check(a.tracked_goal()=="Hot load","Later page can be pinned")
	g.hangar();await process_frame
	var open=marked("open_tracked_goal")
	check(open!=null,"Hangar displays pinned goal with shortcut")
	if open:open.grab_focus();pad(JOY_BUTTON_A)
	check(g.state=="archive" and marked("track_achievement","Hot load").has_focus(),"Hangar jumps to correct page + focused goal")
	check(marked("archive_tracked_goal")==null,"No redundant jump when tracked goal is already on this page")
	a.show("Achievements",0);await process_frame
	var cross_page:=marked("archive_tracked_goal")
	check(cross_page!=null and marked("track_achievement","Hot load")==null,"Other pages expose a shortcut to the tracked goal")
	if cross_page:cross_page.grab_focus();pad(JOY_BUTTON_A)
	var focused_goal:=marked("track_achievement","Hot load")
	check(focused_goal!=null and focused_goal.has_focus() and a.tracked_goal()=="Hot load","Controller jumps directly to the exact pinned row without toggling it")
	a.show("Achievements",0);await process_frame
	cross_page=marked("archive_tracked_goal")
	if cross_page:tap(cross_page)
	check(marked("track_achievement","Hot load")!=null and a.tracked_goal()=="Hot load","Pointer activation jumps without changing tracking")
	a.track_goal("")
	a.show("Achievements",0)
	check(marked("archive_tracked_goal")==null,"An untracked profile has no jump button")
	var earned_before:Dictionary=a.profile.achievements.duplicate(true)
	a.profile.achievements["First sparks"]="test"
	a.show("Achievements",0);await process_frame
	check(marked("track_achievement","First sparks").disabled,"All goals still shows earned rows")
	var filter:=marked("achievement_filter")
	filter.grab_focus();pad(JOY_BUTTON_A)
	check(a.unfinished_achievements_only and marked("achievement_filter").has_focus(),"Controller switches to remaining filter and restores focus")
	check(marked("track_achievement","First sparks")==null and marked("track_achievement","Quick draw")!=null,"Filter hides earned objectives and keeps unfinished ones")
	a.track_goal("Hot load");a.show("Achievements",0)
	if marked("archive_tracked_goal"):tap(marked("archive_tracked_goal"))
	check(marked("track_achievement","Hot load")!=null and marked("track_achievement","Hot load").has_focus(),"Tracked jump uses filtered page indices")
	g.polish_nightmare=true;a.show("Achievements")
	filter=marked("achievement_filter")
	check(filter.get_theme_font("font").get_string_size(filter.text,HORIZONTAL_ALIGNMENT_LEFT,-1,filter.get_theme_font_size("font_size")).x<=filter.size.x-14,"Polish filter text fits")
	for row in a.Collection.ACHIEVEMENTS:a.profile.achievements[row[0]]="test"
	a.show("Achievements",4)
	check(g.ui.get_children().any(func(n):return n is Label and n.text=="Wszystkie cele ukończone."),"Empty filtered archive shows completion")
	g.polish_nightmare=false;a.profile.achievements=earned_before;a.track_goal("")
	a.show("Achievements",0);tap(marked("achievement_filter"))
	check(not a.unfinished_achievements_only and marked("track_achievement","First sparks")!=null,"Pointer returns to all objectives")
	a.show("Achievements",2);a.track_goal("Hot load");a.show("Achievements",2)
	await snap("targets")
	a.track_goal("First sparks");g.launch(2);g.kills=7;g.show_pause()
	var note=g.ui.get_children().filter(func(n):return n.has_meta("tracked_unlock_progress"))
	check(note.size()==1 and note[0].get_meta("tracked_unlock_progress").projected==7,"Pause shows 7 projected kills")
	check(a.profile.totals.get("kills",0)==0 and not a.has_unlock("pet","Emberling"),"Preview is read-only")
	await snap("pause")
	g.kills=160;g.score=1400;g.best_chain=22;g.contracts_cleared=3;g.pilots[0].collection_stats={"dashes":21}
	g.finish(false)
	check(a.new_reward_rows.size()>6 and a.tracked_goal()=="","Multiple rewards, pin cleared only on finish")
	var expected=a.new_reward_rows.duplicate(true);var totals=a.profile.totals.duplicate(true)
	var rb=marked("open_reward_receipt")
	check(rb!=null,"Visible reward receipt on results")
	if rb:tap(rb)
	check(g.state=="reward_receipt" and marked("receipt_page",1)!=null,"Receipt paginates all awards")
	await snap("receipt")
	tap(marked("receipt_page",1));check(marked("receipt_page",-1)!=null and not marked("receipt_page",-1).disabled,"Tap goes to next rewards page")
	pad(JOY_BUTTON_B);check(g.state=="results" and a.new_reward_rows==expected,"Back returns to results without awarding again")
	a.show("Flight log");var log_btn:=marked("archived_receipt");check(log_btn!=null,"Past receipt available in flight archive")
	if log_btn:tap(log_btn)
	g.menu_back();check(g.state=="archive" and a.profile.log[0].reward_receipt==expected and a.profile.totals==totals,"Historical receipt returns to log, no double credit")
	g.polish_nightmare=true;a.show_receipt();check(g.ui.get_children().any(func(n):return n is Label and n.text.contains("POKWITOWANIE")),"Polish reward receipt heading")
	for i in g.ui.get_children():
		if i is Label or i is Button:check(i.position.x>=0 and i.position.x+i.size.x<=1152,"Receipt labels fit logical width")
	print("TRACKED UNLOCK UI: %d checks, %d failures"%[checks,errors]);disp.queue_free();await process_frame;quit(1 if errors else 0)
