extends RefCounted
## Local pilot records, cosmetics, and short flight recordings.

const TABS := ["Flight log","Hull mastery","Field guide","Paint shop","Transmissions","Achievements","Replays","Pets","Profile"]
const CardArt=preload("res://scripts/ship_card_art.gd")
const PROFILE_PL={
	"Profile":"Profil",
	"PILOT PROFILE / BADGES":"PROFIL PILOTA / ODZNAKI",
	"Permanent badges work in eligible solo and co-op flights.":"Odznaki dzialaja w odpowiednich lotach solo i kooperacji.",
	"PILOT PROFILE / LOADOUT":"PROFIL PILOTA / WYPOSAZENIE",
	"Card loadout":"Zestaw kart",
	"Badge gallery":"Galeria odznak",
	"Edit this pilot's cards":"Edytuj karty pilota",
	"Equipped cards: %d / 3":"Zalozone karty: %d / 3",
	"Slot %d / Empty":"Pole %d / puste",
	"Slot %d / %s":"Pole %d / %s",
	"Empty perk slot":"Wolne pole premii",
	"Permanent bonus":"Stala premia",
	"No bonus (not earned)":"Brak premii (niezdobyta)",
	"READY":"GOTOWY",
	"NOT READY":"NIEGOTOWY",
	"LOCAL LOADOUT":"ZESTAW LOKALNY",
	"Cards and earned badges affect eligible regular flights, not fixed challenge or practice modes.":"Karty i zdobyte odznaki dzialaja w zwyklych lotach, nie w wyzwaniach ani treningu.",
	"Eligible: Standard, Quick Flight, Endless Wake, Draft Flight, Route Map, Blackout Run.":"Tryby: Standard, Quick Flight, Endless Wake, Draft Flight, Route Map, Blackout Run.",
	"Bonuses lock at launch; changes do not alter a resumed flight.":"Premie ustala sie przy starcie; zmiany nie wplywaja na wznowiony lot.",
	"Save unavailable; shown collection is read-only.":"Zapis niedostepny; kolekcja tylko do odczytu.",
	"+20 rail reach":"+20 zasiegu dziala",
	"+1 hull":"+1 kadluba",
	"+10 movement speed":"+10 predkosci",
	"+20 crystal pickup range":"+20 zasiegu zbierania krysztalow",
	"-8% rail firing interval":"-8% czasu miedzy strzalami",
	"-0.20s dash cooldown":"-0,20 s odnowienia zrywu",
	"+0.20s dash shield":"+0,20 s oslony zrywu",
	"Founder's Badge":"Odznaka zalozyciela",
	"Veteran's Badge":"Odznaka weterana",
	"+10 crystal pickup range":"+10 zasiegu zbierania krysztalow",
	"+0.5 rail damage":"+0,5 obrazen dziala",
	"EARNED / permanent":"ZDOBYTA / na stale",
	"NOT EARNED":"NIEZDOBYTA",
	"%d / %d cards redeemed":"Wymieniono %d / %d kart",
	"%d / %d distinct cards held":"Posiadane rozne karty: %d / %d",
	"Redeem a complete set in Card Collection.":"Wymien pelny zestaw w kolekcji kart.",
	"Permanent; it stays even after the cards are spent.":"Na stale; pozostaje po wydaniu kart.",
	"Previous local pilot":"Poprzedni lokalny pilot",
	"Next local pilot":"Nastepny lokalny pilot",
}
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
var profile_pilot := 0
var profile_loadout := false
var pet_pilot := 0
var new_rewards: Array[String] = []
var replay_index := -1
var replay_clock := 0.0
var replay_paused := false
var replay_speed:=1
var replay_frame_index:=0
var replay_seek:Control
var replay_play:Button
var replay_speed_buttons:Array[Button]=[]
var replay_counter:Label
var replay_time_label:Label
const GoalUI=preload("res://scripts/tracked_unlock.gd")
var new_reward_rows:Array=[]
var unfinished_achievements_only:=false
var receipt_back:Callable
const ClipStore=preload("res://scripts/clip_store.gd")
const SeekBar=preload("res://scripts/replay_seek_bar.gd")
const SPEEDS=[.5,1.,2.]
const SPEED_NAMES=["0.5x","1x","2x"]
func rt(s:String)->String:return WING_GUIDE_PL.get(s,RECORDER_PL.get(s,s)) if game.polish_nightmare else s
const WING_GUIDE_PL = {"Wing Links":"Wi\u0119\u017a skrzyd\u0142a","Equip a pet and fit two different items in its category. Two copies of one item don't count.":"Wybierz zwierzaka i zainstaluj dwa r\u00f3\u017cne przedmioty z jego kategorii. Dwie kopie jednego nie wystarcz\u0105.","Also fires a 1.5-damage ember at a second target.":"Trafia te\u017c drugi cel iskr\u0105, zadaj\u0105c 1,5 obra\u017cenia.","Each overclock advances the next rail shot by 0.25s.":"Ka\u017cde przyspieszenie skraca czas do strza\u0142u o 0,25 s.","Long-range rail windows last 3.4s instead of 2.2s.":"Premia do zasi\u0119gu trwa 3,4 s zamiast 2,2 s.","The needle can pierce one additional target.":"Ig\u0142a mo\u017ce przebi\u0107 jeszcze jeden cel.","The fan gains two wider flank shots.":"Wachlarz zyskuje dwa boczne strza\u0142y.","Repair the most wounded nearby pilot; self-repairs gain 0.5 hull.":"Naprawia pobliskiego pilota w najgorszym stanie; samonaprawa daje +0,5 kad\u0142uba.","Gather crystals from 285 units instead of 205.":"Zbiera kryszta\u0142y z 285 jednostek zamiast 205.","Each sprint gives 0.35s of shield.":"Ka\u017cdy sprint daje tarcz\u0119 na 0,35 s.","Each recharge removes 1.25s instead of 0.75s.":"Ka\u017cde \u0142adowanie skraca czas o 1,25 s zamiast 0,75 s.","The sweep reaches 112 units instead of 82.":"Zamach si\u0119ga 112 jednostek zamiast 82.","Each shield also clears one nearby incoming shot.":"Ka\u017cda tarcza usuwa tak\u017ce jeden nadlatuj\u0105cy pocisk.","When carrying under 8 scrap, earn 2 instead of 1.":"Przy zapasie poni\u017cej 8 z\u0142omu zarabia 2 zamiast 1.","Each dash also fires a short rear-facing beam.":"Ka\u017cdy unik wystrzeliwuje te\u017c kr\u00f3tk\u0105 wi\u0105zk\u0119 w ty\u0142.","Crystal pulses also pull nearby loose crystals.":"Impuls przyci\u0105ga r\u00f3wnie\u017c pobliskie lu\u017ane kryszta\u0142y.","After a surviving hit, clear up to two nearby incoming shots.":"Po przetrwaniu trafienia usuwa do dw\u00f3ch nadlatuj\u0105cych pocisk\u00f3w."}
const RECORDER_PL = {"FLIGHT RECORDER  /  %d OF 4":"REJESTRATOR LOTU  /  %d Z 4","Save the last 8 seconds from Pause, or use F8 / Back while flying. New clips replace the oldest when all four slots are full.":"Zapisz ostatnie 8 sekund w menu pauzy albo naci\u015bnij F8 / Back podczas lotu. Gdy wszystkie cztery miejsca s\u0105 pe\u0142ne, nowy klip zast\u0105pi najstarszy.","No saved clips yet.":"Nie masz jeszcze zapisanych klip\u00f3w.","Save last 8s to Replays":"Zapisz ostatnie 8 s do powt\u00f3rek","Recorder unavailable during this encounter":"Rejestrator niedost\u0119pny w tym starciu","Recorder warming up":"Rejestrator jeszcze nagrywa","Clip saved to Replays":"Klip zapisany w Powt\u00f3rkach","Couldn't save clip. Try again.":"Nie uda\u0142o si\u0119 zapisa\u0107 klipu. Spr\u00f3buj ponownie.","Flight recorder":"Rejestrator lotu","Previous clip":"Poprz. klip","Next clip":"Nast. klip","Clip %d / %d":"Klip %d / %d","Restart":"Od pocz\u0105tku","-1 sec":"-1 s","Prev frame":"Poprz. klatka","Next frame":"Nast. klatka","+1 sec":"+1 s","Speed (S)":"Pr\u0119dko\u015b\u0107 (S)","Time %.2f s / %.2f s":"Czas %.2f s / %.2f s","Frame %d / %d":"Klatka %d / %d","Play":"Odtw\u00f3rz","Pause":"Pauza"}
var return_to_results := false
var result_record: Dictionary = {}
var damage_back: Callable
var preview_node: Control

func _init(flight):
	game=flight
	var saved = game.settings.get_value("archive","pilot",{})
	profile=saved.duplicate(true) if saved is Dictionary else {}
	for field in ["seen","mastery","trophies","transmissions","appearance","ghosts","achievements","unlocks","totals","pets","circuit_bests","circuit_best_splits"]:
		if not profile.get(field) is Dictionary: profile[field]={}
	if not profile.get("log") is Array: profile.log=[]
	clips=ClipStore.load_clips(clip_path())
	profile.tracked_goal=tracked_goal()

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
	new_rewards.clear()
	new_reward_rows.clear()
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
	if recent.size()<2 or not game.ChickenEvent.find(game).is_empty(): return false
	var duration:float=recent.back().time-recent[0].time
	var clip:Dictionary={"map":game.run_map,"name":Time.get_datetime_string_from_system().replace("T"," "),
		"start":recent[0].time,"duration":duration,"frames":recent.duplicate(true)}
	# Don't evict a clip, even in memory, until its replacement is verified.
	var next:Array=clips.duplicate()
	next.push_front(clip)
	if next.size()>ClipStore.LIMIT: next.resize(ClipStore.LIMIT)
	if not ClipStore.write_verified(clip_path(),next):return false
	clips=next
	return true

func trophy(name_key: String):
	if profile.trophies.has(name_key): return
	profile.trophies[name_key]={"map":game.run_map,"time":Time.get_date_string_from_system()}

func collect_transmission(number: int):
	if number<0 or number>=TRANSMISSIONS.size() or profile.transmissions.has(number): return
	profile.transmissions[number]=true
	commit()

func result(won: bool, pilot: int):
	new_rewards.clear()
	new_reward_rows.clear()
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
		result_record.merge(game.CircuitJournal.summarize(game,won,profile.circuit_bests,profile.circuit_best_splits))
	update_achievements(won,pilots)
	result_record.reward_receipt=new_reward_rows.duplicate(true)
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
		if name_key=="Profile":
			# Keep the eight existing tabs at their original positions: the
			# profile entry occupies the spare header area beside the title.
			game.button(profile_text(name_key),Vector2(810,55),198,show.bind(name_key),name_key==tab)
		else:
			game.button(name_key,Vector2(tab_x,110),tab_widths[index],show.bind(name_key),name_key==tab or (name_key=="Pets" and tab in ["Drone guide","Wing Links"]))
			tab_x+=tab_widths[index]+7
		game.buttons.back().add_theme_font_size_override("font_size",14)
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
		"Wing Links": draw_wing_guide(page)
		"Replays": draw_clips()
		"Profile": draw_profile()
	game.button("Return to hangar",Vector2(56,560),253,game.hangar)
	game.setup_spatial_menu()
	game.buttons[TABS.find(tab) if tab in TABS else TABS.find("Pets") if tab in ["Drone guide","Wing Links"] else TABS.find("Achievements")].grab_focus()
	game.focus_spatial_menu_at(previous_position)

func profile_text(label: String)->String:
	return PROFILE_PL.get(label,label) if game.polish_nightmare else label

func profile_label(content:String,at:Vector2,font_size:int,tint:Color,width:float=0.0)->Label:
	var node:Label=game.caption(profile_text(content),at,font_size,tint,false)
	if width>0:
		node.size.x=width
		node.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return node

func switch_profile_pilot(delta:int):
	if game.online.running or game.online.mode!=game.online.OFFLINE: return
	profile_pilot=posmod(profile_pilot+delta,4)
	show("Profile")

func toggle_profile_loadout():
	profile_loadout=not profile_loadout
	show("Profile")

func edit_profile_cards():
	if game.online.running or game.online.mode!=game.online.OFFLINE:return
	# The collection's normal Hangar entry resets stale lobby/page state.
	# Select the same local pilot after opening it.
	game.cards_ui.open()
	game.cards_ui.seat=profile_pilot
	game.cards_ui.draw()

func draw_profile():
	# The archive is local; an online session never opens another local seat
	# or reads any peer's inventory. It follows Collection's own seat guard.
	var offline:bool=not game.online.running and game.online.mode==game.online.OFFLINE
	if not offline: profile_pilot=0
	var data:Dictionary=game.ship_cards.snapshot(profile_pilot)
	profile_label("PILOT PROFILE / LOADOUT" if profile_loadout else "PILOT PROFILE / BADGES",Vector2(78,190),19,game.ICE)
	var previous:Button=game.button("<",Vector2(724,184),42,switch_profile_pilot.bind(-1))
	previous.tooltip_text=profile_text("Previous local pilot")
	previous.disabled=not offline
	var next:Button=game.button(">",Vector2(1031,184),42,switch_profile_pilot.bind(1))
	next.tooltip_text=profile_text("Next local pilot")
	next.disabled=not offline
	var pilot_name:String=game.local_pilot_names[profile_pilot]
	var label:="PILOT %02d"%(profile_pilot+1)
	if not pilot_name.is_empty(): label+=" / "+pilot_name
	var who:=profile_label(label,Vector2(772,193),17,game.WHITE,253)
	who.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	game.button(profile_text("Badge gallery" if profile_loadout else "Card loadout"),Vector2(324,560),245,toggle_profile_loadout)
	var edit:Button=game.button(profile_text("Edit this pilot's cards"),Vector2(583,560),270,edit_profile_cards)
	edit.disabled=not offline or game.ship_cards.read_only
	if profile_loadout:
		draw_profile_loadout(data,offline)
		return
	profile_label("Permanent badges work in eligible solo and co-op flights.",Vector2(78,229),15,game.MUTED,986)
	var sets: Array=[
		{"keys":game.ship_cards.FOUNDER_KEYS,"definition":game.ship_cards.BADGE,"earned":data.badge},
		{"keys":game.ship_cards.VETERAN_KEYS,"definition":game.ship_cards.VETERAN_BADGE,"earned":data.veteran_badge},
	]
	for i in sets.size():
		var x:=78.0+i*501.0
		var record:Dictionary=sets[i]
		var owned:int=record["keys"].filter(func(key):return int(data.counts.get(key,0))>0).size()
		var earned:bool=record.earned
		game.menu_card(Rect2(x,265,487,245),game.GOLD if earned else game.ICE)
		var art:=CardArt.new()
		art.badge=true
		art.badge_tier=i+1
		art.unlocked=earned
		art.position=Vector2(x+16,301)
		art.size=Vector2(156,130)
		art.set_meta("profile_badge_tier",i+1)
		game.menu_parent.add_child(art)
		profile_label(record.definition.name,Vector2(x+188,281),22,game.WHITE,285)
		profile_label("EARNED / permanent" if earned else "NOT EARNED",Vector2(x+188,319),17,game.GOLD if earned else game.MUTED,285)
		profile_label(record.definition.description,Vector2(x+188,353),17,game.ICE,285)
		var progress:=profile_text("%d / %d cards redeemed")%[record["keys"].size(),record["keys"].size()] if earned else profile_text("%d / %d distinct cards held")%[owned,record["keys"].size()]
		profile_label(progress,Vector2(x+188,387),16,game.WHITE,285)
		game.wrapped_caption(profile_text("Permanent; it stays even after the cards are spent." if earned else "Redeem a complete set in Card Collection."),Vector2(x+188,425),280,15,game.MUTED)

func draw_profile_loadout(data:Dictionary, offline:bool):
	var equipped:Array=data.equipped
	profile_label(profile_text("Equipped cards: %d / 3")%equipped.size(),Vector2(78,232),16,game.ICE,310)
	var readiness:=profile_label("LOCAL LOADOUT" if offline else ("READY" if game.online.local_ready else "NOT READY"),Vector2(724,232),16,game.ICE if offline or game.online.local_ready else game.GOLD,349)
	readiness.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in 3:
		var key:String=equipped[i] if i<equipped.size() else ""
		var x:=78.0+i*334.0
		game.menu_card(Rect2(x,259,320,114),game.ICE if not key.is_empty() else game.MUTED)
		var title:=profile_text("Slot %d / Empty")%(i+1) if key.is_empty() else profile_text("Slot %d / %s")%[i+1,key]
		profile_label(title,Vector2(x+12,270),19,game.WHITE,294)
		if key.is_empty():
			profile_label("Empty perk slot",Vector2(x+12,310),16,game.MUTED,294)
		else:
			var art:=CardArt.new()
			art.hull_name=key
			art.unlocked=true
			art.position=Vector2(x+12,299)
			art.size=Vector2(74,65)
			art.set_meta("profile_equipped_card",key)
			game.menu_parent.add_child(art)
			game.wrapped_caption(profile_text(game.ship_cards.CATALOG[key].description),Vector2(x+94,306),212,16,game.ICE)
	var badges: Array=[{"definition":game.ship_cards.BADGE,"earned":data.badge},{"definition":game.ship_cards.VETERAN_BADGE,"earned":data.veteran_badge}]
	for i in badges.size():
		var badge:Dictionary=badges[i]
		var x:=78.0+i*501.0
		game.menu_card(Rect2(x,385,487,91),game.GOLD if badge.earned else game.MUTED)
		var art:=CardArt.new()
		art.badge=true
		art.badge_tier=i+1
		art.unlocked=badge.earned
		art.position=Vector2(x+10,392)
		art.size=Vector2(90,77)
		art.set_meta("profile_badge_tier",i+1)
		game.menu_parent.add_child(art)
		profile_label(badge.definition.name,Vector2(x+108,394),19,game.WHITE,365)
		profile_label("Permanent bonus" if badge.earned else "No bonus (not earned)",Vector2(x+108,420),15,game.GOLD if badge.earned else game.MUTED,365)
		if badge.earned:profile_label(badge.definition.description,Vector2(x+108,445),16,game.ICE,365)
	profile_label("Cards and earned badges affect eligible regular flights, not fixed challenge or practice modes.",Vector2(78,482),15,game.MUTED,988)
	profile_label("Eligible: Standard, Quick Flight, Endless Wake, Draft Flight, Route Map, Blackout Run.",Vector2(78,500),14,game.MUTED,988)
	profile_label("Save unavailable; shown collection is read-only." if game.ship_cards.read_only else "Bonuses lock at launch; changes do not alter a resumed flight.",Vector2(78,518),14,game.GOLD if game.ship_cards.read_only else game.MUTED,988)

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
	var receipt=selected_flight.get("reward_receipt",[])
	if receipt is Array and not receipt.is_empty():
		var receipt_btn:Button=game.button(GoalUI.msg(self,"Reward receipt (%d)")%receipt.size(),Vector2(708,480),250,open_archived_receipt.bind(receipt,page,selected))
		receipt_btn.set_meta("archived_receipt",true)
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

# One calculation serves the checkpoint-free preview and the authoritative result.
func flight_totals(won: bool, participating: Array, finished:bool) -> Dictionary:
	var totals: Dictionary = profile.totals.duplicate(true)
	for key in ["kills","contracts","clean"]:
		var fields := {"kills":"kills","contracts":"contracts_cleared","clean":"clean_contracts"}
		totals[key]=int(totals.get(key,0))+game.get(fields[key])
	for key in ["crystals","dashes","hits","purchases","revives"]:
		var amount := 0
		for q in participating:
			amount+=int(q.get("collection_stats",{}).get(key,0))
		totals[key]=int(totals.get(key,0))+amount
	if finished: totals.runs=int(totals.get("runs",0))+1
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
	return totals

func update_achievements(won:bool, participating:Array):
	var totals:=flight_totals(won,participating,true)
	profile.totals=totals
	for row in Collection.ACHIEVEMENTS:
		if int(totals.get(row[1],0))>=row[2] and not profile.achievements.has(row[0]):
			profile.achievements[row[0]]=Time.get_date_string_from_system()
			profile.unlocks[Collection.reward_key(row[4],row[5])]=true
			new_rewards.append("%s (%s)"%[row[5],row[4]])
			new_reward_rows.append({"achievement":row[0],"kind":row[4],"reward":row[5]})
	# Never retain a completed target, including after opening an older save.
	profile.tracked_goal=tracked_goal()

func collection_pages(tab: String, page: int, pages: int):
	if pages<=1: return
	game.button("Previous",Vector2(630,556),130,show.bind(tab,posmod(page-1,pages)))
	game.caption("%d / %d"%[page+1,pages],Vector2(780,566),15,game.MUTED)
	game.button("Next",Vector2(863,556),130,show.bind(tab,posmod(page+1,pages)))

func achievement_row(key:String)->Array:
	for row in Collection.ACHIEVEMENTS:
		if row[0]==key:return row
	return []

func tracked_goal()->String:
	var key=profile.get("tracked_goal","")
	if key is String and not key.is_empty() and not profile.achievements.has(key) and not achievement_row(key).is_empty():return key
	return ""

func track_goal(key:String)->bool:
	if not key.is_empty() and (achievement_row(key).is_empty() or profile.achievements.has(key)):return false
	profile.tracked_goal=key
	commit()
	return true

func goal_progress()->Dictionary:
	var key:=tracked_goal()
	if key.is_empty():return {}
	var row:=achievement_row(key)
	var stat:String=row[1]
	var target:int=row[2]
	var banked:=clampi(int(profile.totals.get(stat,0)),0,target)
	var eligible:bool=game.run_mode!="Test Range" and not game.pilots.is_empty() and not game.result_recorded and game.state in ["flight","pause","pause_help","manifest","shop","upgrade"]
	var projected:=banked
	if eligible:
		var crew:Array=game.pilots
		if game.online_pilot>=0:
			crew=[game.pilots[game.online_pilot]] if game.online_pilot<game.pilots.size() else []
		projected=clampi(int(flight_totals(false,crew,false).get(stat,0)),banked,target)
	return {"key":key,"banked":banked,"projected":projected,"target":target,"eligible":eligible}

func draw_achievements(page:int):GoalUI.draw(self,page)
func hangar_goal():GoalUI.hangar(self)
func pause_goal():GoalUI.paused(self)
func receipt_button():GoalUI.receipt_button(self,new_reward_rows,Vector2(56,595),game.show_results)
func show_receipt(page:=0):
	GoalUI.receipt(self,new_reward_rows,page,game.show_results)
func open_archived_receipt(rows:Array,page:int,selected:int):
	GoalUI.receipt(self,rows,0,show.bind("Flight log",page,selected))
func close_receipt():
	if receipt_back.is_valid():receipt_back.call()
	else:game.show_results()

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
	game.button("Drone guide",Vector2(322,556),145,show.bind("Drone guide"))
	game.button(rt("Wing Links"),Vector2(475,556),145,show.bind("Wing Links"))
	collection_pages("Pets",page,ceili(names.size()/6.0))

func companion_cadence(stat: String, interval: float) -> String:
	if interval>0:
		var seconds:=String.num(interval,1).trim_suffix(".0")
		if game.polish_nightmare: seconds=seconds.replace(".",",")
		return game.localized("Cycle: %s s")%seconds
	var trigger: String={"dash_lance":"Trigger: dash","crystal_burst":"Trigger: 4 crystals","reprisal":"Trigger: hull hit"}.get(stat,"Trigger: event")
	return game.localized(trigger)

func draw_wing_guide(page:int):
	game.caption(rt("Wing Links"),Vector2(78,181),22,game.ICE)
	game.caption(rt("Equip a pet and fit two different items in its category. Two copies of one item don't count."),Vector2(78,219),16,game.MUTED)
	var names:=Collection.PETS.keys()
	var row:=0
	for pet in names.slice(page*5,page*5+5):
		var stat:String=Collection.PETS[pet][0]
		var y:=267+row*46
		game.caption(pet,Vector2(78,y),18,Collection.tint(stat))
		game.caption(rt(Collection.WING_ABILITIES[stat]),Vector2(302,y+1),16,game.WHITE)
		row+=1
	game.button("Pets",Vector2(338,556),205,show.bind("Pets"))
	collection_pages("Wing Links",page,ceili(names.size()/5.0))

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
	game.caption(rt("FLIGHT RECORDER  /  %d OF 4")%clips.size(),Vector2(78,185),18,game.ICE)
	game.wrapped_caption(rt("Save the last 8 seconds from Pause, or use F8 / Back while flying. New clips replace the oldest when all four slots are full."),Vector2(78,219),975,15,game.MUTED)
	if clips.is_empty():
		game.caption(rt("No saved clips yet."),Vector2(78,290),21,game.WHITE)
		return
	for index in clips.size():
		var clip: Dictionary = clips[index]
		game.button("%02d    %s   /   %s   /   %.1fs" % [index+1,clip.name,game.localized(clip.map),clip.duration],Vector2(78,282+index*54),948,open_replay.bind(index,false))

func pause_save_button():
	if game.run_mode=="Test Range":return
	game.action(rt("Save last 8s to Replays"),pause_save_clip)
	var b:Button=game.buttons.back()
	b.set_meta("recorder_pause_save",true)
	if not game.ChickenEvent.find(game).is_empty():
		b.text=rt("Recorder unavailable during this encounter")
		b.disabled=true
	elif recent.size()<2:
		b.text=rt("Recorder warming up")
		b.disabled=true

func pause_save_clip():
	var b:Button=null
	for item in game.buttons:
		if item.has_meta("recorder_pause_save"): b=item;break
	if b==null or b.has_meta("clip_saved"):return
	if save_clip():
		b.text=rt("Clip saved to Replays")
		b.set_meta("clip_saved",true)
	else:b.text=rt("Couldn't save clip. Try again.")

func open_replay(index: int, from_results: bool, start_paused: bool=false, focus_clip_nav: int=0):
	if index<0 or index>=clips.size(): return
	return_to_results=from_results
	replay_index=index
	replay_clock=0.0
	replay_paused=start_paused
	replay_speed=1
	replay_frame_index=0
	game.state="replay"
	game.clear_ui()
	game.caption(rt("Flight recorder"),Vector2(26,12),25,game.WHITE)
	var back:Button=game.button("Back",Vector2(967,10),158,close_replay)
	back.set_meta("recorder","back")
	var nav_focus:Button=null
	if clips.size()>1:
		var previous:Button=game.button(rt("Previous clip"),Vector2(392,10),154,switch_replay.bind(-1))
		previous.set_meta("recorder","previous_clip")
		previous.disabled=index==0
		game.caption(rt("Clip %d / %d")%[index+1,clips.size()],Vector2(564,19),17,game.WHITE)
		var next:Button=game.button(rt("Next clip"),Vector2(670,10),154,switch_replay.bind(1))
		next.set_meta("recorder","next_clip")
		next.disabled=index==clips.size()-1
		if focus_clip_nav!=0:
			nav_focus=next if focus_clip_nav>0 else previous
			if nav_focus.disabled:nav_focus=previous if focus_clip_nav>0 else next
	game.menu_card(Rect2(16,480,1120,153),game.ICE)
	game.caption("J / K / L     -1s / "+rt("Play")+" / +1s      |      , / .    "+rt("Prev frame")+" / "+rt("Next frame")+"      |      LB / RB     "+rt("Prev frame")+" / "+rt("Next frame")+"      |      Home / End · L3 / R3",Vector2(33,484),14,game.MUTED,false)
	replay_seek=SeekBar.new()
	replay_seek.name="ReplayTimeline"
	replay_seek.position=Vector2(32,519);replay_seek.size=Vector2(653,45)
	replay_seek.scrubbed.connect(seek_fraction)
	replay_seek.transport.connect(replay_shortcut)
	replay_seek.pad_allowed=game.menu_pad_allowed
	var markers:Array=ClipStore.hull_markers(clips[index])
	replay_seek.set_hull_markers(markers)
	var loss_count:int=markers.filter(func(m):return m.lost).size()
	var gain_count:int=markers.filter(func(m):return m.gained).size()
	var legend:String=("Kadlub (probki): V spadek %d / ^ wzrost %d" if game.polish_nightmare else "Sampled hull: V loss %d / ^ gain %d")%[loss_count,gain_count]
	game.caption(legend,Vector2(32,502),13,game.MUTED,false)
	game.ui.add_child(replay_seek)
	replay_time_label=game.caption("",Vector2(702,518),19,game.WHITE)
	replay_counter=game.caption("",Vector2(702,543),15,game.MUTED)
	var defs=[[rt("Restart"),"restart",jump_start,32,124],[rt("-1 sec"),"back_second",seek_by.bind(-1.),164,115],[rt("Prev frame"),"prev_frame",step_replay.bind(-1),287,151],["","play",toggle_replay,446,130],[rt("Next frame"),"next_frame",step_replay.bind(1),584,151],[rt("+1 sec"),"next_second",seek_by.bind(1.),743,115]]
	for def in defs:
		var b:Button=game.button(def[0],Vector2(def[3],577),def[4],def[2],def[1]=="play")
		b.set_meta("recorder",def[1]);b.size.y=44
		if def[1]=="play":replay_play=b
	replay_speed_buttons.clear()
	game.caption(rt("Speed (S)"),Vector2(868,543),15,game.MUTED,false)
	for speed_index in SPEEDS.size():
		var rate:Button=game.button(SPEED_NAMES[speed_index],Vector2(866+86*speed_index,577),81,set_replay_speed.bind(speed_index))
		rate.set_meta("recorder_speed",speed_index);rate.size.y=44
		replay_speed_buttons.append(rate)
	game.setup_spatial_menu()
	if nav_focus!=null: nav_focus.grab_focus()
	else: replay_play.grab_focus()
	update_replay(0)

func switch_replay(delta:int):
	if replay_index<0 or abs(delta)!=1:return
	var target:=replay_index+delta
	if target>=0 and target<clips.size():open_replay(target,return_to_results,true,delta)

func sync_view():
	if replay_index<0 or replay_index>=clips.size(): return
	var clip:Dictionary=clips[replay_index]
	var frames:Array=clip.frames
	var now:=float(clip.start)+replay_clock
	var low:=0;var high:=frames.size()-1
	while low<high:
		var mid: int=(low+high+1)>>1
		if float(frames[mid].time)<=now+0.00001:low=mid
		else:high=mid-1
	replay_frame_index=low
	game.replay_frame=frames[low]
	game.replay_map=clip.map
	game.replay_caption=game.localized(clip.map)
	if is_instance_valid(replay_seek):
		replay_seek.set_fraction(replay_clock/maxf(float(clip.duration),.0001))
	if is_instance_valid(replay_play):replay_play.text=rt("Play") if replay_paused else rt("Pause")
	for index in replay_speed_buttons.size():
		var rate:=replay_speed_buttons[index]
		if is_instance_valid(rate):
			rate.text="["+SPEED_NAMES[index]+"]" if index==replay_speed else SPEED_NAMES[index]
	if is_instance_valid(replay_time_label):
		replay_time_label.text=rt("Time %.2f s / %.2f s")%[replay_clock,clip.duration]
	if is_instance_valid(replay_counter):
		replay_counter.text=rt("Frame %d / %d")%[low+1,frames.size()]
	game.queue_redraw()

func update_replay(dt: float):
	if replay_index<0 or replay_index>=clips.size(): return
	if not replay_paused:
		var duration:=float(clips[replay_index].duration)
		replay_clock=minf(duration,replay_clock+maxf(0.,dt)*SPEEDS[replay_speed])
		if replay_clock>=duration: replay_paused=true
	sync_view()

func seek_to(at:float):
	if replay_index<0:return
	replay_clock=clampf(at,0.,float(clips[replay_index].duration))
	replay_paused=true
	sync_view()

func seek_fraction(fraction:float):
	if replay_index>=0:seek_to(float(clips[replay_index].duration)*clampf(fraction,0.,1.))

func replay_shortcut(command:String):
	match command:
		"prev_frame":step_replay(-1)
		"next_frame":step_replay(1)
		"back_second":seek_by(-1)
		"next_second":seek_by(1)
		"play":toggle_replay()
		"speed":cycle_speed()
		"restart":jump_start()

func jump_start():seek_to(0.)
func seek_by(seconds:float):seek_to(replay_clock+seconds)
func step_replay(delta:int):
	if replay_index<0:return
	var c:Dictionary=clips[replay_index]
	var idx:=clampi(replay_frame_index+delta,0,c.frames.size()-1)
	seek_to(float(c.frames[idx].time)-float(c.start))
func set_replay_speed(index:int):
	if replay_index<0 or replay_index>=clips.size() or index<0 or index>=SPEEDS.size():return
	replay_speed=index
	sync_view()

func cycle_speed():
	set_replay_speed((replay_speed+1)%SPEEDS.size())

func toggle_replay():
	if replay_index<0:return
	if replay_paused and replay_clock>=float(clips[replay_index].duration): replay_clock=0.
	replay_paused=not replay_paused
	sync_view()

func close_replay():
	replay_index=-1
	replay_play=null;replay_seek=null;replay_counter=null;replay_time_label=null;replay_speed_buttons.clear()
	if return_to_results: game.show_results()
	else: show("Replays")
