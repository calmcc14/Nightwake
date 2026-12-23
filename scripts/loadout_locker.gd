extends RefCounted
## Preferences belong to a seat on this device, not to a run or a remote network identity.
const FIXED=["Bounty Board","Seeded Flight","Challenge Cards","Daily Flight","Draft Flight"]
const PL={"Loadout Locker":"Szafka pilota","Locker":"Szafka","PILOT %02d  /  LOADOUT LOCKER":"PILOT %02d  /  SZAFKA","Current outfit":"Obecne wyposa\u017cenie","Save the current outfit or equip one of this pilot's three favorites.":"Zapisz obecny zestaw lub wybierz jeden z trzech ulubionych zestaw\u00f3w pilota.","Optional name for this outfit":"Opcjonalna nazwa zestawu","FAVORITE %d":"ZESTAW %d","Empty slot":"Puste miejsce","Outfit unavailable":"Zestaw niedost\u0119pny","Equip":"Za\u0142\u00f3\u017c","Save here":"Zapisz tutaj","Replace":"Zast\u0105p","Back":"Wstecz","Keep favorite":"Zachowaj zestaw","Replace favorite":"Zast\u0105p zestaw","Replace favorite %d?":"Zast\u0105pi\u0107 zestaw %d?","Current favorite":"Zapisany zestaw","New favorite":"Nowy zestaw","Saved":"Zapisano","Could not save. Favorite unchanged.":"Nie zapisano. Zestaw pozosta\u0142 bez zmian.","Not available for this flight.":"Niedost\u0119pne w tym locie."}
var game
var baseline:Array=[]
var owner_slot:=-1
var back:Callable
var network_local:=false
var name_field:LineEdit
var note:=""
var selected:=-1
var pending_label:=""
var pending_outfit:Dictionary={}
var pending_original:Variant
func _init(g):
	game=g
	for i in 4:baseline.append(current(i))
	restore()
func msg(value:String)->String:return PL.get(value,value) if game.polish_nightmare else value
func valid_slot(slot:int)->bool:return slot>=0 and slot<4
func current(slot:int)->Dictionary:
	if not valid_slot(slot):return {}
	return {"hull":game.local_hull(slot),"path":game.tracks[slot],"secondary":game.hardpoints[slot]}
func valid(d:Variant)->bool:
	if not d is Dictionary:return false
	for k in ["hull","path","secondary"]:
		if not d.get(k) is String:return false
	return d.hull in game.cart_hulls() and (d.hull!="Interceptor" or game.best>=750) and game.PATHS.has(d.path) and game.HARDPOINTS.has(d.secondary)
func short_name(s:String)->String:
	var label:=""
	for i in s.length():
		var c:=s.unicode_at(i)
		if c<32 or (c>=127 and c<=159) or (c>=0x202a and c<=0x202e) or (c>=0x2066 and c<=0x2069):continue
		label+=s[i]
		if label.length()>=24:break
	return label.strip_edges()
func current_key(i:int)->String:return "seat_%d_current"%i
func fav_key(i:int)->String:return "seat_%d_favorites"%i
func ordinary_format()->bool:
	if game.online.mode==game.online.GUEST and not game.online.roster.is_empty():
		var host=game.online.roster[0]
		if host is Dictionary and host.get("destination",{}) is Dictionary:return host.get("destination",{}).get("mode","Standard") not in FIXED
	return game.selected_mode not in FIXED
func allowed(slot:=0)->bool:
	return valid_slot(slot) and not game.online.running and (game.online.mode==game.online.OFFLINE or slot==0) and ordinary_format() and game.state not in ["flight","pause","shop","upgrade","manifest","replay","versus"]
func raw(slot:int)->Array:
	var rows:Array=[{},{},{}]
	if not valid_slot(slot):return rows
	var v=game.settings.get_value("locker",fav_key(slot),[])
	if v is Array:
		for i in mini(3,v.size()):rows[i]=v[i].duplicate(true) if v[i] is Dictionary or v[i] is Array else v[i]
	return rows
func entries(slot:int)->Array:
	var rows:=raw(slot)
	if game.online.mode!=game.online.OFFLINE and slot!=0:return [{},{},{}]
	for i in 3:
		var d=rows[i]
		if not valid(d) or not d.get("label") is String:rows[i]={}
		else:rows[i]={"hull":d.hull,"path":d.path,"secondary":d.secondary,"label":short_name(d.label)}
	return rows
func write_pref(key:String,value:Variant)->bool:
	# Write the complete shared ConfigFile next to the live file, verify exactly
	# the new value, then replace atomically. A denied save leaves the old favorite.
	var cfg:ConfigFile=game.settings
	var had:=cfg.has_section_key("locker",key)
	var old=cfg.get_value("locker",key,[]) if had else null
	cfg.set_value("locker",key,value)
	var temp:String=game.settings_path+".locker-pending"
	var err:=cfg.save(temp)
	var verifier:=ConfigFile.new()
	if err==OK:
		err=verifier.load(temp)
		if err==OK and verifier.get_value("locker",key,[])!=value:err=ERR_FILE_CORRUPT
	if err==OK:err=DirAccess.rename_absolute(temp,game.settings_path)
	if err==OK:return true
	if FileAccess.file_exists(temp):DirAccess.remove_absolute(temp)
	if had:cfg.set_value("locker",key,old)
	else:cfg.erase_section_key("locker",key)
	return false
func restore():
	if not ordinary_format() or game.online.running:return
	for slot in 4:
		var d=game.settings.get_value("locker",current_key(slot),{})
		if not valid(d):
			d=baseline[slot].duplicate(true)
			if not valid(d):d={"hull":"Scout","path":"Railgunner","secondary":"Arc coil"}
			game.settings.set_value("locker",current_key(slot),d)
		if slot==0 or game.online.mode==game.online.OFFLINE:set_current(slot,d)
func set_current(slot:int,d:Dictionary):
	game.set_local_hull(slot,d.hull);game.tracks[slot]=d.path;game.hardpoints[slot]=d.secondary
func remember(slot:int)->bool:
	if not allowed(slot):return false
	var d:=current(slot)
	if not valid(d):return false
	return write_pref(current_key(slot),d)
func store(slot:int,index:int,label:String,overwrite:=false)->bool:
	if not allowed(slot) or index<0 or index>=3:return false
	var d:=current(slot)
	if not valid(d):return false
	var rows:=raw(slot)
	if not overwrite and rows[index]!={}:return false
	d.label=short_name(label)
	if d.label.is_empty():d.label=short_name("%s / %s"%[d.hull,d.path])
	rows[index]=d
	return write_pref(fav_key(slot),rows)
func apply(slot:int,index:int,online_local:=false)->bool:
	if not allowed(slot) or index<0 or index>=3:return false
	if online_local and (game.online.mode==game.online.OFFLINE or slot!=0):return false
	var d=entries(slot)[index]
	if not valid(d):return false
	var next={"hull":d.hull,"path":d.path,"secondary":d.secondary}
	var changed:bool=current(slot)!=next
	if not write_pref(current_key(slot),next):return false
	set_current(slot,next)
	if changed and (online_local or game.online.mode!=game.online.OFFLINE):game.online_refresh_loadout(false)
	return true
func show(slot:int,return_to:Callable,online_local:=false):
	if not allowed(slot) or (online_local and (slot!=0 or game.online.mode==game.online.OFFLINE)):return
	owner_slot=slot;back=return_to;network_local=online_local;note="";selected=-1
	draw()
func leave():
	var target:=back;owner_slot=-1;selected=-1;note="";name_field=null
	if target.is_valid():target.call()
func pad_allowed(device:int)->bool:
	if network_local or owner_slot<0 or owner_slot>=game.pilot_pads.size():return true
	var assigned:int=game.pilot_pads[owner_slot]
	if assigned>=0:return assigned==device
	return not game.pilot_pads.has(device)
func outfit(d:Dictionary)->String:return "  /  ".join([game.localized(d.hull),game.localized(d.path),game.localized(d.secondary)])
func comparison_text(field:String, equipped:Dictionary, favorite:Dictionary)->String:
	var field_title:String={"hull":"Hull","path":"Path","secondary":"Secondary"}.get(field,field)
	var labels:Dictionary={"Hull":"Kadłub","Path":"Ścieżka","Secondary":"Broń","same":"bez zmian","change":"zmiana"}
	var status:="same" if equipped[field]==favorite[field] else "change"
	if game.polish_nightmare:
		field_title=labels[field_title];status=labels[status]
	return "%s: %s (%s)"%[field_title,game.localized(favorite[field]),status]
func comparison_font_size(font:Font,line:String)->int:
	var size:=14
	while size>10 and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>302:
		size-=1
	return size
func draw():
	var g=game;var slot:=owner_slot
	g.state="loadout_locker";g.draw_menu_background(.95)
	g.caption(msg("PILOT %02d  /  LOADOUT LOCKER")%(slot+1),Vector2(55,33),40,g.WHITE,false)
	g.wrapped_caption(msg("Save the current outfit or equip one of this pilot's three favorites."),Vector2(58,91),1025,17,g.MUTED)
	g.menu_card(Rect2(55,141,1042,99),g.PILOT_COLORS[slot])
	g.caption(msg("Current outfit"),Vector2(73,153),15,g.ICE,false)
	g.caption(outfit(current(slot)),Vector2(73,179),23,g.WHITE,false)
	name_field=LineEdit.new();name_field.position=Vector2(677,165);name_field.size=Vector2(395,47);name_field.max_length=24;name_field.placeholder_text=msg("Optional name for this outfit");name_field.set_meta("locker_name",true);g.ui.add_child(name_field)
	var equipped:=current(slot)
	for i in 3:
		var x:=56+i*352
		var row:Dictionary=entries(slot)[i]
		var used:bool=raw(slot)[i]!={}
		g.menu_card(Rect2(x,266,335,214),g.GOLD if not row.is_empty() else g.MUTED)
		g.caption(msg("FAVORITE %d")%(i+1),Vector2(x+16,280),14,g.GOLD,false)
		var label:Label=g.wrapped_caption(row.label if not row.is_empty() else msg("Outfit unavailable" if used else "Empty slot"),Vector2(x+16,305),302,20,g.WHITE)
		label.max_lines_visible=1;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if not row.is_empty():
			var line:=0
			for field in ["hull","path","secondary"]:
				var changed:bool=equipped[field]!=row[field]
				var comparison:Label=g.caption(comparison_text(field,equipped,row),Vector2(x+16,339+line*22),14,g.ICE if changed else g.MUTED,false)
				comparison.add_theme_font_size_override("font_size",comparison_font_size(comparison.get_theme_font("font"),comparison.text))
				comparison.set_meta("locker_compare_slot",i);comparison.set_meta("locker_compare_field",field)
				line+=1
		var equip:Button=g.button(msg("Equip"),Vector2(x+14,414),135,do_apply.bind(i));equip.disabled=row.is_empty() or not allowed(slot);equip.set_meta("equip_favorite",i)
		var save:Button=g.button(msg("Replace" if used else "Save here"),Vector2(x+162,414),156,request_store.bind(i));save.disabled=not allowed(slot);save.set_meta("store_favorite",i)
	if not note.is_empty():g.caption(note,Vector2(58,505),17,g.GOLD,false)
	g.button(msg("Back"),Vector2(56,564),260,leave)
	var fields:Array[Control]=[name_field]
	g.setup_spatial_menu(fields)
	if selected>=0:g.focus_menu_control("store_favorite",selected)
	elif not entries(slot)[0].is_empty():g.focus_menu_control("equip_favorite",0)
	else:g.focus_menu_control("store_favorite",0)
func do_apply(index:int):
	if apply(owner_slot,index,network_local):leave()
	else:note=msg("Not available for this flight.");selected=index;draw()
func request_store(index:int):
	selected=index
	var rows:=entries(owner_slot)
	pending_label=short_name(name_field.text)
	if pending_label.is_empty() and not rows[index].is_empty():pending_label=rows[index].label
	if raw(owner_slot)[index]=={}:save_now(false);return
	pending_original=raw(owner_slot)[index]
	pending_outfit=current(owner_slot)
	var g=game
	g.state="locker_confirm";g.draw_menu_background(.95)
	g.caption(msg("Replace favorite %d?")%(index+1),Vector2(56,61),43,g.WHITE,false)
	g.menu_card(Rect2(57,160,1039,255),g.GOLD)
	g.caption(msg("Current favorite"),Vector2(81,182),16,g.GOLD,false)
	g.caption(rows[index].label+"   /   "+outfit(rows[index]) if not rows[index].is_empty() else msg("Outfit unavailable"),Vector2(81,218),21,g.WHITE,false)
	g.caption(msg("New favorite"),Vector2(81,285),16,g.ICE,false)
	g.caption(outfit(pending_outfit),Vector2(81,320),21,g.WHITE,false)
	var cancel:Button=g.button(msg("Keep favorite"),Vector2(57,461),376,draw,true)
	var yes:Button=g.button(msg("Replace favorite"),Vector2(461,461),376,save_now.bind(true));yes.set_meta("confirm_locker",true)
	g.setup_spatial_menu();cancel.grab_focus()
func save_now(replace_existing:bool):
	if network_local and game.online.mode==game.online.OFFLINE:leave();return
	var allowed_now:bool=not replace_existing or (raw(owner_slot)[selected]==pending_original and current(owner_slot)==pending_outfit)
	note=msg("Saved") if allowed_now and store(owner_slot,selected,pending_label,replace_existing) else msg("Could not save. Favorite unchanged.")
	draw()
