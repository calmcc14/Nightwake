extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const Cards=preload("res://scripts/ship_cards.gd")
const Stamps=preload("res://scripts/ship_stamps.gd")
const Livery=preload("res://scripts/ship_livery.gd")
var failures:=0
var cases:=0
var g
var view:SubViewport

func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	cases+=1
	if not ok:failures+=1;push_error(msg)
func find_button(label:String)->Button:
	for b in g.buttons:
		if b.text==label:return b
	return null
func click_at(where:Vector2):
	var e:=InputEventMouseButton.new()
	e.position=where;e.global_position=where;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;view.push_input(e,true)
	e=e.duplicate();e.pressed=false;view.push_input(e,true)
func click(b:Button):
	if b==null:return
	click_at(b.get_global_transform_with_canvas()*(b.size*.5))
func select_mission_stamp(name:String=Stamps.MISSION_STAMP):
	var list:ItemList=g.workshop.gear_list
	for i in list.item_count:
		if list.get_item_metadata(i)==name:
			list.select(i);list.item_selected.emit(i);return
	check(false,"Aurora Crest missing from shelf")
func write_legacy(path:String,data:Dictionary):
	var payload:=var_to_bytes(data)
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_buffer(payload);f.store_buffer(Cards._digest(payload));f.close()

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://credit-stamp-%d.cfg"%OS.get_process_id()
	g.online.profile_path=g.settings_path+".online"
	root.add_child(deck);view=deck.game_viewport
	g.set_physics_process(false);g.set_process(false);g.sound=false;g.music=false
	await process_frame
	click(find_button("Ship Workshop"));await process_frame
	click(find_button("Stamps"));await process_frame
	var w=g.workshop
	check(g.state=="ship_workshop" and w.gear_list.item_count==16,"Actual Hangar opens Workshop with new cosmetic")
	select_mission_stamp();await process_frame
	check(w.mission_stamp_btn.visible and w.mission_stamp_btn.disabled and "3 credits" in w.mission_stamp_btn.text,"Price and insufficient credits visible")
	var before:Dictionary=w.draft.duplicate(true)
	var cell:=Vector2i(18,16)
	click_at(Vector2(49,137)+(Vector2(cell)+Vector2(.5,.5))*12)
	check(w.draft==before,"Locked cosmetic cannot paint")
	var day:=Time.get_date_string_from_system(true)
	# Same earned-mission transaction used by the real terminal flight hook.
	check(g.ship_cards.complete_mission(0,"earn-aurora",day,10000,10000,true),"Fund real mission-credit wallet")
	w.select_stamp(w.gear_list.get_selected_items()[0]);await process_frame
	check(not w.mission_stamp_btn.disabled and "3 available" in w.mission_stamp_btn.text,"Earned balance enables purchase")
	var btn:Button=w.mission_stamp_btn
	var text_width:=btn.get_theme_font("font").get_string_size(btn.text,HORIZONTAL_ALIGNMENT_LEFT,-1,btn.get_theme_font_size("font_size")).x
	check(text_width+16<=btn.size.x and btn.position.y+btn.size.y<=w.equip_btn.position.y,"Price label fits and does not overlap ship equip")
	check(btn in g.spatial_menu and g.menu_control_available(btn),"Purchase can receive controller menu focus")
	click(btn);await process_frame
	check(g.ship_cards.snapshot(0).mission_stamp and g.ship_cards.snapshot(0).credits==0 and w.stamp_unlocked(Stamps.MISSION_STAMP),"Click atomically buys permanent cosmetic")
	check(not w.mission_stamp_btn.visible and not g.ship_cards.buy_mission_stamp(0),"Owned stamp cannot be charged again")
	var points:=Stamps.points(Stamps.MISSION_STAMP,cell,0,1,false,"Scout")
	click_at(Vector2(49,137)+(Vector2(cell)+Vector2(.5,.5))*12)
	check(not points.is_empty() and w.draft!=before,"Actual hull canvas paints purchased stamp")
	for q in points:check(w.draft.pixels[Livery.cell_index(q)]==w.brush,"Every clipped stamp pixel uses paint color")
	w.save()
	check(Livery.read(g.settings_path,0,"Scout")==w.draft and w.draft.mounts==before.mounts,"Paint save preserves mounts")
	check(Cards.new(g.settings_path).snapshot(0).mission_stamp and Cards.new(g.settings_path).snapshot(0).credits==0,"Unlock persists cold reload")
	w.switch_design(false);await process_frame
	select_mission_stamp()
	check(w.seat==1 and not w.stamp_unlocked(Stamps.MISSION_STAMP) and w.mission_stamp_btn.disabled,"Second seat cannot use first seat entitlement")
	check(g.ship_cards.complete_mission(1,"blocked-aurora",day,10000,10000,true),"Seat 2 earns separate credits")
	DirAccess.make_dir_recursive_absolute(g.ship_cards.path+".pending")
	var blocked_before:Dictionary=g.ship_cards.snapshot(1)
	w.select_stamp(w.gear_list.get_selected_items()[0]);await process_frame
	click(w.mission_stamp_btn);await process_frame
	check(g.ship_cards.snapshot(1)==blocked_before and "unchanged" in w.status.text,"Real write failure does not lose credits or grant stamp")
	check(not w.stamp_unlocked(Stamps.MISSION_STAMP),"Failed purchase remains visually locked")
	select_mission_stamp("Constellation");await process_frame
	check(w.mission_stamp_btn.visible and "Constellation" in w.mission_stamp_btn.text,"Constellation has independent visible price")
	var constellation_width:float=w.mission_stamp_btn.get_theme_font("font").get_string_size(w.mission_stamp_btn.text,HORIZONTAL_ALIGNMENT_LEFT,-1,w.mission_stamp_btn.get_theme_font_size("font_size")).x
	check(constellation_width+16<=w.mission_stamp_btn.size.x and w.mission_stamp_btn.position.y+w.mission_stamp_btn.size.y<=w.equip_btn.position.y,"Constellation price label fits without overlap")
	click(w.mission_stamp_btn);await process_frame
	check(g.ship_cards.snapshot(1)==blocked_before and not w.stamp_unlocked("Constellation"),"Second stamp failed write preserves ownership and credits")
	DirAccess.remove_absolute(g.ship_cards.path+".pending")
	click(w.mission_stamp_btn);await process_frame
	check(w.stamp_unlocked("Constellation") and not w.stamp_unlocked(Stamps.MISSION_STAMP) and g.ship_cards.snapshot(1).credits==0,"Actual UI buys independent Constellation")
	var pixels:=Stamps.points("Constellation",cell,0,1,false,"Scout")
	check(not pixels.is_empty() and pixels!=points,"Original artwork has distinct clipped geometry")
	click_at(Vector2(49,137)+(Vector2(cell)+Vector2(.5,.5))*12);w.save()
	check(Livery.read(g.settings_path,1,"Scout")==w.draft and Cards.new(g.settings_path).snapshot(1).mission_stamps.has("Constellation"),"Constellation paints and saves on the owning seat")
	for q in pixels:check(w.draft.pixels[Livery.cell_index(q)]==w.brush,"Constellation pixel uses paint color")
	# Literal pre-cosmetic v2 sidecar: retain exact legacy prepared trade and mission.
	var legacy:Dictionary=Cards._empty()
	for seat in legacy.seats:
		seat.erase("mission_stamp")
		seat.erase("mission_stamps")
	legacy.seats[0].counts.Scout=1
	legacy.seats[0].credits=6
	legacy.seats[0].equipped=["Scout"]
	legacy.seats[0].missions={day:"old-mission"}
	legacy.seats[0].awards={"old-win":"Scout"}
	legacy.trades={"old-trade":{"token":"old-trade","seat":0,"give":"Moth","receive":"Needle","peer_profile":"friend-q","proposer":true,"state":"prepared"}}
	var legacy_path:="user://credit-legacy-%d.cfg"%OS.get_process_id()
	write_legacy(legacy_path+".shipcards",legacy)
	var bytes:=FileAccess.get_file_as_bytes(legacy_path+".shipcards")
	var model:=Cards.new(legacy_path)
	check(not model.read_only and not model.snapshot(0).mission_stamp and model.snapshot(0).credits==6 and model.snapshot(0).equipped==["Scout"],"Old v2 normalized without unlocking")
	check(FileAccess.get_file_as_bytes(legacy_path+".shipcards")==bytes,"Read migration does not rewrite legacy profile")
	check(model.buy_mission_stamp(0) and model.snapshot(0).credits==3,"Old v2 buys cosmetic atomically")
	var reopened:=Cards.new(legacy_path)
	check(reopened.snapshot(0).mission_stamps.has("Aurora Crest") and not reopened.snapshot(0).mission_stamps.has("Constellation"),"Migrated ownership is independent")
	check(reopened.buy_mission_stamp(0,"Constellation") and reopened.snapshot(0).credits==0,"Second stamp buys independently")
	check(not reopened.buy_mission_stamp(0,"Constellation") and not reopened.buy_mission_stamp(0,"unknown"),"No repeat or invalid cosmetic charges")
	check(Cards.new(legacy_path).snapshot(0).mission_stamps.size()==2,"Both cosmetics persist")
	check(reopened.snapshot(0).mission_stamp and reopened.trade_record("old-trade")==legacy.trades["old-trade"] and reopened.mission_claimed(0,day),"Prepared trade and mission receipt preserved exactly")
	check(reopened.commit_trade("old-trade") and reopened.snapshot(0).counts.Needle==1,"Prepared trade still commits correctly")
	# Literal previous-v2 Aurora-owned ledger, no generic field.
	legacy.seats[0].mission_stamp=true
	write_legacy(legacy_path+"-aurora.shipcards",legacy)
	var aurora:=Cards.new(legacy_path+"-aurora")
	check(aurora.snapshot(0).mission_stamps.has("Aurora Crest") and not aurora.snapshot(0).mission_stamps.has("Constellation"),"Aurora ownership migrates exactly")
	check(not aurora.buy_mission_stamp(0) and aurora.snapshot(0).credits==6,"Legacy Aurora not double charged")
	legacy.seats[0].mission_stamp="yes"
	write_legacy(legacy_path+"-bad.shipcards",legacy)
	check(Cards.new(legacy_path+"-bad").read_only,"Malformed cosmetic entitlement fails closed")
	legacy.seats[0].mission_stamp=false
	legacy.seats[0].mission_stamps={"unknown":true}
	write_legacy(legacy_path+"-bad-key.shipcards",legacy)
	check(Cards.new(legacy_path+"-bad-key").read_only,"Unknown generic cosmetic key fails closed")
	deck.queue_free();await process_frame
	print("MISSION STAMP: %d checks, %d failures"%[cases,failures])
	quit(1 if failures else 0)
