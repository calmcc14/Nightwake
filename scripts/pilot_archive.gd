extends RefCounted
## Local pilot records, cosmetics, and short flight recordings.

const TABS := ["Flight log","Hull mastery","Field guide","Paint shop","Transmissions","Achievements","Replays","Pets"]
const Collection := preload("res://scripts/flight_collection.gd")
const RECORD_SECONDS := 8
const RECORD_STEP := .12
const GHOST_STEP := .25
const MASTERY := {
	"Scout": [3,"Complete 3 contracts and finish a successful flight.","Scout survey"],
	"Interceptor": [10,"Destroy 10 targets with rail shots fired while dashing and win.","Interceptor wing"],
	"Anvil": [5,"Survive 5 damaging hits and finish a successful flight.","Anvil citadel"],
	"Needle": [8,"Dash past 8 different enemies at close range and win.","Needle thread"],
	"Moth": [12,"Destroy 12 enemies with orbit blades and win.","Moth lantern"]
}
const PAINTS := {
	"Squad colors": [Color.WHITE,""],"Copper": [Color("#f5ad75"),"First win"],
	"Sea glass": [Color("#8ef3cf"),"First revive"],"Amethyst": [Color("#d8aaff"),"First Nightmare clear"],
	"White gold": [Color("#f9edba"),"First hull mastery"],
	"Deep Space": [Color("#7386ff"),"Long haul"],"Frostfire":[Color("#75fff0"),"Icebreaker"],
	"Molten Copper":[Color("#ff7442"),"Still standing"],"Event Horizon":[Color("#ef79e7"),"Beyond the veil"]
}
const TRAILS := {
	"Squad glow": [Color.WHITE,""],"Tangerine": [Color("#fa9469"),"First win"],
	"Ice blue": [Color("#a5d7fa"),"First revive"],"Ember violet": [Color("#df8aff"),"First Nightmare clear"],
	"Starlight": [Color("#fff3ad"),"First hull mastery"],
	"Winglight":[Color("#b5ff73"),"Power in numbers"],"Prism Wake":[Color("#83a5ff"),"Clean sheet"],
	"Sunflare":[Color("#ffd26d"),"Warden hunter"]
}
const TRANSMISSIONS := [
	["Salvage tug 14","They switched off the lamps on Darkside one by one. We left ours on for the next crew."],
	["Chief pilot Imani","If the Warden asks for our flight number again, give it the number painted on the empty berth."],
	["Station engineer Sol","The ring doors still answer the old signal. You can hear the motors two seconds before the gap."],
	["Courier manifest","Three gates, two spare coils, and a letter. The letter survived."],
	["Wing log 08","The dust changed color at the Reef. We knew we were close when the rail split down the middle."],
	["Survey pilot Rook","There were five lights below the moon last watch. One was moving against the tide."],
	["Evac pod 03","I can see the tug from here. There are no lights in its cabin, but someone is keeping it steady."],
	["Last dock record","The black box is still listening. We buried the key beyond the repair lane."]
]
const FIELD_NOTES := {
	"drone":"Closes in on the nearest pilot.","raider":"Weaves during a fast approach.",
	"spitter":"Fires an aimed spread.","lancer":"Warns before firing along a single lane.",
	"sentinel":"Keeps its distance and fires a wide formation.","bomber":"Circles a target and throws a ring of shots.",
	"stalker":"Darts from side to side as it closes in.","disruptor":"Fires a dense fan of slow shots.",
	"elite":"Fires radial volleys with gaps between the spokes.","warden":"Moves from aimed fans to marked charges and double rings.",
	"bulwark":"Flank the shielded nose or the enemies sheltering behind it.",
	"thief":"Chase it down to recover stolen crystals.","shepherd":"Watch for nearby drones being pushed into your flight path.",
	"latch":"Dash after a latch to shake it loose.","mirror":"Its return volley copies the shape of your last rail shot.",
	"anchor":"Break either anchor to sever the tether.","assembler":"Break up groups of three before they combine.",
	"assembled":"Three fused drones fire a tighter spread.","ambush":"Break the pod before it releases another group.",
	"switchback":"The first ring warns of an upcoming course change.","flagship":"Fire between the ships circling its hull.",
	"escort":"An orbiting escort shields its flagship until it breaks formation.",
	"lighthouse":"Destroy reflectors to make wider gaps in the sweep.","mirror_panel":"Each reflector keeps part of the Lighthouse sweep active.",
	"salvager":"Break a wreck panel to open a firing lane.","wreck_panel":"Blocks fire while orbiting the Salvager.",
	"splitter":"Two fast halves emerge when the main hull breaks.","split_half":"The survivor changes its attack based on which half fell.",
	"furnace":"Lure it over a vent to open its armored plates.","horizon":"Avoid the broadside as the ship passes through.",
	"false_dock":"The beacon becomes a hostile ship after a short delay.","weak_point":"Aim at the lit panel as it travels around the hull.",
	"black_box":"Use the recovered key to face the hidden ship after the Warden.",
	"courier":"Complete the pursuit before its third jump."
}

var game
var profile: Dictionary = {}
var clips: Array = []
var recent: Array = []
var route: PackedVector3Array = []
var next_frame := 0.0
var next_route := 0.0
var session_key := ""
var resumed := false
var paint_pilot := 0
var pet_pilot := 0
var new_rewards: Array[String] = []
var replay_index := -1
var replay_clock := 0.0
var replay_paused := false
var return_to_results := false
var result_record: Dictionary = {}
var damage_back: Callable
var preview_node: Control

func _init(flight):
	game=flight
	var saved = game.settings.get_value("archive","pilot",{})
	profile=saved.duplicate(true) if saved is Dictionary else {}
	for field in ["seen","mastery","trophies","transmissions","appearance","ghosts","achievements","unlocks","totals","pets","circuit_bests"]:
		if not profile.get(field) is Dictionary: profile[field]={}
	if not profile.get("log") is Array: profile.log=[]
	var source := FileAccess.open(clip_path(),FileAccess.READ)
	if source:
		var stored = source.get_var()
		if stored is Array: clips=stored

func clip_path() -> String:
	return game.settings_path.get_basename()+".clips"

func commit():
	game.settings.set_value("archive","pilot",profile)
	game.save_settings()

func appearance(index: int) -> Dictionary:
	return profile.appearance.get(index,{"paint":"Squad colors","trail":"Squad glow"})

func assign_appearance(q: Dictionary, selection: Dictionary):
	var paint: String = selection.get("paint","Squad colors")
	var trail: String = selection.get("trail","Squad glow")
	q.paint=PAINTS.get(paint,PAINTS["Squad colors"])[0] if paint!="Squad colors" else q.color
	q.trail=TRAILS.get(trail,TRAILS["Squad glow"])[0] if trail!="Squad glow" else q.color

func unlocked_blueprints() -> Array:
	return profile.mastery.keys()

func start_flight(is_resumed: bool):
	recent.clear()
	route=PackedVector3Array()
	next_frame=game.age
	next_route=game.age
	resumed=is_resumed
	result_record={}
	session_key=""
	game.ghost_route=PackedVector3Array()
	if game.supported_share():
		var code: String = game.FlightModes.share_code(game.run_seed,game.run_map,game.run_danger,game.run_remix,game.launch_loadouts)
		session_key=str(code,"/",game.online_pilot)
		game.ghost_route=profile.ghosts.get(session_key,{}).get("route",PackedVector3Array())

func capture():
	if game.state!="flight" or game.run_mode=="Test Range": return
	if game.age<next_frame: return
	next_frame=game.age+RECORD_STEP
	var index: int = maxi(0,game.online_pilot)
	var focus: Vector2 = game.pilots[index].p if game.online_pilot>=0 else game.crew_center()
	var ships: Array = []
	var enemies: Array = []
	var bullets: Array = []
	var learned := false
	for q in game.pilots:
		ships.append([q.p,q.a,q.get("paint",q.color),q.rig,q.hp,q.get("fittings",[]).duplicate(true),q.get("companions",[]).duplicate(true)])
	for enemy in game.swarm:
		if enemy.p.distance_squared_to(focus)>820.0*820.0: continue
		if FIELD_NOTES.has(enemy.kind) and not profile.seen.has(enemy.kind):
			profile.seen[enemy.kind]=true
			learned=true
		if enemies.size()<48:
			enemies.append([enemy.p,enemy.face,enemy.r,enemy.kind])
	for bullet in game.threats:
		if bullets.size()>=48: break
		if bullet.p.distance_squared_to(focus)<775.0*775.0: bullets.append([bullet.p,bullet.v,bullet.gold])
	var rails: Array = []
	for shot in game.rounds:
		if rails.size()>=32: break
		if shot.p.distance_squared_to(focus)<775.0*775.0: rails.append([shot.p,shot.v,shot.color])
	recent.append({"time":game.age,"observer":game.online_pilot,"center":focus,"ships":ships,"enemies":enemies,"bullets":bullets,"rails":rails})
	while recent.size()>1 and game.age-recent[0].time>RECORD_SECONDS: recent.pop_front()
	if not session_key.is_empty() and not resumed and game.age>=next_route and route.size()<8000:
		next_route=game.age+GHOST_STEP
		var point: Vector2=game.pilots[index].p
		route.append(Vector3(point.x,point.y,game.age))
	if learned: commit()

func save_clip() -> bool:
	if recent.size()<2: return false
	var duration: float = recent.back().time-recent[0].time
	var clip := {"map":game.run_map,"name":Time.get_datetime_string_from_system().replace("T"," "),
		"start":recent[0].time,"duration":duration,"frames":recent.duplicate(true)}
	clips.push_front(clip)
	while clips.size()>4: clips.pop_back()
	var file := FileAccess.open(clip_path(),FileAccess.WRITE)
	if not file: return false
	file.store_var(clips)
	return file.get_error()==OK

func trophy(name_key: String):
	if profile.trophies.has(name_key): return
	profile.trophies[name_key]={"map":game.run_map,"time":Time.get_date_string_from_system()}

func collect_transmission(number: int):
	if number<0 or number>=TRANSMISSIONS.size() or profile.transmissions.has(number): return
	profile.transmissions[number]=true
	commit()

func result(won: bool, pilot: int):
	new_rewards.clear()
	if game.pilots.is_empty() or game.run_mode=="Test Range": return
	var lead: Dictionary = game.pilots[pilot]
	var cleared_hulls: Array = []
	var pilots: Array = game.pilots if game.online_pilot<0 else [lead]
	for q in pilots:
		if q.get("revives_done",0)>0: trophy("First revive")
		if game.run_mode!="Bounty Board" and won and MASTERY.has(q.rig) and q.get("mastery",0)>=MASTERY[q.rig][0] and not profile.mastery.has(q.rig):
			profile.mastery[q.rig]=true
			cleared_hulls.append(q.rig)
			trophy("First hull mastery")
	if won:
		trophy("First win")
		if game.squad==1: trophy("First solo clear")
		if game.run_danger==6 and game.boss_arrived: trophy("First Nightmare clear")
	if game.couriers_caught>0: trophy("First courier recovery")
	if game.clean_contracts>0: trophy("First clean contract")
	var boss_time: float = game.boss_clear_seconds
	if game.run_mode!="Boss Circuit" and boss_time<0 and game.boss_started_at>=0 and won: boss_time=game.age-game.boss_started_at
	result_record={"won":won,"map":game.run_map,"mode":game.run_mode,"hull":lead.rig,"age":game.age,
		"score":game.score,"kills":game.kills,"contracts":game.contracts_cleared,"boss_time":boss_time,
		"gear":lead.cargo.duplicate(),"modules":lead.modules.duplicate(),"damage":lead.get("damage_sources",{}).duplicate(),
		"last_hits":lead.get("last_hits",[]).duplicate(true),"mastery":cleared_hulls}
	if game.run_mode=="Boss Circuit":
		result_record.merge(game.CircuitJournal.summarize(game,won,profile.circuit_bests))
	update_achievements(won,pilots)
	profile.log.push_front(result_record)
	while profile.log.size()>24: profile.log.pop_back()
	if not session_key.is_empty() and route.size()>1:
		if game.score>=profile.ghosts.get(session_key,{}).get("score",-1):
			if not profile.ghosts.has(session_key) and profile.ghosts.size()>=8: profile.ghosts.erase(profile.ghosts.keys()[0])
			profile.ghosts[session_key]={"score":game.score,"route":route}
	commit()

func show(tab := "Flight log", page := 0, selected := 0):
	var focused := game.get_viewport().gui_get_focus_owner() as Control
	var previous_position := focused.position if game.state=="archive" and focused!=null else Vector2.INF
	game.state="archive"
	game.draw_menu_background(.94)
	game.caption("Pilot archive",Vector2(53,36),51)
	var tab_x := 56
	var tab_widths := [107,129,112,115,148,147,108,102]
	for index in TABS.size():
		var name_key: String = TABS[index]
		game.button(name_key,Vector2(tab_x,110),tab_widths[index],show.bind(name_key),name_key==tab or (name_key=="Pets" and tab=="Drone guide"))
		game.buttons.back().add_theme_font_size_override("font_size",14)
		tab_x+=tab_widths[index]+7
	game.menu_card(Rect2(56,169,1040,365),game.ICE)
	match tab:
		"Flight log": draw_log(page,selected)
		"Hull mastery": draw_mastery()
		"Field guide": draw_guide(page,selected)
		"Paint shop": draw_paint(page)
		"Transmissions": draw_transmissions(page,selected)
		"Achievements": draw_achievements(page)
		"Legacy trophies": draw_legacy_trophies()
		"Pets": draw_pets(page)
		"Drone guide": draw_drone_guide()
		"Replays": draw_clips()
	game.button("Return to hangar",Vector2(56,560),253,game.hangar)
	game.setup_spatial_menu()
	game.buttons[TABS.find(tab) if tab in TABS else TABS.find("Pets") if tab=="Drone guide" else TABS.find("Achievements")].grab_focus()
	game.focus_spatial_menu_at(previous_position)

func draw_log(page: int, selected: int):
	var logs: Array = profile.log
	if logs.is_empty():
		game.caption("Your completed flights will appear here.",Vector2(78,197),18,game.MUTED)
		return
	var start := page*5
	for index in range(start,mini(start+5,logs.size())):
		var flight: Dictionary = logs[index]
		var line := "%s · %s · %d" % ["Cleared" if flight.won else "Lost",flight.map,flight.score]
		game.button(line,Vector2(76,190+(index-start)*51),347,show.bind("Flight log",page,index),index==selected)
	var selected_flight: Dictionary = logs[clampi(selected,0,logs.size()-1)]
	game.caption("%s · %s" % [selected_flight.mode,selected_flight.hull],Vector2(450,193),25,game.ICE)
	var boss: String = "%.1fs" % selected_flight.boss_time if selected_flight.boss_time>=0 else "—"
	if selected_flight.has("circuit_splits"):
		var names_line: Array=game.CircuitJournal.metrics(selected_flight,selected_flight.circuit)
		var values:=PackedStringArray()
		for i in 4: values.append(names_line[i][1])
		game.caption("%s / %s / best %s"%[game.FlightModes.CIRCUIT_NAMES[selected_flight.circuit],names_line[4][1],names_line[5][1]],Vector2(450,225),16,game.ICE)
		game.caption("Splits: "+"  /  ".join(values),Vector2(450,247),14,game.MUTED)
	else:
		game.caption("Time %.1fs    Boss %s    Contracts %d    Kills %d" % [selected_flight.age,boss,selected_flight.contracts,selected_flight.kills],
			Vector2(450,235),16,game.MUTED)
	game.wrapped_caption("Gear · "+names(selected_flight.gear),Vector2(450,273),617,15,game.WHITE)
	game.wrapped_caption("Modules · "+names(selected_flight.modules),Vector2(450,347),617,15,game.WHITE)
	game.wrapped_caption("Damage · "+names(selected_flight.damage),Vector2(450,421),617,15,game.GOLD)
	if not selected_flight.last_hits.is_empty():
		game.button("Damage report",Vector2(450,480),235,damage_report.bind(selected_flight,show.bind("Flight log",page,selected)))
	page_buttons("Flight log",page,logs.size())

func names(values: Dictionary) -> String:
	if values.is_empty(): return "—"
	var formatted := PackedStringArray()
	for key in values:
		formatted.append("%s ×%s" % [game.localized(key),str(values[key])])
	return ", ".join(formatted)

func damage_report(record: Dictionary, go_back: Callable):
	damage_back=go_back
	game.state="damage_report"
	game.draw_menu_background(.95)
	game.caption("Damage report",Vector2(53,48),49)
	game.caption(record.get("map",game.run_map),Vector2(56,118),19,game.MUTED)
	var hits: Array = record.get("last_hits",[])
	if hits.is_empty(): game.caption("No hull damage recorded.",Vector2(71,195),23,game.MUTED)
	for index in hits.size():
		var hit: Dictionary = hits[hits.size()-1-index]
		var y := 178+index*47
		game.caption(hit.icon,Vector2(76,y),18,game.ROSE)
		game.caption("%5.1fs    %s" % [hit.at,hit.source],Vector2(116,y),18,game.WHITE)
		game.caption("−%.2f hull   /   %.2f left" % [hit.amount,hit.remaining],Vector2(682,y),17,game.GOLD)
	game.button("Back",Vector2(56,555),247,go_back,true)

func draw_mastery():
	var index := 0
	for hull_name in MASTERY:
		var challenge: Array = MASTERY[hull_name]
		var y := 186+index*60
		game.caption(game.localized(hull_name),Vector2(78,y),21,game.ICE)
		game.caption(challenge[1],Vector2(246,y+2),17,game.WHITE)
		var label: String=challenge[2]+(" unlocked" if profile.mastery.has(hull_name) else " blueprint")
		game.caption(label,Vector2(246,y+26),14,game.GOLD if profile.mastery.has(hull_name) else game.MUTED)
		index+=1

func draw_guide(page: int, selected: int):
	var known: Array = profile.seen.keys()
	known.sort()
	if known.is_empty():
		game.caption("Encounter a threat in flight to add it here.",Vector2(78,197),18,game.MUTED)
		return
	var start := page*5
	for index in range(start,mini(start+5,known.size())):
		var kind: String = known[index]
		game.button(enemy_name(kind),Vector2(76,190+(index-start)*51),347,show.bind("Field guide",page,index),index==selected)
	var active: String = known[clampi(selected,0,known.size()-1)]
	game.caption(enemy_name(active),Vector2(451,193),26,game.ICE)
	game.wrapped_caption(FIELD_NOTES[active],Vector2(451,231),591,17,game.WHITE)
	preview_node=Control.new()
	preview_node.position=Vector2(453,289)
	preview_node.size=Vector2(611,216)
	preview_node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview_node.draw.connect(draw_attack_preview.bind(preview_node,active))
	game.ui.add_child(preview_node)
	page_buttons("Field guide",page,known.size())

func animate_preview():
	if is_instance_valid(preview_node) and not game.reduced_motion: preview_node.queue_redraw()

func draw_attack_preview(canvas: Control, kind: String):
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),Color("#0a1426"))
	var phase := fposmod(game.clock*1.1,2.8) if not game.reduced_motion else 1.6
	var origin := Vector2(144,107)
	var tint: Color = game.Encounters.ENEMIES.get(kind,["",0,0,0,game.ROSE])[4]
	canvas.draw_colored_polygon(PackedVector2Array([origin+Vector2(26,0),origin+Vector2(-16,-19),
		origin+Vector2(-10,0),origin+Vector2(-16,19)]),tint)
	if kind in ["lancer","horizon","warden","lighthouse","anchor"]:
		var direction := Vector2.from_angle(sin(phase*1.1)*.31 if kind=="lighthouse" else 0.0)
		var end := origin+direction*354.0
		if phase<1.0:
			canvas.draw_dashed_line(origin,end,Color(tint,.58),2,15)
		else:
			canvas.draw_line(origin,end,Color(tint,.36),19,true)
			canvas.draw_line(origin,end,tint,3,true)
	elif kind in ["drone","raider","thief","latch","assembler","switchback","courier","escort"]:
		var end := Vector2(506,107+sin(phase*3.0)*36.0)
		canvas.draw_dashed_line(origin+Vector2(28,0),end,Color(tint,.66),2,12)
		canvas.draw_circle(origin.lerp(end,phase/2.8),5,tint)
	else:
		var radial := kind in ["bomber","elite","ambush","furnace","false_dock","black_box"]
		var count := 12 if radial else 5
		for spoke in count:
			var angle := TAU*spoke/count if radial else -.32+spoke*.16
			var end := origin+Vector2.from_angle(angle)*(phase*71.0+36)
			if Rect2(Vector2.ZERO,canvas.size).has_point(end): canvas.draw_circle(end,4.0,tint)

func enemy_name(kind: String) -> String:
	return game.Encounters.ENEMIES.get(kind,[kind.capitalize()])[0]

func draw_paint(page: int):
	var selection := appearance(paint_pilot)
	game.button("Pilot %d" % (paint_pilot+1),Vector2(78,190),125,switch_paint_pilot)
	game.caption("Hull paint",Vector2(78,240),21,game.ICE)
	game.caption("Engine trail",Vector2(589,240),21,game.ICE)
	var paint_pages := 3
	for column in 2:
		var choices: Dictionary = PAINTS if column==0 else TRAILS
		var paint_kind := "paint" if column==0 else "trail"
		var index := 0
		for name_key in choices.keys().slice(page*4,page*4+4):
			var unlocked: bool = paint_available(paint_kind,name_key)
			var mark := "✓  " if selection[paint_kind]==name_key else "   "
			var position := Vector2(78+column*511,274+index*47)
			game.button(mark+name_key,position,267,choose_paint.bind(paint_kind,name_key,page),selection[paint_kind]==name_key)
			game.buttons.back().disabled=not unlocked
			game.caption("Unlocked" if unlocked else choices[name_key][1],position+Vector2(280,10),14,choices[name_key][0])
			index+=1
	collection_pages("Paint shop",page,paint_pages)

func switch_paint_pilot():
	paint_pilot=(paint_pilot+1)%4
	show("Paint shop")

func choose_paint(field: String, name_key: String, page := 0):
	if not paint_available(field,name_key): return
	var selection := appearance(paint_pilot).duplicate()
	selection[field]=name_key
	profile.appearance[paint_pilot]=selection
	commit()
	show("Paint shop",page)

func draw_transmissions(page: int, selected: int):
	var known: Array = profile.transmissions.keys()
	known.sort()
	if known.is_empty():
		game.caption("Recover recordings from wrecks in flight.",Vector2(78,197),18,game.MUTED)
		return
	var start := page*5
	for index in range(start,mini(start+5,known.size())):
		var message: Array=TRANSMISSIONS[known[index]]
		game.button(message[0],Vector2(76,190+(index-start)*51),347,show.bind("Transmissions",page,index),index==selected)
	var selected_message: Array = TRANSMISSIONS[known[clampi(selected,0,known.size()-1)]]
	game.caption(selected_message[0],Vector2(451,193),26,game.ICE)
	game.wrapped_caption(selected_message[1],Vector2(451,253),584,23,game.WHITE)
	page_buttons("Transmissions",page,known.size())

func has_unlock(kind: String, name_key: String) -> bool:
	return profile.unlocks.has(Collection.reward_key(kind,name_key))

func unlocked_pets() -> Array:
	return Collection.PETS.keys().filter(func(key): return has_unlock("pet",key))

func equipped_pet(slot: int) -> String:
	var pet: String = profile.pets.get(slot,"")
	return pet if has_unlock("pet",pet) else ""

func paint_available(kind: String, name_key: String) -> bool:
	var choices: Dictionary = PAINTS if kind=="paint" else TRAILS
	if not choices.has(name_key): return false
	var gate: String = choices[name_key][1]
	return gate.is_empty() or profile.trophies.has(gate) or has_unlock(kind,name_key)

func update_achievements(won: bool, participating: Array):
	var totals: Dictionary = profile.totals
	for key in ["kills","contracts","clean"]:
		var fields := {"kills":"kills","contracts":"contracts_cleared","clean":"clean_contracts"}
		totals[key]=int(totals.get(key,0))+game.get(fields[key])
	for key in ["crystals","dashes","hits","purchases","revives"]:
		var amount := 0
		for q in participating:
			amount+=int(q.get("collection_stats",{}).get(key,0))
		totals[key]=int(totals.get(key,0))+amount
	totals.runs=int(totals.get("runs",0))+1
	totals.score=maxi(totals.get("score",0),game.score)
	totals.chain=maxi(totals.get("chain",0),game.best_chain)
	if game.run_mode not in ["Bounty Board","Boss Circuit"]:
		var completed: int = clampi(floori((game.age-game.wave_delay)/game.wave_length()),0,game.active_round)
		if won: completed=mini(game.active_round,game.survival_waves())
		totals.wave=maxi(totals.get("wave",0),completed)
	if won:
		for key in ["wins","wins_"+game.run_map]:
			totals[key]=int(totals.get(key,0))+1
		if game.squad>1: totals.coop_wins=int(totals.get("coop_wins",0))+1
		if game.run_danger==6 and game.boss_arrived: totals.nightmare=int(totals.get("nightmare",0))+1
	for row in Collection.ACHIEVEMENTS:
		if int(totals.get(row[1],0))>=row[2] and not profile.achievements.has(row[0]):
			profile.achievements[row[0]]=Time.get_date_string_from_system()
			profile.unlocks[Collection.reward_key(row[4],row[5])]=true
			new_rewards.append("%s (%s)"%[row[5],row[4]])

func collection_pages(tab: String, page: int, pages: int):
	if pages<=1: return
	game.button("Previous",Vector2(630,556),130,show.bind(tab,posmod(page-1,pages)))
	game.caption("%d / %d"%[page+1,pages],Vector2(780,566),15,game.MUTED)
	game.button("Next",Vector2(863,556),130,show.bind(tab,posmod(page+1,pages)))

func draw_achievements(page: int):
	var all: Array = Collection.ACHIEVEMENTS
	game.caption("%d / %d unlocked  /  Progress is counted when a flight ends."%[profile.achievements.size(),all.size()],Vector2(78,184),18,game.ICE)
	var index := 0
	for row in all.slice(page*8,page*8+8):
		var position := Vector2(78+511*(index%2),220+int(index/2)*74)
		var earned: bool = profile.achievements.has(row[0])
		game.caption(row[0]+("  [UNLOCKED]" if earned else "  %d/%d"%[mini(profile.totals.get(row[1],0),row[2]),row[2]]),position,19,game.GOLD if earned else game.WHITE)
		game.caption(row[3],position+Vector2(0,23),15,game.MUTED)
		game.caption("Reward: %s (%s)"%[row[5],row[4]],position+Vector2(0,44),15,game.ICE)
		index+=1
	game.button("Legacy trophies",Vector2(338,556),210,show.bind("Legacy trophies"))
	collection_pages("Achievements",page,ceili(all.size()/8.0))

func draw_pets(page: int):
	game.button("Pilot %d  /  %s" % [pet_pilot+1,equipped_pet(pet_pilot) if not equipped_pet(pet_pilot).is_empty() else "No pet"],Vector2(78,181),275,switch_pet_pilot.bind(page))
	game.button("Unequip",Vector2(370,181),125,equip_pet.bind("",page))
	game.caption("One pet per pilot. Pets sit out Daily, Seeded & Bounty flights.",Vector2(514,194),15,game.MUTED)
	var names := Collection.PETS.keys()
	var index := 0
	for pet in names.slice(page*6,page*6+6):
		var position := Vector2(78+511*(index%2),235+int(index/2)*94)
		var info: Array = Collection.PETS[pet]
		var earned := has_unlock("pet",pet)
		var selected: bool = equipped_pet(pet_pilot)==pet
		var label: String = pet+("  [equipped]" if selected else "  [locked]" if not earned else "")
		var control: Button = game.button(label,position,390,equip_pet.bind(pet,page))
		control.disabled=not earned
		control.icon=game.icons.get(game.PET_ICON_BY_CATEGORY.get(info[0],""))
		control.add_theme_constant_override("icon_max_width",25)
		control.size.y=33
		var action: String=game.localized(info[1])
		var cadence: String=companion_cadence(info[0],info[2])
		var note: String=cadence
		if not earned:
			for ach in Collection.ACHIEVEMENTS:
				if ach[4]=="pet" and ach[5]==pet:
					note+="   /   "+game.localized("Unlock: %s")%game.localized(ach[3])
					break
		game.caption(action,position+Vector2(0,36),15,Collection.tint(info[0]),false)
		game.caption(note,position+Vector2(0,59),13,game.MUTED,false)
		control.tooltip_text=action+"   /   "+note
		index+=1
	game.button("Drone guide",Vector2(338,556),205,show.bind("Drone guide"))
	collection_pages("Pets",page,ceili(names.size()/6.0))

func companion_cadence(stat: String, interval: float) -> String:
	if interval>0:
		var seconds:=String.num(interval,1).trim_suffix(".0")
		if game.polish_nightmare: seconds=seconds.replace(".",",")
		return game.localized("Cycle: %s s")%seconds
	var trigger: String={"dash_lance":"Trigger: dash","crystal_burst":"Trigger: 4 crystals","reprisal":"Trigger: hull hit"}.get(stat,"Trigger: event")
	return game.localized(trigger)

func draw_drone_guide():
	game.caption("Drone guide",Vector2(78,181),23,game.ICE)
	game.caption("Installed drone items fly and act automatically. No pet slot needed.",Vector2(257,189),15,game.MUTED)
	var index:=0
	for key in Collection.DRONES:
		var info: Array=Collection.DRONES[key]
		var pos:=Vector2(78+(index%2)*510,222+floori(index*.5)*73)
		var icon:=TextureRect.new()
		icon.texture=game.icons.get(key)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		icon.size=Vector2(35,35)
		icon.position=pos+Vector2(0,3)
		game.menu_parent.add_child(icon)
		game.caption(key,pos+Vector2(43,0),18,game.WHITE)
		game.caption(companion_cadence(info[0],info[1]),pos+Vector2(280,3),14,Collection.tint(info[0]),false)
		game.caption(Collection.DRONE_NOTES.get(key,"Deploys a drone that repairs 1 hull every 14s."),pos+Vector2(43,26),14,game.MUTED)
		index+=1
	game.button("Pets",Vector2(338,556),205,show.bind("Pets"))

func switch_pet_pilot(page: int):
	pet_pilot=(pet_pilot+1)%4
	show("Pets",page)

func equip_pet(pet: String, page: int):
	if not pet.is_empty() and not has_unlock("pet",pet): return
	profile.pets[pet_pilot]=pet
	commit()
	show("Pets",page)

func draw_legacy_trophies():
	game.button("Achievements",Vector2(340,556),200,show.bind("Achievements"))
	if profile.trophies.is_empty():
		game.caption("Your flight milestones will appear here.",Vector2(78,197),18,game.MUTED)
		return
	var index := 0
	for name_key in profile.trophies:
		var trophy_data: Dictionary = profile.trophies[name_key]
		var position := Vector2(78+511*(index%2),190+floorf(index*.5)*76)
		game.caption(name_key,position,20,game.GOLD)
		game.caption("%s · %s" % [trophy_data.map,trophy_data.time],position+Vector2(0,28),15,game.MUTED)
		index+=1

func page_buttons(tab: String, page: int, count: int):
	var pages := ceili(count/5.0)
	if pages<=1: return
	game.button("Previous",Vector2(76,464),128,show.bind(tab,posmod(page-1,pages),posmod(page-1,pages)*5))
	game.button("Next",Vector2(296,464),128,show.bind(tab,posmod(page+1,pages),posmod(page+1,pages)*5))
	game.caption("%d / %d" % [page+1,pages],Vector2(229,474),15,game.MUTED)

func draw_clips():
	if clips.is_empty():
		game.caption("Press F8 or Back / View during flight to save its last few seconds.",Vector2(78,197),18,game.MUTED)
		return
	for index in clips.size():
		var clip: Dictionary = clips[index]
		game.button("%s  /  %s  /  %.1fs" % [clip.name,clip.map,clip.duration],Vector2(78,192+index*62),610,open_replay.bind(index,false))

func open_replay(index: int, from_results: bool):
	if index<0 or index>=clips.size(): return
	return_to_results=from_results
	replay_index=index
	replay_clock=0.0
	replay_paused=false
	game.state="replay"
	game.clear_ui()
	game.caption("Flight replay",Vector2(26,12),25,game.WHITE)
	game.button("Play or pause",Vector2(743,11),178,toggle_replay)
	game.button("Back",Vector2(936,11),192,close_replay)
	game.setup_spatial_menu()
	update_replay(0)

func update_replay(dt: float):
	if replay_index<0 or replay_index>=clips.size(): return
	var clip: Dictionary = clips[replay_index]
	if not replay_paused: replay_clock=fposmod(replay_clock+dt,clip.duration+.6)
	var now: float = clip.start+replay_clock
	var frames: Array = clip.frames
	var index := 0
	while index+1<frames.size() and frames[index+1].time<=now: index+=1
	game.replay_frame=frames[index]
	game.replay_map=clip.map
	game.replay_caption="%s  /  %.1fs" % [clip.map,minf(replay_clock,clip.duration)]

func toggle_replay():
	replay_paused=not replay_paused

func close_replay():
	replay_index=-1
	if return_to_results: game.show_results()
	else: show("Replays")
