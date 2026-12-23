extends SceneTree
const Deck := preload("res://FlightDeck.tscn")
const Livery := preload("res://scripts/ship_livery.gd")
var g
var screen: SubViewport
var failures := 0
var checks := 0
func _initialize(): run.call_deferred()
func check(ok: bool, explanation: String):
	checks+=1
	if not ok: failures+=1;push_error(explanation)
func press(label: String):
	for b in g.buttons:
		if b.text==label:
			b.pressed.emit()
			return
	check(false,"Missing button: "+label)
func key(code: Key):
	var ev:=InputEventKey.new()
	ev.keycode=code;ev.pressed=true
	screen.push_input(ev,true)
func pointer(cell: Vector2i, active: bool, click:=MOUSE_BUTTON_LEFT):
	var ev:=InputEventMouseButton.new()
	ev.button_index=click;ev.pressed=active
	ev.position=Vector2(49,137)+(Vector2(cell)+Vector2(.5,.5))*12
	ev.global_position=ev.position
	screen.push_input(ev,true)
func run():
	var node:=Deck.instantiate()
	g=node.get_node("GameViewport/FlightGame")
	g.settings_path="user://workshop-regression-%d.cfg"%OS.get_process_id()
	g.online.profile_path=g.settings_path+".online"
	root.add_child(node)
	screen=node.game_viewport
	g.set_process(false);g.set_physics_process(false);g.sound=false;g.music=false
	await process_frame
	press("Ship Workshop")
	await process_frame
	check(g.state=="ship_workshop" and g.workshop.model=="Scout","Opened the actual Scout workshop from hangar")
	if g.state!="ship_workshop": quit(1);return
	var w=g.workshop
	var a:=Vector2i(16,16)
	var b:=Vector2i(19,16)
	var material:=Color("#dc72cb")
	w.choose_color(material);w.toggle_mirror()
	pointer(a,true);pointer(a,false)
	check(w.draft.pixels.get(Livery.cell_index(a))==material,"Pointer painted the hull")
	check(w.draft.pixels.get(Livery.cell_index(Vector2i(16,15)))==material,"Mirror paints the symmetric cell")
	var n:int=w.draft.pixels.size()
	pointer(Vector2i.ZERO,true);pointer(Vector2i.ZERO,false)
	check(w.draft.pixels.size()==n,"Out-of-hull paint rejected")
	pointer(a,true,MOUSE_BUTTON_RIGHT);pointer(a,false,MOUSE_BUTTON_RIGHT)
	check(w.draft.pixels.is_empty(),"Quick erase respects mirror")
	w.undo();check(w.draft.pixels.size()==n,"Undo restores both cells")
	w.redo();check(w.draft.pixels.is_empty(),"Redo restores eraser action")
	w.toggle_mirror()
	press("Keyboard / controller cursor")
	key(KEY_RIGHT)
	key(KEY_SPACE)
	check(w.draft.pixels.has(Livery.cell_index(w.cursor)),"Keyboard cursor places paint")
	key(KEY_ESCAPE)
	check(not w.pad_mode and g.state=="ship_workshop","Escape releases cursor without leaving workshop")
	w.tool="Fill";w.start_stroke((Vector2(b)+Vector2(.5,.5))*12,false);w.end_stroke()
	check(w.draft.pixels.size()>20,"Fill stays in connected hull cells")
	for i in w.draft.pixels:
		if not Livery.on_hull(Vector2i(i%32,int(float(i)/32)),"Scout"): check(false,"Flood escaped hull")
	var gear: String=w.available_gear[0]
	w.populate_gear(gear);w.select_gear(0)
	var mount:=Vector2i(6,24)
	w.start_stroke((Vector2(mount)+Vector2(.5,.5))*12,false);w.end_stroke()
	check(w.draft.mounts.has(gear),"A named item acquires its own mount")
	check(g.Collection.fittings({},g.GOODS,w.draft.mounts).is_empty(),"Mount doesn't buy or equip an item")
	check(g.Collection.fittings({gear:1},g.GOODS,w.draft.mounts)[0][3]==Livery.cell_point(mount),"Owned named item inherits the custom mount")
	var moved:=Vector2i(25,8)
	var original: Dictionary=w.draft.duplicate(true)
	var history: int=w.undo_stack.size()
	pointer(moved,true);key(KEY_ESCAPE);pointer(moved,false)
	check(w.draft==original and w.undo_stack.size()==history,"Escape cancels the whole mount move without an undo entry")
	pointer(moved,true);w.stroke_to(Vector2i(-1,8),false)
	check(w.draft==original and not w.dragging,"Dropping outside the board cancels a mount move")
	var touch:=InputEventScreenTouch.new()
	touch.index=3;touch.pressed=true;touch.position=(Vector2(moved)+Vector2(.5,.5))*12
	w.board_input(touch)
	touch.pressed=false;touch.canceled=true
	w.board_input(touch)
	check(w.draft==original and not w.dragging,"Canceled touch restores the original mount")
	pointer(moved,true);pointer(moved,false)
	check(w.draft.mounts[gear]==Livery.cell_point(moved),"Releasing on the board commits the mount move")
	w.undo();check(w.draft==original,"Undo restores the previous mount")
	w.redo();check(w.draft.mounts[gear]==Livery.cell_point(moved),"Redo reapplies the mount move")
	w.undo()
	w.switch_design(false);check(w.seat==0,"Changing seats is blocked while edits are unsaved")
	w.save()
	check(Livery.read(g.settings_path,0,"Scout")==w.draft,"Card persisted exactly")
	check(Livery.read(g.settings_path,1,"Scout").pixels.is_empty(),"Other pilot unaffected")
	check(Livery.read(g.settings_path,0,"Moth").pixels.is_empty(),"Other hull unaffected")
	var livery: Dictionary=w.draft.duplicate(true)
	press("Share / import paint")
	check(w.transfer_open,"Portable paint opened from actual workshop")
	var code: String=w.transfer_field.text
	check(code.begins_with("NWP1:Scout:") and Livery.decode_paint(code,"Scout").pixels==livery.pixels,"Deterministic RGB8 art roundtrip")
	check(Livery.decode_paint(code,"Anvil").is_empty(),"Wrong hull rejected")
	check(Livery.decode_paint("NWP1:Scout:000ffffff","Scout").is_empty(),"Out of hull paint rejected")
	check(Livery.decode_paint(code+"xxx","Scout").is_empty(),"Malformed code rejected")
	var duplicate := "NWP1:Scout:"+code.substr("NWP1:Scout:".length(),9).repeat(2)
	check(Livery.decode_paint(duplicate,"Scout").is_empty(),"Duplicate index rejected")
	var old_cards: Dictionary=g.ship_cards.snapshot(0)
	w.transfer_field.text="bad"
	press("Import into draft")
	check(w.transfer_open and w.draft==livery,"Invalid code is atomic")
	w.transfer_field.text="NWP1:Scout:"
	press("Import into draft")
	check(not w.transfer_open and w.draft.pixels.is_empty() and w.draft.mounts==livery.mounts,"Import replaces only draft paint")
	check(Livery.read(g.settings_path,0,"Scout")==livery and g.ship_cards.snapshot(0)==old_cards,"Import does not change saved design or economy")
	w.undo()
	check(w.draft==livery,"Import is one undo")
	press("Share / import paint")
	w.transfer_field.text="NWP1:Scout:"
	press("Back to workshop")
	check(w.draft==livery,"Back does not import")
	press("Share / import paint")
	w.transfer_field.text=code
	press("Import into draft")
	check(w.draft==livery,"Same-design code import is no-op")
	w.clear_paint();w.save()
	w.undo();w.save()
	check(Livery.read(g.settings_path,0,"Scout")==livery,"Atomic overwrite preserves the chosen design")
	press("Back to hangar")
	check(g.state=="hangar","Saved design returns to the main hangar")
	g.launch(1)
	check(g.state=="flight" and g.pilots[0].workshop==livery,"Actual launch uses saved livery")
	var p: Dictionary=g.pilots[0]
	var old_stats=[p.power,p.speed,p.hp,p.wallet,p.modules.duplicate(true)]
	p.cargo[gear]=1
	g.refresh_fittings(p)
	check(p.fittings[0][3]==Livery.cell_point(mount),"Flight model carries cosmetic placement")
	check(old_stats==[p.power,p.speed,p.hp,p.wallet,p.modules],"Cosmetics did not modify ship stats or wallet")
	check(Livery.clean({"pixels":{-1:Color.RED,0:Color.RED},"mounts":{gear:Vector2(INF,0)}},"Scout")=={"pixels":{},"mounts":{}},"Malformed local art and placement are ignored")
	g.apply_ship_livery(p,0,false)
	check(p.workshop.is_empty(),"Online flight doesn't load local-only custom appearance")
	node.queue_free()
	await process_frame
	print("%d Ship Workshop checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
