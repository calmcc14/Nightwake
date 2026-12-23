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
func compare_label(index:int,field:String)->Label:
	for n in g.ui.get_children():
		if n is Label and n.get_meta("locker_compare_slot",-1)==index and n.get_meta("locker_compare_field","")==field:return n
	return null
func check_compare(index:int,field:String,expected:String):
	var label:=compare_label(index,field)
	check(label!=null and label.text==expected,"Compare %s has exact value and status: %s"%[field,expected])
	if label!=null:
		var width:=label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
		check(width<=302 and label.position.y+label.get_minimum_size().y<=414,"Comparison fits favorite card")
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
	check_compare(0,"hull","Hull: Moth (same)")
	check_compare(0,"path","Path: Skirmisher (same)")
	check_compare(0,"secondary","Secondary: Scrap Cannon (same)")
	check(compare_label(1,"hull")==null,"Empty favorite exposes no comparison")
	await shot("favorites")
	pad(32,JOY_BUTTON_B)
	check(g.state=="crew" and g.pilot_pads==[31,32],"Cancel returns to original two-seat crew")
	g.hardpoints[1]="Cold Snap";g.locker.remember(1);g.open_crew_locker(1,2)
	check_compare(0,"hull","Hull: Moth (same)")
	check_compare(0,"path","Path: Skirmisher (same)")
	check_compare(0,"secondary","Secondary: Scrap Cannon (change)")
	g.set_local_hull(1,"Scout");g.tracks[1]="Railgunner";g.locker.draw()
	check_compare(0,"hull","Hull: Moth (change)")
	check_compare(0,"path","Path: Skirmisher (change)")
	check_compare(0,"secondary","Secondary: Scrap Cannon (change)")
	g.set_local_hull(1,"Moth");g.tracks[1]="Skirmisher";g.locker.draw()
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
	check(g.locker.store(3,0,"Polish test"),"Store a P4 favorite for localized comparison")
	g.polish_nightmare=true;g.locker.draw();check(g.ui.get_children().any(func(n):return n is Label and n.text.contains("SZAFKA")),"Polish locker title")
	check_compare(0,"hull","Kadłub: %s (bez zmian)"%g.localized(g.locker.current(3).hull))
	check_compare(0,"path","Ścieżka: %s (bez zmian)"%g.localized(g.locker.current(3).path))
	check_compare(0,"secondary","Broń: %s (bez zmian)"%g.localized(g.locker.current(3).secondary))
	var sample:=compare_label(0,"hull")
	var options:Dictionary={"hull":g.CREW.keys(),"path":g.PATHS.keys(),"secondary":g.HARDPOINTS.keys()}
	if sample!=null:
		for polish in [false,true]:
			g.polish_nightmare=polish
			for field in options:
				for value in options[field]:
					var saved:Dictionary=g.locker.current(3);saved[field]=value
					var equipped:Dictionary=saved.duplicate();equipped[field]="test: different"
					for source in [equipped,saved]:
						var line:String=g.locker.comparison_text(field,source,saved)
						var font:=sample.get_theme_font("font")
						var size:int=g.locker.comparison_font_size(font,line)
						var width:=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
						check(size>=10 and width<=302,"All localized gear choices fit: "+line)
	print("LOADOUT LOCKER UI: %d checks, %d failures"%[cases,errors]);disp.queue_free();await process_frame;quit(1 if errors else 0)
