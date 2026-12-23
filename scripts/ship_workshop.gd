extends RefCounted

const Livery := preload("res://scripts/ship_livery.gd")
const Canvas := preload("res://scripts/ship_workshop_canvas.gd")
const Stamps := preload("res://scripts/ship_stamps.gd")
const Cards := preload("res://scripts/ship_cards.gd")
const Paint := preload("res://scripts/ship_paint_tools.gd")
const PAINT_TOOLS := ["Pencil","Round brush","Chisel pen","Eraser","Fill","Eyedropper","Line","Rectangle","Ellipse","Recolor"]
const COLORS := ["#eff2fe","#182235","#82f1e6","#5b86ff","#8d69ee","#f786b7","#ff685b","#ffce7a","#c1ee80","#39916a"]
var g
var seat := 0
var model := "Scout"
const COLOR_NAMES := ["Snow","Midnight","Mint","Blue","Violet","Pink","Coral","Gold","Lime","Jade"]

var draft: Dictionary
var saved: Dictionary
var undo_stack: Array[Dictionary]=[]
var redo_stack: Array[Dictionary]=[]
var brush := Color("#82f1e6")
var tool := "Pencil"
var mirror := false
var cursor := Vector2i(-1,-1)
var last_cell := Vector2i(-1,-1)
var action_before: Dictionary={}
var pad_mode := false
var dragging := false
var pointer_source := -3  # -3 none; -2 mouse, -1 simulated, otherwise touch index.
var pointer_button := 0
var quick_eraser := false
var stroke_origin := Vector2i(-1,-1)
var shape_anchor := Vector2i(-1,-1)
var selection_rect := Rect2i()
var clip_pixels: Dictionary={}
var clip_size := Vector2i.ZERO
var select_btn: Button
var copy_pixels_btn: Button
var paste_pixels_btn: Button
var show_grid := true
var brush_radius := 1
var solid_shapes := false
var paint_buttons: Dictionary={}
var grid_btn: Button
var width_btn: Button
var color_picker: ColorPickerButton
var selected_gear := ""
var shelf := "gear"
var selected_stamp := "Star"
var stamp_rotation := 0
var stamp_size := 1
var scale_btn: Button
var mission_stamp_btn: Button
var stamps_caption: Label
var shelf_search: LineEdit
var canvas: Node2D
var board: Control
var status: Label
var color_readout: Label
var gear_list: ItemList
var available_gear: Array = []
var undo_btn: Button
var redo_btn: Button
var mirror_btn: Button
var cursor_btn: Button
var save_btn: Button
var previous_ship_btn: Button
var next_ship_btn: Button
var equip_btn: Button
var copy_source_btn: Button
var copy_draft_btn: Button
var copy_sources: Array[int]=[]
var copy_source_index:=0
var transfer_open:=false
var transfer_field: LineEdit
var transfer_status: Label

func _init(deck): g=deck

func open():
	solid_shapes=false
	show_grid=Livery.grid_visible(g.settings_path)
	shelf="gear"
	seat=0
	model=g.local_hull(seat)
	load_selected()

func load_selected():
	draft=Livery.read(g.settings_path,seat,model)
	saved=draft.duplicate(true)
	undo_stack.clear();redo_stack.clear()
	tool="Pencil";cursor=Vector2i(-1,-1);pad_mode=false;dragging=false
	pointer_source=-3;shape_anchor=Vector2i(-1,-1)
	selection_rect=Rect2i();clip_pixels.clear();clip_size=Vector2i.ZERO
	draw()

func available_ships() -> Array:
	var ships: Array=g.cart_hulls()
	if g.best<750: ships.erase("Interceptor")
	return ships

func switch_design(hull_change: bool, step := 1):
	finish_pointer(false)
	if draft!=saved:
		update_view("Save or discard this design before switching.")
		return
	if hull_change:
		var ships := available_ships()
		if ships.is_empty(): return
		var index := ships.find(model)
		model=ships[posmod(index+step,ships.size())] if index>=0 else ships[0]
	else:
		seat=(seat+1)%4
		model=g.local_hull(seat)
	load_selected()
	if hull_change:
		var arrow: Button=previous_ship_btn if step<0 else next_ship_btn
		arrow.grab_focus()

func equip_ship():
	finish_pointer(false)
	if g.online.mode!=g.online.OFFLINE or not g.locker.allowed(seat):
		update_view("Ship selection is available for normal local flights.")
		return
	var outfit: Dictionary=g.locker.current(seat)
	outfit.hull=model
	if not g.locker.valid(outfit):
		update_view("That ship is not unlocked for this pilot.")
		return
	if g.local_hull(seat)==model:
		update_view("%s is already equipped for Pilot %02d."%[model,seat+1])
		return
	if not g.locker.write_pref(g.locker.current_key(seat),outfit):
		update_view("Couldn't save the ship selection. Your previous ship is still equipped.")
		return
	g.set_local_hull(seat,model)
	equip_btn.text="Equipped  /  %s"%model
	update_view("%s equipped for Pilot %02d. Save design separately to keep any paint changes."%[model,seat+1])

func exit() -> void:
	if transfer_open:
		close_transfer()
		return
	finish_pointer(false)
	shape_anchor=Vector2i(-1,-1)
	if pad_mode:
		pad_mode=false
		update_view("Cursor released.")
		return
	if draft!=saved:
		status.text="Unsaved design. Save it or use Discard changes."
		return
	g.hangar()

func draw():
	transfer_open=false
	g.state="ship_workshop"
	g.clear_ui()
	g.caption("SHIP WORKSHOP",Vector2(47,38),38,g.WHITE,false)
	g.caption("PAINT BAY   /   Pixels and hardpoints only. Flight stats stay the same.",Vector2(49,86),16,g.MUTED,false)
	color_readout=g.caption("",Vector2(734,86),16,g.WHITE,false)
	g.button("Share / import paint",Vector2(456,38),264,open_transfer).tooltip_text="Copy a hull-specific paint code to another modern Nightwake device."
	copy_sources.clear()
	copy_source_index=0
	for pilot in range(4):
		if pilot==seat: continue
		var design:=Livery.read(g.settings_path,pilot,model)
		if not design.pixels.is_empty() or not design.mounts.is_empty(): copy_sources.append(pilot)
	copy_source_btn=g.button("Copy from pilot",Vector2(734,38),174,cycle_copy_source)
	copy_draft_btn=g.button("Copy into draft",Vector2(918,38),176,copy_design_to_draft)
	copy_draft_btn.tooltip_text="Replace only this draft. Undo is available; Save design writes it."
	refresh_copy_buttons()
	# Move the whole painted design one pixel without changing hardpoints.
	for i in range(4):
		var direction: Vector2i=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN][i]
		var nudge: Button=g.button(["Nudge left","Nudge right","Nudge up","Nudge down"][i],Vector2(49+i*96,110),93,nudge_paint.bind(direction))
		nudge.add_theme_font_size_override("font_size",13)
		nudge.alignment=HORIZONTAL_ALIGNMENT_CENTER
		for state in ["normal","hover","pressed","focus","disabled"]:
			var style:=nudge.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			style.content_margin_left=4
			style.content_margin_right=4
			nudge.add_theme_stylebox_override(state,style)
		nudge.size.y=24
		nudge.tooltip_text="Move all paint and stamps one pixel. If any paint would leave the hull, nothing moves. Undo works."
	for i in range(2):
		var flip: Button=g.button(["Flip left/right","Flip up/down"][i],Vector2(464+i*121,110),118,flip_paint.bind(i==0))
		flip.add_theme_font_size_override("font_size",13)
		flip.alignment=HORIZONTAL_ALIGNMENT_CENTER
		for state in ["normal","hover","pressed","focus","disabled"]:
			var style:=flip.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			style.content_margin_left=4
			style.content_margin_right=4
			flip.add_theme_stylebox_override(state,style)
		flip.size.y=24
		flip.tooltip_text="Reflect all painted pixels and stamps. Gear mounts stay fixed. If paint would leave the hull, nothing changes."
	for i in range(2):
		var turn_btn: Button=g.button(["Rotate paint CW","Rotate paint CCW"][i],Vector2(734+i*184,110),176,rotate_paint.bind(i==0))
		turn_btn.add_theme_font_size_override("font_size",13)
		turn_btn.alignment=HORIZONTAL_ALIGNMENT_CENTER
		for state in ["normal","hover","pressed","focus","disabled"]:
			var style:=turn_btn.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			style.content_margin_left=4
			style.content_margin_right=4
			turn_btn.add_theme_stylebox_override(state,style)
		turn_btn.size.y=24
		turn_btn.tooltip_text="Rotate all painted pixels and stamps 90 degrees %s. Gear mounts stay fixed. If paint would leave the hull, nothing changes."%("clockwise" if i==0 else "counterclockwise")
	var wrap := Control.new()
	board=wrap
	wrap.position=Vector2(49,137);wrap.size=Vector2(384,384);wrap.clip_contents=true
	wrap.mouse_filter=Control.MOUSE_FILTER_STOP
	g.menu_parent.add_child(wrap)
	canvas=Canvas.new()
	canvas.workshop=self
	canvas.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	wrap.add_child(canvas)
	wrap.gui_input.connect(board_input)
	wrap.mouse_exited.connect(leave_board)
	select_btn=g.button("Select area",Vector2(49,525),124,pick_tool.bind("Select"))
	copy_pixels_btn=g.button("Copy paint",Vector2(179,525),124,copy_pixels)
	paste_pixels_btn=g.button("Paste paint",Vector2(309,525),124,pick_tool.bind("Paste"))
	for control in [select_btn,copy_pixels_btn,paste_pixels_btn]:
		control.add_theme_font_size_override("font_size",14)
		control.alignment=HORIZONTAL_ALIGNMENT_CENTER
		control.size.y=29
	select_btn.tooltip_text="Drag a rectangle, including blank space, to select painted pixels. Cursor: press A or Space at each corner."
	copy_pixels_btn.tooltip_text="Copy painted pixels in the selected area. Blank cells and gear mounts are not copied."
	paste_pixels_btn.tooltip_text="Place copied pixels relative to the selected area's top-left corner. No clipping: all painted pixels must fit the hull."
	cursor_btn=g.button("Keyboard / controller cursor",Vector2(49,558),384,toggle_cursor)
	var gear_area := Vector2(734,137)
	g.button("Gear mounts",gear_area,174,show_shelf.bind("gear"),shelf=="gear")
	g.button("Stamps",gear_area+Vector2(184,0),176,show_shelf.bind("stamps"),shelf=="stamps")
	var search := LineEdit.new()
	shelf_search=search
	search.position=gear_area+Vector2(0,56);search.size=Vector2(360,35)
	search.placeholder_text="Find a stamp…" if shelf=="stamps" else "Find an item…";search.max_length=64
	g.menu_parent.add_child(search)
	gear_list=ItemList.new()
	gear_list.position=gear_area+Vector2(0,100);gear_list.size=Vector2(360,203)
	gear_list.add_theme_font_size_override("font_size",16)
	g.menu_parent.add_child(gear_list)
	available_gear=g.GOODS.keys().filter(func(k): return not g.Collection.category(k,g.GOODS).is_empty())
	available_gear.sort()
	search.text_changed.connect(populate_gear)
	if shelf=="stamps":
		gear_list.item_selected.connect(select_stamp)
		gear_list.item_activated.connect(select_stamp)
		g.button("Rotate 90°",gear_area+Vector2(0,310),171,rotate_stamp).tooltip_text="Rotate stamp clockwise (R)"
		scale_btn=g.button("Stamp size  /  %dx"%stamp_size,gear_area+Vector2(181,310),179,resize_stamp)
		scale_btn.tooltip_text="Toggle 1x / 2x stamp size (X)"
		stamps_caption=g.caption("",gear_area+Vector2(0,351),14,g.MUTED,false)
		mission_stamp_btn=g.button("Buy Aurora Crest",gear_area+Vector2(0,349),360,buy_mission_stamp)
		mission_stamp_btn.add_theme_font_size_override("font_size",14)
		mission_stamp_btn.size.y=27
		mission_stamp_btn.tooltip_text="Permanently unlock this purely cosmetic stamp for this pilot. Uses earned mission credits only."
		mission_stamp_btn.hide()
	else:
		gear_list.item_selected.connect(select_gear)
		gear_list.item_activated.connect(select_gear)
		g.button("Reset selected mount",gear_area+Vector2(0,310),360,reset_mount)
		g.caption("Release on the board to place. Esc cancels a drag.",gear_area+Vector2(0,351),14,g.MUTED,false)
	populate_gear("")
	g.button("Pilot %02d  /  Switch pilot"%(seat+1),Vector2(464,137),239,switch_design.bind(false))
	previous_ship_btn=g.button("<",Vector2(464,180),43,switch_design.bind(true,-1))
	previous_ship_btn.tooltip_text="Previous ship"
	next_ship_btn=g.button(">",Vector2(660,180),43,switch_design.bind(true,1))
	next_ship_btn.tooltip_text="Next ship"
	var hull_name: Label=g.caption(model,Vector2(511,187),16,g.WHITE,false)
	hull_name.size.x=145
	hull_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	equip_btn=g.button("Equipped  /  %s"%model if g.local_hull(seat)==model else "Fly this ship  /  %s"%model,Vector2(734,514),360,equip_ship,g.local_hull(seat)!=model)
	equip_btn.tooltip_text="Use this ship for the selected pilot's next local flight. Save paint separately."
	equip_btn.disabled=g.online.mode!=g.online.OFFLINE or not g.locker.allowed(seat)
	equip_btn.size.y=33
	paint_buttons.clear()
	for i in PAINT_TOOLS.size():
		var label: String=PAINT_TOOLS[i]
		var shape_row:=i>=6
		var pos:=Vector2(464+[0,48,128,194][i-6],326) if shape_row else Vector2(464+(i%2)*121,224+floori(i*.5)*34)
		var control: Button=g.button(label,pos,[45,77,63,65][i-6] if shape_row else 118,pick_tool.bind(label))
		if label=="Ellipse": control.tooltip_text="Drag between opposite corners to outline an ellipse."
		if label=="Recolor": control.tooltip_text="Click painted pixels to replace that color everywhere with the current paint."
		control.add_theme_font_size_override("font_size",14)
		control.size.y=31
		paint_buttons[label]=control
	grid_btn=g.button("Grid  /  On",Vector2(464,362),118,toggle_grid)
	mirror_btn=g.button("Mirror  /  Off",Vector2(585,362),118,toggle_mirror)
	for control in [grid_btn,mirror_btn]:
		control.add_theme_font_size_override("font_size",14)
		control.size.y=32
	for i in COLORS.size():
		var color := Color(COLORS[i])
		var b: Button=g.button(" ",Vector2(464+(i%5)*48,402+floori(i*.2)*35),44,choose_color.bind(color))
		b.size.y=31;b.tooltip_text="%s  /  %s"%[COLOR_NAMES[i],COLORS[i].to_upper()]
		b.add_theme_stylebox_override("normal",g.box(color,color.darkened(.26)))
		b.add_theme_stylebox_override("hover",g.box(color,Color.WHITE))
		b.add_theme_stylebox_override("pressed",g.box(color.darkened(.15),Color.WHITE))
	color_picker=ColorPickerButton.new()
	color_picker.text="Custom color"
	color_picker.edit_alpha=false;color_picker.color=brush
	color_picker.position=Vector2(464,474);color_picker.size=Vector2(118,32)
	g.menu_parent.add_child(color_picker)
	color_picker.color_changed.connect(choose_color)
	width_btn=g.button("Pen size",Vector2(585,474),118,cycle_width)
	width_btn.add_theme_font_size_override("font_size",14);width_btn.size.y=32
	undo_btn=g.button("Undo",Vector2(464,514),77,undo)
	redo_btn=g.button("Redo",Vector2(545,514),77,redo)
	var clear: Button=g.button("Clear",Vector2(626,514),77,clear_paint)
	clear.tooltip_text="Clear all paint and stamps (Undo restores them)"
	for control in [undo_btn,redo_btn,clear]:
		control.add_theme_font_size_override("font_size",14)
		control.size.y=33
	save_btn=g.button("Save design",Vector2(464,558),197,save,true)
	g.button("Discard changes",Vector2(670,558),207,discard)
	g.button("Back to hangar",Vector2(886,558),208,exit)
	status=g.caption("",Vector2(49,609),15,g.ICE,false)
	var focus_extras: Array[Control]=[search,gear_list]
	g.setup_spatial_menu(focus_extras)
	update_view("Paint and stamps stay inside the hull.")

func open_transfer():
	finish_pointer(false)
	pad_mode=false
	transfer_open=true
	g.clear_ui()
	g.caption("PORTABLE PAINT",Vector2(49,38),38,g.WHITE,false)
	g.caption("Share "+model+" artwork with another modern Nightwake device.",Vector2(49,95),23,g.WHITE,false)
	g.caption("Copy this code into a message, file or another device. Only RGB8 paint is included.",Vector2(49,151),18,g.MUTED,false)
	g.caption("No ship, card, currency, achievement or gear unlocks are transferred.",Vector2(49,183),18,g.MUTED,false)
	var code:=LineEdit.new()
	transfer_field=code
	code.position=Vector2(49,239)
	code.size=Vector2(1045,48)
	code.max_length=9250
	code.text=Livery.paint_code(model,draft)
	g.menu_parent.add_child(code)
	g.button("Copy paint code",Vector2(49,311),250,copy_transfer_code)
	g.button("Paste paint code",Vector2(311,311),250,paste_transfer_code)
	g.button("Import into draft",Vector2(573,311),250,import_transfer_code)
	g.button("Back to workshop",Vector2(836,311),258,close_transfer)
	g.caption("Import replaces only this hull's draft paint. Save explicitly; undo restores the original.",Vector2(49,388),18,g.MUTED,false)
	transfer_status=g.caption("",Vector2(49,431),18,g.ICE,false)
	var share_selection: Button=g.button("Show copied selection code",Vector2(49,478),340,show_selection_code)
	share_selection.disabled=clip_pixels.is_empty()
	share_selection.tooltip_text="Copy a selected patch of art in the Workshop first. A selection works on any hull that fits."
	g.button("Load selection for pasting",Vector2(402,478),340,import_selection_code)
	g.caption("Selection codes preserve margins and load the paste tool without replacing the hull.",Vector2(49,540),18,g.MUTED,false)
	var extras: Array[Control]=[code]
	g.setup_spatial_menu(extras)
	code.grab_focus()
	code.select_all()

func copy_transfer_code():
	DisplayServer.clipboard_set(transfer_field.text)
	transfer_status.text="Code copied. Keep it somewhere safe for the other device."

func paste_transfer_code():
	var pasted:=DisplayServer.clipboard_get()
	if pasted.length()>9250:
		transfer_status.text="Code is too long. Nothing changed."
		return
	transfer_field.text=pasted
	transfer_status.text="Inspect the code, then choose Import into draft."

func show_selection_code():
	var code:=Livery.selection_code(clip_size,clip_pixels)
	if code.is_empty(): return
	transfer_field.text=code
	transfer_field.grab_focus()
	transfer_field.select_all()
	transfer_status.text="Selection code ready. Copy it or share the text."

func import_selection_code():
	var decoded:=Livery.decode_selection(transfer_field.text.strip_edges())
	if decoded.is_empty():
		transfer_status.text="Invalid selection code. Nothing changed."
		return
	clip_pixels=decoded.pixels
	clip_size=decoded.size
	close_transfer()
	pick_tool("Paste")
	update_view("Selection loaded. Click a top-left cell to paste if all pixels fit.")

func close_transfer():
	transfer_open=false
	draw()

func import_transfer_code():
	var decoded:=Livery.decode_paint(transfer_field.text.strip_edges(),model)
	if decoded.is_empty():
		transfer_status.text="Invalid code or different hull. Nothing changed."
		return
	var before:=draft.duplicate(true)
	draft.pixels=decoded.pixels
	close_transfer()
	record(before)
	update_view("Imported paint into draft. Undo or save; gear mounts unchanged.")

func refresh_copy_buttons():
	copy_source_btn.disabled=copy_sources.size()<2
	copy_draft_btn.disabled=copy_sources.is_empty()
	if copy_sources.is_empty():
		copy_source_btn.text="No saved source"
		copy_source_btn.tooltip_text="Another pilot needs a saved design for this same hull."
		return
	var pilot:=copy_sources[copy_source_index]
	copy_source_btn.text="From Pilot %02d"%[pilot+1]
	var design:=Livery.read(g.settings_path,pilot,model)
	copy_source_btn.tooltip_text="%s  /  %d painted pixels  /  %d gear mounts"%[model,design.pixels.size(),design.mounts.size()]

func cycle_copy_source():
	if copy_sources.size()<2: return
	copy_source_index=(copy_source_index+1)%copy_sources.size()
	refresh_copy_buttons()

func copy_design_to_draft():
	if copy_sources.is_empty(): return
	finish_pointer(false)
	var pilot:=copy_sources[copy_source_index]
	var design:=Livery.read(g.settings_path,pilot,model)
	if design.pixels.is_empty() and design.mounts.is_empty():
		update_view("The source design is no longer available.")
		return
	var before:=draft.duplicate(true)
	draft=design
	record(before)
	update_view("Copied Pilot %02d into the draft. Undo or save this design."%[pilot+1])

func show_shelf(key: String):
	finish_pointer(false)
	shape_anchor=Vector2i(-1,-1)
	shelf=key
	tool="Stamp" if key=="stamps" else "Mount"
	pad_mode=false
	draw()
	update_view("Choose a stamp and a paint color." if key=="stamps" else "Choose which item to move.")

func stamp_unlocked(name: String) -> bool:
	if Cards.MISSION_STAMP_PRICES.has(name):return g.ship_cards.snapshot(seat).mission_stamps.has(name)
	return Stamps.unlocked(name,g.archive.profile.achievements)

func buy_mission_stamp():
	if shelf!="stamps" or not Cards.MISSION_STAMP_PRICES.has(selected_stamp) or stamp_unlocked(selected_stamp):return
	if g.ship_cards.buy_mission_stamp(seat,selected_stamp):
		populate_gear(shelf_search.text)
		gear_list.grab_focus()
		update_view("%s unlocked for Pilot %02d. Place it on the hull."%[selected_stamp,seat+1])
	else:
		update_view("Could not buy the stamp. Your credits are unchanged.")

func refresh_mission_stamp():
	if shelf!="stamps" or not is_instance_valid(mission_stamp_btn) or not is_instance_valid(stamps_caption):return
	var locked:=Cards.MISSION_STAMP_PRICES.has(selected_stamp) and not stamp_unlocked(selected_stamp)
	var previous_visible:=mission_stamp_btn.visible
	var previous_disabled:=mission_stamp_btn.disabled
	mission_stamp_btn.visible=locked
	stamps_caption.visible=not locked
	var earned: Array=Stamps.names().filter(func(stamp): return stamp_unlocked(stamp))
	stamps_caption.text="%d / %d collected  ·  R rotates  /  X changes size."%[earned.size(),Stamps.names().size()]
	var balance: int=g.ship_cards.snapshot(seat).credits
	var price:int=Cards.MISSION_STAMP_PRICES.get(selected_stamp,0)
	mission_stamp_btn.text="Buy %s: %d credits (%d available)"%[selected_stamp,price,balance]
	mission_stamp_btn.disabled=balance<price or g.ship_cards.read_only
	if previous_visible!=locked or previous_disabled!=mission_stamp_btn.disabled:
		var extras: Array[Control]=[shelf_search,gear_list]
		g.setup_spatial_menu(extras)

func stamp_points() -> Array[Vector2i]:
	if tool!="Stamp" or not stamp_unlocked(selected_stamp) or cursor.x<0 or cursor.y<0 or cursor.x>=32 or cursor.y>=32:
		return []
	return Stamps.points(selected_stamp,cursor,stamp_rotation,stamp_size,mirror,model)

func select_stamp(index: int):
	var name: String=gear_list.get_item_metadata(index)
	var need := Stamps.requirement(name)
	selected_stamp=name
	tool="Stamp"
	if not stamp_unlocked(name):
		if Cards.MISSION_STAMP_PRICES.has(name):
			update_view(name+" is a permanent cosmetic. Complete a Daily Mission to earn credits.")
			return
		var row: Array=g.archive.achievement_row(need)
		update_view("Locked: "+need+(" · "+row[3] if not row.is_empty() else ""))
		return
	update_view(name+" ready. Place it on the hull.")

func rotate_stamp():
	stamp_rotation=(stamp_rotation+1)%4
	update_view("Stamp rotation: %d°."%(stamp_rotation*90))

func resize_stamp():
	stamp_size=2 if stamp_size==1 else 1
	scale_btn.text="Stamp size  /  %dx"%stamp_size
	update_view("Stamp size: %dx."%stamp_size)

func populate_gear(filter: String):
	gear_list.clear()
	if shelf=="stamps":
		for name in Stamps.names():
			if not filter.is_empty() and not name.to_lower().contains(filter.to_lower()): continue
			var earned := stamp_unlocked(name)
			var need := Stamps.requirement(name)
			var n := gear_list.add_item(name if earned else name+"  ·  LOCKED",Stamps.icon(name,earned))
			gear_list.set_item_metadata(n,name)
			gear_list.set_item_custom_fg_color(n,g.WHITE if earned else g.MUTED)
			gear_list.set_item_tooltip(n,"Ready to place." if earned else ("%d mission credits to unlock."%Cards.MISSION_STAMP_PRICES[name] if Cards.MISSION_STAMP_PRICES.has(name) else "Unlock: "+need))
			if name==selected_stamp: gear_list.select(n)
		return
	for key in available_gear:
		if not filter.is_empty() and not key.to_lower().contains(filter.to_lower()): continue
		var n := gear_list.add_item(key)
		gear_list.set_item_metadata(n,key)
		if key==selected_gear: gear_list.select(n)

func select_gear(index: int):
	selected_gear=gear_list.get_item_metadata(index)
	tool="Mount"
	update_view("Place "+selected_gear+" on the canvas.")

func fittings() -> Array:
	var cargo := {}
	for key in draft.mounts: cargo[key]=1
	if not selected_gear.is_empty(): cargo[selected_gear]=1
	return g.Collection.fittings(cargo,g.GOODS,draft.mounts)

func update_view(message := ""):
	if canvas!=null: canvas.queue_redraw()
	if not is_instance_valid(status): return
	if not message.is_empty(): status.text=message
	refresh_mission_stamp()
	var hex := "#"+brush.to_html(false)
	var preset := COLORS.find(hex)
	var color_name: String=COLOR_NAMES[preset] if preset>=0 else "Custom"
	color_readout.text="Paint: %s  /  %s"%[color_name,hex.to_upper()]
	for name in paint_buttons:
		var b: Button=paint_buttons[name]
		b.add_theme_color_override("font_color",g.GOLD if name==tool else g.WHITE)
		b.add_theme_stylebox_override("normal",g.box(Color("#254653"),g.GOLD) if name==tool else g.box(g.INK,Color("#405069")))
	select_btn.add_theme_color_override("font_color",g.GOLD if tool=="Select" else g.WHITE)
	paste_pixels_btn.add_theme_color_override("font_color",g.GOLD if tool=="Paste" else g.WHITE)
	copy_pixels_btn.disabled=not selection_rect.has_area()
	paste_pixels_btn.disabled=clip_pixels.is_empty()
	grid_btn.text="Grid  /  "+("On" if show_grid else "Off")
	if tool=="Paste":
		width_btn.text="Rotate copy"
		width_btn.tooltip_text="Rotate the copied selection clockwise 90 degrees before pasting."
	elif tool in ["Rectangle","Ellipse"]:
		width_btn.text="Shape  /  "+("Solid" if solid_shapes else "Outline")
		width_btn.tooltip_text="Toggle a solid silhouette or an outline for rectangles and ellipses."
	else:
		width_btn.text="Size  /  %d px"%(brush_radius*2+1)
		width_btn.tooltip_text="Change the size of the brush, chisel and eraser."
	mirror_btn.text="Flip copy" if tool=="Paste" else "Mirror  /  "+("On" if mirror else "Off")
	mirror_btn.tooltip_text="Flip copied paint left to right before pasting." if tool=="Paste" else "Mirror painted pixels across the hull."
	undo_btn.disabled=undo_stack.is_empty()
	redo_btn.disabled=redo_stack.is_empty()
	save_btn.disabled=draft==saved
	cursor_btn.text="Cursor active  /  Esc or B releases" if pad_mode else "Keyboard / controller cursor"

func pick_tool(name: String):
	finish_pointer(false)
	shape_anchor=Vector2i(-1,-1)
	tool=name
	if name=="Select":
		update_view("Select: drag a rectangle, then Copy paint.")
		return
	if name=="Paste":
		update_view("Paste: click the destination top-left cell. Blank cells stay unchanged.")
		return
	if name=="Recolor":
		update_view("Recolor: click a painted pixel to replace that color across the ship.")
		return
	update_view(name+" selected. "+("Drag from a start point to an end point." if name in Paint.SHAPES else ""))

func toggle_grid():
	var next:=not show_grid
	if Livery.save_grid(g.settings_path,next):
		show_grid=next
		update_view("Grid "+("shown." if show_grid else "hidden."))
	else: update_view("Couldn't save the grid setting.")

func cycle_width():
	if tool=="Paste":
		transform_clip(true)
		return
	if tool in ["Rectangle","Ellipse"]:
		finish_pointer(false)
		solid_shapes=not solid_shapes
		update_view("Solid shapes selected." if solid_shapes else "Shape outlines selected.")
		return
	brush_radius=(brush_radius+1)%3
	update_view("Brush, chisel and eraser width: %d px."%(brush_radius*2+1))

func choose_color(color: Color):
	brush=color
	brush.a=1.0
	if is_instance_valid(color_picker): color_picker.color=brush
	if tool in ["Eraser","Mount"]: tool="Pencil"
	update_view("Paint color  #"+brush.to_html(false).to_upper())

func toggle_mirror():
	if tool=="Paste":
		transform_clip(false)
		return
	mirror=not mirror
	update_view("Paint mirror "+("on." if mirror else "off."))

func toggle_cursor():
	finish_pointer(false)
	shape_anchor=Vector2i(-1,-1)
	pad_mode=not pad_mode
	if pad_mode and cursor.x<0: cursor=Vector2i(16,16)
	update_view("Move with arrows or D-pad. Space / A applies the tool." if pad_mode else "Cursor released.")

func handle_editor_input(event: InputEvent) -> bool:
	if transfer_open: return false
	if dragging and tool=="Mount" and not quick_eraser and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		finish_pointer(false)
		return true
	if dragging and is_instance_valid(board):
		if event is InputEventScreenTouch and event.pressed and event.index!=pointer_source:
			if not board.get_global_rect().has_point(event.position):finish_pointer(false)
		elif event is InputEventMouseButton and event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:
			if not board.get_global_rect().has_point(event.position):finish_pointer(false)
	if event is InputEventKey and event.pressed and not event.echo and (event.ctrl_pressed or event.meta_pressed):
		if g.get_viewport().gui_get_focus_owner() is LineEdit: return false
		if event.keycode==KEY_Z or event.keycode==KEY_Y:
			finish_pointer(false)
			if event.keycode==KEY_Y or event.shift_pressed: redo()
			else: undo()
			return true
	if shelf=="stamps" and tool=="Stamp" and not dragging and event is InputEventKey and event.pressed and not event.echo:
		if not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed):
			if not g.get_viewport().gui_get_focus_owner() is LineEdit:
				match event.keycode:
					KEY_R: rotate_stamp();return true
					KEY_X: resize_stamp();return true
	return cursor_input(event)

func cursor_input(event: InputEvent) -> bool:
	if not pad_mode: return false
	var offset := Vector2i.ZERO
	var apply := false
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: offset.x=-1
			KEY_RIGHT: offset.x=1
			KEY_UP: offset.y=-1
			KEY_DOWN: offset.y=1
			KEY_SPACE,KEY_ENTER: apply=true
			KEY_ESCAPE: toggle_cursor();return true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT: offset.x=-1
			JOY_BUTTON_DPAD_RIGHT: offset.x=1
			JOY_BUTTON_DPAD_UP: offset.y=-1
			JOY_BUTTON_DPAD_DOWN: offset.y=1
			JOY_BUTTON_A: apply=true
			JOY_BUTTON_B: toggle_cursor();return true
	if offset!=Vector2i.ZERO:
		cursor=(cursor+offset).clamp(Vector2i.ZERO,Vector2i(31,31))
		update_view()
		return true
	if apply:
		var before:=draft.duplicate(true)
		if tool=="Select":
			if shape_anchor.x<0:
				shape_anchor=cursor
				update_view("Choose the opposite corner, then press Space or A.")
				return true
			select_rect(shape_anchor,cursor)
			shape_anchor=Vector2i(-1,-1)
			update_view()
			return true
		if tool=="Paste":
			paste_pixels(cursor)
			return true
		if tool in Paint.SHAPES:
			if shape_anchor.x<0:
				if Livery.on_hull(cursor,model):shape_anchor=cursor
				update_view("Choose the other end, then press Space or A.")
				return true
			apply_shape(shape_anchor,cursor)
			shape_anchor=Vector2i(-1,-1)
		else:use_at(cursor)
		record(before)
		return true
	return false

func reset_mount():
	if selected_gear.is_empty(): return
	var before := draft.duplicate(true)
	draft.mounts.erase(selected_gear)
	record(before)
	update_view("Selected item returned to its default position.")

func nudge_paint(direction: Vector2i):
	finish_pointer(false)
	shape_anchor=Vector2i(-1,-1)
	if direction not in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]: return
	if draft.pixels.is_empty():
		update_view("Paint something before nudging the design.")
		return
	var shifted := {}
	for i in draft.pixels:
		var cell:=Vector2i(i%Livery.SIZE,int(float(i)/Livery.SIZE))+direction
		if not Livery.on_hull(cell,model):
			update_view("Nudge blocked: paint would leave the hull. No pixels changed.")
			return
		shifted[Livery.cell_index(cell)]=draft.pixels[i]
	var before:=draft.duplicate(true)
	draft.pixels=shifted
	record(before)
	update_view("Moved the paint one pixel. Gear mounts stay in place.")

func flip_paint(horizontal: bool):
	finish_pointer(false)
	shape_anchor=Vector2i(-1,-1)
	if draft.pixels.is_empty():
		update_view("Paint something before flipping the design.")
		return
	var reflected := {}
	for i in draft.pixels:
		var cell:=Vector2i(i%Livery.SIZE,int(float(i)/Livery.SIZE))
		if horizontal: cell.x=Livery.SIZE-1-cell.x
		else: cell.y=Livery.SIZE-1-cell.y
		if not Livery.on_hull(cell,model):
			update_view("Flip blocked: paint would leave the hull. No pixels changed.")
			return
		reflected[Livery.cell_index(cell)]=draft.pixels[i]
	var before:=draft.duplicate(true)
	draft.pixels=reflected
	record(before)
	update_view("Flipped the paint. Gear mounts stay in place." if before!=draft else "The design is already symmetric.")

func rotate_paint(clockwise: bool):
	finish_pointer(false)
	shape_anchor=Vector2i(-1,-1)
	if draft.pixels.is_empty():
		update_view("Paint something before rotating the design.")
		return
	var turned := {}
	for i in draft.pixels:
		var old_cell:=Vector2i(i%Livery.SIZE,int(float(i)/Livery.SIZE))
		var cell:=Vector2i(Livery.SIZE-1-old_cell.y,old_cell.x) if clockwise else Vector2i(old_cell.y,Livery.SIZE-1-old_cell.x)
		if not Livery.on_hull(cell,model):
			update_view("Rotation blocked: paint would leave the hull. No pixels changed.")
			return
		turned[Livery.cell_index(cell)]=draft.pixels[i]
	var before:=draft.duplicate(true)
	draft.pixels=turned
	record(before)
	update_view("Rotated paint 90 degrees. Gear mounts stay in place." if before!=draft else "The design is already symmetric.")

func clear_paint():
	var before := draft.duplicate(true)
	draft.pixels.clear()
	record(before)

func discard():
	var before:=draft.duplicate(true)
	draft=saved.duplicate(true)
	record(before)
	update_view("Returned to the saved design.")

func save():
	if Livery.save_design(g.settings_path,seat,model,draft):
		saved=draft.duplicate(true)
		update_view("Design saved for Pilot %02d / %s."%[seat+1,model])
	else: update_view("Couldn't save. Your draft is still here.")

func record(before: Dictionary):
	if before!=draft:
		undo_stack.append(before)
		if undo_stack.size()>40: undo_stack.pop_front()
		redo_stack.clear()
	update_view()

func undo():
	if undo_stack.is_empty(): return
	redo_stack.append(draft.duplicate(true))
	draft=undo_stack.pop_back()
	update_view("Undid last change.")

func redo():
	if redo_stack.is_empty(): return
	undo_stack.append(draft.duplicate(true))
	draft=redo_stack.pop_back()
	update_view("Redid last change.")

func inside_board(cell:Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<Livery.SIZE and cell.y<Livery.SIZE

func leave_board():
	# A drag that reaches the toolbar is over, even if the mouse is still down.
	if pointer_source==-2:finish_pointer(false)
	if not pad_mode:
		cursor=Vector2i(-1,-1)
		update_view()

func board_input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.device==InputEvent.DEVICE_ID_EMULATION: return
		if event.pressed:
			if not dragging:
				pointer_button=event.button_index
				start_stroke(event.position,event.button_index==MOUSE_BUTTON_RIGHT,-2)
		elif pointer_source==-2 and event.button_index==pointer_button:
			var cell:=Vector2i((event.position/12.0).floor())
			if inside_board(cell):stroke_to(cell,quick_eraser)
			finish_pointer(inside_board(cell))
	elif event is InputEventMouseMotion:
		if event.device==InputEvent.DEVICE_ID_EMULATION: return
		var cell:=Vector2i((event.position/12.0).floor())
		if pointer_source==-2:
			if event.button_mask==0:finish_pointer(false)
			else:stroke_to(cell,quick_eraser)
		elif not dragging and not pad_mode:
			cursor=cell if inside_board(cell) else Vector2i(-1,-1)
			update_view()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if not dragging:start_stroke(event.position,false,event.index)
		elif pointer_source==event.index:
			if event.canceled:
				finish_pointer(false)
				return
			var cell:=Vector2i((event.position/12.0).floor())
			if inside_board(cell):stroke_to(cell,false)
			finish_pointer(inside_board(cell))
	elif event is InputEventScreenDrag and pointer_source==event.index:
		stroke_to(Vector2i((event.position/12.0).floor()),false)

func start_stroke(position: Vector2, erase: bool, source := -1):
	if dragging:return
	var cell:=Vector2i((position/12.0).floor())
	if not inside_board(cell):return
	if not (tool in ["Mount","Select","Paste"] and not erase) and not Livery.on_hull(cell,model):return
	action_before=draft.duplicate(true)
	dragging=true;pointer_source=source;quick_eraser=erase
	last_cell=cell;cursor=cell;stroke_origin=cell
	if erase or not tool in Paint.SHAPES+["Select","Paste"]:use_at(cell,erase)
	update_view()

func stroke_to(cell: Vector2i, erase: bool):
	if not dragging:return
	if not inside_board(cell):
		finish_pointer(false)
		cursor=Vector2i(-1,-1)
		update_view()
		return
	if tool=="Mount" and not erase:use_at(cell)
	elif erase or tool in Paint.FREEHAND:
		for q in Paint.line(last_cell,cell):use_at(q,erase)
	last_cell=cell;cursor=cell
	update_view()

func end_stroke():
	finish_pointer(true)

func finish_pointer(commit: bool):
	if not dragging:return
	if commit and not quick_eraser and tool in Paint.SHAPES:apply_shape(stroke_origin,last_cell)
	if commit and not quick_eraser and tool=="Select":select_rect(stroke_origin,last_cell)
	var paste_now:=commit and not quick_eraser and tool=="Paste"
	var destination:=last_cell
	dragging=false
	pointer_source=-3
	if not commit and tool=="Mount" and not quick_eraser:
		draft=action_before
		action_before={}
		update_view("Mount move canceled.")
		return
	if paste_now:
		action_before={}
		paste_pixels(destination)
		return
	record(action_before)
	action_before={}

func rectangle_between(a: Vector2i,b: Vector2i) -> Rect2i:
	var top:=Vector2i(mini(a.x,b.x),mini(a.y,b.y))
	return Rect2i(top,Vector2i(absi(a.x-b.x)+1,absi(a.y-b.y)+1))

func select_rect(a: Vector2i,b: Vector2i):
	if not inside_board(a) or not inside_board(b):return
	selection_rect=rectangle_between(a,b)
	update_view("Selected %d x %d cells. Copy paint when ready."%[selection_rect.size.x,selection_rect.size.y])

func selection_outline() -> Rect2i:
	if tool!="Select":return Rect2i()
	var anchor:=stroke_origin if dragging and not quick_eraser else shape_anchor
	if inside_board(anchor) and inside_board(cursor):return rectangle_between(anchor,cursor)
	return selection_rect

func copy_pixels():
	finish_pointer(false)
	if not selection_rect.has_area():return
	var copy: Dictionary={}
	for i in draft.pixels:
		var cell:=Vector2i(i%Livery.SIZE,int(float(i)/Livery.SIZE))
		if selection_rect.has_point(cell):
			copy[cell-selection_rect.position]=draft.pixels[i]
	if copy.is_empty():
		update_view("No painted pixels in that selection. Previous copy kept.")
		return
	clip_pixels=copy
	clip_size=selection_rect.size
	pick_tool("Paste")
	update_view("Copied %d painted pixels. Click the destination top-left cell."%clip_pixels.size())

# Transform the entire copied rectangle, including transparent margins.
# The clipboard is independent of draft history; only pasting changes the hull.
func transform_clip(rotate: bool):
	finish_pointer(false)
	if clip_pixels.is_empty():return
	var transformed: Dictionary={}
	for offset: Vector2i in clip_pixels:
		var destination:=Vector2i(clip_size.y-1-offset.y,offset.x) if rotate else Vector2i(clip_size.x-1-offset.x,offset.y)
		transformed[destination]=clip_pixels[offset]
	clip_pixels=transformed
	if rotate:clip_size=Vector2i(clip_size.y,clip_size.x)
	update_view("Copied paint %s. Click a destination to paste."%("rotated" if rotate else "flipped"))

func can_paste(origin: Vector2i) -> bool:
	if not inside_board(origin) or clip_pixels.is_empty():return false
	for offset in clip_pixels:
		if not Livery.on_hull(origin+offset,model):return false
	return true

func paste_pixels(origin: Vector2i):
	if not can_paste(origin):
		update_view("Paste blocked: every copied pixel must fit the hull.")
		return
	var before:=draft.duplicate(true)
	for offset in clip_pixels:draft.pixels[Livery.cell_index(origin+offset)]=clip_pixels[offset]
	record(before)
	update_view("Pasted paint. Gear mounts stay fixed." if before!=draft else "Paint already matches the copied pixels.")

func shape_points() -> Array[Vector2i]:
	var origin:=stroke_origin if dragging and not quick_eraser else shape_anchor
	if not tool in Paint.SHAPES or not inside_board(origin) or not inside_board(cursor):return []
	var out: Array[Vector2i]=[]
	var seen: Dictionary={}
	for pos in Paint.shape(tool,origin,cursor,solid_shapes):
		for q in images_of(pos):
			if not seen.has(q) and Livery.on_hull(q,model):
				seen[q]=true
				out.append(q)
	return out

func apply_shape(a: Vector2i, b: Vector2i):
	for cell in Paint.shape(tool,a,b,solid_shapes):write_pixel(cell,false)

func images_of(cell: Vector2i) -> Array[Vector2i]:
	if mirror:return [cell,Vector2i(cell.x,Livery.SIZE-1-cell.y)]
	return [cell]

func write_pixel(cell: Vector2i, erase: bool):
	for q in images_of(cell):
		if not Livery.on_hull(q,model):continue
		var index:=Livery.cell_index(q)
		if erase:draft.pixels.erase(index)
		else:draft.pixels[index]=brush

func use_at(cell: Vector2i, quick_erase := false):
	if not inside_board(cell):return
	if tool=="Stamp" and not quick_erase:
		if stamp_unlocked(selected_stamp):
			for q in Stamps.points(selected_stamp,cell,stamp_rotation,stamp_size,mirror,model):
				draft.pixels[Livery.cell_index(q)]=brush
		return
	if tool=="Mount" and not quick_erase:
		if not selected_gear.is_empty():draft.mounts[selected_gear]=Livery.cell_point(cell).clamp(Vector2(-30,-27),Vector2(30,27))
		return
	if not Livery.on_hull(cell,model):return
	if tool=="Eyedropper" and not quick_erase:
		var index:=Livery.cell_index(cell)
		if draft.pixels.has(index):
			choose_color(draft.pixels[index])
			tool="Pencil"
			update_view("Picked up the paint color. Pencil selected.")
		else:update_view("That pixel has no paint to sample.")
		return
	if tool=="Fill" and not quick_erase:
		for q in images_of(cell):flood(q)
		return
	if tool=="Recolor" and not quick_erase:
		var index:=Livery.cell_index(cell)
		if not draft.pixels.has(index):return
		var old_color: Color=draft.pixels[index]
		if old_color==brush:return
		for pixel in draft.pixels:
			if draft.pixels[pixel]==old_color:draft.pixels[pixel]=brush
		return
	var erase:=quick_erase or tool=="Eraser"
	if not quick_erase and tool in ["Round brush","Chisel pen","Eraser"]:
		for offset in Paint.nib(tool,brush_radius):write_pixel(cell+offset,erase)
	elif quick_erase or tool=="Pencil":write_pixel(cell,erase)

func flood(start: Vector2i):
	if not Livery.on_hull(start,model): return
	var target: Color=draft.pixels.get(Livery.cell_index(start),Color.TRANSPARENT)
	if target==brush: return
	var todo: Array[Vector2i]=[start]
	while not todo.is_empty():
		var p: Vector2i=todo.pop_back()
		if not Livery.on_hull(p,model): continue
		var i := Livery.cell_index(p)
		if draft.pixels.get(i,Color.TRANSPARENT)!=target: continue
		draft.pixels[i]=brush
		todo.append_array([p+Vector2i.LEFT,p+Vector2i.RIGHT,p+Vector2i.UP,p+Vector2i.DOWN])
