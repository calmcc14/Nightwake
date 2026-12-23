extends SceneTree
const Deck := preload("res://FlightDeck.tscn")
const Livery := preload("res://scripts/ship_livery.gd")
const Stamps := preload("res://scripts/ship_stamps.gd")
var checks := 0
var failures := 0
var g
var view: SubViewport
func _initialize(): run.call_deferred()
func verify(ok: bool, desc: String):
	checks+=1
	if not ok: failures+=1;push_error(desc)
func press(label: String):
	for button in g.buttons:
		if button.text==label:
			button.pressed.emit()
			return
	verify(false,"Missing control: "+label)
func click(cell: Vector2i):
	var e := InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true
	e.position=Vector2(49,137)+(Vector2(cell)+Vector2(.5,.5))*12;e.global_position=e.position
	view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func key(code: Key, repeat := false, ctrl := false):
	var e := InputEventKey.new()
	e.keycode=code;e.pressed=true;e.echo=repeat;e.ctrl_pressed=ctrl
	view.push_input(e,true)
func find_stamp(name:String) -> int:
	for i in g.workshop.gear_list.item_count:
		if g.workshop.gear_list.get_item_metadata(i)==name:return i
	return -1
func run():
	var ui:=Deck.instantiate()
	g=ui.get_node("GameViewport/FlightGame")
	g.settings_path="user://stamps-regression-%d.cfg"%OS.get_process_id()
	g.online.profile_path=g.settings_path+".online"
	# Simulate a profile whose milestone was earned in the 5.0 build.
	g.settings.set_value("archive","pilot",{"achievements":{"Breakaway":"2026-12-17"}})
	g.settings.save(g.settings_path)
	verify(Livery.save_design(g.settings_path,0,"Scout",{"pixels":{Livery.cell_index(Vector2i(14,16)):Color.BLUE},"mounts":{"Ballast plate":Vector2(5,7)}}),"Pre-update livery written")
	root.add_child(ui)
	view=ui.game_viewport
	g.set_process(false);g.set_physics_process(false);g.sound=false;g.music=false
	await process_frame
	press("Ship Workshop")
	press("Stamps")
	await process_frame
	var w=g.workshop
	var cell:=Vector2i(18,16)
	verify(w.gear_list.item_count==16,"Shelf shows achievement, starter and mission stamps")
	verify(w.stamp_unlocked("Star") and w.stamp_unlocked("Moon"),"Free designs require no progress")
	verify(w.stamp_unlocked("Comet"),"Previously earned achievement unlocks its stamp automatically")
	verify(w.draft.mounts.has("Ballast plate") and w.draft.pixels.size()==1,"Existing mount and paint loaded intact")
	var before: Dictionary=w.draft.duplicate(true)
	w.select_stamp(find_stamp("Black Hole"))
	verify(w.status.text.contains("Beyond the veil"),"Locked design displays its actual requirement")
	click(cell)
	verify(w.draft==before,"Click cannot apply a locked stamp or previous design")
	w.select_stamp(find_stamp("Star"))
	var expected=Stamps.points("Star",cell,0,1,false,"Scout")
	click(cell)
	verify(expected.size()>5 and w.draft.pixels.size()>before.pixels.size(),"Actual canvas applies the selected starter stamp")
	for q in expected: verify(w.draft.pixels[Livery.cell_index(q)]==w.brush,"Stamp honors the selected paint color")
	w.undo()
	verify(w.draft==before,"Whole stamp is one undo step")
	w.redo()
	verify(w.draft!=before,"Whole stamp is one redo step")
	w.select_stamp(find_stamp("Comet"))
	press("Rotate 90°")
	press("Stamp size  /  1x")
	verify(w.stamp_rotation==1 and w.stamp_size==2,"Rotation and size controls apply")
	var art_before_keys: Dictionary=w.draft.duplicate(true)
	var search := g.menu_parent.find_children("*","LineEdit",false,false)[0] as LineEdit
	search.grab_focus()
	key(KEY_R);key(KEY_X)
	verify(w.stamp_rotation==1 and w.stamp_size==2,"Search focus keeps stamp shortcuts from activating")
	search.release_focus()
	key(KEY_R);key(KEY_X)
	verify(w.stamp_rotation==2 and w.stamp_size==1,"R rotates and X changes scale without leaving the canvas")
	key(KEY_R,true);key(KEY_X,false,true)
	verify(w.stamp_rotation==2 and w.stamp_size==1,"Held keys and system chords do not change the stamp")
	key(KEY_R);key(KEY_R);key(KEY_R);key(KEY_X)
	verify(w.stamp_rotation==1 and w.stamp_size==2 and w.draft==art_before_keys,"Rotation wraps and shortcuts don't paint")
	var a:=Stamps.points("Comet",cell,1,2,false,"Scout")
	var b:=Stamps.points("Comet",cell,0,2,false,"Scout")
	verify(a!=b and not a.is_empty(),"Rotation changes the pixel layout")
	w.toggle_mirror()
	var m:=Stamps.points("Comet",cell,1,2,true,"Scout")
	for p in m:
		verify(Livery.on_hull(p,"Scout") and Vector2i(p.x,31-p.y) in m,"Mirrored stamp is clipped to the hull and symmetric")
	click(cell);w.save()
	verify(Livery.read(g.settings_path,0,"Scout")==w.draft,"Saved artwork reopens without a new format")
	verify(w.draft.mounts==before.mounts,"Stamp tools don't touch mount positions")
	# Use the real achievement award path, no injected stamp entitlement or currency.
	g.kills=10
	g.archive.update_achievements(false,[])
	verify(g.archive.profile.achievements.has("First sparks") and w.stamp_unlocked("Spark"),"Real achievement award unlocks Spark")
	verify(not w.stamp_unlocked("Black Hole"),"Unrelated achievement stays locked")
	verify(Stamps.SHELF.keys().filter(func(k):return Stamps.requirement(k).is_empty()).size()==4,"Four starter stamps")
	for name in Stamps.SHELF:
		var goal:=Stamps.requirement(name)
		verify(goal.is_empty() or not g.archive.achievement_row(goal).is_empty(),"Stamp points to an actual achievement: "+name)
	ui.queue_free()
	await process_frame
	print("SHIP STAMPS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
