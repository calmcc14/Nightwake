extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
var g
var view:SubViewport
var errors:=0
var cases:=0
func _initialize():run.call_deferred()
func check(ok:bool,txt:String):
	cases+=1
	if not ok:errors+=1;push_error(txt)
func find(key:String,value)->Button:
	for b in g.buttons:
		if b.has_meta(key) and b.get_meta(key)==value:return b
	return null
func pad(device:int,id:int):
	var e:=InputEventJoypadButton.new();e.device=device;e.button_index=id;e.pressed=true;view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func key(code:Key):
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=true;view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func click(b:Button):
	var where:=b.get_global_transform_with_canvas()*(b.size*.5)
	var e:=InputEventMouseButton.new();e.position=where;e.global_position=where;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func shot(label:String):
	if "--capture-locker" not in OS.get_cmdline_user_args():return
	await process_frame;await RenderingServer.frame_post_draw
	var im:=view.get_texture().get_image()
	check(not im.is_empty() and im.save_png("res://.build/tactical-test/locker-"+label+".png")==OK,"Rendered screen")
func run():
	var disp=Deck.instantiate();g=disp.get_node("GameViewport/FlightGame")
	g.settings_path="user://locker-ui-%d.cfg"%OS.get_process_id();g.online.profile_path=g.settings_path+".online"
	root.add_child(disp);view=disp.game_viewport;g.set_process(false);g.set_physics_process(false);g.sound=false;g.music=false
	g.crew_screen(2);g.pilot_pads=[31,32]
	g.set_local_hull(1,"Moth");g.tracks[1]="Skirmisher";g.hardpoints[1]="Scrap Cannon";g.locker.remember(1)
	g.crew_screen(2,false)
	await process_frame
	var open:=find("crew_locker",1)
	check(open!=null and g.pilot_menu_buttons[1].has(open),"Second pilot has a reachable locker button")
	if open==null:quit(1);return
	click(open)
	check(g.state=="loadout_locker" and g.locker.owner_slot==1,"Touch opens only P2's locker")
	g.locker.name_field.text="Moon Moth"
	find("store_favorite",0).grab_focus();pad(31,JOY_BUTTON_A)
	check(g.locker.entries(1)[0].is_empty(),"P1's pad cannot write P2 locker")
	pad(32,JOY_BUTTON_A)
	check(g.locker.entries(1)[0].label=="Moon Moth" and g.locker.entries(1)[0].secondary=="Scrap Cannon","Owning pad stores named setup")
	check(g.locker.entries(0)[0].is_empty(),"Other seat is untouched")
	await shot("favorites")
	pad(32,JOY_BUTTON_B)
	check(g.state=="crew" and g.pilot_pads==[31,32],"Cancel returns to original two-seat crew")
	g.hardpoints[1]="Cold Snap";g.locker.remember(1);g.open_crew_locker(1,2)
	g.locker.name_field.text="Frost Moth";click(find("store_favorite",0))
	check(g.state=="locker_confirm" and g.locker.entries(1)[0].secondary=="Scrap Cannon","Replace waits and leaves old data on disk")
	await shot("replace")
	key(KEY_ESCAPE);check(g.state=="loadout_locker" and g.locker.entries(1)[0].label=="Moon Moth","Escape cancels replacement")
	find("equip_favorite",0).grab_focus();key(KEY_ENTER);await process_frame
	check(g.state=="crew" and g.hardpoints[1]=="Scrap Cannon","Keyboard recalls original favorite")
	g.hardpoints[1]="Cold Snap";g.open_crew_locker(1,2);g.locker.name_field.text="Frost Moth";click(find("store_favorite",0));click(find("confirm_locker",true))
	check(g.locker.entries(1)[0].secondary=="Cold Snap" and g.locker.entries(1)[0].label=="Frost Moth","Explicit overwrite replaces name and equipment")
	for i in [1,2]:g.locker.name_field.text="Fav%d"%i;click(find("store_favorite",i))
	check(g.locker.entries(1).size()==3 and not g.locker.store(1,3,"extra"),"Three stable slots")
	g.locker.leave();g.selected_mode="Daily Flight";g.crew_screen(2,false)
	check(find("crew_locker",0)==null and not g.locker.apply(1,0),"No favorite overrides Daily Flight")
	g.hardpoints[1]="Lance beam";g.hangar()
	check(g.hardpoints[1]=="Scrap Cannon","Leaving a rental restores last equipped ordinary loadout, not the last saved favorite")
	g.crew_screen(4);await process_frame
	for i in 4:
		var b:=find("crew_locker",i)
		check(b!=null and b in g.pilot_menu_buttons[i],"Every couch seat can open its own locker")
	click(find("crew_locker",3));check(g.state=="loadout_locker" and g.locker.owner_slot==3,"P4 far-side touch transform opens correct seat")
	g.polish_nightmare=true;g.locker.draw();check(g.ui.get_children().any(func(n):return n is Label and n.text.contains("SZAFKA")),"Polish locker title")
	print("LOADOUT LOCKER UI: %d checks, %d failures"%[cases,errors]);disp.queue_free();await process_frame;quit(1 if errors else 0)
