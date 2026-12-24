extends "res://scripts/instruments.gd"

signal tape_display_changed(enabled: bool, animate_tracking: bool)

const FlightTrials = preload("res://scripts/flight_trials.gd")
var trials
const TouchWingman = preload("res://scripts/touch_wingman.gd")
const Synth = preload("res://scripts/sound.gd")
const SynthScore = preload("res://scripts/synth_score.gd")
const OnlineSession = preload("res://scripts/online_session.gd")
const OnlineMenu = preload("res://scripts/online_menu.gd")
const FlightNetwork = preload("res://scripts/flight_network.gd")
const FlightSave = preload("res://scripts/flight_save.gd")
const CircuitJournal = preload("res://scripts/circuit_journal.gd")
const ChickenEvent = preload("res://scripts/chicken_encounter.gd")
const ScoreRace = preload("res://scripts/score_race.gd")
const ExchangeServices = preload("res://scripts/exchange_services.gd")
const PilotArchive = preload("res://scripts/pilot_archive.gd")
const DOCK_OFFER_LIMIT = 4
const DOCK_REPAIR_COST = 3
const DOCK_REPAIR_HULL = 2
const WAVE_SCRAP = 4
const REPAIR_DROP_TIME = 15.0
const FLIGHT_ACTIONS = ["brake","recall","cannon","ping"]
const PILOT_KEYS = [[KEY_Q,KEY_E,KEY_F,KEY_G],[KEY_COMMA,KEY_PERIOD,KEY_SLASH,KEY_KP_0]]
const PILOT_BUTTONS = [JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_Y]
const MENU_ARROWS = {KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN, KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT}
const MENU_DPAD = {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}
const WEB_NES_GUID := "nightwake-nes"
const NES_SELECT_SHORTCUTS = {
	"flight": {JOY_BUTTON_A: JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B: JOY_BUTTON_X, JOY_BUTTON_START: JOY_BUTTON_Y},
	"keyboard": {JOY_BUTTON_A: JOY_BUTTON_X, JOY_BUTTON_B: JOY_BUTTON_Y},
	"dock": {JOY_BUTTON_A: JOY_BUTTON_Y, JOY_BUTTON_B: JOY_BUTTON_X,
		JOY_BUTTON_DPAD_LEFT: JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_RIGHT: JOY_BUTTON_RIGHT_SHOULDER},
}
const ControllerKeyboard = preload("res://scripts/controller_keyboard.gd")
const MAX_LOCAL_PILOTS = 4
const PILOT_CORNERS = ["Bottom left","Bottom right","Top left","Top right"]
const STAGE_CELL = 160.0
const RAIL_AIM_DEADZONE = .19
const TOUCH_STICK_TRAVEL = 44.0
const TOUCH_STICK_DEADZONE = 6.0
const RAIL_SPEED = 585.0
const RAIL_MUZZLE = 10.0
const DASH_BUFFER = .14
const DODGE_RECHARGE = .30
const SPLIT_RAIL_DAMAGE = .85
const SPLIT_RAIL_INTERVAL = 1.12
const REGULAR_SPAWN_INTERVALS = [1.89,1.62,1.49,1.35,1.22,1.11,1.00,.92]
const HORDE_INTERVAL_FACTOR = .57
const ORE_HULL = 3
const ORE_RADIUS = 24.0
const WARDEN_PHASE_SHIFT = .9
const WARDEN_PHASE_MESSAGES = [
	"WARDEN PHASE 1   /   Watch its firing lanes",
	"WARDEN PHASE 2   /   Clear the charge lane",
	"WARDEN PHASE 3   /   Overload"
]
const WARDEN_REINFORCEMENTS = [[],["raider"],["spitter","lancer"]]
const WARDEN_REINFORCEMENT_INTERVALS = [0.0,14.0,11.0]
const WARDEN_SUPPORT_LIMIT = 3
const MODULES = {
	"Split rail": "Add an attack copy. −15% damage and +12% attack time per stack.",
	"Pulse drive": "Fire your main weapon 10% faster.",
	"Ion core": "Add 0.5 damage to every rail shot.",
	"Orbit blades": "Cut nearby enemies with a rotating plasma field.",
	"Tractor array": "Pull crystals in from 55 units farther away.",
	"Long lens": "Extend rail reach by 65 units.",
	"Afterburner": "Move 10% faster and recover dash 12% sooner.",
	"Piercing rail": "Rails pass through one more enemy.",
	"Repair bay": "Add one hull segment and repair two.",
	"Afterimage Decoy": "Dash leaves a decoy that draws enemy attention.",
	"Drift Shot": "A sharp turn primes a rail shot that can pierce enemies.",
	"Redline": "Dash faster. Your thrusters coast and cool afterward.",
	"Shard Press": "Rail hits on ore spray shards out the far side.",
	"Hot Chamber": "Build heat while firing. Pause to vent it around your ship.",
	"Wing Salvage": "When your wingmate breaks ore, pulse around your ship.",
	"Wing Guard": "Gain a short shield when your wingmate takes a hit.",
	"Wing Rescue": "Earn extra scrap when your wingmate revives you.",
	"Arc coil": "Chain stronger lightning through one more target.",
	"Seeker rack": "Increase missile blast radius and direct damage.",
	"Pulse emitter": "Increase pulse radius and impact damage.",
	"Lance beam": "Increase beam damage and range.",
	"Shard fan": "Fire two more shards across the same cone.",
	"Rift mine": "Increase blast radius and damage.",
	"Magnet Launcher": "Pull more strongly and shock both targets.",
	"Return Blade": "Deal more damage on the flight out and back.",
	"Scrap Cannon": "Increase blast damage and radius.",
	"Cold Snap": "Freeze more incoming shots in a wider patch."
}
# Each entry lists its price and the effect of one copy.
var GOODS = {
	"Ballast plate": [12, "+2 hull and repair 2"],
	"Glass lens": [16, "+1 rail damage"],
	"Slip fins": [11, "Move 12% faster"],
	"Static spool": [10, "+15% chance per shot to deal double damage."],
	"Wake battery": [10, "Dash recharges 18% faster."],
	"Scrap prism": [8, "+25% scrap income per copy. Maximum 2 copies."],
	"Patch drone": [15, "Deploys a drone that repairs 1 hull every 14s."],
	"Salvage tether": [7, "+45 crystal pickup range."],
	"Lens drone": [14, "+55 rail reach for 2.2s every 7s (nonstacking)."],
	"Anchor plating": [13, "+0.30s dash shield; move 6% slower."],
	"Siphon coil": [11, "+50% crystal income (cap +100%); rail interval +15%."],
	"Focusing iris": [12, "+1 rail pierce; -30 rail reach."],
	"Interdictor drone": [15, "Intercepts up to 2 nearby enemy shots every 7.5s."],
	"Cryo drone": [13, "Freezes up to 3 nearby enemy shots for 2s every 8s."]
}
const Catalog = preload("res://scripts/item_catalog.gd")
const PATHS = {
	"Railgunner": ["Long lens", "Rail conductor", "Hunter optics", "Storm circuit", "Thunder express"],
	"Skirmisher": ["Orbit blades", "Blade dancer", "Comet engine", "Rift runner", "Star eater"],
	"Guardian": ["Repair bay", "Bastion frame", "Medic swarm", "Glacier rig", "Last light"]
}
const SIGNATURE_FUSIONS = {
	"Thunder Wake": ["Thunder express","Star eater","Dash beams pull crystals in from their path."],
	"Last Thunder": ["Thunder express","Last light","Taking damage also fires a piercing rail lance."],
	"Last Star": ["Star eater","Last light","Crystal bursts also grant a brief shield."]
}
const Icons = preload("res://scripts/equipment_icons.gd")
var icons = {}
const PET_ICON_BY_CATEGORY := {
	"power":"Ion core","rate":"Pulse drive","reach":"Long lens","pierce":"Piercing rail",
	"spread":"Split rail","hull":"Patch drone","pull":"Tractor array","speed":"Slip fins",
	"recovery":"Wake battery","blade":"Orbit blades","shield":"Repair bay","income":"Scrap prism",
	"dash_lance":"Lance beam","crystal_burst":"Pulse emitter","reprisal":"Shard fan"
}
const HARDPOINTS = {
	"Arc coil":"Lightning jumps between nearby enemies.",
	"Seeker rack":"Homing missiles burst on impact.",
	"Pulse emitter":"A close-range pulse hits every enemy nearby.",
	"Lance beam":"A long-range beam pierces enemies in its path.",
	"Shard fan":"A wide burst of shards hits close formations.",
	"Rift mine":"Drops a mine that detonates when enemies approach.",
	"Magnet Launcher":"Shock a target and draw nearby pairs together.",
	"Return Blade":"Throw a blade that cuts on the way out and on the way back.",
	"Scrap Cannon":"Press F, slash, or RB to spend 1 scrap on a heavy blast.",
	"Cold Snap":"Freeze incoming shots, then shatter them with your rail."
}
var hardpoints=["Arc coil","Seeker rack","Pulse emitter","Lance beam"]
var tracks = ["Railgunner","Guardian","Railgunner","Guardian"]
var active_pilot = 0
var pilot_pads = []
const MENU_STICK_PRESS = .65
const MENU_STICK_RELEASE = .35
var menu_stick_held = {}
var crew_cursor = [0, 0]
var dock_cursor = [0, 0]
var pilot_menu_cursor = []
var pilot_menu_buttons = []
var pilot_menu_outlines = []
var dock = []
var run_crew: Array = []
var dock_view = -1
var checkpoint_clock = 0.0
var repair_clock = 0.0
# Hull, shot reach, movement, shot interval, rail power, blades, pickup, dash recovery.
const CREW = {
	"Scout": [5,225,201,.46,1,0,74,1.85,"Balanced rail and handling."],
	"Interceptor": [4,200,222,.33,1,0,74,1.65,"Rapid fire with a light hull."],
	"Anvil": [8,175,168,.70,2,0,74,2.15,"Heavy double-damage rail."],
	"Needle": [3,320,214,.66,2,0,60,1.85,"Long reach and fragile armor."],
	"Moth": [5,150,226,.53,1,1,105,1.40,"Orbit blade and quick dash."],
	"Firefly": [4,190,244,.41,1,0,84,1.30,"Fast salvage skiff with a short dash cooldown."],
	"Bastion": [9,187,154,.76,2,1,68,2.30,"Heavy escort shell with an orbit blade."]
}
const LoadoutLocker=preload("res://scripts/loadout_locker.gd")
var locker
const ShipWorkshop=preload("res://scripts/ship_workshop.gd")
var workshop
const CardCollectionUI=preload("res://scripts/card_collection_ui.gd")
var cards_ui
var wing_rig = "Scout"
var extra_rigs: Array[String] = ["Scout","Scout"]
var pressure_at = 48
var ui = Control.new()
var menu_parent: Control = ui
var audio = Synth.new()
var buttons = []
var crew_name_fields: Array[LineEdit] = []
var controller_keyboard: ControllerKeyboard
var nes_pads := {}
var nes_select_held := {}
var web_nes_status_callback: JavaScriptObject
var menu_pad_device := -1
var cancel_confirmation: Callable
var panel_y = 0
var spawn_timer = 0.0
var beat = 0
var beat_timer = 0.0
var kills = 0
var rig = "Scout"
var music = true
var sound = true
var tape_display_enabled := true
var auto_aim = true
var touch_joystick_enabled := true
var touch_short_drag := false
var mobile_flight_buttons := OS.has_feature("android") or OS.has_feature("ios")
const TOUCH_FLIGHT_BUTTONS := [
	["pause","Pause",Rect2(1035,94,98,50)],
	["dash","Dash",Rect2(1035,566,98,62)],
	["cannon","Fire",Rect2(1035,505,98,50)],
	["brake","Brake",Rect2(1035,449,98,46)],
	["recall","Beacon",Rect2(1035,397,98,43)],
	["ping","Ping",Rect2(1035,348,98,40)]
]
var touch_sticks: Dictionary = {}
var wingman_trays: Dictionary = {}
var rng = RandomNumberGenerator.new()
var settings = ConfigFile.new()
# Name, description, regular spawn multiplier, hull, speed, damage, boss count.
const DANGERS = [
	["Outer orbit", "No difficulty modifiers.", 1.0, 1.0, 1.0, 1.0, 1],
	["First contact", "New enemies appear.", 1.0, 1.0, 1.0, 1.0, 1],
	["Hostile skies", "New enemies. Elite or horde on round 11 or 12.", 1.0, 1.0, 1.0, 1.0, 1],
	["Rising threat", "New enemies. 1 elite/horde round (11–12). +12% damage and hull.", 1.0, 1.12, 1.0, 1.12, 1],
	["Deadly orbit", "New enemies. 3 elite/horde rounds (11–18). +26% damage and hull.", 1.0, 1.26, 1.0, 1.26, 1],
	["Twin eclipse", "3 elite/horde rounds. +40% damage/hull. Two bosses, each -25% hull.", 1.0, 1.40, 1.0, 1.40, 2],
	["Nightmare", "Danger 5 events. +60% damage/hull, +10% speed. Projectiles and fog.", 1.0, 1.60, 1.10, 1.60, 2]
]
const MAPS = ["Heliopause","Ember Reach","Graveyard Grid","Ring Station","Darkside Array",
	"Glass Reef","Twin Gates","Solar Tide","Broken Moon","Aurora Veil"]
var selected_map = "Heliopause"
var unlocked_danger = 0
var danger5_clears = {}
var event_rounds = {}
var round_event = ""
var hazard_clock = 4.0
var result_recorded = false
var settings_path = "user://flight.cfg"
const LOCAL_PILOT_NAME_LIMIT = 24
var local_pilot_names: Array[String] = ["","","",""]
var spatial_menu: Array[Control] = []
var fullscreen = false
var online = OnlineSession.new()
var online_menu
var flight_network
var encounter_director
var encountered: Array = []
var secret_key := false
var secret_encounter := false
var contract_director
var contract_pick := ""
var last_call := false
var exchange_services
var crew_stash := 0
var selected_mode := "Standard"
var selected_bounty := 0
var run_seed := 0
var draft_seed := 0
var draft_pool: Array = []
const ChallengeCards=preload("res://scripts/challenge_cards.gd")
const ShipCards=preload("res://scripts/ship_cards.gd")
var ship_cards
var run_card_token := ""
const DailyMissions=preload("res://scripts/daily_missions.gd")
var daily_missions
var run_mission_day := ""
const SHIP_CARD_MODES := ["Standard","Quick Flight","Endless Wake","Draft Flight","Route Map","Blackout Run"]
var seed_source: Dictionary = {}
var selected_challenge := ""
var run_challenge := ""
var launch_loadouts: Array = []
var mode_back_to_difficulty := false
var selected_circuit := 0
var run_circuit := 0
var circuit_splits: Array = []
var circuit_fight_start := -1.0
var queued_route := 0
var run_route_pool: Array = []
var boss_started_at := -1.0
var boss_clear_seconds := -1.0
var archive
var run_transmissions: Array = []
var couriers_caught := 0
var clean_contracts := 0
var result_view: Dictionary = {}
var barrier_cells: Dictionary = {}
var barrier_map := ""
var barrier_age := -1.0
var barrier_round := -1
var barrier_site_count := -1
var selected_remix := 0
const REMIX_OPTIONS = ["Classic Warden","Charge opening","Overload opening"]
const HUD_LAYOUTS = ["Classic","Centered","Lower edge"]

func nightmare_progress():
	var total=0
	for character in CREW:
		for map_name in MAPS+Collection.MAPS:
			if danger5_clears.get(character+"|"+map_name,false): total+=1
	return total

func danger_unlocked(value):
	return value>=0 and value<DANGERS.size() and (nightmare_progress()>=10 if value==6 else value<=unlocked_danger)

func load_progress():
	unlocked_danger=clampi(int(settings.get_value("progress","danger",0)),0,5)
	var saved=settings.get_value("progress","danger5_clears",{})
	danger5_clears=saved if saved is Dictionary else {}
	selected_map=settings.get_value("flight","map",MAPS[0])
	if selected_map not in MAPS+Collection.MAPS: selected_map=MAPS[0]
	selected_danger=clampi(int(settings.get_value("flight","danger",0)),0,6)
	selected_remix=clampi(int(settings.get_value("flight","remix",0)),0,2)
	if not danger_unlocked(selected_danger): selected_danger=0

func plan_events():
	event_rounds.clear()
	if run_danger<2: return
	var candidates=[11,12] if run_danger<4 else [11,12,13,14,15,16,17,18]
	for i in (1 if run_danger<4 else 3):
		var index=rng.randi_range(0,candidates.size()-1)
		event_rounds[candidates[index]]="elite" if rng.randf()<.5 else "horde"
		candidates.remove_at(index)

func begin_round():
	var number := planned_round()
	if active_round==number: return
	active_round=number
	var expedition: Dictionary={}
	if run_mode=="Route Map" and number>1:
		expedition=route_cards(number)[queued_route]
		run_map=expedition.map
		active_lamps.clear()
		announce("ROUTE   /   "+run_map.to_upper())
	if number==14 and last_call and run_mode!="Route Map":
		next_dock+=10
		wave_delay+=10
	stage_sites=StageLayout.layout(run_map,ARENA_SIZE,active_round)
	barrier_age=-1.0
	ore_deposits.clear()
	if number<=survival_waves() or endless_started:
		spawn_ore_deposit()
		if run_mode=="Route Map" and number>1 and queued_route==1: spawn_ore_deposit()
	start_contract(number,expedition)
	round_event=event_rounds.get(number, "")
	if round_event=="elite": spawn_enemy("elite")
	if not round_event.is_empty(): announce("ROUND %02d / %s INCOMING"%[number,round_event.to_upper()])
	var new_encounter := number in [5,9,13,17] or (endless_started and number%2==1)
	if new_encounter and not round_event in ["elite","horde"]:
		var available := Encounters.ELITES.filter(func(kind): return kind not in encountered)
		if available.is_empty() and endless_started:
			encountered.clear()
			available=Encounters.ELITES.duplicate()
		if not available.is_empty():
			var kind: String = available[rng.randi_range(0,available.size()-1)]
			if run_mode=="Route Map" and queued_route==1 and number%3==0: kind="false_dock"
			encountered.append(kind)
			encounter_director.start(kind)
			announce("ELITE INBOUND   /   "+Encounters.ENEMIES[kind][0].to_upper())
			radio("Dispatch · Heavy contact. Watch its first move.")
	if number==7 and round_event.is_empty():
		encounter_director.start("courier")
		announce("PAYDAY PURSUIT   /   Catch the courier before it escapes")
	if number==15 and not secret_key and not endless_started:
		var center := crew_center()
		var site := safe_flight_site(center,Vector2.from_angle(rng.randf_range(0,TAU))*277.0,32.0)
		salvage.append({"p":site,"used":false,"key":true})
	if number in [3,7,11,15,19] and not endless_started and number<=survival_waves():
		place_transmission(number)
	ChickenEvent.offer(self,number)

func place_transmission(number: int):
	var center := crew_center()
	var code := posmod(hash("%s/%d/%d" % [run_map,run_seed,number]),PilotArchive.TRANSMISSIONS.size())
	var direction := Vector2.from_angle(float(code)*TAU/PilotArchive.TRANSMISSIONS.size())
	var site := safe_flight_site(center,direction*255.0,52.0)
	if run_map=="Graveyard Grid":
		var distance := INF
		var wreck_site := site
		for wreck in stage_sites:
			var separation: float = site.distance_squared_to(wreck.p)
			if separation<distance:
				wreck_site=Vector2(wreck.p)+direction*48.0
				distance=separation
		site=safe_flight_site(center,wreck_site-center,24.0)
	salvage.append({"p":site,"used":false,"transmission":code})

func start_contract(number: int, expedition: Dictionary={}):
	contract={}
	if number<=0 or (number>survival_waves() and not endless_started): return
	var kind: String = FlightContracts.SCHEDULE[(number-1)%FlightContracts.SCHEDULE.size()]
	if run_mode=="Bounty Board": kind=FlightModes.BOUNTIES[run_bounty][5]
	var alternate_reward := ""
	if not expedition.is_empty():
		kind=expedition.contract
		alternate_reward=expedition.reward
	if dispatch_available(number) and not dock.is_empty() and dock[0].get("dispatch_round",-1)==number:
		var picked: String = dock[0].get("dispatch","")
		if picked in FlightContracts.DISPATCH and not picked.is_empty():
			kind=picked
			alternate_reward="reroll"
	if kind=="double":
		kind="evac" if contract_pick=="evac" else "tug"
		if kind=="evac": alternate_reward="reroll"
	elif kind=="last_call" and not last_call:
		kind="chain"
	elif expedition.is_empty() and kind=="lock" and number>6 and squad>1:
		kind="split_relays"
	var core_goals := {"ore":2,"crystals":8+4*(squad-1),"relay":4,"chain":5}
	var goal: float = core_goals.get(kind,FlightContracts.GOALS.get(kind,1))
	contract={"kind":kind,"goal":goal,"progress":0.0,"awarded":false}
	if not alternate_reward.is_empty(): contract.reward=alternate_reward
	if not expedition.is_empty(): contract.reward_scrap=expedition.reward_scrap
	if kind=="relay":
		var bearing=number*2.399963
		var offset=Vector2.from_angle(bearing)*Vector2(320,185)
		var center := crew_center()
		contract.site=safe_flight_site(center,offset,RELAY_RADIUS)
		if not ore_deposits.is_empty() and contract.site.distance_to(ore_deposits[0].p)<RELAY_RADIUS+ORE_RADIUS+14:
			contract.site=safe_flight_site(center,-offset,RELAY_RADIUS)
	elif kind in FlightContracts.GOALS:
		contract_director.configure(kind,crew_center())

func update_contract(kind: String, amount: float):
	if state!="flight" or contract.get("kind")!=kind or contract.get("failed",false) or contract.progress>=contract.goal: return
	if kind=="chain":
		contract.progress=maxf(contract.progress,minf(amount,contract.goal))
	else:
		contract.progress=minf(contract.progress+amount,contract.goal)
	if is_equal_approx(contract.progress,float(contract.goal)):
		contract.progress=float(contract.goal)
		cue("contract",-13)

func settle_contract():
	if contract.is_empty() or contract.awarded or contract.get("failed",false): return
	if contract.kind in ["clean","antenna","last_call"]: contract.progress=contract.goal
	if contract.progress<contract.goal: return
	contract.awarded=true
	contracts_cleared+=1
	score+=75
	if contract.kind=="clean": clean_contracts+=1
	for q in pilots:
		if q.hp>0 and q.rig=="Scout": q.mastery=q.get("mastery",0)+1
		if contract.get("reward")=="reroll":
			q.bonus_rerolls=q.get("bonus_rerolls",0)+1
		else:
			q.wallet+=int(contract.get("reward_scrap",CONTRACT_SCRAP))
		if contract.kind=="clean": q.exchange_voucher=4
		if contract.kind=="last_call": q.rare_offer=true

func planned_round() -> int:
	var current := int((next_dock-wave_delay)/wave_length())
	return current if endless_started else mini(survival_waves()+1,current)

func boss_start_time() -> int:
	return survival_waves()*wave_length()+wave_delay

func route_cards(number: int) -> Array:
	# Pre-4.6 checkpoints have no frozen unlock list: use the original ten maps.
	return FlightModes.expedition(run_seed,run_map,number,MAPS if run_route_pool.is_empty() else run_route_pool,number>survival_waves())

func route_options(number: int) -> Array:
	return route_cards(number).map(func(card): return card.map)

func stage_for_round(number: int) -> String:
	return route_options(number)[queued_route] if run_mode=="Route Map" and number>1 else run_map

func switch_route():
	if state!="shop" or run_mode!="Route Map" or planned_round()<=1 or dock[0].ready: return
	queued_route=1-queued_route
	cue("select",-15)
	show_shop()

func dispatch_available(number: int) -> bool:
	return run_mode=="Standard" and number in FlightContracts.DISPATCH_WAVES and number<=survival_waves()

func dock_contract_choice():
	if state!="shop" or dock[0].ready: return
	match planned_round():
		13: contract_pick="evac" if contract_pick!="evac" else "tug"
		14: last_call=not last_call
		_:
			if not dispatch_available(planned_round()): return
			var current: int = FlightContracts.DISPATCH.find(dock[0].get("dispatch",""))
			dock[0].dispatch=FlightContracts.DISPATCH[(current+1)%FlightContracts.DISPATCH.size()]
			dock[0].dispatch_round=planned_round()
			dock[0].note="Standard contract / Scrap reward" if dock[0].dispatch=="" else "%s / Earn a module reroll"%FlightContracts.TITLES[dock[0].dispatch]
	cue("select",-15)
	show_shop()

func regular_enemy(roll):
	if age>=155 and roll>=.91 and roll<.94: return "thief"
	if age>=94 and roll>=.94: return "assembler"
	if run_danger>=2 and age>=120 and roll<.08: return "disruptor"
	if run_danger>=1 and age>=60 and roll>=.08 and roll<.16: return "stalker"
	if age>=90 and roll<.12: return "bomber"
	if age>=60 and roll>=.12 and roll<.24: return "sentinel"
	if age>=30 and roll>=.24 and roll<.43: return "lancer"
	if age>=9 and roll>=.43 and roll<.66: return "spitter"
	return "drone"

func advance_environment(dt):
	if run_danger!=6 and run_mode!="Blackout Run": return
	hazard_clock-=dt
	if hazard_clock<=0:
		hazard_clock=6.0
		var center := crew_center()
		var x := maxf(0, center.x-530)
		environment_warnings.append({"x":x,"end":minf(ARENA_SIZE.x,x+260.0*8.0),"y":clampf(center.y+rng.randf_range(-155,155),105,ARENA_SIZE.y-40),"left":1.4})
		if run_mode=="Blackout Run": cue("warning",-17,1.23)
	for warning in environment_warnings:
		warning.left-=dt
		if warning.left<=0:
			for i in 5:
				threats.append({"p":Vector2(warning.get("x",12.0),warning.y+(i-2)*14),"v":Vector2(260,0),"left":8.0,"gold":true,"source":"Solar crossing"})
	environment_warnings=environment_warnings.filter(func(w): return w.left>0)

var selected_danger = 0
var difficulty_crew = 1

func _ready():
	if polish_nightmare: get_window().title=PolishNightmare.TITLE
	elif not seasonal_event.is_empty(): get_window().title=SeasonalEvents.title(seasonal_event)
	GOODS.merge(Catalog.build())
	GOODS.merge(Collection.GOODS)
	icons = Icons.build(GOODS, MODULES, Catalog)
	rng.randomize()
	workshop=ShipWorkshop.new(self)
	cards_ui=CardCollectionUI.new(self)
	trials=FlightTrials.new(self)
	encounter_director=Encounters.new(self)
	contract_director=FlightContracts.new(self)
	exchange_services=ExchangeServices.new(self)
	if OS.has_feature("web"):
		Input.add_joy_mapping(WEB_NES_GUID+",Nintendo NES Controller,a:b0,b:b1,leftshoulder:b4,rightshoulder:b5,back:b8,start:b9,dpup:b12,dpdown:b13,dpleft:b14,dpright:b15,",true)
	Input.joy_connection_changed.connect(pad_connection_changed)
	for device in Input.get_connected_joypads():
		register_nes_pad(device)
	load_sky()
	settings.load(settings_path)
	ship_cards=ShipCards.new(settings_path)
	var saved_names = settings.get_value("flight","pilot_names",[])
	if saved_names is Array:
		for i in mini(saved_names.size(),local_pilot_names.size()):
			if saved_names[i] is String:
				local_pilot_names[i]=clean_local_pilot_name(saved_names[i])
	load_progress()
	archive=PilotArchive.new(self)
	daily_missions=DailyMissions.new(self)
	if selected_map not in available_maps(): selected_map=MAPS[0]
	best = int(settings.get_value("flight","best",0))
	rig = settings.get_value("flight","rig","Scout")
	wing_rig = settings.get_value("flight","wing_rig","Scout")
	if not CREW.has(rig) or (rig=="Interceptor" and best<750) or (rig in Collection.RIGS and not archive.has_unlock("hull",rig)): rig="Scout"
	if not CREW.has(wing_rig) or (wing_rig=="Interceptor" and best<750) or (wing_rig in Collection.RIGS and not archive.has_unlock("hull",wing_rig)): wing_rig="Scout"
	for slot in extra_rigs.size():
		var hull = settings.get_value("flight","pilot_%d_rig"%(slot+3),"Scout")
		if CREW.has(hull) and (hull!="Interceptor" or best>=750) and (hull not in Collection.RIGS or archive.has_unlock("hull",hull)): extra_rigs[slot]=hull
	locker=LoadoutLocker.new(self)
	sound = settings.get_value("audio","effects",true)
	music = settings.get_value("audio","music",true)
	audio.tape_enabled = settings.get_value("audio","tape_music",true)
	tape_display_enabled = settings.get_value("display","tape_display",true)
	reduced_motion = settings.get_value("flight","reduce_motion",false)
	couch_arrow_long = settings.get_value("flight","couch_arrow_long",false)==true
	apply_tape_display()
	auto_aim = settings.get_value("flight","auto_aim",true)
	touch_joystick_enabled = settings.get_value("flight","touch_joystick",true)
	touch_short_drag = settings.get_value("flight","touch_short_drag",false)==true
	hazard_shapes=settings.get_value("display","hazard_shapes",false)
	hud_layout=clampi(settings.get_value("display","hud_layout",0),0,HUD_LAYOUTS.size()-1)
	radio_enabled=settings.get_value("flight","radio",true)
	ghost_enabled=settings.get_value("flight","ghost",true)
	fullscreen = settings.get_value("display","fullscreen",false)
	if fullscreen: get_window().mode=Window.MODE_FULLSCREEN
	add_child(audio)
	var layer = CanvasLayer.new()
	layer.layer=2
	add_child(layer)
	layer.add_child(ui)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.size=SIZE
	ui.draw.connect(draw_touch_sticks)
	online.name="OnlineSession"
	online.polish_nightmare=polish_nightmare
	add_child(online)
	online_menu=OnlineMenu.new(self,online)
	flight_network=FlightNetwork.new(self,online)
	online.changed.connect(online_changed)
	online.partner_lost.connect(online_partner_lost)
	hangar()

func save_settings():
	settings.set_value("progress","danger",unlocked_danger)
	settings.set_value("progress","danger5_clears",danger5_clears)
	settings.set_value("flight","map",selected_map)
	settings.set_value("flight","remix",selected_remix)
	settings.set_value("flight","danger",selected_danger)
	settings.set_value("flight","rig",rig)
	settings.set_value("flight","wing_rig",wing_rig)
	for slot in extra_rigs.size():
		settings.set_value("flight","pilot_%d_rig"%(slot+3),extra_rigs[slot])
	settings.set_value("flight","pilot_names",local_pilot_names)
	settings.set_value("flight","best",best)
	settings.set_value("flight","reduce_motion",reduced_motion)
	settings.set_value("flight","couch_arrow_long",couch_arrow_long)
	settings.set_value("flight","auto_aim",auto_aim)
	settings.set_value("flight","touch_joystick",touch_joystick_enabled)
	settings.set_value("flight","touch_short_drag",touch_short_drag)
	settings.set_value("display","hazard_shapes",hazard_shapes)
	settings.set_value("display","hud_layout",hud_layout)
	settings.set_value("flight","radio",radio_enabled)
	settings.set_value("flight","ghost",ghost_enabled)
	settings.set_value("audio","effects",sound)
	settings.set_value("audio","music",music)
	settings.set_value("audio","tape_music",audio.tape_enabled)
	settings.set_value("display","tape_display",tape_display_enabled)
	settings.set_value("display","fullscreen",fullscreen)
	settings.save(settings_path)

func apply_tape_display():
	tape_display_changed.emit(tape_display_enabled, not reduced_motion)

func cue(key, volume=-9.0, pitch=1.0):
	if sound: audio.cue(key,volume,pitch)
	if flight_network!=null: flight_network.record_cue(key,volume,pitch)

func clear_ui():
	if state!="flight": clear_couch_arrow_taps()
	if state!="flight": clear_touch_sticks()
	controller_keyboard=null
	menu_parent=ui
	cancel_confirmation=Callable()
	spatial_menu.clear()
	queue_redraw()
	for node in ui.get_children():
		ui.remove_child(node)
		node.queue_free()
	buttons.clear()
	crew_name_fields.clear()
	pilot_menu_buttons.clear()
	pilot_menu_outlines.clear()

func caption(s,p,font_size,color=WHITE,translate_text=true,wrap_width=0.0):
	var node=Label.new()
	if wrap_width>0:
		node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		node.size.x=wrap_width
	node.text=localized(s) if translate_text else s
	node.position=p
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)
	menu_parent.add_child(node)
	return node

func box(color,border):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left=16
	style.content_margin_right=16
	return style

func menu_card(bounds: Rect2, accent: Color):
	var card=Panel.new()
	card.position=bounds.position
	card.size=bounds.size
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style=box(Color("#121d32ed") if not polish_nightmare else Color("#2a1b2aee"),Color(accent,.34))
	style.border_width_top=2
	style.shadow_color=Color(0,0,0,.28)
	style.shadow_size=8
	card.add_theme_stylebox_override("panel",style)
	menu_parent.add_child(card)

func far_side_menu(pivot: Vector2) -> Control:
	var section := Control.new()
	section.mouse_filter=Control.MOUSE_FILTER_IGNORE
	section.pivot_offset=pivot
	section.rotation=PI
	ui.add_child(section)
	return section

func wrapped_caption(content: String, position: Vector2, width: float, font_size: int, tint: Color) -> Label:
	return caption(content,position,font_size,tint,true,width)

func make_menu_button(s,p,w,primary) -> Button:
	var b=Button.new()
	b.text=localized(s)
	b.position=p
	b.size=Vector2(w,39)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size",17)
	var normal=box(Color("#16373d") if primary else INK,ICE if primary else Color("#405069"))
	if polish_nightmare:
		normal=box(Color("#65182a") if primary else Color("#241824"),Color("#f57389") if primary else Color("#684354"))
	normal.border_width_left=3 if primary else 1
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",box(Color("#225053"),ICE))
	b.add_theme_stylebox_override("pressed",box(Color("#336471"),WHITE))
	if polish_nightmare:
		b.add_theme_stylebox_override("hover",box(Color("#831f3a"),WHITE))
		b.add_theme_stylebox_override("pressed",box(Color("#9f2142"),WHITE))
	var focus=box(Color.TRANSPARENT,WHITE)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_stylebox_override("disabled",box(Color("#101726"),Color("#2c3649")))
	b.add_theme_color_override("font_disabled_color",Color("#93a0b9"))
	return b

func button(s,p,w,callback,primary=false):
	var b := make_menu_button(s,p,w,primary)
	b.pressed.connect(callback)
	menu_parent.add_child(b)
	buttons.append(b)
	if buttons.size()==1: b.grab_focus()
	if buttons.size()>1:
		var prev=buttons[buttons.size()-2]
		prev.focus_neighbor_bottom=b.get_path()
		b.focus_neighbor_top=prev.get_path()
	buttons[0].focus_neighbor_top=b.get_path()
	b.focus_neighbor_bottom=buttons[0].get_path()
	return b

var hangar_return_item := ""

func hangar_entry(id: String, label: String, point: Vector2, width: float, open: Callable) -> Button:
	var entry: Button = button(label,point,width,func():
		hangar_return_item=id
		open.call())
	entry.set_meta("hangar_item",id)
	return entry

func hangar():
	if trials!=null: trials.fresh()
	state="hangar"
	var return_from_fixed:bool=selected_mode in LoadoutLocker.FIXED
	selected_mode="Standard"
	if return_from_fixed and locker!=null:locker.restore()
	clear_ui()
	var title=caption("NIGHTWAKE",Vector2(51,76),64 if polish_nightmare else 74)
	var title_font=FontVariation.new()
	title_font.base_font=ThemeDB.fallback_font
	title_font.variation_embolden=.65
	title.add_theme_font_override("font",title_font)
	var web_build := OS.has_feature("web")
	caption("Arcade survival for up to four pilots",Vector2(56,179),21,MUTED)
	if not polish_nightmare and not seasonal_event.is_empty():
		caption(SeasonalEvents.title(seasonal_event).to_upper(),Vector2(56,209),17,SeasonalEvents.accent(seasonal_event))
	var y=259
	var checkpoint=FlightSave.read(settings_path,false)
	if not checkpoint.is_empty():
		button("Resume flight",Vector2(56,y),430,restore_flight.bind(checkpoint),true)
		var saved_mode: String = checkpoint.get("run_mode","Standard")
		var saved_round := int((checkpoint.next_dock-checkpoint.get("wave_delay",0))/FlightModes.FORMATS[saved_mode][1])
		if checkpoint.phase in ["upgrade","shop"]: saved_round-=1
		var detail=caption(localized("%s  /  Round %d")%[localized(checkpoint.run_map),saved_round],Vector2(236,y+8),15,ICE)
		detail.size.x=234
		detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
		y+=43
	button("Launch solo",Vector2(56,y),430,crew_screen.bind(1),checkpoint.is_empty())
	button("Launch local co-op",Vector2(56,y+43),430,crew_screen.bind(2))
	if web_build and not online.has_method("join_websocket"):
		caption("Online co-op is available in the desktop builds.",Vector2(56,y+92),17,MUTED)
	else:
		hangar_entry("online","Wi-Fi & online co-op",Vector2(56,y+86),430,open_online)
	hangar_entry("guide","Flight controls",Vector2(56,y+129),430,guide)
	hangar_entry("workshop","Ship Workshop",Vector2(56,y+172),430,workshop.open)
	hangar_entry("settings","Settings",Vector2(56,y+215),430,options)
	hangar_entry("ship_cards","Card Collection",Vector2(56,y+258),430,cards_ui.open)
	if not web_build: button("Quit Game",Vector2(56,602),170,quit_game)
	if not polish_nightmare and seasonal_event=="easter" and online.mode==online.OFFLINE:
		button("Easter Egg Hunt",Vector2(775,412),315,launch_egg_hunt)
	var quick_flight: Button = button("Quick Flight",Vector2(775,458),315,func():
		selected_mode="Quick Flight"
		crew_screen(1))
	quick_flight.tooltip_text=localized("Eight 22-second waves, then the Warden.")
	button("Local Versus",Vector2(775,503),315,launch_versus,true)
	hangar_entry("modes","Flight modes",Vector2(775,548),315,mode_screen.bind(1,false))
	hangar_entry("archive","Pilot archive",Vector2(775,593),315,archive.show)
	archive.hangar_goal()
	setup_spatial_menu()
	if not hangar_return_item.is_empty():
		focus_menu_control("hangar_item",hangar_return_item)
		hangar_return_item=""
	var best_label=caption("PERSONAL BEST",Vector2(254,613),13,MUTED)
	caption("%07d"%best,Vector2(best_label.position.x+best_label.size.x+20,609) if polish_nightmare else Vector2(386,609),19,ICE)

func launch_egg_hunt():
	if polish_nightmare or seasonal_event!="easter" or online.mode!=online.OFFLINE: return
	selected_mode="Test Range"
	launch(1)
	trials.start("eggs")

func quit_game():
	# The hangar has no running flight to checkpoint. Existing saves stay intact.
	if state=="hangar" and not OS.has_feature("web"): get_tree().quit()

func launch_versus():
	state="versus"
	clear_ui()
	var race = ScoreRace.new()
	race.name="ScoreRace"
	race.preferred_pad=menu_pad_device
	race.set("reduced_motion",reduced_motion)
	race.return_requested.connect(hangar)
	race.cue_requested.connect(cue)
	ui.add_child(race)

func open_online():
	online_refresh_loadout(false)
	online_menu.show()

func online_refresh_loadout(ready):
	var cards: Dictionary=ship_cards.snapshot(0)
	var badges: Array=[]
	if cards.get("badge",false): badges.append("founder")
	if cards.get("veteran_badge",false): badges.append("veteran")
	online.set_loadout([rig,tracks[0],hardpoints[0]],ready,{"blueprints":archive.unlocked_blueprints(),
		"appearance":archive.appearance(0),"wishlist":settings.get_value("exchange","wishlist_0",[]),
		"pet":archive.equipped_pet(0),"collection_items":earned_gear(),"unlocked_pets":archive.unlocked_pets(),
		"ship_cards":cards.get("equipped",[]),"ship_card_badges":badges})

func online_changed():
	if state in ["online","online_lobby"]: online_menu.refresh()
	elif state in ["ship_cards","ship_cards_confirm"] and cards_ui!=null: cards_ui.lobby_changed()
	elif state=="difficulty" and online.mode==online.HOST:
		for control in buttons:
			if control.has_meta("online_launch"):
				set_host_launch_status(control)
				setup_spatial_menu()
				break

func set_host_launch_status(control: Button):
	control.disabled=not online_can_launch()
	control.tooltip_text=localized("Waiting for all guests to ready up.") if control.disabled else ""

func online_partner_lost():
	if online.mode==online.HOST:
		if not run_crew.is_empty() and save_flight():
			online.note=localized("Flight saved. Reconnect with the same crew to resume.")
		flight_network.to_lobby()
	else:
		flight_network.reset()
		flight_network.revision=0
		online_pilot=-1
		online_menu.show()

func online_can_launch():
	if online.mode!=online.HOST or online.guests.is_empty(): return false
	for pilot in online.guests.values():
		var loadout: Array = pilot.loadout
		if not pilot.ready or loadout.size()!=3 or not CREW.has(loadout[0]) or not PATHS.has(loadout[1]) or not HARDPOINTS.has(loadout[2]):
			return false
	return true

func back_from_difficulty():
	if selected_mode==ChallengeCards.MODE: challenge_screen()
	elif online.mode==online.HOST: online_menu.show()
	else: crew_screen(difficulty_crew,false)

func crew_screen(count,reset_selection=true,preserve_pads=false):
	state="crew"
	var coop=count>1
	var compact=count>2
	var locker_anchors:Array=[]
	if coop and reset_selection:
		crew_cursor.resize(count)
		crew_cursor.fill(0)
		assign_local_pads(count,preserve_pads)
	panel("Outfit your crew","Select a hull, build and secondary weapon for each pilot.")
	for i in count:
		var x=250 if count==1 else 125+i*470
		var width=650 if count==1 else 438
		if compact:
			width=floori((1016.0-20.0*(count-1))/count)
			x=68+i*(width+20)
		var hull_name=local_hull(i)
		var stats=CREW[hull_name]
		var tint: Color = PILOT_COLORS[i]
		var card_bounds := Rect2(x-(8 if compact else 13),247,width+(16 if compact else 26),283 if compact else 268)
		if i>=2: menu_parent=far_side_menu(card_bounds.get_center())
		menu_card(card_bounds,tint)
		caption(localized("PILOT %02d")%(i+1),Vector2(x,253),14,tint)
		if compact:
			caption(PILOT_CORNERS[i],Vector2(x+80,254),11,MUTED)
		elif coop:
			var keys="W / S + Space" if i==0 else "Up / Down + Enter"
			caption(localized(keys)+localized(" or controller"),Vector2(x+120,253),14,MUTED)
		crew_name_field(i,Vector2(x,278),width)
		var first=buttons.size()
		var hull_text=localized("%s    /    %d hull    /    %d rail range")%[localized(hull_name),stats[0],stats[1]]
		var hull_label=localized("%s / %d hull")%[localized(hull_name),stats[0]] if compact else hull_text
		button(hull_label,Vector2(x,320),width,cycle_crew.bind(i,count)).tooltip_text=hull_text
		wrapped_caption(stats[8],Vector2(x+12,363),width-24,13 if compact else 15,MUTED)
		var build_text=localized(tracks[i])+"    /    "+localized(PATHS[tracks[i]][0])
		button(localized(tracks[i]) if compact else build_text,Vector2(x,400 if compact else 392),width,cycle_track.bind(i,count)).tooltip_text=build_text
		button(hardpoints[i],Vector2(x,444),width,cycle_hardpoint.bind(i,count))
		buttons.back().icon=icons[hardpoints[i]]
		buttons.back().tooltip_text=localized(hardpoints[i])+"\n"+localized(HARDPOINTS[hardpoints[i]])
		var weapon_note := wrapped_caption(HARDPOINTS[hardpoints[i]],Vector2(x+12,487),width-24,13 if compact else 15,MUTED)
		if compact:
			weapon_note.max_lines_visible=2
			weapon_note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if coop: pilot_menu_buttons.append(buttons.slice(first))
		locker_anchors.append([menu_parent,Vector2(x+width-78,248)])
		menu_parent=ui
	panel_y=539 if compact else 526
	action("Choose difficulty  /  Pilot 01" if coop else "Choose difficulty",difficulty_screen.bind(count))
	action("Back to hangar  /  Pilot 01" if coop else "Back to hangar",hangar)
	var primary_choices:Array=buttons.slice(-2)
	if locker.allowed(0):
		for i in count:
			menu_parent=locker_anchors[i][0]
			var entry:Button=button(locker.msg("Locker"),locker_anchors[i][1],78,open_crew_locker.bind(i,count))
			entry.add_theme_font_size_override("font_size",13);entry.size.y=26;entry.set_meta("crew_locker",i)
			if coop and i>0:pilot_menu_buttons[i].append(entry)
		menu_parent=ui
	caption("X / Square / NES Select  ·  Edit pilot name",Vector2(819,218),13,MUTED)
	if not coop:
		setup_spatial_menu([crew_name_fields[0]])
		return
	pilot_menu_buttons[0].append_array(primary_choices)
	if locker.allowed(0):
		for entry in buttons:
			if entry.get_meta("crew_locker",-1)==0:pilot_menu_buttons[0].append(entry);break
	if selected_mode!="Seeded Flight":
		var count_button: Button = button(localized("Local pilots  /  %d")%count,Vector2(823,169),259,
			cycle_local_crew_size.bind(count))
		pilot_menu_buttons[0].append(count_button)
	activate_pilot_menu(crew_cursor)

func open_crew_locker(slot:int,count:int):
	locker.show(slot,return_from_crew_locker.bind(slot,count))

func return_from_crew_locker(slot:int,count:int):
	crew_screen(count,false)
	if count==1:focus_menu_control("crew_locker",slot)

func cycle_local_crew_size(count: int):
	crew_screen(2+(count-1)%(MAX_LOCAL_PILOTS-1),true,true)
	var rows: Array = pilot_menu_buttons[0]
	select_pilot_row(0,rows.size()-1)

func crew_name_field(pilot: int, position: Vector2, width: int):
	var field := LineEdit.new()
	field.text=local_pilot_names[pilot]
	field.placeholder_text=localized("Pilot name (optional)")
	field.max_length=LOCAL_PILOT_NAME_LIMIT
	field.position=position
	field.size=Vector2(width,32)
	field.add_theme_stylebox_override("normal",box(INK,MUTED))
	field.add_theme_font_size_override("font_size",16)
	field.text_changed.connect(change_local_pilot_name.bind(pilot))
	field.focus_exited.connect(func():
		change_local_pilot_name(field.text,pilot)
		field.text=local_pilot_names[pilot])
	field.text_submitted.connect(func(_value): finish_crew_name(field))
	menu_parent.add_child(field)
	crew_name_fields.append(field)
	if polish_nightmare: PolishNightmare.translate_popup(field.get_menu())

func change_local_pilot_name(value: String, pilot: int):
	var cleaned := clean_local_pilot_name(value)
	if cleaned == local_pilot_names[pilot]: return
	local_pilot_names[pilot]=cleaned
	save_settings()

func clean_local_pilot_name(value: String) -> String:
	return value.replace("\n"," ").replace("\r"," ").replace("\t"," ").strip_edges().left(LOCAL_PILOT_NAME_LIMIT)

func finish_crew_name(field: LineEdit):
	field.release_focus()
	if pilot_menu_buttons.is_empty(): buttons[0].grab_focus()

func activate_pilot_menu(cursor):
	pilot_menu_cursor=cursor
	for b in buttons: b.focus_mode=Control.FOCUS_NONE
	for i in pilot_menu_buttons.size():
		var outline=Panel.new()
		outline.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var style=box(Color.TRANSPARENT,PILOT_COLORS[i])
		style.set_border_width_all(2)
		outline.add_theme_stylebox_override("panel",style)
		var rows: Array = pilot_menu_buttons[i]
		var parent: Node = ui if rows.is_empty() else rows[0].get_parent()
		parent.add_child(outline)
		pilot_menu_outlines.append(outline)
		select_pilot_row(i,0)

func select_pilot_row(pilot,step):
	var rows=pilot_menu_buttons[pilot]
	var outline=pilot_menu_outlines[pilot]
	outline.hide()
	if rows.is_empty(): return
	var row=clampi(pilot_menu_cursor[pilot],0,rows.size()-1)+step
	for offset in rows.size():
		var index=posmod(row+offset*(-1 if step<0 else 1),rows.size())
		var selected=rows[index]
		if selected.disabled: continue
		pilot_menu_cursor[pilot]=index
		outline.position=selected.position
		outline.size=selected.size
		outline.show()
		break

func difficulty_screen(count):
	state="difficulty"
	difficulty_crew=count
	var destination := selected_destination()
	if online.mode==online.HOST: online.set_destination(destination)
	var map_name: String = destination.map
	var danger: int = destination.danger
	var fixed_map := selected_mode in ["Daily Flight","Seeded Flight","Bounty Board",ChallengeCards.MODE]
	var fixed_danger := selected_mode in ["Daily Flight","Seeded Flight",ChallengeCards.MODE]
	var warden_choice := selected_mode not in ["Bounty Board","Test Range"]
	var stage_tint: Color = StageLayout.STAGES[map_name][1]
	draw_menu_background(.88)
	caption("Flight setup",Vector2(53,48),54)
	var briefing := "Eight 22-second waves, then the Warden." if selected_mode=="Quick Flight" else "Choose a stage and danger for your crew."
	if selected_mode==ChallengeCards.MODE:
		var card: Dictionary=ChallengeCards.CARDS[selected_challenge]
		briefing=localized(card.title)+"  /  "+challenge_goal_label(card)
	caption(briefing,Vector2(56,120),18,MUTED)
	menu_card(Rect2(56,168,470,384),stage_tint)
	menu_card(Rect2(546,168,550,384),GOLD)
	var danger_control: Button
	if selected_mode==ChallengeCards.MODE:
		var rental: Array=ChallengeCards.config(selected_challenge).loadouts[0]
		var rental_labels := ["Hull", "Path", "Secondary"]
		caption("Fixed rental loadout",Vector2(562,188),24,GOLD)
		for slot in rental.size():
			var y := 235+slot*66
			caption(rental_labels[slot],Vector2(562,y),14,MUTED)
			caption(rental[slot],Vector2(562,y+21),21,WHITE)
		caption("Solo / Danger 0 / Eight waves",Vector2(562,448),16,GOLD)
	else:
		for i in DANGERS.size():
			var danger_name := localized("Danger %d  /  %s")%[i,localized(DANGERS[i][0])] if i<6 else localized("Nightmare")
			var control: Button = button(danger_name,Vector2(562,185+i*37),518,select_danger.bind(i),i==danger)
			var unlock_hint=localized("\nUnlocked from the start.")
			if i==6: unlock_hint=localized("\nWin 10 unique Danger 5 hull/map combinations.")
			elif i>0: unlock_hint=localized("\nWin Danger %d to unlock.")%(i-1)
			control.tooltip_text=localized(DANGERS[i][1])+unlock_hint
			control.disabled=not danger_unlocked(i) or fixed_danger
			if not danger_unlocked(i): control.text+=localized("  /  LOCKED")
			control.size.y=32
		danger_control = buttons[danger]
		wrapped_caption("Matched to this flight format." if fixed_danger else DANGERS[danger][1],
			Vector2(563,448),515,15,GOLD)
	var preview_texture := map_backdrop(map_name)
	if selected_mode=="Boss Circuit":
		caption("CHOOSE A CIRCUIT",Vector2(73,180),17,stage_tint)
		for idx in FlightModes.CIRCUIT_NAMES.size():
			var route_button: Button=button(FlightModes.CIRCUIT_NAMES[idx],Vector2(72+idx*148,211),140,pick_circuit.bind(idx),idx==selected_circuit)
			route_button.set_meta("circuit_card",idx)
		var lineup: Array=FlightModes.circuit_lineup(selected_circuit)
		for j in 4:
			var kind: String=lineup[j]
			caption("%02d   %s"%[j+1,localized(FlightModes.CIRCUIT_BOSS_NAMES[kind])],Vector2(76+(j%2)*218,268+floori(j/2.0)*33),17,WHITE,false)
		wrapped_caption(FlightModes.circuit_tell(lineup[0]),Vector2(76,337),420,14,stage_tint)
	elif preview_texture:
		var preview=TextureRect.new()
		preview.texture=preview_texture
		preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.position=Vector2(70,183)
		preview.size=Vector2(442,190)
		preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.add_child(preview)
	var previous: Button
	var following: Button
	if fixed_map:
		caption(map_name,Vector2(72,387),23,stage_tint)
		caption("Matched to this flight format.",Vector2(72,468),14,stage_tint)
	else:
		previous=button("‹",Vector2(72,388),48,cycle_map.bind(-1))
		following=button("›",Vector2(462,388),48,cycle_map.bind(1))
		previous.tooltip_text=localized("Previous stage")
		following.tooltip_text=localized("Next stage")
		for control in [previous,following]:
			control.alignment=HORIZONTAL_ALIGNMENT_CENTER
			control.add_theme_font_size_override("font_size",23)
		caption(map_name,Vector2(133,385),23,stage_tint)
		var stage_index: Label = caption("%02d / %02d"%[available_maps().find(map_name)+1,available_maps().size()],Vector2(374,400),14,MUTED)
		stage_index.size.x=74
		stage_index.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	wrapped_caption(StageLayout.STAGES[map_name][0],Vector2(72,433 if not fixed_map else 423),430,15,MUTED)
	caption(localized("Nightmare: %d / 10")%mini(10,nightmare_progress()),Vector2(72,479),15,GOLD)
	caption("Unique hull/map wins",Vector2(244,479),14,MUTED)
	var cleared_hulls: PackedStringArray = []
	for character in CREW:
		if danger5_clears.get(character+"|"+map_name,false): cleared_hulls.append(localized(character))
	var clears := localized("Danger 5 clears here  /  %s") % (
		localized("None yet") if cleared_hulls.is_empty() else ", ".join(cleared_hulls))
	caption(clears,Vector2(72,506),14,stage_tint,false,425)
	if warden_choice:
		var remix: Button = button(REMIX_OPTIONS[selected_remix],Vector2(562,499),250,cycle_remix)
		remix.disabled=fixed_map
		remix.tooltip_text=localized("Choose the attack pattern the Warden opens with.")
		remix.set_meta("setup_remix",true)
	var format: Button = button(selected_mode,Vector2(830 if warden_choice else 562,499),250,mode_screen.bind(count,true))
	format.tooltip_text=localized("Choose the flight format.")
	button("Back to cards" if selected_mode==ChallengeCards.MODE else ("Back to lobby" if online.mode==online.HOST else "Back to crew"),
		Vector2(56,572),240,back_from_difficulty)
	var launch_button: Button = button("Launch Nightmare" if danger==6 else localized("Launch Danger %d")%danger,
		Vector2(546,572),504 if polish_nightmare else 550,request_launch.bind(count),true)
	launch_button.set_meta("launch_flight",true)
	if online.mode==online.HOST:
		launch_button.set_meta("online_launch",true)
		set_host_launch_status(launch_button)
	setup_spatial_menu()
	if fixed_danger:
		if launch_button.disabled: format.grab_focus()
		else: launch_button.grab_focus()
	else: danger_control.grab_focus()
	if previous:
		previous.set_meta("stage_step",-1)
		following.set_meta("stage_step",1)
	format.set_meta("setup_format",true)

func pick_circuit(index: int):
	if state!="difficulty" or selected_mode!="Boss Circuit" or index<0 or index>=FlightModes.CIRCUIT_NAMES.size(): return
	selected_circuit=index
	cue("select",-15)
	difficulty_screen(difficulty_crew)
	focus_menu_control("circuit_card",index)

func mode_screen(count: int, from_difficulty: bool):
	state="modes"
	difficulty_crew=count
	mode_back_to_difficulty=from_difficulty
	draw_menu_background(.94)
	caption("Flight modes",Vector2(53,40),50)
	caption("Choose a run format or enter a shared flight code.",Vector2(56,110),18,MUTED)
	var row := 0
	var selected_format_button: Button
	for format in FlightModes.FORMATS:
		if format in ["Seeded Flight",ChallengeCards.MODE]: continue
		var position := Vector2(56+(row%2)*531,151+floorf(row*.5)*66)
		var label := localized(format)
		if format=="Bounty Board": label+=" · "+localized(FlightModes.BOUNTIES[selected_bounty][0])
		var control: Button = button(label,position,512,pick_mode.bind(format),selected_mode==format)
		control.disabled=online.mode==online.HOST and format=="Test Range"
		var description: String = "Practice is available in local play." if control.disabled else FlightModes.FORMATS[format][2]
		control.tooltip_text=localized(description)
		wrapped_caption(description,position+Vector2(2,39),508,14,MUTED)
		if selected_mode==format: selected_format_button=control
		row+=1
	var code := LineEdit.new()
	code.placeholder_text=localized("Paste a Nightwake flight code")
	code.position=Vector2(56,494)
	code.size=Vector2(512,39)
	code.max_length=512
	code.add_theme_stylebox_override("normal",box(INK,Color("#405069")))
	code.add_theme_font_size_override("font_size",16)
	ui.add_child(code)
	if polish_nightmare: PolishNightmare.translate_popup(code.get_menu())
	var feedback: Label = caption("",Vector2(58,538),15,ROSE)
	code.text_submitted.connect(func(_value): use_seed_code(code,feedback))
	code.text_changed.connect(func(_value): feedback.text="")
	button("Load shared flight",Vector2(585,494),245,use_seed_code.bind(code,feedback))
	var bounty: Button = button("Next bounty",Vector2(845,494),251,cycle_bounty)
	bounty.set_meta("next_bounty",true)
	button("Back",Vector2(56,580),270,leave_modes)
	var cards_button: Button=button(ChallengeCards.MODE,Vector2(342,580),270,challenge_screen)
	cards_button.set_meta("challenge_cards",true)
	cards_button.disabled=online.mode==online.HOST
	cards_button.tooltip_text=localized("Challenge Cards are for local solo play.")
	setup_spatial_menu([code])
	if selected_format_button and not selected_format_button.disabled: selected_format_button.grab_focus()

func challenge_screen():
	if online.mode==online.HOST: return
	state="challenge_cards"
	draw_menu_background(.94)
	caption(ChallengeCards.MODE,Vector2(53,40),50)
	caption("Fixed solo routes. Eight short waves, then the Warden.",Vector2(56,110),18,MUTED)
	var row := 0
	for key in ChallengeCards.CARDS:
		var card: Dictionary=ChallengeCards.CARDS[key]
		var y := 143+61*row
		menu_card(Rect2(56,y,1040,60),ICE)
		var choose: Button=button(card.title,Vector2(76,y+3),324,pick_challenge.bind(key),selected_challenge==key)
		choose.set_meta("challenge_card",key)
		caption(localized("%s  /  %s")%[localized(card.map), "  /  ".join(card.loadout)],Vector2(77,y+42),14,MUTED,false)
		var goal := challenge_goal_label(card)
		caption(goal,Vector2(665,y+8),18,GOLD,false)
		var card_best := ChallengeCards.best_score(settings_path,key)
		caption(localized("Card best: %d")%card_best if card_best>=0 else localized("No card record yet"),Vector2(665,y+36),16,MUTED,false)
		row+=1
	button("Back",Vector2(56,580),270,leave_challenge_cards)
	setup_spatial_menu()
	if not selected_challenge.is_empty(): focus_menu_control("challenge_card",selected_challenge)

func leave_challenge_cards():
	mode_screen(difficulty_crew,mode_back_to_difficulty)
	focus_menu_control("challenge_cards",true)

func pick_challenge(key: String):
	if online.mode==online.HOST or not ChallengeCards.CARDS.has(key): return
	selected_challenge=key
	var start:=ChallengeCards.config(key)
	selected_map=start.map
	selected_danger=start.danger
	selected_remix=start.remix
	difficulty_crew=1
	pick_mode(ChallengeCards.MODE)

func leave_modes():
	if mode_back_to_difficulty:
		difficulty_screen(difficulty_crew)
		focus_menu_control("setup_format",true)
	else: hangar()

func cycle_bounty():
	selected_bounty=(selected_bounty+1)%FlightModes.BOUNTIES.size()
	mode_screen(difficulty_crew,mode_back_to_difficulty)
	focus_menu_control("next_bounty",true)

func use_seed_code(input: LineEdit, feedback: Label):
	var parsed := FlightModes.parse_code(input.text,MAPS+Collection.MAPS,CREW,PATHS,HARDPOINTS)
	var error := ""
	if parsed.is_empty():
		error="Enter a valid Nightwake flight code."
	elif not danger_unlocked(parsed.danger):
		error="Unlock the danger in this flight code first."
	elif online.mode==online.HOST and parsed.loadouts.size()!=online.guests.size()+1:
		error="Choose a flight code that matches your crew size."
	if not error.is_empty():
		feedback.text=localized(error)
		input.grab_focus()
		input.edit()
		input.select_all()
		return
	seed_source=parsed
	selected_map=parsed.map
	selected_danger=parsed.danger
	selected_remix=parsed.remix
	difficulty_crew=parsed.loadouts.size()
	pick_mode("Seeded Flight")

func pick_mode(format: String):
	var leaving_fixed:bool=selected_mode in LoadoutLocker.FIXED and format not in LoadoutLocker.FIXED
	selected_mode=format
	if leaving_fixed:locker.restore()
	if format=="Daily Flight":
		var daily := daily_config()
		selected_map=daily.map
		selected_danger=daily.danger
		selected_remix=daily.remix
		draft_seed=daily.seed
		draft_pool=daily.loadout
	elif format=="Draft Flight":
		draft_seed=rng.randi()
		draft_pool=FlightModes.draft(draft_seed,cart_hulls(),PATHS.keys(),HARDPOINTS.keys())
	elif format=="Bounty Board":
		selected_map=FlightModes.BOUNTIES[selected_bounty][4]
	else:
		draft_pool=[]
	if format in ["Daily Flight","Draft Flight"]:
		for i in MAX_LOCAL_PILOTS:
			set_local_hull(i,draft_choice(local_hull(i),0,i))
			tracks[i]=draft_choice(tracks[i],1,i)
			hardpoints[i]=draft_choice(hardpoints[i],2,i)
	if format in ["Seeded Flight",ChallengeCards.MODE] or (mode_back_to_difficulty and (online.mode==online.HOST or format not in ["Draft Flight","Daily Flight"])):
		difficulty_screen(difficulty_crew)
	else:
		crew_screen(difficulty_crew)

func daily_config() -> Dictionary:
	return FlightModes.daily(Time.get_date_string_from_system(true),MAPS,["Scout","Anvil","Needle","Moth"],PATHS.keys(),HARDPOINTS.keys())

func selected_destination() -> Dictionary:
	var destination := {"map": selected_map, "danger": selected_danger, "mode": selected_mode}
	match selected_mode:
		"Daily Flight":
			var daily := daily_config()
			destination.map=daily.map
			destination.danger=daily.danger
		"Seeded Flight":
			destination.map=seed_source.get("map",selected_map)
			destination.danger=seed_source.get("danger",selected_danger)
		ChallengeCards.MODE:
			var card := ChallengeCards.config(selected_challenge)
			destination.map=card.map
			destination.danger=card.danger
		"Boss Circuit": destination.circuit=selected_circuit
		"Bounty Board": destination.map=FlightModes.BOUNTIES[selected_bounty][4]
	return destination

func uses_draft() -> bool:
	return selected_mode in ["Draft Flight","Daily Flight"] and not draft_pool.is_empty()

func draft_choice(value: String, category: int, pilot: int) -> String:
	if not uses_draft(): return value
	var options: Array = draft_pool[category]
	return value if value in options else options[pilot%options.size()]

func lock_launch_configuration():
	run_seed=rng.randi()
	if run_mode=="Daily Flight":
		var daily := daily_config()
		run_seed=daily.seed
		run_remix=daily.remix
		draft_pool=daily.loadout
	elif run_mode=="Draft Flight":
		run_seed=draft_seed
	elif run_mode==ChallengeCards.MODE:
		var card:=ChallengeCards.config(run_challenge)
		run_seed=card.seed
		run_remix=card.remix
	elif run_mode=="Seeded Flight":
		run_seed=seed_source.seed
		run_remix=seed_source.remix
	rng.seed=run_seed

func share_flight():
	if launch_loadouts.is_empty(): return
	DisplayServer.clipboard_set(FlightModes.share_code(run_seed,run_map,run_danger,run_remix,launch_loadouts))
	cue("select",-14)
	if state=="results":
		for control in buttons:
			if control.has_meta("share_flight"):
				control.text=localized("Flight code copied")
				break

func supported_share() -> bool:
	return run_mode in ["Standard","Seeded Flight","Daily Flight","Draft Flight"] and not launch_loadouts.is_empty()

func cycle_map(step := 1):
	if selected_mode in ["Daily Flight","Seeded Flight","Bounty Board",ChallengeCards.MODE]: return
	var choices := available_maps()
	selected_map=choices[posmod(choices.find(selected_map)+step,choices.size())]
	save_settings()
	difficulty_screen(difficulty_crew)
	focus_menu_control("stage_step",step)

func cycle_remix():
	if selected_mode in ["Daily Flight","Seeded Flight","Bounty Board",ChallengeCards.MODE]: return
	selected_remix=(selected_remix+1)%REMIX_OPTIONS.size()
	save_settings()
	difficulty_screen(difficulty_crew)
	focus_menu_control("setup_remix",true)

func select_danger(value):
	if selected_mode in ["Daily Flight","Seeded Flight",ChallengeCards.MODE] or not danger_unlocked(value): return
	selected_danger=clampi(value,0,DANGERS.size()-1)
	save_settings()
	difficulty_screen(difficulty_crew)

func cycle_hardpoint(index,count):
	var names=draft_pool[2] if uses_draft() else HARDPOINTS.keys()
	hardpoints[index]=names[(names.find(hardpoints[index])+1)%names.size()]
	locker.remember(index)
	refresh_crew_choice(index,count,2)

func cycle_track(index,count):
	var names=draft_pool[1] if uses_draft() else PATHS.keys()
	tracks[index]=names[(names.find(tracks[index])+1)%names.size()]
	locker.remember(index)
	refresh_crew_choice(index,count,1)

func available_maps() -> Array:
	var choices := MAPS.duplicate()
	for map_name in Collection.MAPS:
		if archive.has_unlock("map",map_name): choices.append(map_name)
	return choices

func cart_hulls() -> Array:
	var names := CREW.keys()
	for hull_name in Collection.RIGS:
		if not archive.has_unlock("hull",hull_name): names.erase(hull_name)
	return names

func earned_gear() -> Array:
	return Collection.GOODS.keys().filter(func(key): return archive.has_unlock("item",key))

func next_rig(current):
	var names=draft_pool[0].duplicate() if uses_draft() else cart_hulls()
	if best<750 and not uses_draft(): names.erase("Interceptor")
	return names[(names.find(current)+1)%names.size()]

func local_hull(pilot: int) -> String:
	match pilot:
		0: return rig
		1: return wing_rig
		_: return extra_rigs[pilot-2]

func set_local_hull(pilot: int, hull: String):
	match pilot:
		0: rig=hull
		1: wing_rig=hull
		_: extra_rigs[pilot-2]=hull

func cycle_crew(index,count):
	set_local_hull(index,next_rig(local_hull(index)))
	locker.remember(index)
	save_settings()
	refresh_crew_choice(index,count,0)

func refresh_crew_choice(pilot,count,row):
	if count>1: crew_cursor[pilot]=row
	crew_screen(count,false)
	if count==1: buttons[row].grab_focus()

func guide():
	state="guide"
	draw_menu_background(.85)
	caption("Flight controls",Vector2(53,48),54)
	menu_card(Rect2(56,136,432,416),ICE)
	menu_card(Rect2(508,136,588,416),GOLD)
	caption("Inputs",Vector2(76,156),21,ICE)
	caption("Combat and salvage",Vector2(528,156),21,GOLD)
	var input_rows:=VBoxContainer.new()
	input_rows.position=Vector2(76,185)
	input_rows.size.x=392
	input_rows.mouse_filter=Control.MOUSE_FILTER_IGNORE
	input_rows.add_theme_constant_override("separation",0)
	input_rows.set_meta("guide_input_rows",true)
	ui.add_child(input_rows)
	guide_inputs(input_rows,"keyboard","Keyboard",[
		"P1: WASD + Space  |  P2/solo: Arrows + Enter",
		"Brake / Beacon / Cannon / Ping:",
		"P1: Q E F G  |  P2: Comma, Period, Slash, 0"])
	guide_inputs(input_rows,"standard_pad","Xbox / PlayStation",[
		"Fly: Left stick  |  Aim & fire rail: Right stick",
		"Dash: A / Cross  |  Pause: Menu / Options",
		"Brake: B / Circle  |  Beacon: X / Square",
		"Cannon: RB / R1  |  Ping: Y / Triangle"])
	guide_inputs(input_rows,"nes","Switch NES controller",[
		"Fly: D-pad  |  Dash: A  |  Pause: Start",
		"Hold Select: A Cannon / B Beacon / Start Ping"])
	guide_inputs(input_rows,"touch","Touch",["Drag to fly. Tap Dash, or open Tools for actions."])
	guide_input_line(input_rows,"Esc: Pause  |  F11: Fullscreen",MUTED,13)
	guide_input_line(input_rows,"F8 / pad Back / NES Select: Save replay",MUTED,13)
	var combat="Hold the right stick to aim and fire the rail.\nAuto Aim leads enemies in clear lanes, then looks for ore.\nWith Auto Aim off, keyboard movement and the NES D-pad aim and fire the rail.\nBreak gold ore and fly close to collect scrap for the Exchange.\nStay near a downed pilot for two seconds to revive them."
	var combat_text=wrapped_caption(combat,Vector2(528,200),548,16,WHITE)
	combat_text.add_theme_constant_override("line_spacing",1)
	wrapped_caption("Pick up green repair caches mid-wave or patch your hull at the Exchange.",Vector2(528,438),548,16,REPAIR_TINT)
	wrapped_caption("Complete optional flight contracts for extra scrap at the next dock.",Vector2(528,492),548,16,ICE)
	wrapped_caption("Block a shot during your dash to recover 30% of its charge.",Vector2(528,395),548,16,GOLD)
	button("Return to hangar",Vector2(56,570),345,hangar,true)

func guide_inputs(rows: VBoxContainer, id: String, heading: String, hints: Array[String]):
	guide_input_line(rows,heading,ICE,15)
	for hint in hints:
		var line := guide_input_line(rows,hint,WHITE,14)
		line.set_meta("guide_inputs",id)

func guide_input_line(rows: VBoxContainer, content: String, tint: Color, font_size: int) -> Label:
	var line := Label.new()
	line.text=localized(content)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("font_size",font_size)
	line.add_theme_color_override("font_color",tint)
	rows.add_child(line)
	return line

const ControllerAxisTest = preload("res://scripts/controller_axis_test.gd")
var settings_pad_status: Label
var controller_axis_test: ControllerAxisTest

func options():
	state="options"
	clear_ui()
	caption("Settings",Vector2(53,51),54)
	menu_card(Rect2(56,141,436,419),ICE)
	button(localized("Sound effects     ")+localized("On" if sound else "Off"),Vector2(76,161),396,toggle.bind("sound"))
	button(localized("Synth score          ")+localized("On" if music else "Off"),Vector2(76,211),396,toggle.bind("music"))
	button(localized("Reduced motion    ")+localized("On" if reduced_motion else "Off"),Vector2(76,261),396,toggle.bind("motion"))
	button(localized("Auto Aim     ")+localized("On" if auto_aim else "Off"),Vector2(76,311),396,toggle.bind("auto_aim"))
	wrapped_caption("When off, aim and fire with the right stick, movement keys, or touch.",Vector2(79,355),388,15,MUTED)
	button(localized("Starting rig     ")+localized(rig),Vector2(76,409),396,cycle_rig)
	wrapped_caption(CREW[rig][8],Vector2(79,452),388,15,MUTED)
	button(localized("Fullscreen     ")+localized("On" if fullscreen else "Off"),Vector2(76,501),396,toggle_fullscreen.bind(true))
	button("Return to hangar",Vector2(56,578),345,hangar,true)
	menu_card(Rect2(513,141,568,461),GOLD)
	var keys := ["hazard_shapes","hud_layout","ghost","radio","touch_joystick"]
	var labels := ["Hazard shapes","HUD layout","Personal best ghost","Pilot radio","Virtual joystick"]
	var values := ["On" if hazard_shapes else "Off",HUD_LAYOUTS[hud_layout],"On" if ghost_enabled else "Off",
		"On" if radio_enabled else "Off","On" if touch_joystick_enabled else "Off"]
	for i in keys.size():
		button(localized(labels[i])+"     "+localized(values[i]),
			Vector2(535,161+52*i),524,toggle_secondary_setting.bind(keys[i],buttons.size()))
	var can_connect_nes := OS.has_feature("web") and JavaScriptBridge.get_interface("NightwakeNES")!=null
	var touch_drag_setting: Button=button(localized("Touch drag")+"     "+localized("Short" if touch_short_drag else "Normal"),
		Vector2(535,421),264 if can_connect_nes else 524,toggle_secondary_setting.bind("touch_short_drag",buttons.size()))
	touch_drag_setting.set_meta("touch_short_drag",true)
	touch_drag_setting.tooltip_text=localized("Short reaches full speed with less thumb travel. Keyboard and controller steering are unchanged.")
	wrapped_caption("Drag to steer. Local co-op: P1/P2 lower, P3/P4 upper.",Vector2(538,467),518,15,MUTED)
	if can_connect_nes:
		var connect_nes: Button = button("Connect NES controller",Vector2(813,421),246,request_web_nes)
		connect_nes.tooltip_text="Pair the NES controller over Bluetooth first, then give the browser access."
	button(localized("VHS and CRT display")+"     "+localized("On" if tape_display_enabled else "Off"),
		Vector2(535,497),524,toggle_secondary_setting.bind("tape_display",buttons.size()))
	button(localized("Tape music effects")+"     "+localized("On" if audio.tape_enabled else "Off"),
		Vector2(535,547),524,toggle_secondary_setting.bind("tape_music",buttons.size()))
	var tap_setting: Button=button(localized("P2 arrow taps")+"     "+localized("Long" if couch_arrow_long else "Normal"),
		Vector2(407,75),327,toggle_secondary_setting.bind("couch_arrow_long",buttons.size()))
	tap_setting.set_meta("couch_arrow_long",true)
	tap_setting.tooltip_text=localized("Long makes quick arrow taps steer Pilot 2 farther in local co-op. Held keys are unchanged.")
	var tester: Button=button("Test controller sticks",Vector2(754,75),327,open_controller_axis_test)
	tester.set_meta("controller_axis_test",true)
	setup_spatial_menu()
	settings_pad_status=caption("",Vector2(426,608),14,MUTED,false)
	settings_pad_status.size.x=656
	settings_pad_status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	settings_pad_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	refresh_settings_pad_status()

func settings_controller_text(connected: PackedInt32Array, last_device: int, device_name: String) -> String:
	if connected.is_empty():
		return localized("No controller detected. Connect or pair one, then try the D-pad.")
	if last_device not in connected:
		var count := "1 controller detected" if connected.size()==1 else "%d controllers detected"
		return (localized(count)%connected.size() if connected.size()>1 else localized(count)) + "  /  " + localized("Try the D-pad")
	var used := device_name.strip_edges().replace("
"," ").replace("
"," ")
	if used.is_empty(): used=localized("Controller %d")%(connected.find(last_device)+1)
	return localized("Controller input: %s")%used

func refresh_settings_pad_status():
	if state!="options" or not is_instance_valid(settings_pad_status): return
	settings_pad_status.text=settings_controller_text(Input.get_connected_joypads(),menu_pad_device,
		Input.get_joy_name(menu_pad_device) if menu_pad_device>=0 else "")

func open_controller_axis_test():
	state="controller_axis_test"
	draw_menu_background(.9)
	caption("Test controller sticks",Vector2(54,55),48)
	caption("Move either stick or squeeze a trigger. No controller settings are changed.",Vector2(56,128),18,MUTED)
	menu_card(Rect2(56,188,1040,306),ICE)
	controller_axis_test=ControllerAxisTest.new()
	controller_axis_test.position=Vector2(56,245)
	controller_axis_test.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(controller_axis_test)
	if menu_pad_device in Input.get_connected_joypads():
		var initial:=PackedFloat32Array()
		for axis in ControllerAxisTest.AXES: initial.append(Input.get_joy_axis(menu_pad_device,axis))
		controller_axis_test.select_pad(menu_pad_device,initial)
	caption("Left stick",Vector2(204,205),19,ICE)
	caption("Right stick",Vector2(545,205),19,ICE)
	caption("Left trigger",Vector2(800,271),18,ICE)
	caption("Right trigger",Vector2(800,372),18,ICE)
	button("Back to Settings",Vector2(56,550),345,close_controller_axis_test,true)
	button("Reset peaks",Vector2(751,550),345,controller_axis_test.reset_peaks)
	caption("B / Circle or Esc: Back   /   Y / Triangle: Reset peaks",Vector2(56,601),16,MUTED)

func close_controller_axis_test():
	var tested_device := controller_axis_test.device
	controller_axis_test=null
	# Release the ordinary navigation latch so the next deliberate movement works.
	menu_stick_held.erase(tested_device)
	options()
	focus_menu_control("controller_axis_test",true)

func request_web_nes():
	var control := get_viewport().gui_get_focus_owner() as Button
	web_nes_status_callback=JavaScriptBridge.create_callback(func(args):
		if is_instance_valid(control): control.text=localized(str(args[0]))
	)
	JavaScriptBridge.get_interface("NightwakeNES").request(web_nes_status_callback)

func toggle_secondary_setting(key: String, index: int):
	match key:
		"hazard_shapes": hazard_shapes=not hazard_shapes
		"hud_layout": hud_layout=(hud_layout+1)%HUD_LAYOUTS.size()
		"ghost": ghost_enabled=not ghost_enabled
		"radio": radio_enabled=not radio_enabled
		"touch_joystick": touch_joystick_enabled=not touch_joystick_enabled
		"touch_short_drag": touch_short_drag=not touch_short_drag
		"tape_display":
			tape_display_enabled = not tape_display_enabled
			apply_tape_display()
		"tape_music": audio.tape_enabled = not audio.tape_enabled
		"couch_arrow_long": couch_arrow_long=not couch_arrow_long
	save_settings()
	options()
	buttons[index].grab_focus()

func toggle_fullscreen(focus_control := false):
	fullscreen=not fullscreen
	get_window().mode=Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	save_settings()
	if state=="options":
		var selected=buttons.find(get_viewport().gui_get_focus_owner())
		options()
		if focus_control: buttons[5].grab_focus()
		elif selected>=0: buttons[selected].grab_focus()

func cycle_rig():
	rig=next_rig(rig)
	locker.remember(0)
	save_settings()
	options()
	buttons[4].grab_focus()

func toggle(key, from_pause:=false):
	var idx=0
	if key=="sound":
		sound=not sound
		if not sound: audio.stop_effects()
	if key=="music":
		music=not music
		if not music: audio.stop_music()
		idx=1
	if key=="motion":
		reduced_motion=not reduced_motion
		apply_tape_display()
		idx=2
	if key=="auto_aim":
		auto_aim=not auto_aim
		idx=3
	save_settings()
	if from_pause:
		pause_guide()
	else:
		options()
	buttons[idx].grab_focus()

func draw_menu_background(opacity=.91):
	clear_ui()
	var scrim=ColorRect.new()
	scrim.size=SIZE
	scrim.color=Color(.07,.027,.054,.82) if polish_nightmare else Color(.025,.036,.08,opacity)
	scrim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(scrim)
	if polish_nightmare:
		scrim.draw.connect(func():
			PolishNightmare.draw_flag(scrim,Rect2(1036,32,80,50))
			PolishNightmare.draw_flag(scrim,Rect2(1068,596,48,30))
		)

func panel(title,subtitle,translate_title := true,far_side := false) -> Label:
	draw_menu_background()
	if far_side: menu_parent=far_side_menu(SIZE*.5)
	caption("NIGHTWAKE   /   FLIGHT DECK",Vector2(250,93),14,ICE)
	var heading: Label = caption(title,Vector2(247,131),52,WHITE,translate_title)
	caption(subtitle,Vector2(250,215),18,MUTED)
	panel_y=272
	return heading

func action(s,callback):
	button(s,Vector2(250,panel_y),650,callback,buttons.is_empty())
	panel_y+=52

func request_launch(count: int):
	if selected_mode=="Test Range" or FlightSave.read(settings_path,online.mode==online.HOST).is_empty():
		launch(count)
		return
	panel("Replace the saved flight?","Starting a new flight replaces the existing save for this mode.")
	cancel_confirmation=difficulty_screen.bind(count)
	action("Back to difficulty",cancel_confirmation)
	action("Start new flight",launch.bind(count))

func launch_again():
	selected_mode=run_mode
	selected_challenge=run_challenge
	selected_map=run_map
	selected_remix=run_remix
	selected_danger=run_danger
	selected_bounty=run_bounty
	selected_circuit=run_circuit
	if run_mode=="Seeded Flight":
		seed_source={"seed":run_seed,"map":run_map,"danger":run_danger,"remix":run_remix,"loadouts":launch_loadouts.duplicate(true)}
	if run_mode=="Draft Flight": draft_seed=run_seed
	for slot in (1 if online.running else squad):
		set_local_hull(slot,pilots[slot].rig)
		tracks[slot]=pilots[slot].track
		hardpoints[slot]=pilots[slot].hardpoint
	save_settings()
	launch(squad,true)

func launch(count,preserve_pads=false):
	if selected_mode==ChallengeCards.MODE:
		if online.mode==online.HOST or not ChallengeCards.CARDS.has(selected_challenge): return
		count=1
	var destination := selected_destination()
	if not danger_unlocked(destination.danger): return
	var online_run=online.mode==online.HOST
	if online_run and not online_can_launch():
		online_menu.show()
		return
	run_crew=online.crew_profiles() if online_run else []
	if online_run:
		count=run_crew.size()+1
		if selected_mode=="Seeded Flight" and seed_source.get("loadouts",[]).size()!=count:
			online.note=localized("Choose a flight code that matches your crew size.")
			online_menu.show()
			return
		flight_network.start(run_crew)
	run_danger=destination.danger
	run_map=destination.map
	run_remix=selected_remix
	run_mode=selected_mode
	run_card_token=Crypto.new().generate_random_bytes(16).hex_encode() if ship_card_run_allowed() else ""
	run_mission_day=Time.get_date_string_from_system(true) if not run_card_token.is_empty() else ""
	run_challenge=selected_challenge if run_mode==ChallengeCards.MODE else ""
	trials.fresh()
	run_bounty=selected_bounty
	run_circuit=selected_circuit if run_mode=="Boss Circuit" else 0
	circuit_splits=[]
	circuit_fight_start=-1.0
	endless_started=false
	circuit_step=0
	boss_started_at=-1.0
	boss_clear_seconds=-1.0
	queued_route=0
	run_route_pool=available_maps() if run_mode=="Route Map" else []
	lock_launch_configuration()
	launch_loadouts=[]
	encountered.clear()
	secret_key=false
	secret_encounter=false
	contract_pick=""
	last_call=false
	wave_delay=0
	crew_stash=0
	couriers_caught=0
	clean_contracts=0
	run_transmissions.clear()
	result_view={}
	result_recorded=false
	active_round=0
	round_event=""
	hazard_clock=4.0
	environment_warnings.clear()
	plan_events()
	squad=count
	dock_view=-1
	if online_run:
		assign_online_pad(0)
	elif preserve_pads:
		assign_local_pads(count,true)
	elif count==1 or state!="difficulty" or pilot_pads.size()!=count:
		assign_local_pads(count)
	clear_touch_sticks()
	active_pilot=0
	dock.clear()
	next_dock=wave_length()
	pressure_at=48
	repair_clock=0.0
	pilots.clear()
	swarm.clear()
	ore_deposits.clear()
	rounds.clear()
	threats.clear()
	salvage.clear()
	dust.clear()
	missiles.clear()
	rift_mines.clear()
	return_blades.clear()
	pilot_pings.clear()
	weapon_traces.clear()
	active_lamps.clear()
	chain=0
	chain_left=0
	best_chain=0
	contracts_cleared=0
	age=0
	score=0
	xp=0
	level=1
	spawn_timer=.5
	boss_arrived=false
	kills=0
	shake=0
	radio_left=0.0
	radio_line=""
	audio.stop_music()
	beat=0
	beat_timer=0
	for i in count:
		pilots.append({"p":ARENA_SIZE*.5+Vector2(48*i-24*(count-1),0),"a":-PI/2,"hp":5,"maxhp":5,"shield":1.4,"boost":0.0,"cool":0.0,"fire":.1,"rate":.46,"spread":1,"power":1,"blade":0,"pull":74,"revive":0.0,"color":PILOT_COLORS[i]})
		var remote: Dictionary = online.member(online.flight_peers[i]) if online_run and i>0 else {}
		var loadout: Array = remote.loadout if not remote.is_empty() else [local_hull(i),tracks[i],hardpoints[i]]
		var name_key: String = loadout[0]
		var build: String = loadout[1]
		var weapon: String = loadout[2]
		if run_mode=="Bounty Board":
			var preset: Array = FlightModes.BOUNTIES[run_bounty]
			name_key=preset[1]
			build=preset[2]
			weapon=preset[3]
		elif run_mode in ["Seeded Flight",ChallengeCards.MODE]:
			var config := ChallengeCards.config(run_challenge) if run_mode==ChallengeCards.MODE else seed_source
			var from_code: Array = config.loadouts[i]
			name_key=from_code[0]
			build=from_code[1]
			weapon=from_code[2]
		else:
			name_key=draft_choice(name_key,0,i)
			build=draft_choice(build,1,i)
			weapon=draft_choice(weapon,2,i)
		launch_loadouts.append([name_key,build,weapon])
		var stats=CREW[name_key]
		var q=pilots[i]
		q.merge({"rig":name_key,"hp":stats[0],"maxhp":stats[0],"reach":stats[1],"speed":stats[2],"rate":stats[3],"power":stats[4],"blade":stats[5],"pull":stats[6],"recovery":stats[7]},true)
		q.merge({"wallet":3,"fraction":0,"cargo":{},"modules":{},"links":{},"locked_items":[],"income":0,"track":build,"pierce":0})
		var preferences: Dictionary = remote.get("preferences",{})
		q.wishlist=(settings.get_value("exchange","wishlist_%d"%i,[]) if remote.is_empty() else preferences.get("wishlist",[])).duplicate()
		q.blueprints=archive.unlocked_blueprints() if remote.is_empty() else preferences.get("blueprints",[])
		q.collection_items=earned_gear() if remote.is_empty() else preferences.get("collection_items",[])
		if pets_allowed():
			q.unlocked_pets=archive.unlocked_pets() if remote.is_empty() else preferences.get("unlocked_pets",[])
			var pet: String = archive.equipped_pet(i) if remote.is_empty() else preferences.get("pet","")
			q.pet_owned=[]
			if pet in q.unlocked_pets:
				q.pet=pet
				q.pet_owned.append(pet)
		apply_ship_livery(q,i,not online_run)
		refresh_fittings(q)
		archive.assign_appearance(q,archive.appearance(i) if remote.is_empty() else preferences.get("appearance",{}))
		fit_module(q,PATHS[build][0])
		apply_ship_cards(q,i,preferences)
		q.hardpoint=weapon
		q.modules[q.hardpoint]=1
		q.secondary_clock=1.0+i*.3
	assign_flight_names()
	begin_round()
	state="flight"
	clear_ui()
	archive.start_flight(false)
	if run_mode=="Test Range":
		trials.remember()
		reset_training_targets()
	announce(("SECTOR 01    /    NIGHTMARE" if run_danger==6 else "SECTOR 01    /    DANGER %d"%run_danger) if run_mode=="Standard" else ("FREE PRACTICE   /   Pause for Flight Trials" if run_mode=="Test Range" else run_mode.to_upper()))
	cue("select")
	save_flight()
	flight_network.sync_phase()

func ship_card_run_allowed() -> bool:
	return run_mode in SHIP_CARD_MODES and ((run_crew.is_empty() and not online.running and online.mode==online.OFFLINE) or (not run_crew.is_empty() and online.running and online.mode==online.HOST))

func apply_ship_cards(pilot: Dictionary, seat: int, remote_preferences: Dictionary={}):
	# The launch snapshot is persisted with the pilot stats. Resuming must not
	# recalculate perks from the current binder or apply them a second time.
	if not ship_card_run_allowed() or ship_cards==null: return
	var binder: Dictionary={}
	if online.mode==online.HOST and seat>0:
		# The host trusts the selected cooperative peer's bounded equipped keys,
		# never numerical stats, currency, inventory, or another seat's profile.
		var remote_cards=remote_preferences.get("ship_cards",[])
		var remote_badges=remote_preferences.get("ship_card_badges",[])
		binder={"equipped":remote_cards if remote_cards is Array else [],"badge":remote_badges is Array and "founder" in remote_badges,"veteran_badge":remote_badges is Array and "veteran" in remote_badges}
	else: binder=ship_cards.snapshot(seat)
	var equipped: Array=binder.get("equipped",[])
	var applied: Array=[]
	for card in equipped:
		if not card is String or not ShipCards.CATALOG.has(card) or card in applied or applied.size()>=3: continue
		match card:
			"Scout": pilot.reach+=20
			"Anvil": pilot.maxhp+=1;pilot.hp+=1
			"Needle": pilot.speed+=10
			"Moth": pilot.pull+=20
			"Interceptor": pilot.rate*=.92
			"Firefly": pilot.recovery=maxf(.2,pilot.recovery-.20)
			"Bastion": pilot.dash_shield=pilot.get("dash_shield",0.0)+.20
		applied.append(card)
	pilot.ship_cards_equipped=applied
	pilot.ship_card_badge=binder.get("badge",false)
	if pilot.ship_card_badge: pilot.pull+=10
	pilot.ship_card_veteran_badge=binder.get("veteran_badge",false)
	if pilot.ship_card_veteran_badge: pilot.power+=.5

func card_mission_result(won: bool) -> Dictionary:
	var eligible:=ship_card_run_allowed() and not run_card_token.is_empty() and not run_mission_day.is_empty()
	var cleared: bool=eligible and won and boss_arrived and not swarm.any(func(e): return e.kind in ["warden","black_box"] and e.hp>0)
	var genuine_defeat: bool=eligible and not won and not pilots.is_empty() and not pilots.any(func(q): return q.hp>0)
	return {"eligible":eligible,"cleared":cleared,"genuine_defeat":genuine_defeat}

func award_flight_ship_cards(won: bool) -> Array:
	var earned: Array=[]
	if ship_cards==null or not card_mission_result(won).cleared: return earned
	# A completed ordinary flight is a shared victory. Every participating
	# local seat earns the card matching its flown hull, even if downed.
	# Host writes only its own profile; validated guest receipts own guest rewards.
	for seat in (1 if online.mode==online.HOST else pilots.size()):
		var hull: String=pilots[seat].rig
		if ShipCards.CATALOG.has(hull) and ship_cards.award(seat,run_card_token,hull):
			earned.append("P%d: %s"%[seat+1,hull])
	return earned

func assign_flight_names():
	if online.running:
		pilots[0].display_name=online.pilot_name
		for i in range(1,pilots.size()):
			pilots[i].display_name=online.member(online.flight_peers[i]).get("name","")
	else:
		for i in pilots.size():
			pilots[i].display_name=pilots[i].get("display_name",local_pilot_names[i])

func online_checkpoint():
	if online.mode!=online.HOST or not online.has_partner(): return {}
	var checkpoint=FlightSave.read(settings_path,true)
	return checkpoint if same_online_crew(checkpoint.get("crew",[])) else {}

func same_online_crew(crew: Array) -> bool:
	var connected: Array = online.crew_profiles()
	return not crew.is_empty() and crew.size()==connected.size() and crew.all(func(id): return id in connected)

func save_flight():
	var phase="flight" if state in ["pause","pause_help","manifest"] else state
	if phase not in ["flight","upgrade","shop"] or result_recorded: return false
	if online_pilot>0 or run_mode=="Test Range": return false
	checkpoint_clock=0.0
	return FlightSave.write(self,phase)

func suspend_flight():
	if not save_flight():
		caption("Flight could not be saved. Try again before leaving.",Vector2(56,570),16,ROSE)
		return
	if online.running: flight_network.to_lobby()
	else: hangar()

func restore_flight(checkpoint):
	var crew: Array = checkpoint.get("crew",[])
	if not crew.is_empty():
		if not online_can_launch() or not same_online_crew(crew): return
		flight_network.start(crew)
	else:
		online_pilot=-1
		assign_local_pads(checkpoint.squad)
	trials.fresh()
	FlightSave.restore(self,checkpoint)
	if not crew.is_empty(): assign_online_pad(0)
	assign_flight_names()
	dock_view=-1
	archive.start_flight(true)
	for number in run_transmissions: archive.collect_transmission(number)
	stage_sites=StageLayout.layout(run_map,ARENA_SIZE,active_round)
	if ChickenEvent.find(self).get("accepted",false): stage_sites.clear()
	barrier_age=-1.0
	for e in swarm:
		if e.kind!="warden": continue
		var max_hull=warden_max_hull()
		if e.maxhp!=max_hull:
			e.hp*=max_hull/float(e.maxhp)
			e.maxhp=max_hull
		if e.has("shift"): continue
		# Checkpoints from the old attack cycle resume at the same hull threshold.
		e.phase=warden_phase(e)
		e.shift=0.0
		e.warn=0.0
		e.timer=.65
		e.pattern=0
	run_crew=crew.duplicate()
	result_recorded=false
	active_pilot=0
	checkpoint_clock=0.0
	dock_cursor.resize(squad)
	dock_cursor.fill(0)
	match checkpoint.phase:
		"upgrade": show_upgrade()
		"shop": show_shop()
		"flight": resume()
	flight_network.sync_phase()

func available_menu_pads() -> Array[int]:
	var connected := Input.get_connected_joypads()
	if connected.has(menu_pad_device):
		connected.erase(menu_pad_device)
		connected.push_front(menu_pad_device)
	return connected

func assign_local_pads(count,preserve_pads=false):
	var connected := available_menu_pads()
	if not preserve_pads: pilot_pads.clear()
	var previous_count := pilot_pads.size()
	pilot_pads.resize(count)
	for i in mini(previous_count,count):
		connected.erase(pilot_pads[i])
	for i in count:
		if i>=previous_count or pilot_pads[i]<0:
			pilot_pads[i]=connected.pop_front() if not connected.is_empty() else -1

func assign_online_pad(index):
	var connected := available_menu_pads()
	online_pilot=index
	pilot_pads.resize(squad)
	pilot_pads.fill(-1)
	if not connected.is_empty(): pilot_pads[index]=connected[0]

func announce(s):
	announcement=s
	announcement_left=3.0

func radio(line: String):
	radio_line=line
	radio_left=3.2

func pause_run():
	if online.mode==online.GUEST and online.running:
		if state in ["pause","flight"]: online.send_pause(flight_network.revision)
	elif state=="pause":
		resume()
	elif state=="flight":
		show_pause()
		save_flight()
		flight_network.sync_phase()

func show_pause():
	state="pause"
	var status := "Flight paused. Your squad and the swarm are holding position."
	if run_mode==ChallengeCards.MODE:
		var card: Dictionary=ChallengeCards.CARDS[run_challenge]
		status=localized(card.title)+"  /  "+challenge_goal_status(false)
	panel("Holding orbit",status)
	action("Resume flight",pause_run)
	action("Cargo manifest",manifest)
	action("Controls & comfort",pause_guide)
	if archive.has_method("pause_save_button"): archive.call("pause_save_button")
	archive.pause_goal()
	var chicken := ChickenEvent.find(self)
	if not chicken.is_empty() and online.mode!=online.GUEST:
		if not chicken.accepted: action("Investigate chicken signal",chicken_menu_action.bind(true))
		if chicken.phase<13: action("Return to campaign",chicken_menu_action.bind(false))
		return
	if run_mode=="Test Range":
		action("Flight Trials",trials.menu)
		if trials.key!="": action("Restart "+trials.COURSES[trials.key],trials.request_start.bind(trials.key,show_pause))
		else: action("Reset practice targets",reset_training_targets.bind(true))
		action("Return to hangar",hangar)
		return
	if run_mode==ChallengeCards.MODE and not online.running:
		action("Retry card",confirm_card_retry)
		buttons.back().set_meta("challenge_retry",true)
	if online.mode!=online.GUEST:
		action("End this run",confirm_end_run.bind(show_pause))
		if endless_started: action("Cash out",finish.bind(true))

func chicken_menu_action(investigate: bool):
	var e := ChickenEvent.find(self)
	if e.is_empty() or online.mode==online.GUEST: return
	resume()
	if investigate: ChickenEvent.accept(self,e)
	else: ChickenEvent.leave(self,e,false)

func confirm_card_retry():
	if state!="pause" or run_mode!=ChallengeCards.MODE or online.running: return
	state="challenge_retry_confirm"
	panel("Retry this card?","Restarting replaces this attempt. Card records stay unchanged.")
	cancel_confirmation=show_pause
	action("Cancel",show_pause)
	buttons.back().set_meta("challenge_retry_cancel",true)
	action("Restart card",retry_challenge_card)
	buttons.back().set_meta("challenge_retry_accept",true)

func retry_challenge_card():
	if run_mode!=ChallengeCards.MODE or online.running or not ChallengeCards.CARDS.has(run_challenge): return
	if state not in ["results","challenge_retry_confirm"]: return
	selected_mode=ChallengeCards.MODE
	selected_challenge=run_challenge
	launch(1,true)

func confirm_end_run(return_to: Callable):
	panel("End this run?","Ending the run clears its saved flight.")
	cancel_confirmation=return_to
	action("Cancel",return_to)
	action("End this run",finish.bind(false))

func pause_guide():
	state="pause_help"
	var keys="WASD or arrows to fly  /  Space or Enter to dash" if online.running else "P1  WASD + Space     /     P2  Arrows + Enter"
	panel("Controls & comfort",localized(keys)+localized("\nPad  Left stick to fly  /  Right stick to aim  /  Cross (A) to dash"))
	action(localized("Sound effects     ")+localized("On" if sound else "Off"),toggle.bind("sound",true))
	action(localized("Synth score          ")+localized("On" if music else "Off"),toggle.bind("music",true))
	action(localized("Reduced motion    ")+localized("On" if reduced_motion else "Off"),toggle.bind("motion",true))
	action("Back to pause menu",back_to_pause)

func back_to_pause():
	active_pilot=maxi(0,online_pilot)
	show_pause()

func resume():
	state="flight"
	clear_ui()
	flight_network.sync_phase()

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if not is_node_ready(): return
		clear_touch_sticks()
		nes_select_held.clear()
		clear_couch_arrow_taps()
		if state=="ship_workshop": workshop.finish_pointer(false)
		if state=="flight" and not online.running:
			pause_run() # Pauses and immediately checkpoints the local flight.
		elif what==NOTIFICATION_APPLICATION_PAUSED and online.mode!=online.GUEST:
			# A suspended host may be evicted before its next autosave. Save in
			# place without pausing the whole lobby. Guests never write its slot.
			save_flight()
	elif what==NOTIFICATION_WM_CLOSE_REQUEST:
		save_flight()

func _input(event):
	if is_queued_for_deletion() or state=="versus": return
	if event is InputEventKey and state=="flight" and squad>1 and not online.running and MENU_ARROWS.has(event.keycode):
		track_couch_arrow(event)
	if state=="ship_workshop" and workshop.handle_editor_input(event):
		get_viewport().set_input_as_handled()
		return
	if state=="flight" and mobile_flight_buttons and event is InputEventScreenTouch:
		if handle_mobile_flight_button(event):
			get_viewport().set_input_as_handled()
			return
	if state=="flight" and touch_joystick_enabled:
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			handle_touch_joystick(event)
			get_viewport().set_input_as_handled()
			return
	if state=="controller_axis_test" and (event is InputEventJoypadMotion or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		if event is InputEventJoypadMotion: controller_axis_test.sample(event)
		elif event.pressed:
			var back_index := JOY_BUTTON_A if nes_pads.get(event.device,false) else JOY_BUTTON_B
			if event.button_index==back_index: close_controller_axis_test()
			elif event.button_index==JOY_BUTTON_Y: controller_axis_test.reset_peaks()
		return
	if event is InputEventJoypadMotion:
		if state!="flight": get_viewport().set_input_as_handled()
		if not nes_pads.has(event.device) and event.axis in [JOY_AXIS_LEFT_Y,JOY_AXIS_LEFT_X]:
			navigate_menu_stick(event)
		return
	if event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if nes_pads.has(event.device):
			handle_nes_pad_button(event.device,event.button_index,event.pressed)
		elif event.pressed and menu_pad_allowed(event.device):
			handle_pad_button(event.device,event.button_index)
		return
	if controller_keyboard!=null:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			close_controller_keyboard(false)
			get_viewport().set_input_as_handled()
		return
	if state=="crew" and event is InputEventKey and event.keycode!=KEY_F11:
		var field := get_viewport().gui_get_focus_owner() as LineEdit
		if field != null:
			if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
				finish_crew_name(field)
				get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and at_dock() and handle_dock_key(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and not pilot_menu_buttons.is_empty() and handle_pilot_menu_key(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and not spatial_menu.is_empty() and MENU_ARROWS.has(event.keycode):
		var focus := get_viewport().gui_get_focus_owner()
		if focus in spatial_menu and not (focus is LineEdit or focus is ItemList):
			if event.pressed: navigate_spatial_menu(MENU_ARROWS[event.keycode])
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F11:
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
		elif state=="flight" and event.keycode==KEY_F8:
			if archive.save_clip(): announce("FLIGHT REPLAY SAVED")
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_ESCAPE:
			menu_back()
			get_viewport().set_input_as_handled()
		elif state=="flight":
			if online.running and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]: online_dash()
			elif event.keycode==KEY_SPACE: dash(0)
			elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]: dash(0 if squad==1 else 1)
			else:
				var action_key: Key = KEY_KP_0 if event.keycode==KEY_0 else event.keycode
				for i in PILOT_KEYS.size():
					var key: int = PILOT_KEYS[i].find(action_key)
					if key>=0:
						request_flight_action(0 if squad==1 or online.running else i,FLIGHT_ACTIONS[key])
						get_viewport().set_input_as_handled()
						break
func handle_nes_pad_button(device: int, control: int, pressed: bool):
	var context: String = "keyboard" if controller_keyboard!=null else ("dock" if at_dock() else state)
	var allowed: bool = menu_pad_allowed(device)
	if control==JOY_BUTTON_BACK:
		if pressed:
			if allowed: nes_select_held[device]=context
		else:
			var started_in = nes_select_held.get(device,"")
			nes_select_held.erase(device)
			if allowed and started_in==context:
				if context=="flight": handle_pad_button(device,JOY_BUTTON_BACK)
				elif context=="crew": handle_pad_button(device,JOY_BUTTON_X)
		return
	if not pressed or not allowed: return
	if nes_pads[device] and control in [JOY_BUTTON_A,JOY_BUTTON_B]:
		control=JOY_BUTTON_B if control==JOY_BUTTON_A else JOY_BUTTON_A
	if nes_select_held.has(device):
		var shortcuts: Dictionary = NES_SELECT_SHORTCUTS.get(context,{})
		if shortcuts.has(control):
			nes_select_held[device]=""
			control=shortcuts[control]
	handle_pad_button(device,control)

func handle_pad_button(device: int, control: int):
	if controller_keyboard!=null:
		if MENU_DPAD.has(control): controller_keyboard.move(MENU_DPAD[control])
		else: controller_keyboard.press(control)
		return
	var pilot := pilot_pads.find(device)
	if state=="flight":
		if pilot<0: return
		if control in PILOT_BUTTONS:
			request_flight_action(pilot,FLIGHT_ACTIONS[PILOT_BUTTONS.find(control)])
		elif control==JOY_BUTTON_A:
			if online.running: online_dash()
			else: dash(pilot)
		elif control==JOY_BUTTON_START: pause_run()
		elif control==JOY_BUTTON_BACK and archive.save_clip(): announce("FLIGHT REPLAY SAVED")
		return
	if pilot_menu_buttons.is_empty() and not online.running:
		menu_pad_device=device
		refresh_settings_pad_status()
	if control==JOY_BUTTON_START:
		if cancel_confirmation.is_valid(): cancel_confirmation.call()
		elif state in ["pause_help","manifest"]: back_to_pause()
		elif state=="replay": archive.toggle_replay()
		elif state=="pause": pause_run()
	elif control==JOY_BUTTON_B:
		menu_back(device)
	elif control in [JOY_BUTTON_A,JOY_BUTTON_LEFT_STICK]:
		if pilot_menu_buttons.is_empty(): confirm_menu_focus(device)
		else: confirm_pilot_row(pilot)
	elif MENU_DPAD.has(control):
		move_menu(MENU_DPAD[control],device)
	elif state=="crew" and control==JOY_BUTTON_X:
		open_controller_keyboard(crew_name_fields[0 if pilot_menu_buttons.is_empty() else pilot],device)
	elif at_dock():
		match control:
			JOY_BUTTON_X: dock_shortcut(dock_input_pilot(device),"lock")
			JOY_BUTTON_Y: dock_shortcut(dock_input_pilot(device),"reroll")
			JOY_BUTTON_LEFT_SHOULDER: cycle_dock_view(-1)
			JOY_BUTTON_RIGHT_SHOULDER: cycle_dock_view(1)

func menu_back(device := -1):
	if cancel_confirmation.is_valid():
		cancel_confirmation.call()
		return
	match state:
		"pause","flight": pause_run()
		"crew":
			if device<0 or pilot_menu_buttons.is_empty() or device==pilot_pads[0]: hangar()
		"options","guide","archive": hangar()
		"controller_axis_test": close_controller_axis_test()
		"difficulty": back_from_difficulty()
		"modes": leave_modes()
		"challenge_cards": leave_challenge_cards()
		"replay": archive.close_replay()
		"ship_workshop": workshop.exit()
		"ship_cards": cards_ui.exit()
		"ship_cards_confirm": cards_ui.draw()
		"loadout_locker": locker.leave()
		"locker_confirm": locker.draw()
		"reward_receipt": archive.close_receipt()
		"damage_report":
			if archive.damage_back.is_valid(): archive.damage_back.call()
		"online","online_lobby": online_menu.back()
		"pause_help","manifest": back_to_pause()
		"shop":
			if device>=0: back_from_exchange_service(dock_input_pilot(device))
		"results":
			if device<0: return
			if not online.running: hangar()
			elif online.mode==online.HOST: flight_network.to_lobby()

func confirm_menu_focus(device: int):
	var focus := get_viewport().gui_get_focus_owner()
	if focus!=null and menu_control_available(focus):
		if focus is Button and focus in buttons:
			focus.pressed.emit()
			return
		if focus is LineEdit and focus in spatial_menu:
			open_controller_keyboard(focus,device)
			return
		if focus is ItemList and focus in spatial_menu:
			var selected: PackedInt32Array = focus.get_selected_items()
			if not selected.is_empty() and not focus.is_item_disabled(selected[0]):
				focus.item_activated.emit(selected[0])
			return
	if spatial_menu.is_empty(): focus_menu(1)
	else: navigate_spatial_menu(Vector2.DOWN)

func open_controller_keyboard(field: LineEdit,device: int):
	if not field.editable: return
	controller_keyboard=ControllerKeyboard.new(self,field,device)
	ui.add_child(controller_keyboard)

func close_controller_keyboard(accepted: bool):
	var keyboard := controller_keyboard
	controller_keyboard=null
	ui.remove_child(keyboard)
	keyboard.queue_free()
	if is_instance_valid(keyboard.previous_focus):
		keyboard.previous_focus.grab_focus()
	if accepted and keyboard.target.text!=keyboard.field.text:
		keyboard.target.text=keyboard.field.text
		keyboard.target.text_changed.emit(keyboard.target.text)
	if state in ["online","online_lobby"]: online_menu.finish_edit()

func at_dock() -> bool:
	return state in ["shop","upgrade"]

func dock_input_pilot(device) -> int:
	if online.running: return online_pilot
	if pilot_menu_buttons.is_empty(): return 0
	return pilot_pads.find(device)

func handle_dock_key(event: InputEventKey) -> bool:
	var pilot=online_pilot if online.running else 0
	var direction_key=Vector2.ZERO
	var shortcut=""
	match event.physical_keycode:
		KEY_W: direction_key=Vector2.UP
		KEY_S: direction_key=Vector2.DOWN
		KEY_A: direction_key=Vector2.LEFT
		KEY_D: direction_key=Vector2.RIGHT
		KEY_F: shortcut="lock"
		KEY_R: shortcut="reroll"
		_:
			if not pilot_menu_buttons.is_empty(): pilot=1
			match event.keycode:
				KEY_UP: direction_key=Vector2.UP
				KEY_DOWN: direction_key=Vector2.DOWN
				KEY_LEFT: direction_key=Vector2.LEFT
				KEY_RIGHT: direction_key=Vector2.RIGHT
				KEY_COMMA, KEY_PERIOD:
					if pilot_menu_buttons.is_empty(): return false
					shortcut="lock" if event.keycode==KEY_COMMA else "reroll"
				_: return false
	if event.pressed:
		if direction_key!=Vector2.ZERO: navigate_dock(pilot,direction_key)
		elif not event.echo: dock_shortcut(pilot,shortcut)
	return true

func handle_pilot_menu_key(event):
	var pilot=0
	var step=0
	if event.physical_keycode==KEY_W: step=-1
	elif event.physical_keycode==KEY_S: step=1
	else:
		match event.keycode:
			KEY_SPACE: pass
			KEY_UP, KEY_DOWN:
				pilot=1
				step=-1 if event.keycode==KEY_UP else 1
			KEY_ENTER, KEY_KP_ENTER: pilot=1
			_: return false
	if event.pressed and not event.echo:
		if step==0: confirm_pilot_row(pilot)
		else: select_pilot_row(pilot,step)
	return true

func confirm_pilot_row(pilot):
	if pilot<0 or reveal_dock_pilot(pilot) or pilot_menu_buttons[pilot].is_empty(): return
	var selected=pilot_menu_buttons[pilot][pilot_menu_cursor[pilot]]
	if not selected.disabled: selected.pressed.emit()

func direction(i):
	if online.running and i>0:
		return online.controls(i).get("move",Vector2.ZERO) if flight_network.remote_input_fresh(i) else Vector2.ZERO
	return local_direction(i)

func handle_touch_joystick(event: InputEvent):
	var active_slot := -1
	for slot in touch_sticks:
		if touch_sticks[slot].finger==event.index:
			active_slot=slot
			break
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if touch_sticks.erase(active_slot): ui.queue_redraw()
		elif active_slot<0:
			var point: Vector2 = make_input_local(event).position
			if not Rect2(Vector2.ZERO,SIZE).has_point(point): return
			var slot := touch_pilot_at(point)
			if slot>=squad or touch_sticks.has(slot): return
			touch_sticks[slot]={"finger":event.index,"origin":point,"offset":Vector2.ZERO}
			ui.queue_redraw()
	elif event is InputEventScreenDrag and active_slot>=0:
		var point: Vector2 = make_input_local(event).position
		var stick: Dictionary = touch_sticks[active_slot]
		stick.offset=(point-Vector2(stick.origin)).limit_length(touch_travel())
		ui.queue_redraw()

func touch_pilot_at(point: Vector2) -> int:
	if online.running or squad==1: return 0
	if coop_split_active:
		for slot in squad:
			if coop_pane_bounds(slot,squad).has_point(point): return slot
		return squad
	var column := int(point.x>=SIZE.x*.5)
	var upper_row: bool = squad>2 and point.y<SIZE.y*.5
	if upper_row and squad==3: return 2
	return column+(2 if upper_row else 0)

func clear_touch_sticks():
	if touch_sticks.is_empty() and wingman_trays.is_empty(): return
	wingman_trays.clear()
	touch_sticks.clear()
	ui.queue_redraw()

# Short mode still uses a deadzone and analog strength, with less movement
# needed to reach full thrust. No change to non-touch inputs.
func touch_travel() -> float:
	return 28.0 if touch_short_drag else TOUCH_STICK_TRAVEL

func touch_direction(i: int) -> Vector2:
	if state!="flight" or not touch_joystick_enabled or not touch_sticks.has(i):
		return Vector2.ZERO
	var offset: Vector2 = touch_sticks[i].offset
	var strength := clampf(inverse_lerp(4.0 if touch_short_drag else TOUCH_STICK_DEADZONE,touch_travel(),offset.length()),0.0,1.0)
	return offset.normalized()*strength

func mobile_flight_button_rows() -> Array:
	return TouchWingman.rows(self)

func handle_mobile_flight_button(event: InputEventScreenTouch) -> bool:
	return TouchWingman.handle(self,event)

func draw_touch_sticks():
	if state!="flight": return
	if mobile_flight_buttons: TouchWingman.draw_controls(self,ui)
	for slot in touch_sticks:
		var stick: Dictionary = touch_sticks[slot]
		var pilot: int = online_pilot if online.running else slot
		var tint: Color = ROSE if squad==1 and polish_nightmare else PILOT_COLORS[pilot]
		var center: Vector2 = stick.origin
		var knob: Vector2 = center+stick.offset
		var radius := touch_travel()+18.0
		ui.draw_circle(center,radius,Color(INK,.55))
		ui.draw_arc(center,radius,0.0,TAU,48,Color(tint,.78),2.0,true)
		ui.draw_line(center,knob,Color(tint,.55),2.0,true)
		ui.draw_circle(knob,17.0,Color(tint,.55))
		ui.draw_arc(knob,17.0,0.0,TAU,48,Color(WHITE,.86),2.0,true)

func local_direction(i):
	var v=keyboard_direction(i)+touch_direction(i)
	var pad=local_pad(i)
	if pad>=0:
		var stick=Vector2.ZERO if nes_pads.has(pad) else Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		var strength=stick.length()
		if strength>.19: v+=stick.normalized()*clampf((strength-.19)/.81,0,1)
		else:
			v+=pad_direction(pad)
	return v.limit_length(1)

func pad_direction(device: int) -> Vector2:
	var direction := Vector2.ZERO
	for control in MENU_DPAD:
		if Input.is_joy_button_pressed(device,control): direction+=MENU_DPAD[control]
	return direction.limit_length(1)

# A very brief on/off pair can occur entirely between physics frames.
# Buffer only short taps; held keys and other input devices remain unchanged.
const COUCH_ARROW_TAP_MS := 40
const COUCH_ARROW_BUFFER_SECONDS := .11
const COUCH_ARROW_LONG_BUFFER_SECONDS := .25
var couch_arrow_long := false
const COUCH_OPPOSITE_ARROW := {KEY_UP: KEY_DOWN, KEY_DOWN: KEY_UP, KEY_LEFT: KEY_RIGHT, KEY_RIGHT: KEY_LEFT}
var couch_arrow_down := {}
var couch_arrow_buffer := {}

func clear_couch_arrow_taps():
	couch_arrow_down.clear()
	couch_arrow_buffer.clear()

func track_couch_arrow(event: InputEventKey):
	if event.echo: return
	var code := event.keycode
	var now := Time.get_ticks_msec()
	if event.pressed:
		couch_arrow_down[code]=now
		couch_arrow_buffer.erase(COUCH_OPPOSITE_ARROW[code])
	elif couch_arrow_down.has(code):
		var elapsed: int = now-int(couch_arrow_down[code])
		couch_arrow_down.erase(code)
		if elapsed<=COUCH_ARROW_TAP_MS:
			couch_arrow_buffer[code]=COUCH_ARROW_LONG_BUFFER_SECONDS if couch_arrow_long else COUCH_ARROW_BUFFER_SECONDS
		else:
			couch_arrow_buffer.erase(code)

func flight_arrow(code: Key, allow_buffer: bool) -> bool:
	return Input.is_key_pressed(code) or (allow_buffer and float(couch_arrow_buffer.get(code,0.0))>0.0)

func keyboard_direction(i) -> Vector2:
	var x=0.0
	var y=0.0
	if i==0:
		x=int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
		y=int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
	if i==1 or squad==1 or online.running:
		var allow_buffer: bool = i==1 and state=="flight" and squad>1 and not online.running
		x+=int(flight_arrow(KEY_RIGHT,allow_buffer))-int(flight_arrow(KEY_LEFT,allow_buffer))
		y+=int(flight_arrow(KEY_DOWN,allow_buffer))-int(flight_arrow(KEY_UP,allow_buffer))
	return Vector2(x,y)

func local_pad(i):
	var index=online_pilot if online.running and online.mode==online.GUEST else i
	return pilot_pads[index] if index<pilot_pads.size() else -1

func local_aim(i) -> Vector2:
	var pad=local_pad(i)
	if pad>=0 and not nes_pads.has(pad):
		var stick=Vector2(Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X),Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y))
		if stick.length()>RAIL_AIM_DEADZONE: return stick
	if auto_aim: return Vector2.ZERO
	var dpad := pad_direction(pad) if nes_pads.has(pad) else Vector2.ZERO
	return (keyboard_direction(i)+touch_direction(i)+dpad).limit_length(1)

func pilot_aim(pilot: int) -> Vector2:
	if online.running and pilot>0:
		return online.controls(pilot).get("aim",Vector2.ZERO) if flight_network.remote_input_fresh(pilot) else Vector2.ZERO
	return local_aim(pilot)

func online_dash():
	if online.mode==online.GUEST: flight_network.queue_dash()
	else: dash(0)

func request_flight_action(pilot: int, action_name: String):
	if online.mode==online.GUEST and online.running:
		flight_network.send_flight_action(action_name)
	else:
		use_flight_action(pilot,action_name)

func use_flight_action(pilot: int, action_name: String):
	if state!="flight" or pilot<0 or pilot>=pilots.size(): return
	var q: Dictionary = pilots[pilot]
	if q.hp<=0:
		if action_name=="ping": distress_pulse(pilot)
		return
	match action_name:
		"brake":
			if toggle_tow(pilot): return
			if q.get("brake_cool",0.0)>0: return
			q.boost=0.0
			q.brake=.18
			q.brake_cool=.68
			vent_chamber(q)
			burst(q.p,q.color,5)
			cue("dash",-17,.67)
		"recall":
			if q.get("recall_cool",0.0)>0: return
			if q.get("beacon_left",0.0)>0:
				var start: Vector2=q.p
				q.p=stage_slide(start,q.beacon,11.0).clamp(ARENA_MIN,ARENA_MAX)
				q.beacon_left=0.0
				q.recall_cool=7.0
				q.boost=0.0
				q.shield=maxf(q.shield,.32)
				weapon_traces.append({"path":PackedVector2Array([start,q.p]),"life":.30,"color":RIFT_TINT,"width":5})
				cue("revive",-14,1.28)
			else:
				q.beacon=q.p
				q.beacon_left=4.5
				cue("select",-15)
		"cannon":
			fire_scrap_cannon(q,pilot)
		"ping":
			ping_flight_target(pilot)

func toggle_tow(pilot: int) -> bool:
	if squad<2: return false
	var carrier: Dictionary = pilots[pilot]
	if carrier.get("towing",false):
		carrier.towing=false
		announce("TOW RELEASED   /   Stay close to revive")
		return true
	var closest := 68.0*68.0
	var target := -1
	for i in squad:
		var wing: Dictionary = pilots[i]
		if i==pilot or wing.hp>0 or pilots.any(func(q): return q.hp>0 and q.get("towing",false) and q.get("tow_target",-1)==i): continue
		var distance: float = carrier.p.distance_squared_to(wing.p)
		if distance<=closest:
			closest=distance
			target=i
	if target<0: return false
	carrier.towing=true
	carrier.tow_target=target
	pilots[target].revive=0.0
	announce("WINGMATE IN TOW   /   Press brake to release")
	return true

func distress_pulse(pilot: int):
	if not pilots.any(func(wing): return wing.hp>0): return
	var q: Dictionary = pilots[pilot]
	if q.get("distress_cool",0.0)>0: return
	q.distress_cool=4.5
	for enemy in swarm:
		if enemy.hp<=0 or enemy.kind in ["warden","chicken"]: continue
		var separation: Vector2 = enemy.p-q.p
		if separation.length_squared()>144.0*144.0: continue
		var direction := separation.normalized() if separation!=Vector2.ZERO else Vector2.UP
		enemy.p=stage_slide(enemy.p,q.p+direction*155.0,enemy.r*.7).clamp(ARENA_MIN,ARENA_MAX)
	weapon_traces.append({"p":q.p,"radius":148.0,"life":.3,"color":q.color})
	cue("pulse",-13,.64)

func ping_flight_target(pilot: int):
	var chicken := ChickenEvent.find(self)
	if not chicken.is_empty() and not chicken.accepted and pilot==0:
		ChickenEvent.accept(self,chicken)
		return
	if squad<2: return
	var q: Dictionary = pilots[pilot]
	if q.get("ping_cool",0.0)>0: return
	var aim: Vector2 = pilot_aim(pilot)
	if aim.length()<RAIL_AIM_DEADZONE: aim=Vector2.from_angle(q.a)
	aim=aim.normalized()
	var point: Vector2 = (q.p+aim*140.0).clamp(ARENA_MIN,ARENA_MAX)
	var best := 250.0
	var label := "HERE"
	var marked_enemy: Dictionary = {}
	var candidates: Array = ore_deposits+salvage.filter(func(pickup): return pickup.get("repair",false) and not pickup.used)
	candidates.append_array(swarm.filter(func(enemy): return enemy.hp>0 and (enemy.kind in Encounters.ELITES or enemy.kind in ["warden","elite","black_box","courier"])))
	for target in candidates:
		var offset: Vector2 = target.p-q.p
		var distance := offset.length()
		var cost := distance*(1.5-.5*offset.normalized().dot(aim))
		if cost>=best: continue
		best=cost
		point=target.p
		label="REPAIR" if target.get("repair",false) else "ELITE" if target.has("kind") else "ORE"
		marked_enemy=target if target.has("kind") else {}
	q.ping_cool=1.0
	if not marked_enemy.is_empty():
		marked_enemy.ping={"life":4.8,"color":q.color,"label":label}
	else:
		pilot_pings=pilot_pings.filter(func(ping):return ping.pilot!=pilot)
		pilot_pings.append({"p":point,"life":4.8,"color":q.color,"label":label,"pilot":pilot})
	cue("select",-15,1.4)

func dash(i):
	if i<0 or i>=pilots.size(): return
	var q=pilots[i]
	if q.hp<=0: return
	if q.cool>0:
		if q.cool<=DASH_BUFFER: q.dash_buffer=true
		return
	q.erase("dash_buffer")
	for enemy in swarm:
		if enemy.get("attached_to",-1)==i:
			enemy.erase("attached_to")
			enemy.latch_after=age+1.6
			enemy.p=q.p-Vector2.from_angle(q.a)*35
	var v=direction(i)
	if v.length_squared()>.01: q.a=v.angle()
	q.boost=.19
	var redline: int = q.modules.get("Redline",0)
	if redline>0:
		q.boost=.22
		q.redline=.59
	q.erase("sling")
	for well in gravity_wells():
		var relative: Vector2 = q.p-well
		if relative.length()<49.0 or relative.length()>118.0: continue
		var tangent := relative.normalized().orthogonal()
		if tangent.dot(Vector2.from_angle(q.a))<0: tangent=-tangent
		if absf(tangent.dot(Vector2.from_angle(q.a)))<.55: continue
		q.sling={"well":well,"turn":signf(relative.cross(tangent))}
		q.boost=.34
		q.a=tangent.angle()
		break
	var decoy_rank: int = q.modules.get("Afterimage Decoy",0)
	if decoy_rank>0: q.decoy={"p":q.p,"a":q.a,"left":1.25+.38*decoy_rank}
	q.dodge_armed=q.shield<=0
	q.shield=maxf(q.shield,.38+q.get("dash_shield",0.0))
	q.cool=dash_interval(q)
	contract_director.on_dash(q)
	collection_count(q,"dashes")
	if q.get("pet","")=="Streakfox":
		var pet_position := Collection.orbit_position(q,0,age)
		fire_lance(pet_position,pet_position+Vector2.from_angle(q.a),174.0,2.0,0.0,Collection.tint("dash_lance"),"Streakfox")
		if q.get("wing_link",false): fire_lance(pet_position,pet_position-Vector2.from_angle(q.a),104.0,1.0,0.0,Collection.tint("dash_lance"),"Streakfox")
	record_tandem_dash(q,i)
	burst(q.p,q.color,8)
	weapon_traces.append({"p":q.p,"radius":34.0,"life":.23,"color":q.color})
	cue("dash",-10)
	var dash_power=q.get("dash_lance",0)
	if dash_power>0:
		fire_lance(q.p,q.p+Vector2.from_angle(q.a),190.0,dash_power,0.0,Color("#6af9ff"))
		if q.links.has("Thunder Wake"): sweep_crystals(q.p,q.a,190.0)
		cue("arc",-12,.82)
	if not reduced_motion:
		var pad=pilot_pads[i] if i<pilot_pads.size() else -1
		if pad>=0: Input.start_joy_vibration(pad,.12,.2,.1)

func record_tandem_dash(q: Dictionary, pilot: int):
	if squad<2: return
	var finish: Vector2 = q.p+Vector2.from_angle(q.a)*q.speed*.62
	finish=finish.clamp(ARENA_MIN,ARENA_MAX)
	var cover := stage_shot_contact(q.p,finish)
	if not cover.is_empty(): finish=Vector2(q.p).lerp(finish,cover.fraction)
	var dash_path := PackedVector2Array([q.p,finish])
	q.tandem={"path":dash_path,"at":age}
	for i in squad:
		if i==pilot: continue
		var wing: Dictionary = pilots[i]
		var other: Dictionary = wing.get("tandem",{})
		if wing.hp<=0 or age-other.get("at",-INF)>.35: continue
		var crossing = Geometry2D.segment_intersects_segment(dash_path[0],dash_path[1],other.path[0],other.path[1])
		if crossing==null:
			var same_lane := Geometry2D.get_closest_point_to_segment(dash_path[0],other.path[0],other.path[1])
			var other_direction: Vector2 = Vector2(other.path[0]).direction_to(other.path[1])
			if dash_path[0].distance_squared_to(same_lane)<18.0*18.0 and dash_path[0].direction_to(dash_path[1]).dot(other_direction)<-.7:
				crossing=same_lane
		if crossing==null: continue
		q.erase("tandem")
		wing.erase("tandem")
		for path in [dash_path,other.path]:
			fire_lance(path[0],path[1],Vector2(path[0]).distance_to(path[1]),1.5+q.power+wing.power,0.0,RIFT_TINT)
		weapon_traces.append({"p":crossing,"radius":85.0,"life":.3,"color":ICE})
		cue("streak",-14,1.27)
		return


func is_switch_nes_pad(name_on_os: String) -> bool:
	var name := name_on_os.to_lower().replace("-"," ")
	return (" "+name).contains(" nes controller") and (
		name.contains("nintendo nes controller") or name.contains("nes controller (l)") or name.contains("nes controller (r)"))

func register_nes_pad(device: int):
	if not OS.has_feature("web") and device not in Input.get_connected_joypads(): return
	var guid := Input.get_joy_guid(device)
	if guid==WEB_NES_GUID:
		nes_pads[device]=false
		return
	var mapped_name := Input.get_joy_name(device)
	var info := Input.get_joy_info(device)
	if not is_switch_nes_pad(mapped_name) and not is_switch_nes_pad(info.get("raw_name","")): return
	var linux_evdev := OS.has_feature("linux") and guid.begins_with("0500") and guid.ends_with("7e0500000720000001800000")
	var swap_face_buttons := false
	if linux_evdev:
		if info.get("mapping_handled",false):
			# SDL's positional evdev mapping reverses the labels on these two NES buttons.
			swap_face_buttons=mapped_name.begins_with("Nintendo NES Controller")
		else:
			# Match the Linux kernel's NES hat and button order on older SDL builds.
			Input.add_joy_mapping(guid+",Nintendo NES Controller,a:b0,b:b1,back:b4,start:b5,leftshoulder:b2,rightshoulder:b3,dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8,",true)
	nes_pads[device]=swap_face_buttons

func pad_connection_changed(device,connected):
	if state=="controller_axis_test" and not connected: controller_axis_test.disconnect_pad(device)
	if connected:
		register_nes_pad(device)
	else:
		nes_pads.erase(device)
		nes_select_held.erase(device)
		menu_stick_held.erase(device)
		if menu_pad_device==device: menu_pad_device=-1
		if controller_keyboard!=null and controller_keyboard.owner_device==device:
			close_controller_keyboard(false)
	refresh_settings_pad_status()
	if online.running:
		var index=online_pilot
		if index<0 or index>=pilot_pads.size(): return
		if connected and pilot_pads[index]<0:
			pilot_pads[index]=device
			menu_pad_device=device
		elif not connected and pilot_pads[index]==device: pilot_pads[index]=-1
		return
	if connected:
		if not pilot_pads.has(device):
			var slot=pilot_pads.find(-1)
			if slot>=0: pilot_pads[slot]=device
	else:
		var slot=pilot_pads.find(device)
		if slot>=0:
			pilot_pads[slot]=-1
			if state=="flight": pause_run()

func menu_pad_allowed(device):
	if controller_keyboard!=null: return device==controller_keyboard.owner_device
	if state in ["loadout_locker","locker_confirm"]:return locker.pad_allowed(device)
	if not pilot_menu_buttons.is_empty(): return pilot_pads.has(device)
	if online.running:
		var pad=local_pad(0)
		return pad<0 or pad==device
	return true

func navigate_menu_stick(event):
	var vertical=event.axis==JOY_AXIS_LEFT_Y
	var held=menu_stick_held.get(event.device,0)
	var axis=1<<event.axis
	var distance=absf(event.axis_value)
	if distance<=MENU_STICK_RELEASE:
		menu_stick_held[event.device]=held&~axis
	elif distance>=MENU_STICK_PRESS and (held&axis)==0:
		menu_stick_held[event.device]=held|axis
		if state!="flight" and menu_pad_allowed(event.device):
			if controller_keyboard==null and pilot_menu_buttons.is_empty() and not online.running:
				menu_pad_device=event.device
				refresh_settings_pad_status()
			var step=signf(event.axis_value)
			move_menu(Vector2(0,step) if vertical else Vector2(step,0),event.device)

func move_menu(direction_key: Vector2, device: int):
	if controller_keyboard!=null:
		controller_keyboard.move(direction_key)
	elif at_dock():
		navigate_dock(dock_input_pilot(device),direction_key)
	elif not spatial_menu.is_empty():
		var list := get_viewport().gui_get_focus_owner() as ItemList
		if list==null or direction_key.y==0 or not move_list_selection(list,int(direction_key.y)):
			navigate_spatial_menu(direction_key)
	elif direction_key.y!=0:
		var step := int(direction_key.y)
		if pilot_menu_buttons.is_empty(): focus_menu(step)
		else: select_pilot_row(pilot_pads.find(device),step)

func setup_spatial_menu(extra_controls: Array[Control] = []):
	spatial_menu.assign(buttons)
	spatial_menu.append_array(extra_controls)
	spatial_menu.sort_custom(func(a: Control,b: Control):
		return a.position.x<b.position.x if absf(a.position.y-b.position.y)<1.0 else a.position.y<b.position.y)
	var enabled := spatial_menu.filter(menu_control_available)
	for i in enabled.size():
		enabled[i].focus_previous=enabled[posmod(i-1,enabled.size())].get_path()
		enabled[i].focus_next=enabled[(i+1)%enabled.size()].get_path()

func menu_control_available(control: Control) -> bool:
	return control.is_visible_in_tree() and control.focus_mode!=Control.FOCUS_NONE and (
		not control is BaseButton or not control.disabled)

func move_list_selection(list: ItemList,step: int) -> bool:
	var selection := list.get_selected_items()
	var current := (-1 if step>0 else list.item_count) if selection.is_empty() else selection[0]
	for index in range(current+step,list.item_count if step>0 else -1,step):
		if not list.is_item_selectable(index) or list.is_item_disabled(index): continue
		list.select(index)
		list.ensure_current_is_visible()
		list.item_selected.emit(index)
		return true
	return false

func navigate_spatial_menu(direction_key: Vector2):
	var enabled := spatial_menu.filter(menu_control_available)
	if enabled.is_empty(): return
	var selected := get_viewport().gui_get_focus_owner()
	if selected not in enabled:
		enabled[0].grab_focus()
		return
	var best_control: Control = selected
	var best_distance := INF
	for control in enabled:
		var delta: Vector2 = control.position-selected.position
		var step := delta.dot(direction_key)
		if step<12.0: continue
		var distance := step+absf(delta.cross(direction_key))*2.0
		if distance<best_distance:
			best_distance=distance
			best_control=control
	best_control.grab_focus()

func focus_menu_control(key: String, value):
	for control in buttons:
		if control.has_meta(key) and control.get_meta(key)==value:
			control.grab_focus()
			return

func focus_spatial_menu_at(position: Vector2):
	for control in spatial_menu:
		if control.position==position and menu_control_available(control):
			control.grab_focus()
			return

func focus_menu(axis):
	var current=buttons.find(get_viewport().gui_get_focus_owner())
	if current<0: current=-1 if axis>0 else 0
	for step in range(1,buttons.size()+1):
		var index=posmod(current+axis*step,buttons.size())
		if menu_control_available(buttons[index]):
			buttons[index].grab_focus()
			break

func _process(dt):
	sync_coop_cameras(online.mode == online.OFFLINE)
	if mobile_flight_buttons: TouchWingman.refresh(self)
	update_music(dt)
	if state=="replay":
		archive.update_replay(dt)
		queue_redraw()
	if state=="archive": archive.animate_preview()
	if online.mode==online.GUEST and online.running and state=="flight" and ChickenEvent.find(self).is_empty():
		archive.capture()
	if state=="flight" or (not reduced_motion and state in ["hangar","options","guide","online","online_lobby","archive"]):
		clock+=dt
		queue_redraw()

func _physics_process(dt):
	if state=="flight" and online.mode!=online.GUEST:
		if online.running:
			for slot in range(1,squad):
				var controls: Dictionary = online.controls(slot)
				if controls.erase("dash"): dash(slot)
				var actions: Array = controls.get("actions",[])
				controls.erase("actions")
				for flight_action in actions: use_flight_action(slot,flight_action)
		advance(dt)
		for code in couch_arrow_buffer.keys():
			var remaining: float = couch_arrow_buffer[code]-dt
			if remaining<=0.0: couch_arrow_buffer.erase(code)
			else: couch_arrow_buffer[code]=remaining
		if state=="flight":
			if ChickenEvent.find(self).is_empty(): archive.capture()
			checkpoint_clock+=dt
			if checkpoint_clock>=5.0: save_flight()
	flight_network.tick(dt)

func advance(dt):
	begin_round()
	var chicken := ChickenEvent.find(self)
	if not chicken.is_empty():
		ChickenEvent.tick(self,chicken,dt)
		return
	if run_mode=="Test Range" and trials.key!="":
		dt=minf(dt,maxf(0.0,trials.LIMIT-trials.elapsed))
		trials.before(dt)
	else: advance_environment(dt)
	age+=dt
	var round_started_at=(active_round-1)*wave_length()+wave_delay
	if contract.get("kind")=="last_call": round_started_at-=10
	var repair_drop_at=round_started_at+REPAIR_DROP_TIME
	if age-dt<repair_drop_at and age>=repair_drop_at and (active_round<=survival_waves() or endless_started):
		var repair_offset := Vector2(-236 if active_round%2==1 else 236,-98 if (active_round-1)%4<2 else 128)
		var site := safe_flight_site(crew_center(),repair_offset,24.0)
		salvage.append({"p":site,"repair":true,"used":false})
	chain_left=maxf(0,chain_left-dt)
	if chain_left<=0: chain=0
	for trace in weapon_traces: trace.life-=dt
	weapon_traces=weapon_traces.filter(func(trace):return trace.life>0)
	for ping in pilot_pings: ping.life-=dt
	pilot_pings=pilot_pings.filter(func(ping):return ping.life>0)
	announcement_left-=dt
	radio_left=maxf(0.0,radio_left-dt)
	shake=move_toward(shake,0,20*dt)
	if run_mode=="Boss Circuit" and not boss_arrived:
		start_circuit_boss()
	elif run_mode not in ["Boss Circuit","Bounty Board","Test Range"] and next_dock>boss_start_time() and age>=boss_start_time() and not boss_arrived:
		boss_arrived=true
		boss_started_at=age
		for i in DANGERS[run_danger][6]:
			spawn_enemy("warden")
			if DANGERS[run_danger][6]==2:
				swarm.back().p.x=clampf(crew_center().x+280*(i*2-1),WARDEN_MIN.x,WARDEN_MAX.x)
				swarm.back().timer+=i*.9
		announce(WARDEN_PHASE_MESSAGES[0] if run_remix==0 else "WARDEN   /   "+REMIX_OPTIONS[run_remix].to_upper())
		radio("Dispatch · Warden in sight. Keep a lane open.")
		cue("alarm")
	elif run_mode not in ["Boss Circuit","Test Range","Bounty Board"] and age>=180 and age-dt<180: announce("SECTOR 04    /    Final approach")
	elif run_mode not in ["Boss Circuit","Test Range","Bounty Board"] and age>=120 and age-dt<120: announce("SECTOR 03    /    Raider wings inbound")
	elif run_mode not in ["Boss Circuit","Test Range","Bounty Board"] and age>=60 and age-dt<60: announce("SECTOR 02    /    Crossing fire")
	if age>=pressure_at and age<next_dock and (not boss_arrived or endless_started) and run_mode!="Test Range":
		pressure_at+=32
		var wing_size=2+mini(3,int(age/120))+(squad-1)
		var formation=rng.randi_range(0,2 if age>=90 else 1 if age>=60 else 0)
		var center := crew_center()
		var lane := center.y + rng.randf_range(-150,150)
		var side := -1.0 if rng.randf()<.5 else 1.0
		for j in wing_size:
			var kind="raider" if age>=120 else "drone"
			if formation==1 and age>=60: kind="lancer" if j%2==0 else "spitter"
			if formation==2 and age>=90: kind="sentinel" if j==0 else "bomber"
			spawn_enemy(kind)
			var spread=(j-(wing_size-1)*.5)*42
			if formation==2:
				swarm.back().p=(center+Vector2(spread,-370)).clamp(ARENA_MIN,ARENA_MAX)
			else:
				swarm.back().p=Vector2(center.x+side*(550+absf(spread)*.6),lane+spread).clamp(ARENA_MIN,ARENA_MAX)
		announce(["PURSUIT WING   /   Keep moving","CROSSFIRE WING   /   Watch the rails","SIEGE WING   /   Break formation"][formation])

	spawn_timer-=dt
	if spawn_timer<=0 and run_mode=="Test Range" and trials.key=="":
		var center := crew_center()
		var emitter := {"p":center+Vector2(-235,0),"r":10.0,"kind":"training_dummy"}
		bolt(emitter,0,178.0,false)
		spawn_timer=2.5
	if spawn_timer<=0 and (not boss_arrived or endless_started) and run_mode not in ["Test Range","Boss Circuit"]:
		var kind=regular_enemy(rng.randf())
		if kind=="assembler":
			var leader := spawn_enemy(kind)
			for offset in [Vector2(-64,36),Vector2(64,28)]:
				var drone := spawn_enemy(kind)
				drone.p=(leader.p+offset).clamp(ARENA_MIN,ARENA_MAX)
		else: spawn_enemy(kind)
		var wave=mini(7,int(age/75))
		spawn_timer=REGULAR_SPAWN_INTERVALS[wave]/sqrt(squad)/DANGERS[run_danger][2]
		if age<round_started_at+5: spawn_timer*=1.25
		if boss_arrived: spawn_timer*=1.6
		if endless_started: spawn_timer=maxf(.24,spawn_timer/(1.0+(active_round-survival_waves())*.13))
		if round_event=="horde": spawn_timer*=HORDE_INTERVAL_FACTOR
		if run_mode=="Route Map" and active_round>1 and queued_route==1: spawn_timer*=.78
	for i in pilots.size():
		move_pilot(i,dt)
		update_companions(i)
	move_swarm(dt)
	update_ore_deposits(dt)
	move_ammo(dt)
	move_missiles(dt)
	move_rift_mines(dt)
	move_return_blades(dt)
	var won=resolve_hits()
	if run_mode=="Test Range" and trials.key!="":
		trials.after()
		if state!="flight": return
	if collect(dt): won=resolve_hits() or won
	contract_director.tick(dt)
	if contract.has("site") and contract.progress<contract.goal:
		for q in pilots:
			if q.hp>0 and q.p.distance_squared_to(contract.site)<=RELAY_RADIUS*RELAY_RADIUS:
				update_contract("relay",dt)
				break

	for f in dust:
		f.p+=f.v*dt
		f.v*=maxf(0,1-dt*2)
		f.life-=dt
	dust=dust.filter(func(f):return f.life>0)
	var crew_down := not pilots.any(func(pilot): return pilot.hp>0)
	if crew_down and not won and weapon_traces.any(func(trace): return trace.get("fog_blast",false)):
		return
	if won and run_mode=="Boss Circuit": CircuitJournal.split(self)
	if won and run_mode=="Endless Wake" and not endless_started and not crew_down:
		start_endless()
	elif won or crew_down:
		finish(won)
	elif run_mode=="Boss Circuit" and swarm.is_empty():
		CircuitJournal.split(self)
		circuit_step+=1
		boss_arrived=false
		CircuitJournal.clean_arena(self)
		level+=1
		offer_upgrade()
		save_flight()
	elif age>=next_dock and (next_dock<=boss_start_time() or endless_started) and run_mode not in ["Test Range","Boss Circuit"]:
		if run_mode=="Bounty Board":
			settle_contract()
			finish(contract.get("awarded",false))
			return
		next_dock+=wave_length()
		cue("clear",-14)
		swarm.clear()
		ore_deposits.clear()
		threats.clear()
		environment_warnings.clear()
		rounds.clear()
		missiles.clear()
		rift_mines.clear()
		return_blades.clear()
		pilot_pings.clear()
		weapon_traces.clear()
		salvage=salvage.filter(func(g): return not g.get("repair",false))
		chain_left=0
		chain=0
		settle_contract()
		for q in pilots:
			var repayment := mini(2,q.get("scrap_debt",0))
			q.wallet+=WAVE_SCRAP+int(gear_modifier(q,"dock_scrap"))-repayment
			q.scrap_debt=q.get("scrap_debt",0)-repayment
			q.erase("dash_buffer")
		active_pilot=0
		settle_rewards()
		save_flight()

func start_endless():
	endless_started=true
	if boss_started_at>=0: boss_clear_seconds=age-boss_started_at
	var elapsed := ceili(age)
	wave_delay=elapsed-survival_waves()*wave_length()
	next_dock=elapsed+wave_length()
	active_round=0
	swarm.clear()
	threats.clear()
	rounds.clear()
	announce("ENDLESS WAKE   /   Cash out from pause or the Exchange")
	cue("streak",-12,1.08)

func start_circuit_boss():
	var roster: Array=FlightModes.circuit_lineup(run_circuit)
	if circuit_step>=roster.size(): return
	var kind: String=roster[circuit_step]
	if kind=="warden": spawn_enemy(kind)
	else: encounter_director.start(kind)
	announce("%s  /  %d OF 4  /  %s"%[FlightModes.CIRCUIT_NAMES[run_circuit].to_upper(),circuit_step+1,FlightModes.CIRCUIT_BOSS_NAMES[kind].to_upper()])
	radio(FlightModes.circuit_tell(kind))
	boss_arrived=true
	circuit_fight_start=age
	if boss_started_at<0: boss_started_at=age
	cue("alarm")

func reset_training_targets(resume_now := false):
	if run_mode=="Test Range": trials.leave(resume_now)

func draw_contract_objects(offset: Vector2):
	super.draw_contract_objects(offset)
	if run_mode=="Test Range" and trials!=null: trials.draw_pulses(offset)

func draw_contract():
	if run_mode=="Test Range" and contract.get("kind") in ["trial_slalom","trial_hunt","trial_eggs"]: return
	super.draw_contract()

func draw_flight_hud():
	super.draw_flight_hud()
	if run_mode=="Test Range" and trials!=null: trials.draw_hud(self)

func nearest(p,group):
	var selected=null
	var distance=INF
	for entity in group:
		if entity.hp<=0: continue
		var d=p.distance_squared_to(entity.p)
		if d<distance:
			distance=d
			selected=entity
	return selected

func move_pilot(i,dt):
	var q=pilots[i]
	if q.get("distress_cool",0.0)>0: q.distress_cool-=dt
	if q.hp<=0:
		q.towing=false
		var friend=nearest(q.p,pilots)
		for slot in squad:
			var carrier: Dictionary = pilots[slot]
			if carrier.hp<=0 or not carrier.get("towing",false) or carrier.get("tow_target",1-slot)!=i: continue
			var tow_point: Vector2 = carrier.p-Vector2.from_angle(carrier.a)*40.0
			q.p=stage_slide(q.p,Vector2(q.p).move_toward(tow_point,560.0*dt),11.0).clamp(ARENA_MIN,ARENA_MAX)
			q.revive=0.0
			return
		if friend!=null and q.p.distance_to(friend.p)<REVIVE_RANGE: q.revive+=dt
		else: q.revive=move_toward(q.revive,0,dt)
		if q.revive>=REVIVE_SECONDS:
			q.hp=minf(2,q.maxhp)
			q.shield=2
			q.revive=0
			if friend!=null:
				friend.revives_done=friend.get("revives_done",0)+1
				collection_count(friend,"revives")
			var bonus: int = q.modules.get("Wing Rescue",0)
			if bonus>0:
				q.wallet+=bonus
				if friend!=null: friend.wallet+=bonus
			announce("WINGMATE RECOVERED")
			radio("Wingmate · Signal restored. I’m back with you.")
			cue("revive")
		return
	var v=direction(i)
	var flying_with_cargo: bool = contract.get("kind")=="jettison" and contract.get("carrier",-1)==i and contract.progress<contract.goal
	var has_latch: bool = swarm.any(func(enemy): return enemy.get("attached_to",-1)==i and enemy.hp>0)
	for timer in ["brake","brake_cool","beacon_left","recall_cool","redline","drift_left","cannon_cool","ping_cool","wing_guard_cool"]:
		if q.has(timer): q[timer]=maxf(0.0,q[timer]-dt)
	if q.get("decoy",{}).get("left",0.0)>0: q.decoy.left-=dt
	if q.get("brake",0.0)>0:
		v=Vector2.ZERO
	elif q.boost>0:
		var speed := 3.25
		if q.has("sling"):
			var radial: Vector2 = q.p-q.sling.well
			var tangent := radial.normalized().orthogonal()*float(q.sling.turn)
			var correction := clampf((radial.length()-84.0)/60.0,-.65,.65)
			q.a=(tangent-radial.normalized()*correction).angle()
			speed=4.25
		elif q.get("redline",0.0)>0:
			speed=4.25+.35*q.modules.get("Redline",1)
		v=Vector2.from_angle(q.a)*speed
		if Engine.get_physics_frames()%2==0: burst(q.p,q.color,1)
	elif q.get("redline",0.0)>0:
		v=Vector2.from_angle(q.a)*lerpf(.55,1.35,q.redline/.59)
	else:
		if q.has("sling"):
			q.erase("sling")
			v=Vector2.from_angle(q.a)*1.6
		elif v.length_squared()>.01:
			var turn := angle_difference(q.a,v.angle())
			if q.modules.get("Drift Shot",0)>0 and absf(turn)>1.14 and not q.get("drift_turning",false):
				q.drift_left=.65
			q.drift_turning=absf(turn)>.56
			q.a=lerp_angle(q.a,v.angle(),minf(1,dt*(7 if has_latch else 10 if flying_with_cargo else 20)))
	var drift := StageLayout.wind(stage_sites,q.p,age)
	var speed: float = q.speed*pow(1.12,q.cargo.get("Slip fins",0))*(1.18 if q.get("pet_speed_until",0.0)>age else 1.0)
	var intended: Vector2 = q.p+(v*speed+drift)*dt
	if flying_with_cargo:
		intended=q.p+(intended-q.p)*.66
	if q.boost<=0 and has_latch:
		intended=q.p+(intended-q.p)*.58
	q.p=stage_slide(q.p,intended,11.0).clamp(ARENA_MIN,ARENA_MAX)
	q.shield-=dt
	apply_stage_contact(q,dt,true)
	if q.hp>0: update_edge_fog(q,dt)
	if q.hp<=0: return
	q.boost-=dt
	if q.boost<=0: q.erase("dodge_armed")
	q.cool=maxf(0,q.cool-dt)
	q.impact_flash=move_toward(q.get("impact_flash",0.0),0,dt)
	if q.get("dash_buffer",false) and q.cool<=0: dash(i)
	fire_secondary(q,dt)
	q.fire-=dt/gear_modifier(q,"dash_rail_interval",1.0) if q.boost>0 else dt
	if q.fire>0: return
	var aim: Vector2
	var reach := rail_reach(q)
	var use_auto_aim=auto_aim
	if online.running and i>0:
		aim=pilot_aim(i)
		use_auto_aim=online.controls(i).get("auto_aim",false)
	else:
		aim=local_aim(i)
	if aim.length()<=RAIL_AIM_DEADZONE:
		if not use_auto_aim:
			vent_chamber(q)
			return
		aim=automatic_rail_aim(q,reach,i)
		if aim==Vector2.ZERO:
			vent_chamber(q)
			return
	var base=aim.angle()
	var drift_rank: int = q.modules.get("Drift Shot",0) if q.get("drift_left",0.0)>0 else 0
	var power: float = q.power
	if q.hp<=q.maxhp*.5: power*=1.0+gear_modifier(q,"low_hull_damage")
	for j in q.spread:
		var angle=base+(j-(q.spread-1)*.5)*.11
		var vector=Vector2.from_angle(angle)
		rounds.append({"p":q.p+vector*RAIL_MUZZLE,"v":vector*RAIL_SPEED,"left":(reach-RAIL_MUZZLE)/RAIL_SPEED,
			"power":power*(2 if rng.randf()<minf(1,.15*q.cargo.get("Static spool",0)) else 1),
			"color":RIFT_TINT if drift_rank>0 else q.color,"pierce":q.get("pierce",0)+drift_rank,
			"rail":true,"spread":q.spread,"press":q.modules.get("Shard Press",0),
			"weapon":"Dash rail" if q.boost>0 else "Rail","pilot":i,"hit":[]})
	q.drift_left=0.0
	if q.modules.get("Hot Chamber",0)>0: q.heat=mini(q.get("heat",0)+1,8)
	q.fire=rail_interval(q)
	cue("laser",-20,1.0+i*.13)

func automatic_rail_aim(pilot: Dictionary, reach: float, slot: int) -> Vector2:
	var origin: Vector2 = pilot.p
	var aim := Vector2.ZERO
	var target_position := origin
	if contract.get("kind")=="lock" and contract.progress<contract.goal:
		var node: Dictionary = contract.objects[int(contract.progress)]
		if origin.direction_to(node.p).dot(Vector2.from_angle(pilot.a))>.65 and origin.distance_squared_to(node.p)<=reach*reach:
			aim=rail_solution(origin,node,reach)
			target_position=node.p
	if aim==Vector2.ZERO:
		for group in [swarm,ore_deposits]:
			var closest := reach*reach
			for target in group:
				if target.hp<=0: continue
				var distance := origin.distance_squared_to(target.p)
				if distance>closest or (distance==closest and aim!=Vector2.ZERO): continue
				var bearing := rail_solution(origin,target,reach)
				if bearing==Vector2.ZERO: continue
				aim=bearing
				closest=distance
				target_position=target.p
			if aim!=Vector2.ZERO: break
	if aim!=Vector2.ZERO and (StageLayout.in_aurora(stage_sites,origin,age) or StageLayout.in_aurora(stage_sites,target_position,age)):
		aim=aim.rotated(sin(age*6+slot)*.26)
	return aim

func rail_solution(origin: Vector2, target: Dictionary, reach: float) -> Vector2:
	var offset: Vector2 = target.p-origin
	var velocity: Vector2 = target.get("velocity",Vector2.ZERO)
	var radius: float = target.r+4.0
	# The shot first touches the target when its center is one radius past the shot.
	var contact_distance := RAIL_MUZZLE+radius
	var speed_gap := RAIL_SPEED*RAIL_SPEED-velocity.length_squared()
	var approach := RAIL_SPEED*contact_distance-offset.dot(velocity)
	var distance_term := offset.length_squared()-contact_distance*contact_distance
	var lead := 0.0
	if speed_gap>0.0 and distance_term>0.0:
		lead=distance_term/(sqrt(approach*approach+speed_gap*distance_term)+approach)
	var aim := offset+velocity*lead
	var heading := aim.normalized() if aim!=Vector2.ZERO else Vector2.RIGHT
	var muzzle := origin+heading*RAIL_MUZZLE
	var first_hit := maxf(RAIL_MUZZLE,aim.length()-radius)
	if first_hit>reach or not stage_shot_contact(muzzle,origin+heading*first_hit).is_empty():
		return Vector2.ZERO
	return heading

func rail_interval(q: Dictionary) -> float:
	return maxf(.1,q.rate*gear_modifier(q,"rail_interval",1.0)*pow(SPLIT_RAIL_INTERVAL,split_rail_rank(q))*(.76 if q.get("pet_rate_until",0.0)>age else 1.0))

func secondary_interval(q: Dictionary, base: float) -> float:
	return base*pow(SPLIT_RAIL_INTERVAL,split_rail_rank(q))

func pets_allowed() -> bool:
	return run_mode not in ["Daily Flight","Seeded Flight","Bounty Board",ChallengeCards.MODE]

func pet_price(key: String, pilot: int) -> int:
	var q: Dictionary = pilots[pilot]
	if key in q.get("pet_owned",[]) or q.get("pet","")==key: return 0
	return Collection.pet_price(key)

func buy_pet(key: String, pilot: int):
	if state!="shop" or not pets_allowed() or pilot<0 or pilot>=dock.size(): return
	var q: Dictionary = pilots[pilot]
	var entry: Dictionary = dock[pilot]
	if entry.ready or key not in entry.stock or not Collection.PETS.has(key): return
	if key not in q.get("unlocked_pets",[]) or q.get("pet","")==key: return
	var price := pet_price(key,pilot)
	if q.wallet<price: return
	q.wallet-=price
	if price>0: collection_count(q,"purchases")
	entry.stock.erase(key)
	q.get("locked_items",[]).erase(key)
	var owned: Array = q.get("pet_owned",[])
	if key not in owned: owned.append(key)
	q.pet_owned=owned
	q.pet=key
	q.pet_charge=0
	var clocks: Dictionary = q.get("companion_due",{})
	clocks.erase(key+":0")
	refresh_fittings(q)
	entry.note="%s equipped%s"%[key,"  /  %d scrap spent"%price if price>0 else ""]
	cue("select")
	show_shop()

func collection_count(q: Dictionary, key: String):
	var stats: Dictionary = q.get("collection_stats",{})
	stats[key]=int(stats.get(key,0))+1
	q.collection_stats=stats

func apply_ship_livery(q: Dictionary, slot: int, local: bool):
	q.workshop=ShipLivery.read(settings_path,slot,q.rig) if local else {}

func refresh_fittings(q: Dictionary):
	q.wing_link=pets_allowed() and Collection.wing_link_progress(q,GOODS).active
	q.fittings=Collection.fittings(q.cargo,GOODS,q.get("workshop",{}).get("mounts",{}))
	q.companions=Collection.companion_slots(q.cargo,q.get("pet",""))
	var previous: Dictionary = q.get("companion_due",{})
	var clocks := {}
	for buddy in q.companions:
		var key := "%s:%d"%[buddy[0],buddy[3]]
		var config: Array = Collection.PETS[buddy[0]] if buddy[2] else Collection.DRONES[buddy[0]]
		var interval: float = config.back()
		# Identical support drones take alternating turns, even when purchased at separate docks.
		var due: float=previous.get(key,age+interval)
		if not buddy[2] and buddy[3]==1 and buddy[1] in ["rate","shield","reach","intercept","cryo"]:
			var lead: float=clocks.get("%s:0"%buddy[0],age+interval)
			if not previous.has(key) or is_equal_approx(due,lead):
				due=age+fposmod(lead-age+interval*.5,interval)
		clocks[key]=due
	q.companion_due=clocks

func update_companions(pilot: int):
	var q: Dictionary = pilots[pilot]
	if q.hp<=0: return
	for index in q.get("companions",[]).size():
		var buddy: Array = q.companions[index]
		var key := "%s:%d"%[buddy[0],buddy[3]]
		if age<q.companion_due[key]: continue
		var config: Array = Collection.PETS[buddy[0]] if buddy[2] else Collection.DRONES[buddy[0]]
		var interval: float = config.back()
		if interval<=0.0: continue
		var point := Collection.orbit_position(q,index,age)
		if companion_action(q,pilot,buddy,point):
			q.companion_due[key]=age+interval
			if not buddy[2] and buddy[1] in ["rate","shield","reach","intercept","cryo"]:
				# Migrates already-synchronized old saves and keeps paired buffs distinct after a revive.
				var other: String="%s:%d"%[buddy[0],1-int(buddy[3])]
				if q.companion_due.has(other): q.companion_due[other]=maxf(q.companion_due[other],age+interval*.5)

func wing_clear_shots(center: Vector2, radius: float, limit: int) -> void:
	# Mark rather than erase; reprisal may be executing inside the threat loop.
	var nearby: Array=threats.filter(func(b): return b.left>0 and (b.p as Vector2).distance_squared_to(center)<=radius*radius)
	nearby.sort_custom(func(a,b): return (a.p as Vector2).distance_squared_to(center)<(b.p as Vector2).distance_squared_to(center))
	for ix in mini(limit,nearby.size()):
		nearby[ix].left=0.0
		weapon_traces.append({"p":nearby[ix].p,"radius":8.0,"life":.14,"color":ICE})

func wing_repair_patient(q: Dictionary) -> Dictionary:
	var chosen: Dictionary=q
	var fraction: float=q.hp/q.maxhp
	for ally in pilots:
		if ally.hp<=0 or ally.hp>=ally.maxhp or (q.p as Vector2).distance_squared_to(ally.p)>150.0*150.0: continue
		var ratio: float=ally.hp/ally.maxhp
		if ratio<fraction:
			chosen=ally
			fraction=ratio
	return chosen

func companion_action(q: Dictionary, pilot: int, buddy: Array, point: Vector2) -> bool:
	var stat: String = buddy[1]
	var tint := Collection.tint(stat)
	var linked: bool=bool(buddy[2]) and q.get("wing_link",false) and q.get("pet","")==buddy[0]
	match stat:
		"hull":
			var patient: Dictionary=wing_repair_patient(q) if linked else q
			if patient.hp>=patient.maxhp: return false
			repair_hull(patient,1.5 if linked and is_same(patient,q) else 1.0)
		"intercept":
			# Keep the charge ready until there is a live enemy shot in the owner's vicinity.
			if not threats.any(func(b): return b.left>0 and (b.p as Vector2).distance_squared_to(q.p)<=115.0*115.0): return false
			wing_clear_shots(q.p,115.0,2)
		"cryo":
			var nearby: Array=threats.filter(func(b):return b.left>0 and b.get("ice",0.0)<=0 and q.p.distance_squared_to(b.p)<=135.0*135.0)
			if nearby.is_empty(): return false
			nearby.sort_custom(func(a,b):return q.p.distance_squared_to(a.p)<q.p.distance_squared_to(b.p))
			for ix in mini(3,nearby.size()):
				nearby[ix].ice=2.0
				weapon_traces.append({"p":nearby[ix].p,"radius":10.0,"life":.25,"color":tint})
		"shield":
			q.shield=maxf(q.shield,.8)
			if linked: wing_clear_shots(q.p,98.0,1)
		"rate":
			q.pet_rate_until=age+1.9
			if linked: q.fire=maxf(0,q.fire-.25)
		"reach":
			q.pet_reach_until=maxf(q.get("pet_reach_until",0.0),age+(3.4 if linked else 2.2))
		"speed":
			q.pet_speed_until=age+1.9
			if linked: q.shield=maxf(q.shield,.35)
		"recovery":
			if q.cool<=.25: return false
			q.cool=maxf(0,q.cool-(1.25 if linked else .75))
		"income":
			q.wallet+=2 if linked and q.wallet<8 else 1
		"pull":
			var moved := false
			var reach: float=285.0 if linked else 205.0
			for pickup in salvage:
				if pickup.used or pickup.get("repair",false) or pickup.get("key",false) or pickup.has("transmission"): continue
				if pickup.p.distance_squared_to(point)>reach*reach: continue
				pickup.p=pickup.p.move_toward(q.p,160.0)
				moved=true
			if not moved: return false
		"power","pierce","spread","blade":
			var target = nearest(point,swarm)
			if target==null: return false
			var distance: float = point.distance_to(target.p)
			if stat=="blade":
				var radius: float=112.0 if linked else 82.0
				if distance>radius: return false
				radial_hit(point,radius,1.7,tint,buddy[0])
			else:
				if distance>325.0: return false
				var angles: Array=[-.30,-.16,0.0,.16,.30] if linked and stat=="spread" else [-.16,0.0,.16] if stat=="spread" else [0.0]
				for angle in angles:
					var heading := point.direction_to(target.p).rotated(angle)
					rounds.append({"p":point,"v":heading*470.0,"left":.76,
						"power":3.0 if stat=="power" else 1.8 if stat=="pierce" else 1.15,
						"color":tint,"pierce":(3 if linked else 2) if stat=="pierce" else 0,"pilot":pilot,"weapon":buddy[0],"hit":[]})
				if linked and stat=="power":
					var flank=nearest(point,swarm.filter(func(e): return not is_same(e,target)))
					if flank!=null and point.distance_squared_to(flank.p)<=325.0*325.0:
						rounds.append({"p":point,"v":point.direction_to(flank.p)*470.0,"left":.76,"power":1.5,
							"color":tint,"pierce":0,"pilot":pilot,"weapon":buddy[0],"hit":[]})
		_: return false
	weapon_traces.append({"p":point,"radius":18.0,"life":.25,"color":tint})
	return true

func fire_secondary(q,dt):
	q.secondary_clock-=dt
	if q.secondary_clock>0: return
	if q.hardpoint=="Cold Snap":
		freeze_shots(q)
		return
	if q.hardpoint=="Scrap Cannon": return
	var target=nearest(q.p,swarm+ore_deposits)
	if q.hardpoint=="Magnet Launcher": target=nearest(q.p,swarm)
	if target==null: return
	var rank=q.modules[q.hardpoint]
	var distance=q.p.distance_to(target.p)
	var split=split_rail_rank(q)
	var copies=1+split
	var power_scale=pow(SPLIT_RAIL_DAMAGE,split)
	var direction: Vector2=q.p.direction_to(target.p)
	var sideways=direction.orthogonal() if direction!=Vector2.ZERO else Vector2.from_angle(q.a).orthogonal()
	match q.hardpoint:
		"Arc coil":
			if distance>205: return
			var origin=q.p
			var candidates=swarm+ore_deposits
			var power: float = (1.15+rank*.25)*copies*power_scale
			for jump in rank+1:
				if target==null or (jump>0 and origin.distance_to(target.p)>100): break
				var midpoint=origin.lerp(target.p,.5)
				var side=origin.direction_to(target.p).orthogonal()
				for copy in copies:
					var bend=midpoint+side*(8+(copy-split*.5)*18)
					weapon_traces.append({"path":PackedVector2Array([origin,bend,target.p]),"life":.18,"color":Color("#91eee8")})
				hit_target(target,power,.12,origin,"Arc coil")
				origin=target.p
				candidates.erase(target)
				target=nearest(origin,candidates)
			q.secondary_clock=secondary_interval(q,2.65)
			cue("arc",-18)
		"Seeker rack":
			if distance>270: return
			for copy in copies:
				var offset=copy-split*.5
				missiles.append({"p":q.p+sideways*offset*12,"dir":direction.rotated(offset*.26),
					"target":target,"life":1.8,"rank":rank,"color":q.color,"power_scale":power_scale})
			q.secondary_clock=secondary_interval(q,3.45)
			cue("seeker",-18)
		"Pulse emitter":
			var radius=84+rank*12
			if distance>radius: return
			for copy in copies:
				radial_hit(q.p+sideways*(copy-split*.5)*24,radius,(1+rank)*power_scale,q.color,"Pulse emitter")
			q.secondary_clock=secondary_interval(q,3.0)
			cue("pulse",-17)
		"Lance beam":
			var reach=280+rank*20
			if distance>reach: return
			for copy in copies:
				var offset=ceili(copy*.5)*(.12 if copy%2==1 else -.12)
				fire_lance(q.p,target.p,reach,(1+rank)*power_scale,offset,ICE,"Lance beam")
			q.secondary_clock=secondary_interval(q,4.05)
			cue("arc",-16,.7)
		"Shard fan":
			var reach=145.0
			if distance>reach: return
			var count=(3+rank*2)*copies
			var aim=q.p.angle_to_point(target.p)
			var half_angle=.46+.06*split
			for shard in count:
				var dir=Vector2.from_angle(aim+lerpf(-half_angle,half_angle,float(shard)/(count-1)))
				rounds.append({"p":q.p,"v":dir*460,"left":reach/460,"power":.65*power_scale,"color":ROSE,"pierce":0,"weapon":"Shard fan","hit":[]})
			q.secondary_clock=secondary_interval(q,2.9)
			cue("laser",-15,.65)
		"Rift mine":
			if distance>150: return
			for copy in copies:
				var p=(q.p+sideways*(copy-split*.5)*24).clamp(ARENA_MIN,ARENA_MAX)
				rift_mines.append({"p":p,"life":5.0,"arm":.38,"radius":56+rank*10,"power":(2+rank)*power_scale})
			q.secondary_clock=secondary_interval(q,3.8)
			cue("seeker",-22,.75)
		"Magnet Launcher":
			if distance>280 or target not in swarm: return
			var others := swarm.filter(func(enemy):return not is_same(enemy,target))
			var partner=nearest(target.p,others)
			var power: float = (.65+rank*.75)*copies*power_scale
			hit_target(target,power,.12,q.p,"Magnet Launcher")
			if partner!=null and target.p.distance_to(partner.p)<=195:
				var midpoint: Vector2 = (target.p+partner.p)*.5
				for enemy in [target,partner]:
					enemy.magnet={"p":midpoint,"left":1.25,"force":150.0+rank*34.0}
				hit_target(partner,power,.12,target.p,"Magnet Launcher")
				weapon_traces.append({"path":PackedVector2Array([target.p,partner.p]),"life":.36,"color":RIFT_TINT,"width":4})
			else:
				weapon_traces.append({"path":PackedVector2Array([q.p,target.p]),"life":.22,"color":RIFT_TINT,"width":3})
			q.secondary_clock=secondary_interval(q,3.5)
			cue("arc",-17,.82)
		"Return Blade":
			if distance>235: return
			var pilot := FlightSave.target_index(pilots,q)
			q.blade_serial=q.get("blade_serial",0)+1
			for copy in copies:
				return_blades.append({"p":q.p,"v":direction.rotated((copy-split*.5)*.24)*490.0,
					"out":.48,"life":2.25,"pilot":pilot,"serial":q.blade_serial*4+copy,
					"power":(1+rank)*power_scale,"color":q.color})
			q.secondary_clock=secondary_interval(q,3.35)
			cue("seeker",-17,1.3)

func vent_chamber(q: Dictionary):
	var heat: int = q.get("heat",0)
	if heat<3: return
	q.heat=0
	radial_hit(q.p,64.0+heat*5,(1.2+.42*heat)*q.modules["Hot Chamber"],GOLD)
	cue("pulse",-16,1.26)

func fire_scrap_cannon(q: Dictionary, pilot: int):
	if q.hardpoint!="Scrap Cannon" or q.wallet<1 or q.get("cannon_cool",0.0)>0: return
	var aim: Vector2 = pilot_aim(pilot)
	if aim.length()<=RAIL_AIM_DEADZONE:
		var target=nearest(q.p,swarm)
		aim=q.p.direction_to(target.p) if target!=null else Vector2.from_angle(q.a)
		if aim==Vector2.ZERO: aim=Vector2.from_angle(q.a)
	var rank: int = q.modules[q.hardpoint]
	var split: int = split_rail_rank(q)
	q.wallet-=1
	q.cannon_cool=secondary_interval(q,1.15)
	for copy in split+1:
		var heading := aim.normalized().rotated((copy-split*.5)*.24)
		var velocity := heading*680.0
		rounds.append({"p":q.p+heading*12,"v":velocity,"left":.56,"power":(6+rank*3)*pow(SPLIT_RAIL_DAMAGE,split),
			"color":GOLD,"pierce":0,"splash":55+rank*9,"hit":[]})
	cue("laser",-11,.53)

func freeze_shots(q: Dictionary):
	var rank: int = q.modules["Cold Snap"]
	var split: int = split_rail_rank(q)
	var radius := 117.0+rank*14
	var candidates := threats.filter(func(shot): return shot.get("ice",0.0)<=0 and q.p.distance_squared_to(shot.p)<radius*radius)
	if candidates.is_empty(): return
	candidates.sort_custom(func(a,b): return q.p.distance_squared_to(a.p)<q.p.distance_squared_to(b.p))
	for i in mini((4+rank*2)*(1+split),candidates.size()):
		candidates[i].ice=2.1+.25*rank
		candidates[i].ice_power=(.65+.3*rank)*pow(SPLIT_RAIL_DAMAGE,split)
	weapon_traces.append({"p":q.p,"radius":radius,"life":.30,"color":ICE})
	q.secondary_clock=secondary_interval(q,3.25)
	cue("pulse",-17,1.42)

func move_return_blades(dt: float):
	for blade in return_blades:
		var q: Dictionary = pilots[blade.pilot]
		var origin: Vector2 = blade.p
		blade.life-=dt
		blade.out-=dt
		if blade.out<=0:
			blade.p=origin.move_toward(q.p,610.0*dt)
			if blade.p.distance_squared_to(q.p)<81.0: blade.life=0.0
		else:
			blade.p=origin+blade.v*dt
		var mark: int = blade.serial*2+(1 if blade.out<=0 else 0)
		for target in swarm+ore_deposits:
			if target.hp<=0 or projectile_contact(origin,blade.p,target.p,target.r+11)<0: continue
			var marks: Dictionary = target.get("blade_marks",{})
			var recent: Array = marks.get(blade.pilot,[])
			if mark in recent: continue
			recent.append(mark)
			if recent.size()>12: recent.pop_front()
			marks[blade.pilot]=recent
			target.blade_marks=marks
			hit_target(target,blade.power,.12)
	return_blades=return_blades.filter(func(blade): return blade.life>0)

func sweep_crystals(origin: Vector2, heading: float, distance: float):
	var end := origin+Vector2.from_angle(heading)*distance
	for pickup in salvage:
		if not pickup.get("repair",false) and not pickup.get("scrap",false):
			if projectile_contact(origin,end,pickup.p,26.0)>=0: pickup.p=origin

func fire_lance(origin: Vector2, target: Vector2, reach: float, power: float, angle_offset := 0.0, tint := ICE, weapon := ""):
	var direction=origin.direction_to(target)
	if direction==Vector2.ZERO: direction=Vector2.RIGHT
	var end=origin+direction.rotated(angle_offset)*reach
	var cover := stage_shot_contact(origin,end)
	if not cover.is_empty(): end=origin.lerp(end,cover.fraction)
	weapon_traces.append({"path":PackedVector2Array([origin,end]),"life":.18,"color":tint,"width":7.0})
	for entity in swarm+ore_deposits:
		if entity.hp<=0: continue
		var closest=Geometry2D.get_closest_point_to_segment(entity.p,origin,end)
		if closest.distance_squared_to(entity.p)<=pow(entity.r+3,2):
			hit_target(entity,power,.15,origin,weapon)

func move_rift_mines(dt):
	if rift_mines.is_empty(): return
	var targets=swarm+ore_deposits
	for mine in rift_mines:
		mine.life-=dt
		mine.arm-=dt
		if mine.life<=0 or mine.arm>0: continue
		for entity in targets:
			if entity.hp>0 and mine.p.distance_squared_to(entity.p)<=pow(RIFT_TRIGGER_RADIUS+entity.r,2):
				radial_hit(mine.p,mine.radius,mine.power,RIFT_TINT)
				cue("pulse",-16,.7)
				mine.life=0
				break
	rift_mines=rift_mines.filter(func(mine): return mine.life>0)

func radial_hit(origin,radius,power,tint,weapon := ""):
	weapon_traces.append({"p":origin,"radius":radius,"life":.30,"color":tint})
	for entity in swarm+ore_deposits:
		if entity.hp>0 and origin.distance_to(entity.p)<=radius+entity.r:
			hit_target(entity,power,.15,origin,weapon)

func move_missiles(dt):
	for missile in missiles:
		missile.life-=dt
		if missile.target.hp<=0:
			var replacement=nearest(missile.p,swarm+ore_deposits)
			if replacement!=null: missile.target=replacement
		var target=missile.target
		if target.hp>0:
			missile.dir=Vector2.from_angle(rotate_toward(missile.dir.angle(),missile.p.angle_to_point(target.p),8*dt))
		missile.p+=missile.dir*245*dt
		if target.hp>0 and missile.p.distance_to(target.p)<=target.r+8:
			var power_scale=missile.get("power_scale",1.0)
			hit_target(target,(1+missile.rank*.8)*power_scale,.12,missile.p,"Seeker rack")
			radial_hit(missile.p,40+10*missile.rank,.8*power_scale,GOLD,"Seeker rack")
			cue("pulse",-20,1.4)
			missile.life=0
	missiles=missiles.filter(func(missile): return missile.life>0)

func spawn_ore_deposit():
	var pilot=nearest(crew_center(),pilots)
	if pilot==null: return
	var offset=Vector2.from_angle(rng.randf_range(-PI/3,PI/3))*rng.randf_range(180,230)
	if pilot.p.x>ARENA_SIZE.x*.5: offset.x=-offset.x
	var p := safe_flight_site(pilot.p,offset,ORE_RADIUS+16)
	ore_deposits.append({"p":p,"r":ORE_RADIUS,"hp":ORE_HULL,"maxhp":ORE_HULL,"flash":0.0,"cut":[0.0,0.0,0.0,0.0]})

func update_ore_deposits(dt):
	for ore in ore_deposits:
		ore.flash-=dt
		for i in squad:
			ore.cut[i]-=dt
			var q=pilots[i]
			if q.hp>0: orbit_blade_hit(q,ore,i,q.p.distance_to(ore.p))

func spawn_enemy(kind) -> Dictionary:
	var center := crew_center()
	var living := pilots.filter(func(pilot): return pilot.hp>0)
	if living.size()>1 and living[0].p.distance_squared_to(living[1].p)>420.0*420.0:
		center=living[rng.randi_range(0,living.size()-1)].p
	var bearing := rng.randf_range(0,TAU)
	var p := center
	for attempt in 8:
		p=(center+Vector2.from_angle(bearing+attempt*TAU/8)*Vector2(500,345)).clamp(ARENA_MIN,ARENA_MAX)
		if p.distance_squared_to(center)>=305.0*305.0: break
	var data: Array
	if Encounters.ENEMIES.has(kind):
		var featured: Array = Encounters.ENEMIES[kind]
		var scale_factor: float = 1.0+.32*(squad-1)
		data=[featured[1],float(featured[2])*scale_factor,featured[3]]
	else:
		data={"drone":[11,1+int(age/42),64],"raider":[10,3+int(age/75),116],"spitter":[14,3+int(age/70),54],"lancer":[16,4+int(age/60),60],"sentinel":[21,10+int(age/40),42],"bomber":[17,5+int(age/65),82],"stalker":[13,5+int(age/70),110],"disruptor":[19,8+int(age/55),55],"elite":[32,65+int(age/4),65],"warden":[38,0,78]}[kind]
	if kind=="warden":
		var approach := -325.0 if center.y>ARENA_SIZE.y*.35 else 325.0
		p=(center+Vector2(0,approach)).clamp(WARDEN_MIN,WARDEN_MAX)
		data[1]=warden_max_hull()
	else:
		data[1]*=DANGERS[run_danger][3]
	data[2]*=DANGERS[run_danger][4]
	var enemy={"kind":kind,"p":p,"r":data[0],"hp":data[1],"maxhp":data[1],"speed":data[2],"face":0.0,"aim":0.0,"warn":0.0,"timer":rng.randf_range(1.3,3),"phase":0,"reinforce":7.0,"pattern":0,"flash":0.0,"cut":[0.0,0.0,0.0,0.0]}
	if kind=="warden":
		enemy.timer=.65
		enemy.shift=0.0
		enemy.remix=run_remix
	swarm.append(enemy)
	return enemy

# Scale against the squad's actual rail output, with a floor for blade builds.
func warden_hull():
	var output=0.0
	for q in pilots:
		var rate := rail_interval(q)
		var critical=1+minf(1,.15*q.cargo.get("Static spool",0))
		output+=q.power/rate*critical*(1+maxi(0,q.spread-1)*.6)+q.blade/.4
	return int(465*squad+minf(1335*squad,output*18))

func warden_max_hull():
	var format_scale := .53 if run_mode in ["Quick Flight",ChallengeCards.MODE] else .72 if run_mode=="Boss Circuit" else 1.0
	return warden_hull()*DANGERS[run_danger][3]*(.75 if run_danger>=5 else 1.0)*format_scale

func warden_phase(e):
	for phase in WARDEN_THRESHOLDS.size():
		if e.hp>e.maxhp*WARDEN_THRESHOLDS[phase]: return phase
	return WARDEN_THRESHOLDS.size()

func hit_target(target,power,flash,origin := Vector2.INF,weapon := "",pilot := -1):
	if target.get("kind")=="chicken":
		ChickenEvent.hit(self,target,power,flash)
		return
	if target.has("objective"):
		contract_director.hit(target,power)
		return
	if target.get("kind","").is_empty()==false:
		power*=encounter_director.target_guard(target,origin)
		if squad>1 and pilot>=0: power*=crossfire_multiplier(target,origin,pilot)
	if run_mode=="Test Range": trials.hit(target,power)
	var remaining: float=target.hp-power
	if target.get("kind")=="warden":
		if target.shift>0: return
		if target.phase<WARDEN_THRESHOLDS.size():
			# Any weapon can reach the next threshold. Only the next phase can take the rest.
			var threshold: float=target.maxhp*WARDEN_THRESHOLDS[target.phase]
			remaining=maxf(remaining,minf(target.hp,threshold))
			if remaining==target.hp: return
	target.hp=remaining
	target.flash=flash
	if target.get("bounty",false): target.last_weapon="Rail" if weapon=="Dash rail" else weapon
	if not target.has("kind") and pilot>=0: target.last_pilot=pilot
	if target.has("kind") and target.hp<=0 and pilot>=0:
		var shooter: Dictionary = pilots[pilot]
		if (shooter.rig=="Interceptor" and weapon=="Dash rail") or (shooter.rig=="Moth" and weapon=="Orbit blades"):
			shooter.mastery=shooter.get("mastery",0)+1

func crossfire_multiplier(enemy: Dictionary, origin: Vector2, pilot: int) -> float:
	var bonus := 1.0
	if enemy.get("crossfire",false):
		bonus=1.65
		enemy.crossfire=false
		weapon_traces.append({"p":enemy.p,"radius":enemy.r+18,"life":.28,"color":GOLD})
	var side := Vector2(enemy.p).direction_to(origin)
	var mark: Dictionary = enemy.get("crossfire_mark",{})
	if mark.get("pilot",pilot)!=pilot and age-mark.get("at",-INF)<1.0 and side.dot(mark.side)<-.48:
		enemy.crossfire=true
		weapon_traces.append({"p":enemy.p,"radius":enemy.r+11,"life":.25,"color":ICE})
	enemy.crossfire_mark={"pilot":pilot,"side":side,"at":age}
	return bonus

func move_warden(e,ray,distance,dt,reinforcements) -> float:
	var phase=warden_phase(e)
	if phase>e.phase:
		e.phase=phase
		e.shift=WARDEN_PHASE_SHIFT
		e.warn=0.0
		e.pattern=0
		e.timer=0.0
		e.erase("charge_to")
		e.reinforce=minf(e.reinforce,1.8)
		announce(WARDEN_PHASE_MESSAGES[phase])
		cue("alarm")
	if e.shift>0:
		e.shift=maxf(0,e.shift-dt)
		return 1.5
	e.p=e.p.clamp(WARDEN_MIN,WARDEN_MAX)
	if phase>0:
		e.reinforce-=dt
		if e.reinforce<=0:
			e.reinforce=WARDEN_REINFORCEMENT_INTERVALS[phase]
			var support_count: int = swarm.filter(func(enemy): return enemy.kind!="warden" and enemy.hp>0).size()+reinforcements.size()
			var slots := WARDEN_SUPPORT_LIMIT-support_count
			if slots>0: reinforcements.append_array(WARDEN_REINFORCEMENTS[phase].slice(0,slots))
	if e.has("charge_to"):
		e.face=e.aim
		e.p=e.p.move_toward(e.charge_to,e.speed*(6 if phase==1 else 7)*dt)
		if e.p==e.charge_to: e.erase("charge_to")
		return 2.0
	if e.warn>0:
		e.face=e.aim
		e.warn-=dt
		if e.warn<=0: enemy_volley(e)
	else:
		var ideal_range=[200.0,165.0,130.0][phase]
		var closing=clampf((distance-ideal_range)/75,-.65,1.0)
		var strafe=.85 if phase!=1 else -.75
		e.p=(e.p+(ray*closing+ray.orthogonal()*strafe)*e.speed*(1+phase*.24)*dt).clamp(WARDEN_MIN,WARDEN_MAX)
		e.timer-=dt
		if e.timer<=0:
			e.warn=WARDEN_WINDUP[warden_attack(e)]
			e.aim=e.face
	return 1.5

func move_swarm(dt):
	var reinforcements=[]
	for e in swarm:
		if e.hp<=0: continue
		var target=nearest(e.p,pilots)
		if target==null: return
		if e.kind!="warden":
			var best_distance: float = e.p.distance_squared_to(target.p)
			for pilot in pilots:
				var decoy: Dictionary = pilot.get("decoy",{})
				if decoy.get("left",0.0)<=0: continue
				var distance: float = e.p.distance_squared_to(decoy.p)*.56
				if distance<best_distance and distance<89000.0:
					best_distance=distance
					target={"p":decoy.p,"reach":rail_reach(pilot)}
			if contract.get("kind")=="tug" and e.kind in ["lancer","spitter","raider","disruptor"]:
				var tug: Dictionary = contract.objects[0]
				if not tug.used and e.p.distance_squared_to(tug.p)<best_distance*.90:
					target={"p":tug.p,"reach":230.0}
		var previous: Vector2=e.p
		var ray=e.p.direction_to(target.p)
		var d=e.p.distance_to(target.p)
		e.flash-=dt
		if e.get("ping",{}).get("life",0.0)>0: e.ping.life-=dt
		for i in squad: e.cut[i]-=dt
		e.face=ray.angle()
		var impact=1.0
		if e.kind=="warden":
			impact=move_warden(e,ray,d,dt,reinforcements)
		elif encounter_director.move(e,target,ray,d,dt,reinforcements):
			if e.hp<=0: continue
		elif e.kind=="bomber":
			e.p+=(ray*(1.0 if d>125 else -.8)+ray.orthogonal()*.5)*e.speed*dt
		elif e.kind=="sentinel":
			e.p+=(ray*(1.0 if d>250 else -.4)+ray.orthogonal()*.7)*e.speed*dt
		elif e.kind in ["raider","stalker"]:
			e.p+=(ray+ray.orthogonal()*.65*sin(age*4+e.pattern))*e.speed*dt
		elif e.kind=="drone" or d>minf(185,rail_reach(target)*.85):
			e.p+=ray*e.speed*dt
		if e.kind!="warden":
			if e.get("magnet",{}).get("left",0.0)>0:
				e.magnet.left-=dt
				e.p=e.p.move_toward(e.magnet.p,e.magnet.force*dt)
			e.p=stage_slide(previous,e.p+StageLayout.wind(stage_sites,e.p,age)*dt,float(e.r)*.7)
		apply_stage_contact(e,dt,false)
		if dt>0: e.velocity=((e.p-previous)/dt).limit_length(245.0)
		if e.kind not in ["drone","raider","warden","thief","courier","assembler","mirror_panel","wreck_panel","training_dummy"]:
			if e.warn>0:
				e.warn-=dt
				if e.warn<=0: enemy_volley(e)
			else:
				e.timer-=dt
				if e.timer<=0:
					e.warn=.9
					e.aim=e.face
					if StageLayout.in_aurora(stage_sites,e.p,age):
						e.aim+=sin(age*4+e.r)*.38
		for i in squad:
			var q=pilots[i]
			if q.hp<=0: continue
			var delta=q.p.distance_to(e.p)
			if delta<e.r+8 and not e.has("attached_to"):
				if e.kind=="latch" and q.boost<=0 and e.get("latch_after",0.0)<=age: e.attached_to=i
				damage(q,impact,enemy_source(e),"◆")
			if q.rig=="Needle" and q.boost>0 and delta>e.r+11 and delta<e.r+38 and not (e.get("close_pass",0)&(1<<i)):
				e.close_pass=e.get("close_pass",0)|(1<<i)
				q.mastery=q.get("mastery",0)+1
			orbit_blade_hit(q,e,i,delta)

	for entry in reinforcements:
		if entry is Dictionary:
			var spawned := spawn_enemy(entry.kind)
			spawned.p=entry.p
		else: spawn_enemy(entry)

func orbit_blade_hit(pilot,target,index,distance):
	if pilot.blade>0 and distance<44+target.r and target.cut[index]<=0:
		var split=split_rail_rank(pilot)
		hit_target(target,pilot.blade*(1+split)*pow(SPLIT_RAIL_DAMAGE,split),.12,pilot.p,"Orbit blades",index)
		target.cut[index]=.40*pow(SPLIT_RAIL_INTERVAL,split)

func enemy_volley(e):
	if e.kind=="warden":
		match warden_attack(e):
			WardenAttack.FAN:
				for offset in WARDEN_FAN:
					bolt(e,e.aim+offset,270,true)
					bolt(e,e.aim+offset,175,false)
			WardenAttack.RING:
				for i in 20: bolt(e,e.aim+(i+.5)*TAU/20,172,false)
			WardenAttack.CHARGE:
				e.charge_to=warden_charge_end(e.p,e.aim)
				cue("pulse",-10,.7)
			WardenAttack.SPLIT:
				for offset in WARDEN_SPLIT:
					bolt(e,e.aim+offset,285,true)
					bolt(e,e.aim+offset,190,false)
			WardenAttack.NOVA:
				for i in 22:
					bolt(e,e.aim+i*TAU/22,155,false)
					bolt(e,e.aim+(i+.5)*TAU/22,265,true)
		e.timer=[.75,.55,.35][e.phase]
	elif encounter_director.volley(e):
		pass
	elif e.kind=="lancer":
		for i in 3: bolt(e,e.aim,155+i*44,true)
	elif e.kind=="elite":
		for i in 16: bolt(e,e.pattern*.22+i*TAU/16,135,true)
		e.timer=1.5
	elif e.kind=="disruptor":
		for i in range(-2,3): bolt(e,e.aim+i*.18,190,false)
		e.timer=1.9
	elif e.kind=="bomber":
		for i in 10: bolt(e,e.pattern*.31+i*TAU/10,100,false)
		e.timer=2.3
	elif e.kind=="sentinel":
		for i in range(-2,3): bolt(e,e.aim+i*.32,165,true)
		e.timer=2.1
	else:
		for i in 3: bolt(e,e.aim+(i-1)*.19,132,false)
	if e.kind not in ["warden","bomber","sentinel","elite","disruptor"]: e.timer=maxf(1.7,2.8-age*.004)
	e.pattern+=1

func bolt(e,angle,speed,gold):
	var v=Vector2.from_angle(angle)
	var shot={"p":e.p+v*e.r,"v":v*speed,"left":11.0,"gold":gold,"source":enemy_source(e)}
	if e.kind=="warden": shot.impact=1.5
	threats.append(shot)

func enemy_source(enemy: Dictionary) -> String:
	return Encounters.ENEMIES.get(enemy.kind,[str(enemy.kind).capitalize()])[0]

func update_edge_fog(pilot: Dictionary, dt: float):
	if BATTLEFIELD.has_point(pilot.p):
		pilot.fog_left=0.0
		return
	var time_left: float = pilot.get("fog_left",0.0)
	pilot.fog_left=maxf(0.0,(time_left if time_left>0.0 else EDGE_FOG_GRACE)-dt)
	if pilot.fog_left>.000001: return
	pilot.fog_left=0.0
	if run_mode=="Test Range":
		trials.fog(pilot)
		return
	damage(pilot,1.0,"Boundary fog","!",true)
	weapon_traces.append({"p":pilot.p,"life":EDGE_FOG_BLAST_TIME,"color":GOLD,"fog_blast":true})
	burst(pilot.p,GOLD,28)
	shake=8.0
	cue("break",-8,.64)

func damage(q,impact=1.0,source := "Impact",icon := "•",fatal := false):
	if q.hp<=0 or (not fatal and (q.shield>0 or run_mode=="Test Range")): return
	var previous: float = q.hp
	collection_count(q,"hits")
	q.hp=0.0 if fatal else maxf(0.0,q.hp-DANGERS[run_danger][5]*impact)
	if q.hp<=0: q.fog_left=0.0
	if q.rig=="Anvil": q.mastery=q.get("mastery",0)+1
	var causes: Dictionary = q.get("damage_sources",{})
	causes[source]=causes.get(source,0)+1
	q.damage_sources=causes
	var history: Array = q.get("last_hits",[])
	history.append({"at":age,"source":source,"icon":icon,"amount":previous-q.hp,"remaining":q.hp})
	while history.size()>7: history.pop_front()
	q.last_hits=history
	if contract.get("kind")=="clean": contract.failed=true
	for wing in pilots:
		if is_same(wing,q) or wing.hp<=0 or wing.get("wing_guard_cool",0.0)>0: continue
		var guard_rank: int = wing.modules.get("Wing Guard",0)
		if guard_rank>0:
			wing.shield=maxf(wing.shield,.38+.24*guard_rank)
			wing.wing_guard_cool=2.2
	q.shield=1.15
	q.impact_flash=.28
	q.erase("dash_buffer")
	q.erase("dodge_armed")
	shake=3.8
	burst(q.p,q.color,12)
	weapon_traces.append({"p":q.p,"radius":42.0,"life":.24,"color":ROSE})
	cue("hit")
	var reprisal_power=q.get("reprisal",0)
	if q.hp>0 and q.get("pet","")=="Bristleback":
		if q.get("wing_link",false): wing_clear_shots(q.p,112.0,2)
		var pet_position := Collection.orbit_position(q,0,age)
		for shard in 10:
			var heading := Vector2.from_angle(q.a+shard*TAU/10)
			rounds.append({"p":pet_position+heading*5,"v":heading*440,"left":.32,
				"power":1.5,"color":Collection.tint("reprisal"),"pierce":0,"weapon":"Bristleback","hit":[]})
	if reprisal_power>0:
		for shard in 10:
			var heading=Vector2.from_angle(q.a+shard*TAU/10)
			rounds.append({"p":q.p+heading*6,"v":heading*440,"left":144.0/440,
				"power":reprisal_power,"color":GOLD,"pierce":0,"hit":[]})
		cue("laser",-13,.46)
		if q.links.has("Last Thunder"):
			fire_lance(q.p,q.p+Vector2.from_angle(q.a),210.0,reprisal_power+q.get("dash_lance",0))
	if q.hp==0 and squad>1:
		announce("PILOT DOWN    /    Hold close to revive")
		radio("Dispatch · Wingmate down. Stay close or tow them to cover.")
		cue("warning",-14,.78)
	elif q.hp>0 and q.hp<=1:
		cue("warning",-16)

func move_ammo(dt):
	var targets=swarm+ore_deposits
	for objective in contract.get("objects",[]):
		if objective.objective in ["node","antenna"] and not objective.used: targets.append(objective)
	var refracted: Array = []
	for b in rounds:
		var origin: Vector2=b.p
		var end: Vector2 = origin+b.v*minf(dt,b.left)
		var cover := stage_shot_contact(origin,end,b.get("rail",false) and not b.get("refracted",false))
		if b.get("rail",false):
			var obstacle_fraction: float = cover.get("fraction",1.01)
			for shot in threats:
				if shot.get("ice",0.0)<=0: continue
				var contact := projectile_contact(origin,end,shot.p,9.0)
				if contact>=0 and contact<obstacle_fraction:
					obstacle_fraction=contact
					cover={"kind":"ice","fraction":contact,"shot":shot}
		b.p=origin.lerp(end,cover.fraction) if not cover.is_empty() else end
		b.left-=dt
		var hits: Array=b.get("hit",[])
		var spent := false
		while true:
			var impact=null
			var earliest=INF
			for e in targets:
				if e.hp<=0 or e.get("used",false) or hits.has(e): continue
				var fraction=projectile_contact(origin,b.p,e.p,e.r+4)
				if fraction>=0 and fraction<earliest:
					earliest=fraction
					impact=e
			if impact==null: break
			var point: Vector2 = origin.lerp(b.p,earliest)
			var previous_hp: float = impact.hp
			hit_target(impact,b.power,.11,origin,b.get("weapon",""),b.get("pilot",-1))
			if b.get("rail",false) and impact.hp<previous_hp and impact.get("spark_after",0.0)<=age:
				impact.spark_after=age+.08
				var spark: Vector2 = b.v.normalized()*11.0
				weapon_traces.append({"path":PackedVector2Array([point-spark,point+spark*.5]),"life":.12,"color":b.color,"width":3.0})
			if impact.get("kind")=="mirror" and b.get("rail",false):
				impact.echo_spread=b.get("spread",1)
				impact.echo_pierce=b.get("pierce",0)
			hits.append(impact)
			if not impact.has("kind") and b.get("press",0)>0 and impact.get("press_after",0.0)<=age:
				impact.press_after=age+.22
				var heading: Vector2 = b.v.normalized()
				spray_shards(impact.p+heading*(impact.r+5),heading,b.press*.85,refracted)
			if b.get("pierce",0)<=0:
				b.p=point
				b.left=0
				spent=true
				break
			b.pierce-=1
		if not cover.is_empty():
			if cover.kind=="ice" and not spent:
				var frozen: Dictionary = cover.shot
				frozen.left=0.0
				frozen.ice=0.0
				spray_shards(frozen.p,b.v.normalized(),frozen.ice_power,refracted)
				burst(frozen.p,ICE,7)
			elif cover.kind=="prism" and b.left>0:
				for angle in [-.22,.22]:
					var branch: Dictionary = b.duplicate()
					branch.v=b.v.rotated(angle)
					branch.power*=.62
					branch.refracted=true
					branch.hit=hits.duplicate()
					refracted.append(branch)
			b.left=0
		if b.has("splash") and b.left<=0:
			radial_hit(b.p,b.splash,b.power*.65,GOLD)
	rounds.append_array(refracted)
	for b in threats:
		if b.left<=0: continue
		if b.get("ice",0.0)>0:
			b.ice-=dt
			continue
		var origin: Vector2=b.p
		var end: Vector2 = origin+b.v*minf(dt,b.left)
		var cover := stage_shot_contact(origin,end)
		b.p=origin.lerp(end,cover.fraction) if not cover.is_empty() else end
		b.left-=dt
		var impact=null
		var earliest=INF
		var decoy_hit: Dictionary = {}
		for q in pilots:
			if q.hp<=0: continue
			var radius := 23.0 if covers_wingmate(q) else 10.5
			var fraction=projectile_contact(origin,b.p,q.p,radius)
			if fraction>=0 and fraction<earliest:
				earliest=fraction
				impact=q
		for objective in contract.get("objects",[]):
			if objective.objective not in ["tug","antenna"] or objective.used: continue
			var fraction := projectile_contact(origin,b.p,objective.p,objective.r)
			if fraction>=0 and fraction<earliest:
				earliest=fraction
				impact=objective
		for q in pilots:
			var decoy: Dictionary = q.get("decoy",{})
			if decoy.get("left",0.0)<=0: continue
			var fraction=projectile_contact(origin,b.p,decoy.p,13.0)
			if fraction>=0 and fraction<earliest:
				earliest=fraction
				impact=null
				decoy_hit=decoy
		if not decoy_hit.is_empty():
			decoy_hit.left=maxf(0.0,decoy_hit.left-.4)
			b.left=0
		elif impact!=null:
			# A round that already hit cannot consume one of a linked pet's defensive clears.
			b.left=0
			if impact.has("objective"): contract_director.hit(impact,b.get("impact",1.0))
			elif impact.get("dodge_armed",false) and impact.boost>0 and impact.shield>0:
				reward_dodge(impact,origin.lerp(b.p,earliest),b.v)
			else: damage(impact,b.get("impact",1.0),b.get("source","Incoming fire"),"▲" if b.gold else "•")
		if not cover.is_empty(): b.left=0
	var bounds := Rect2(Vector2(-25,32),ARENA_SIZE+Vector2(50,30))
	rounds=rounds.filter(func(b):return b.left>0 and bounds.has_point(b.p))
	threats=threats.filter(func(b):return b.left>0 and bounds.has_point(b.p))

func reward_dodge(pilot: Dictionary, contact: Vector2, velocity: Vector2) -> void:
	pilot.erase("dodge_armed")
	pilot.cool=maxf(0.0,pilot.cool-dash_interval(pilot)*DODGE_RECHARGE)
	var direction := velocity.normalized()
	var side := direction.orthogonal()*13.0
	var tip := contact+direction*17.0
	var trace := PackedVector2Array([contact-side,tip,contact+side])
	weapon_traces.append({"path":trace,"life":.30,"color":GOLD})
	weapon_traces.append({"p":pilot.p,"radius":48.0,"life":.30,"color":GOLD})
	cue("dodge",-12)

func spray_shards(origin: Vector2, heading: Vector2, power: float, destination: Array):
	for spread in [-.42,-.19,0.0,.19,.42]:
		var velocity := heading.rotated(spread)*430
		destination.append({"p":origin,"v":velocity,"left":.33,"color":ICE,"power":power,"pierce":0,"hit":[]})

func safe_flight_site(center: Vector2, offset: Vector2, margin: float) -> Vector2:
	var bounds := BATTLEFIELD.grow(-margin)
	var origin := center.clamp(bounds.position,bounds.end)
	var destination := (origin+offset).clamp(bounds.position,bounds.end)
	return stage_slide(origin,destination,margin).clamp(bounds.position,bounds.end)

func stage_slide(origin: Vector2, destination: Vector2, padding: float) -> Vector2:
	var point := destination
	for object in barriers_along(destination,destination):
		if object.kind=="prism": continue
		var center: Vector2 = object.p
		var radius: float = object.r+padding
		if point.distance_squared_to(center)>=radius*radius: continue
		var normal := center.direction_to(point)
		if normal==Vector2.ZERO: normal=center.direction_to(origin)
		if normal==Vector2.ZERO: normal=Vector2.UP
		point=center+normal*radius
	return point

func barriers_along(origin: Vector2, end: Vector2) -> Array:
	if stage_sites.is_empty(): return []
	if barrier_map!=run_map or barrier_age!=age or barrier_round!=active_round or barrier_site_count!=stage_sites.size():
		barrier_cells.clear()
		barrier_map=run_map
		barrier_age=age
		barrier_round=active_round
		barrier_site_count=stage_sites.size()
		for object in stage_sites:
			if object.kind!="prism" and not StageLayout.solid(object,age): continue
			var center := StageLayout.position(object,age)
			var extent := Vector2.ONE*(float(object.r)+36.0)
			var left := Vector2i(((center-extent)/STAGE_CELL).floor())
			var right := Vector2i(((center+extent)/STAGE_CELL).floor())
			var barrier := {"kind":object.kind,"p":center,"r":object.r}
			for x in range(left.x,right.x+1):
				for y in range(left.y,right.y+1):
					var cell := Vector2i(x,y)
					if not barrier_cells.has(cell): barrier_cells[cell]=[]
					barrier_cells[cell].append(barrier)
	if barrier_cells.is_empty(): return []
	var first := Vector2i((origin.min(end)/STAGE_CELL).floor())
	var last := Vector2i((origin.max(end)/STAGE_CELL).floor())
	if first==last: return barrier_cells.get(first,[])
	var candidates: Array = []
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			if barrier_cells.has(Vector2i(x,y)): candidates.append_array(barrier_cells[Vector2i(x,y)])
	return candidates

func apply_stage_contact(entity: Dictionary, dt: float, is_pilot: bool):
	if run_map not in ["Twin Gates","Ember Reach","Cinder Vault","Darkside Array"]: return
	var gate_lock := maxf(0.0,entity.get("gate_lock",0.0)-dt)
	if run_map=="Twin Gates": entity.gate_lock=gate_lock
	for object in stage_sites:
		if entity.p.distance_squared_to(object.p)>object.r*object.r: continue
		match object.kind:
			"vent":
				if StageLayout.vent_erupting(object,age):
					if is_pilot: damage(entity,1.0,"Heat vent","≈")
					else: hit_target(entity,16.0*dt,.08)
			"lamp":
				if is_pilot and not active_lamps.has(object.index):
					active_lamps[object.index]=true
					cue("select",-18)
			"gate":
				if gate_lock>0: continue
				var exit: Vector2 = stage_sites[object.index^1].p
				entity.p=exit+Vector2.from_angle(entity.get("a",entity.get("face",0.0)))*50
				entity.gate_lock=.75
				weapon_traces.append({"p":exit,"radius":46.0,"life":.3,"color":RIFT_TINT})
				break

func stage_shot_contact(origin: Vector2, end: Vector2, prism := false) -> Dictionary:
	var first := {}
	var earliest := INF
	var travel := origin.distance_to(end)
	for object in barriers_along(origin,end):
		if object.kind=="prism" and not prism: continue
		var center: Vector2 = object.p
		var radius: float = object.r
		if origin.distance_squared_to(center)>(radius+travel)*(radius+travel): continue
		var contact := projectile_contact(origin,end,center,radius)
		if contact>=0 and contact<earliest:
			earliest=contact
			first={"kind":object.kind,"fraction":contact}
	return first

func projectile_contact(origin: Vector2, end: Vector2, center: Vector2, radius: float) -> float:
	if origin.distance_squared_to(center)<=radius*radius: return 0.0
	if origin==end: return -1.0
	return Geometry2D.segment_intersects_circle(origin,end,center,radius)

func resolve_hits():
	if run_mode=="Test Range":
		if trials.key!="":
			trials.resolve()
			return false
		for target in swarm:
			if target.hp<=0:
				target.hp=target.maxhp
				target.p=target.get("restore_p",target.p)
				burst(target.p,ICE,12)
		return false
	for i in range(ore_deposits.size()-1,-1,-1):
		var ore=ore_deposits[i]
		if ore.hp>0: continue
		for side in [-1,1]:
			salvage.append({"p":ore.p+Vector2(side*16,side*10),"used":false,"scrap":true,"source_round":active_round})
		burst(ore.p,GOLD,16)
		cue("break",-14,.7)
		ore_deposits.remove_at(i)
		var culprit: int = ore.get("last_pilot",-1)
		if culprit>=0:
			for slot in squad:
				if slot==culprit: continue
				var wing: Dictionary = pilots[slot]
				var rank: int = wing.modules.get("Wing Salvage",0)
				if wing.hp>0 and rank>0: radial_hit(wing.p,91.0,rank*2.5,wing.color)
	var won=false
	var divisions: Array = []
	for e in swarm:
		if e.hp>0 or e.get("escaped",false): continue
		if e.get("bounty",false) and contract.get("kind")=="bounty":
			if e.get("last_weapon","")==contract.weapon: update_contract("bounty",1)
			else: contract.failed=true
		var boss: bool = e.kind in ["warden","black_box"]
		won=won or boss
		score+=1500 if boss else 150 if e.kind in Encounters.ELITES else 25 if e.kind=="drone" else 60
		match e.kind:
			"courier":
				couriers_caught+=1
				for pilot in pilots: pilot.wallet+=8
				announce("COURIER CAUGHT   /   +8 SCRAP EACH")
			"splitter":
				divisions.append(e)
			"split_half":
				var mate: Dictionary = encounter_director.find_partner(e,"split_half")
				if not mate.is_empty():
					mate.fury="ring" if e.get("orbit_index",0)==0 else "fan"
					mate.timer=minf(mate.timer,.2)
		kills+=1
		chain+=1
		chain_left=CHAIN_WINDOW
		best_chain=maxi(best_chain,chain)
		update_contract("chain",chain)
		if chain%5==0:
			score+=50
			cue("streak",-12,minf(1.6,1+chain*.024))
			burst(e.p,ICE,12)
		burst(e.p,GOLD if boss else ROSE,28 if boss else 9)
		salvage.append({"p":e.p.clamp(ARENA_MIN,ARENA_MAX),"used":false})
		if e.kind=="thief" and e.get("stolen",0)>0:
			salvage.append({"p":(e.p+Vector2(12,-4)).clamp(ARENA_MIN,ARENA_MAX),"used":false})
		cue("break",-18,rng.randf_range(.82,1.15))
	swarm=swarm.filter(func(e):return e.hp>0)
	for parent in divisions:
		for side in 2:
			var child: Dictionary = encounter_director.add_support("split_half",parent,side)
			child.p=(parent.p+Vector2(94*side-47,25)).clamp(ARENA_MIN,ARENA_MAX)
			child.fury=""
	if not won or swarm.any(func(e): return e.kind in ["warden","black_box"]): return false
	if boss_clear_seconds<0 and boss_started_at>=0: boss_clear_seconds=age-boss_started_at
	if secret_key and not secret_encounter:
		secret_encounter=true
		encounter_director.start("black_box")
		announce("SECRET ENCOUNTER   /   WARDEN BLACK BOX")
		cue("alarm",-12,.78)
		return false
	return true

func collect(dt) -> bool:
	var pulsed=false
	for g in salvage:
		if g.used: continue
		if g.has("transmission"):
			var closest=nearest(g.p,pilots)
			if closest!=null and g.p.distance_squared_to(closest.p)<43.0*43.0:
				g.used=true
				if g.transmission not in run_transmissions: run_transmissions.append(g.transmission)
				archive.collect_transmission(g.transmission)
				announce("TRANSMISSION RECOVERED   /   "+PilotArchive.TRANSMISSIONS[g.transmission][0])
				cue("contract",-13,1.22)
			continue
		if g.get("key",false):
			var pilot=nearest(g.p,pilots)
			if pilot!=null and g.p.distance_squared_to(pilot.p)<27.0*27.0:
				secret_key=true
				g.used=true
				announce("BLACK BOX KEY RECOVERED")
				cue("contract",-12)
			continue
		if g.get("repair",false):
			for pilot in pilots:
				if pilot.hp>0 and pilot.hp<pilot.maxhp and g.p.distance_squared_to(pilot.p)<=24.0*24.0:
					repair_hull(pilot,1)
					g.used=true
					break
			continue
		var q=nearest(g.p,pilots)
		if q==null: break
		var d=g.p.distance_to(q.p)
		if d<16:
			var ore_scrap=g.get("scrap",false)
			if not ore_scrap:
				xp+=1
				collection_count(q,"crystals")
				if q.get("pet","")=="Geode Pup":
					q.pet_charge=(q.get("pet_charge",0)+1)%4
					if q.pet_charge==0:
						radial_hit(Collection.orbit_position(q,0,age),
							100.0,2.5,Collection.tint("crystal_burst"),"Geode Pup")
						if q.get("wing_link",false):
							for gem in salvage:
								if is_same(g,gem) or not Collection.loose_crystal(gem): continue
								if (gem.p as Vector2).distance_squared_to(q.p)<=160.0*160.0: gem.p=gem.p.move_toward(q.p,64.0)
						pulsed=true
				update_contract("crystals",1)
				q.cool=maxf(0.0,q.cool-gear_modifier(q,"crystal_dash"))
				var burst_power=q.get("crystal_burst",0)
				if burst_power>0:
					q.crystal_charge=(q.get("crystal_charge",0)+1)%CRYSTALS_PER_BURST
					if q.crystal_charge==0:
						radial_hit(q.p,112.0,burst_power,RIFT_TINT)
						if q.links.has("Last Star"): q.shield=maxf(q.shield,.55)
						cue("pulse",-13,1.18)
						pulsed=true
			elif g.get("source_round",0)==active_round: update_contract("ore",1)
			for pilot in pilots:
				var income=4+mini(4,pilot.cargo.get("Scrap prism",0)+pilot.income)
				pilot.fraction+=income*(2 if ore_scrap else 1)
				var divisor=8*squad
				pilot.wallet+=int(pilot.fraction/divisor)
				pilot.fraction%=divisor
			g.used=true
			cue("gem",-19)
		elif d<maxf(16,q.pull):
			g.p=g.p.move_toward(q.p,300*dt)
	salvage=salvage.filter(func(g):return not g.used)
	return pulsed

func repair_strength(pilot: Dictionary, amount: float) -> float:
	return amount*gear_modifier(pilot,"repairs",1.0)

func repair_hull(pilot,amount):
	pilot.hp=minf(pilot.maxhp,pilot.hp+repair_strength(pilot,amount))
	if state=="flight":
		burst(pilot.p,REPAIR_TINT,10)
		weapon_traces.append({"p":pilot.p,"radius":33.0,"life":.3,"color":REPAIR_TINT})
	cue("gem",-13,1.3)

func burst(p,color,count):
	for i in count:
		var v=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(29,144)
		var life=rng.randf_range(.14,.42)
		dust.append({"p":p,"v":v,"life":life,"maxlife":life,"color":color})

func update_music(dt: float) -> void:
	beat_timer -= dt
	if beat_timer > 0.0: return
	var flying: bool = state == "flight"
	var boss: bool = flying and boss_arrived and not endless_started
	var chicken := ChickenEvent.find(self) if flying else {}
	if chicken.get("accepted",false):
		beat_timer=maxf(0.0,beat_timer+SynthScore.chicken_interval(int(chicken.phase)))
		if music: SynthScore.play_chicken(audio,beat,int(chicken.phase))
		beat=(beat+1)%SynthScore.LOOP_LENGTH
		return
	var interval := 0.52
	if flying:
		interval = 0.215 if boss else 0.252
	beat_timer = maxf(0.0, beat_timer + interval)
	if music:
		if flying:
			var intensity := mini(3, chain / 5) if chain_left > 0.0 else 0
			SynthScore.play_flight(audio, beat, intensity, boss)
		elif state == "results":
			SynthScore.play_results(audio, beat, result_view.get("won", false))
		else:
			SynthScore.play_ambient(audio, beat)
	beat = (beat + 1) % SynthScore.LOOP_LENGTH

func settle_rewards():
	if xp>=xp_cost():
		xp-=xp_cost()
		level+=1
		offer_upgrade()
	else:
		start_exchange()

func reset_dock():
	dock.clear()
	dock_cursor.resize(squad)
	dock_cursor.fill(0)
	for i in squad:
		dock.append({"choices":[],"stock":[],"cost":4,"note":"","ready":false})

func offer_upgrade():
	reset_dock()
	cue("bell",-14,1.2)
	for i in squad:
		dock[i].choices=roll_modules(pilots[i],[])
	show_upgrade()

func module_groups(pilot) -> Array:
	var groups=[[pilot.hardpoint,"Pulse drive","Ion core","Split rail","Piercing rail","Drift Shot","Shard Press","Hot Chamber"],
		["Orbit blades","Repair bay","Afterimage Decoy"],["Long lens","Afterburner","Tractor array","Redline"]]
	if squad>1: groups[1].append_array(["Wing Salvage","Wing Guard","Wing Rescue"])
	return groups.map(func(group): return group.filter(func(key): return pilot.modules.get(key,0)<3))

func roll_modules(pilot,previous: Array) -> Array:
	var choices=[]
	var remaining=[]
	for pool in module_groups(pilot):
		if pool.is_empty(): continue
		choices.append(pick_module(pool,previous))
		remaining.append_array(pool)
	for slot in mini(DOCK_OFFER_LIMIT-choices.size(),remaining.size()):
		choices.append(pick_module(remaining,previous))
	return choices

func pick_module(pool: Array,previous: Array):
	var fresh=pool.filter(func(key): return key not in previous)
	var candidates=pool if fresh.is_empty() else fresh
	var key=candidates[rng.randi_range(0,candidates.size()-1)]
	pool.erase(key)
	return key

func show_upgrade():
	state="upgrade"
	draw_dock()

func install_module(key,pilot=0):
	if state!="upgrade" or dock[pilot].ready or key not in dock[pilot].choices: return
	fit_module(pilots[pilot],key)
	dock[pilot].note=key+" installed"
	cue("select")
	next_reward(pilot)

func next_reward(pilot=0):
	dock[pilot].ready=true
	if dock.all(func(entry): return entry.ready):
		if run_mode=="Boss Circuit": resume()
		else: settle_rewards()
	else: show_upgrade()

func fit_module(q,key):
	q.modules[key]=q.modules.get(key,0)+1
	match key:
		"Long lens": q.reach+=65
		"Afterburner":
			q.speed*=1.10
			q.recovery*=.88
		"Piercing rail": q.pierce+=1
		"Split rail":
			q.spread+=1
			q.power*=SPLIT_RAIL_DAMAGE
			for tag in q.get("gear_power",{}):
				var applied: Array = q.gear_power[tag]
				for index in applied.size(): applied[index]*=SPLIT_RAIL_DAMAGE
		"Pulse drive": q.rate=maxf(.16,q.rate*.90)
		"Ion core": q.power+=.5
		"Orbit blades": q.blade+=1
		"Tractor array": q.pull+=55
		"Repair bay":
			q.maxhp+=1
			if q.hp>0: q.hp=minf(q.maxhp,q.hp+repair_strength(q,2))

func start_exchange():
	reset_dock()
	for i in squad: restock(i)
	show_shop()

func leave_exchange(pilot=0):
	dock[pilot].ready=true
	if dock.all(func(entry): return entry.ready):
		if next_dock<=boss_start_time(): announce("WAVE %02d   /   Weapons online"%planned_round())
		begin_round()
		resume()
	else: show_shop()

func has_future_exchange() -> bool:
	return (endless_started or planned_round()<=survival_waves()) and run_mode not in ["Boss Circuit","Bounty Board","Test Range"]

func price_for(key,pilot=0):
	if Collection.PETS.has(key): return pet_price(key,pilot)
	var q: Dictionary = pilots[pilot]
	var discount := 0
	if pilot<dock.size() and key==dock[pilot].get("discount_item",""): discount=4
	return maxi(1,GOODS[key][0]+4*q.cargo.get(key,0)-q.get("exchange_voucher",0)-discount)

func remember_wishlist(pilot: int, wish: Array):
	if not online.running or pilot==online_pilot:
		var slot := 0 if online.running else pilot
		if settings.get_value("exchange","wishlist_%d"%slot,[])==wish: return
		settings.set_value("exchange","wishlist_%d"%slot,wish)
		save_settings()

func restock(pilot=0):
	var entry: Dictionary = dock[pilot]
	var stock: Array = entry.stock
	stock.clear()
	var q=pilots[pilot]
	var locked_items=q.get("locked_items",[])
	locked_items=locked_items.filter(func(key): return not Collection.PETS.has(key) or (pets_allowed() and key!=q.get("pet","") and key in q.get("unlocked_pets",[])))
	q.locked_items=locked_items
	stock.append_array(locked_items)
	var pet_offer := ""
	if pets_allowed() and stock.size()<DOCK_OFFER_LIMIT and not stock.any(func(key): return Collection.PETS.has(key)):
		var options: Array = q.get("unlocked_pets",[]).filter(func(key): return Collection.PETS.has(key) and key!=q.get("pet",""))
		if not options.is_empty() and (not q.get("pet_stock_seen",false) or rng.randf()<.52):
			pet_offer=options[rng.randi_range(0,options.size()-1)]
			q.pet_stock_seen=true
	var pool=GOODS.keys().filter(func(key): return q.cargo.get(key,0)<2 and key not in locked_items and equipment_available(key,pilot))
	if q.get("order_dock",999)<=planned_round():
		var matches := pool.filter(func(key):return GOODS[key].size()>3 and GOODS[key][3]==q.gear_order)
		if matches.is_empty():
			q.wallet+=ExchangeServices.DEPOSIT
			entry.note="Order unavailable / Deposit returned"
		else:
			var delivery: String = matches[rng.randi_range(0,matches.size()-1)]
			if stock.size()<DOCK_OFFER_LIMIT: stock.append(delivery)
			else: entry.delivery=delivery
			pool.erase(delivery)
			entry.note="Custom order ready / "+delivery
		q.erase("gear_order")
		q.erase("order_dock")
	if run_mode=="Daily Flight" and entry.cost==4 and planned_round() in [2,3,4]:
		var daily_rng := RandomNumberGenerator.new()
		daily_rng.seed=run_seed+4501
		var common := GOODS.keys().filter(func(key):return key not in ["Lens drone","Anchor plating","Siphon coil","Focusing iris","Interdictor drone","Cryo drone"] and (GOODS[key].size()<4 or (not Catalog.MASTERY_HULLS.has(GOODS[key][3]) and not Collection.GOODS.has(key))))
		var daily_items := FlightModes.sample(daily_rng,common,12)
		var start := (planned_round()-2)*4
		for key in daily_items.slice(start,start+4):
			if stock.size()>=DOCK_OFFER_LIMIT: break
			if key in pool:
				stock.append(key)
				pool.erase(key)
	var gear_limit := DOCK_OFFER_LIMIT-(0 if pet_offer.is_empty() else 1)
	# Give earned equipment a reliable shop slot without changing the old pool for new pilots.
	if entry.cost==4 and stock.size()<gear_limit:
		var earned := pool.filter(func(key): return Collection.GOODS.has(key) and not q.cargo.has(key))
		if not earned.is_empty():
			var featured = earned[posmod(planned_round()-2,earned.size())]
			stock.append(featured)
			pool.erase(featured)
	for slot in mini(gear_limit-stock.size(),pool.size()):
		var preferred=[]
		var rare: bool = slot==0 and q.get("rare_offer",false)
		if rare:
			preferred=pool.filter(func(key): return key in Catalog.FEATURED_ITEMS and not q.cargo.has(key))
			if preferred.is_empty(): preferred=pool.filter(func(key):return GOODS[key][0]>=15)
			if preferred.is_empty(): rare=false
		if slot<2 and not rare:
			for key in pool:
				if GOODS[key].size()<3 or q.cargo.has(key): continue
				var family=GOODS[key][3]
				if family=="Collection": continue
				if (slot==0 and set_count(family,pilot)>0) or (slot==1 and family in PATHS[q.track]):
					preferred.append(key)
		elif slot==2 and not stock.any(func(key): return key in Catalog.FEATURED_ITEMS):
			preferred=pool.filter(func(key): return key in Catalog.FEATURED_ITEMS and not q.cargo.has(key))
		var picks=pool if preferred.is_empty() else preferred
		var key=picks[rng.randi_range(0,picks.size()-1)]
		if rare: q.rare_offer=false
		stock.append(key)
		pool.erase(key)
	if not pet_offer.is_empty() and stock.size()<DOCK_OFFER_LIMIT:
		stock.insert(rng.randi_range(locked_items.size(),stock.size()),pet_offer)
	entry.discount_item=""
	if not entry.get("discount_used",false) and q.hp>0 and q.hp<=1.0:
		for key in stock:
			if not Collection.PETS.has(key):
				entry.discount_item=key
				break

func equipment_available(key: String, pilot: int) -> bool:
	# Preserve the established fixed competition shop pools.
	if key in ["Lens drone","Anchor plating","Siphon coil","Focusing iris","Interdictor drone","Cryo drone"]: return run_mode not in ["Daily Flight","Seeded Flight","Bounty Board",ChallengeCards.MODE]
	if Collection.GOODS.has(key):
		return run_mode not in ["Daily Flight","Seeded Flight","Bounty Board",ChallengeCards.MODE] and key in pilots[pilot].get("collection_items",[])
	if GOODS[key].size()<4: return true
	var hull_name: String = Catalog.MASTERY_HULLS.get(GOODS[key][3],"")
	return hull_name.is_empty() or hull_name in pilots[pilot].get("blueprints",[])

func show_shop():
	for entry in dock:
		if entry.get("service","")=="pets": entry.erase("service")
	state="shop"
	draw_dock()

func dock_button(label,p,width,action_name,pilot,item="",primary=false) -> Button:
	button(label,p,width,flight_network.dock_action.bind(action_name,item,pilot),primary)
	var control: Button=buttons.back()
	control.set_meta("dock_action",[pilot,action_name,item])
	return control

func draw_dock():
	var shopping=state=="shop"
	var next_round := planned_round()
	dock_map=stage_for_round(next_round) if shopping else run_map
	var title="Salvage exchange" if shopping else localized("Level %02d")%level
	var subtitle=localized("Wave %d cleared  /  +%d scrap each")%[maxi(1,planned_round()-1),WAVE_SCRAP] if shopping else "Choose one free module. You can reroll once per level."
	if shopping and contract.get("awarded",false):
		if contract.get("reward")=="reroll":
			subtitle="Wave %d cleared  /  Each pilot earned a module reroll" % maxi(1,planned_round()-1)
		else:
			subtitle=localized("Wave %d cleared  /  +%d scrap each, including contract bonus")%[maxi(1,planned_round()-1),WAVE_SCRAP+int(contract.get("reward_scrap",CONTRACT_SCRAP))]
	if not shopping and run_mode=="Boss Circuit" and circuit_step>0 and circuit_step<4:
		var next_kind: String=FlightModes.circuit_lineup(run_circuit)[circuit_step]
		title="Circuit service / "+FlightModes.CIRCUIT_NAMES[run_circuit]
		subtitle="NEXT: %s   /   %s"%[FlightModes.CIRCUIT_BOSS_NAMES[next_kind],FlightModes.circuit_tell(next_kind)]
	var local_coop=squad>1 and not online.running
	var left=56 if squad>1 else 250
	var width=510 if squad>1 else 650
	var focused=get_viewport().gui_get_focus_owner()
	var focused_action=focused.get_meta("dock_action",[]) if focused in buttons else []
	var focused_position=focused.position if focused in buttons else Vector2.ZERO
	draw_menu_background(.68)
	var expedition_dock: bool=shopping and run_mode=="Route Map" and next_round>1
	if expedition_dock:
		var columns: int=750 if squad>2 else 1040 if squad==2 else 650
		draw_expedition_cards(route_cards(next_round),queued_route,next_round,Rect2(left,12,columns,133),subtitle)
	else:
		caption(title,Vector2(left,40),46)
		caption(subtitle,Vector2(left,109),18,MUTED)
	if shopping and not expedition_dock:
		var destination := localized("Next: Wave %d  /  %s")%[next_round,localized(dock_map)]
		if not endless_started and next_round>survival_waves():
			destination=localized("Next: Warden  /  %s")%localized(dock_map)
		var preview: Label = caption(destination,Vector2(left,133),13,ICE,false)
		preview.size.x=1040 if squad>1 else 650
		preview.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var visible_pilots: Array = range(squad)
	if squad>2:
		var lead_slot: int = online_pilot if online.running else 0
		var wingmates := dock_wingmates()
		if dock_view not in wingmates: dock_view=wingmates[0]
		for j in wingmates.size():
			var slot: int = wingmates[j]
			var status := " ✓" if dock[slot].ready else ""
			var tab: Button = button("P%d%s"%[slot+1,status],Vector2(838+j*86,56),78,view_dock_pilot.bind(slot),slot==dock_view)
			if local_coop and slot>=2:
				tab.pivot_offset=tab.size*.5
				tab.rotation=PI
			tab.tooltip_text=pilot_display_name(slot)
		visible_pilots=[lead_slot,dock_view]
	if local_coop:
		for i in squad: pilot_menu_buttons.append([])
	for column in visible_pilots.size():
		var i: int = visible_pilots[column]
		var x=left+column*(width+20)
		var card_bounds := Rect2(x,153,width,425)
		if local_coop and i>=2: menu_parent=far_side_menu(card_bounds.get_center())
		var first=buttons.size()
		var tint: Color = pilots[i].color
		var entry=dock[i]
		var q=pilots[i]
		var locked_items=q.get("locked_items",[])
		var inactive=entry.ready or (online.running and i!=online_pilot)
		var card=Panel.new()
		card.position=card_bounds.position
		card.size=card_bounds.size
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel",box(INK,tint.darkened(.6)))
		menu_parent.add_child(card)
		var contract_action: bool = shopping and i==0 and (planned_round() in [13,14] or dispatch_available(next_round)) and run_mode!="Route Map"
		var route_action: bool = shopping and i==0 and run_mode=="Route Map" and next_round>1
		var cash_action: bool = shopping and i==0 and endless_started
		var pilot_name="%s  /  %s"%[pilot_display_name(i),localized(q.rig)]
		if online.running and i==online_pilot: pilot_name+=localized("  /  You")
		var heading: Label = caption(pilot_name,Vector2(x+16,168),23,tint,false)
		heading.clip_text=true
		heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		heading.size.x=width-(236 if contract_action or route_action or cash_action else 32)
		heading.tooltip_text=pilot_name
		if contract_action:
			var offer_text := "Contract: Rescue pods" if contract_pick=="evac" else "Contract: Escort tug"
			if planned_round()==14: offer_text="Last Call accepted" if last_call else "Last Call available"
			if dispatch_available(next_round): offer_text=FlightContracts.TITLES.get(entry.get("dispatch",""),"Dispatch: Standard")
			var choice := dock_button(offer_text,Vector2(x+width-214,163),198,"contract",i)
			choice.disabled=inactive
			choice.add_theme_font_size_override("font_size",14)
			choice.tooltip_text="Toggle the next flight contract. The tug pays scrap and the pods earn a module reroll." if planned_round()==13 else "Agree to 10 more seconds next wave to earn a rare Exchange offer."
			if dispatch_available(next_round): choice.tooltip_text="Cycle the next contract: standard scrap, numbered gates, scan fields, or dash capacitors. Extra routes award a module reroll to each pilot."
		if route_action:
			var route_label := localized("Change route")+"  ["+("A" if queued_route==0 else "B")+"]"
			var change_route := dock_button(route_label,Vector2(x+width-214,163),198,"route",i)
			change_route.disabled=inactive
			change_route.add_theme_font_size_override("font_size",14)
			change_route.tooltip_text=localized("Choose Patrol for normal traffic and a module reroll, or Salvage for heavier traffic, extra ore and 5 scrap per pilot on success." if next_round<=survival_waves() else "Choose the arena and traffic for the Warden fight.")
		if cash_action:
			var bank := dock_button("Cash out",Vector2(x+width-214,163),198,"cash",i)
			bank.disabled=inactive
		var service: String = entry.get("service","")
		var details=localized(q.track)
		if shopping:
			details+=localized("  /  %d scrap")%q.wallet
			var hull="%d/%d"%[q.hp,q.maxhp] if is_equal_approx(q.hp,roundf(q.hp)) else "%.1f/%d"%[q.hp,q.maxhp]
			if polish_nightmare: hull=hull.replace(".",",")
			details+=localized("  /  Hull %s")%hull
		if local_coop and i<2: details+="  /  "+localized("WASD + Space" if i==0 else "Arrows + Enter")
		caption(details,Vector2(x+16,205),15,MUTED)
		var message=PolishNightmare.translate_dock_note(entry.note) if polish_nightmare else entry.note
		if shopping and not q.get("pet","").is_empty() and message.is_empty():
			var wing: Dictionary=Collection.wing_link_progress(q,GOODS)
			message="%s / Wing Link %s / two different %s parts"%[wing.pet,"ACTIVE" if wing.active else "%d/2"%wing.count,wing.category]
		if shopping and entry.ready: message=localized("Ready for launch")
		if not message.is_empty():
			var status=caption(message,Vector2(x+16,231),14,tint)
			if polish_nightmare: status.clip_text=true
			status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			status.size.x=width-(144 if shopping else 32)
			status.tooltip_text=message
		var items=[] if not service.is_empty() else (entry.stock if shopping else entry.choices)
		if shopping and service.is_empty() and items.is_empty():
			caption("No offers on this shelf.",Vector2(x+17,278),17,MUTED)
		for row in items.size():
			var key=items[row]
			var price=price_for(key,i) if shopping else 0
			var is_pet: bool = shopping and Collection.PETS.has(key)
			var price_label: String = "Equip (owned)  /  "+key if is_pet and price==0 else ""
			var y=258+row*64
			var label=localized("%d scrap  /  %s")%[price,localized(key)] if shopping else localized(key)
			if not price_label.is_empty(): label=price_label
			if is_pet: label+="   /   PET"
			if shopping and not is_pet and GOODS[key].size()>3: label+="  ·  %d/5"%set_count(GOODS[key][3],i)
			var reserved: bool = shopping and key in locked_items
			var wishlisted: bool = shopping and key in q.get("wishlist",[])
			if wishlisted: label="★  "+label
			var offer=dock_button(label,Vector2(x+16,y),width-(136 if shopping else 32),"buy" if shopping else "module",i,key,wishlisted)
			offer.icon=icons[PET_ICON_BY_CATEGORY[Collection.PETS[key][0]]] if is_pet else icons[key]
			offer.disabled=inactive or (shopping and q.wallet<price)
			offer.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var description: String
			var tooltip: String
			if shopping:
				var extras := Catalog.extras(key)
				description=Collection.PETS[key][1] if is_pet else item_benefits(key,extras,true)
				tooltip=description+"\nEquips for this flight." if is_pet else item_description(key,i)
				offer.size.y=32
				var notes: Array[String] = []
				if reserved:
					notes.append(localized("Reserved"))
					tooltip+="\n"+localized("Reserved offers stay after rerolling.")
				if is_pet:
					var equipped: String=q.get("pet","")
					if Collection.PETS.has(equipped):
						var comparison := localized("Replaces %s")%localized(equipped)
						notes.append(comparison)
						tooltip+="\n"+comparison+": "+localized(Collection.PETS[equipped][1])
				else:
					var owned: int=q.cargo.get(key,0)
					if owned>0:
						var comparison := localized("%d owned / stacks to 2")%owned
						notes.append(comparison)
						tooltip+="\n"+comparison
				var link: Dictionary=Collection.wing_link_progress(q,GOODS,key)
				if is_pet or (not link.pet.is_empty() and Collection.category(key,GOODS)==link.category):
					var badge: String="Wing Link: ACTIVE" if link.active else "Wing Link: %d/2"%mini(2,link.preview_count)
					if link.will_activate: badge="ACTIVATES WING LINK"
					notes.append(badge)
					tooltip+="\n%s / %s: %s"%( [badge,link.pet,link.ability] )
				if not extras.is_empty() and not extras[1].is_empty(): notes.append(localized(extras[1]))
				if key==entry.get("discount_item",""):
					notes.push_front(localized("Last Hull Discount"))
					tooltip=localized("Last Hull Discount")+"\n"+tooltip
				if not inactive and q.wallet<price:
					var shortfall := localized("Need %d more scrap")%(price-int(q.wallet))
					notes.push_front(shortfall)
					tooltip+="\n"+shortfall
				elif not inactive:
					var balance := localized("%d scrap left after buying")%(int(q.wallet)-price)
					notes.push_front(balance)
					tooltip+="\n"+balance
				if not notes.is_empty():
					var cost=caption("  /  ".join(notes),Vector2(x+17,y+48),13,ROSE,false)
					cost.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
					cost.size.x=width-34
					cost.tooltip_text=tooltip
					cost.mouse_filter=Control.MOUSE_FILTER_PASS
			else:
				description=localized("Rank %d/3  /  %s")%[q.modules.get(key,0)+1,localized(MODULES[key])]
				tooltip=description
			var detail=caption(description,Vector2(x+17,y+(32 if shopping else 39)),14,MUTED,false)
			detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			detail.size.x=width-34
			detail.tooltip_text=tooltip
			detail.mouse_filter=Control.MOUSE_FILTER_PASS
			offer.tooltip_text=label+"\n"+tooltip
			if shopping:
				var lock_button=dock_button("Release" if reserved else "Reserve",Vector2(x+width-112,y),96,"lock",i,key,reserved)
				lock_button.size.y=32
				lock_button.tooltip_text=localized("Let %s reroll again." if reserved else "Keep %s through rerolls.")%localized(key)
				lock_button.disabled=inactive
				lock_button.set_meta("shop_lock",[i,key])
		if shopping and not service.is_empty():
			exchange_services.draw(i,x,width,inactive)
		elif shopping:
			var footer_width=(width-48)/3.0
			var roll=dock_button(localized("Reroll · %d scrap")%entry.cost,Vector2(x+16,527),footer_width,"reroll",i)
			roll.disabled=inactive or not can_reroll(i)
			if locked_items.size()>=DOCK_OFFER_LIMIT: roll.tooltip_text=localized("Release a reserved offer to reroll stock.")
			elif q.wallet<entry.cost: roll.tooltip_text=localized("Need %d more scrap")%(int(entry.cost)-int(q.wallet))
			var patch=dock_button(localized("Patch · %d scrap")%DOCK_REPAIR_COST,Vector2(x+24+footer_width,527),footer_width,"repair",i)
			patch.disabled=inactive or not can_patch_hull(i)
			if q.hp<=0: patch.tooltip_text=localized("A wingmate can recover you under Services or revive you in flight.")
			elif q.hp>=q.maxhp: patch.tooltip_text=localized("Hull already full.")
			elif q.wallet<DOCK_REPAIR_COST: patch.tooltip_text=localized("Need %d more scrap")%(DOCK_REPAIR_COST-int(q.wallet))
			else:
				var repair := String.num(minf(q.maxhp-q.hp,repair_strength(q,DOCK_REPAIR_HULL)),2)
				patch.tooltip_text=localized("Restore %s hull.")%(repair.replace(".",",") if polish_nightmare else repair)
			var ready_text := "Ready up" if squad>1 else "Launch next wave"
			if squad==1 and not endless_started and next_round>survival_waves(): ready_text="Face the Warden"
			var launch_button=dock_button("Ready" if entry.ready else ready_text,Vector2(x+32+2*footer_width,527),footer_width,"leave",i,"",true)
			launch_button.disabled=inactive
			for control in [roll,patch,launch_button]: control.add_theme_font_size_override("font_size",15)
		elif items.is_empty():
			dock_button("Continue",Vector2(x+16,258),width-32,"skip",i).disabled=inactive
		else:
			var label="Reroll modules  /  Free" if not entry.get("module_rerolled",false) else "Use bonus reroll" if q.get("bonus_rerolls",0)>0 else "Reroll used"
			var roll=dock_button(label,Vector2(x+16,527),width-32,"reroll",i)
			roll.disabled=inactive or not can_reroll(i)
			if roll.disabled and not inactive and not entry.get("module_rerolled",false):
				roll.text=localized("All available modules shown")
		if shopping:
			var service_button := dock_button("Stock" if not service.is_empty() else "Services",Vector2(x+width-124,205),108,
				"service",i,"" if not service.is_empty() else "menu")
			service_button.disabled=inactive
			service_button.add_theme_font_size_override("font_size",14)
		if local_coop: pilot_menu_buttons[i]=buttons.slice(first)
		menu_parent=ui
	var controls="Left / Right Select action   ·   F Lock   ·   R Reroll   ·   Pad X / Y" if shopping else "R or Pad Y to reroll"
	if local_coop:
		controls="P1 F / R   ·   P2 , / .   ·   Pad X / Y   —   Lock / Reroll" if shopping else "P1 R   ·   P2 .   ·   Pad Y   —   Reroll"
	caption(controls,Vector2(left,596),14,MUTED)
	if squad>2: caption("LB / RB  ·  View wingmates",Vector2(left,617),13,MUTED)
	if online.running and online.mode!=online.GUEST:
		button("End this run",Vector2(766,588),280,confirm_end_run.bind(draw_dock))
	if local_coop:
		activate_pilot_menu(dock_cursor)
		for i in squad:
			for b in pilot_menu_buttons[i]:
				b.button_down.connect(select_dock_button.bind(i,b))
		return
	for b in buttons:
		if b.disabled: b.focus_mode=Control.FOCUS_NONE
	var enabled=buttons.filter(func(b): return not b.disabled)
	if enabled.is_empty(): return
	enabled.sort_custom(func(a,b): return a.position.x<b.position.x if a.position.y==b.position.y else a.position.y<b.position.y)
	var restore_focus=enabled[0]
	for control in enabled:
		var dock_action_meta: Array = control.get_meta("dock_action",[])
		if dock_action_meta.size()==3 and dock_action_meta[1] in ["buy","lock","module"]:
			restore_focus=control
			break
	for b in enabled:
		if b.position==focused_position: restore_focus=b
	for b in enabled:
		if not focused_action.is_empty() and b.get_meta("dock_action",[])==focused_action:
			restore_focus=b
			break
	for i in enabled.size():
		var b=enabled[i]
		b.focus_previous=enabled[posmod(i-1,enabled.size())].get_path()
		b.focus_next=enabled[(i+1)%enabled.size()].get_path()
		b.focus_neighbor_top=dock_neighbor(b,enabled,Vector2.UP).get_path()
		b.focus_neighbor_bottom=dock_neighbor(b,enabled,Vector2.DOWN).get_path()
		b.focus_neighbor_left=dock_neighbor(b,enabled,Vector2.LEFT).get_path()
		b.focus_neighbor_right=dock_neighbor(b,enabled,Vector2.RIGHT).get_path()
	restore_focus.grab_focus()

func view_dock_pilot(slot: int):
	dock_view=slot
	draw_dock()

func dock_wingmates() -> Array:
	var lead: int = online_pilot if online.running else 0
	return range(squad).filter(func(slot): return slot!=lead)

func cycle_dock_view(step: int):
	if squad<=2: return
	var wingmates := dock_wingmates()
	view_dock_pilot(wingmates[posmod(wingmates.find(dock_view)+step,wingmates.size())])

func back_from_exchange_service(pilot: int):
	if pilot<0 or pilot>=dock.size(): return
	var service: String = dock[pilot].get("service","")
	if not service.is_empty():
		reveal_dock_pilot(pilot)
		var parent_service := "" if service=="menu" else "menu"
		if service=="gift" and squad>2: parent_service="gift_targets"
		flight_network.dock_action("service",parent_service,pilot)

func reveal_dock_pilot(pilot: int) -> bool:
	if at_dock() and not online.running and squad>2 and pilot>0 and pilot!=dock_view:
		view_dock_pilot(pilot)
		return true
	return false

func dock_neighbor(selected: Button,controls: Array,direction_key: Vector2) -> Button:
	var target=selected
	var best_step=INF
	var best_offset=INF
	for control in controls:
		if control==selected or control.disabled: continue
		var delta=control.position-selected.position
		var step=delta.dot(direction_key)
		var offset=0.0
		if direction_key.y!=0:
			if step==0: continue
			step=fposmod(step,SIZE.y)
			offset=absf(delta.x)
		elif delta.y!=0 or step<=0:
			continue
		if step<best_step or (step==best_step and offset<best_offset):
			best_step=step
			best_offset=offset
			target=control
	return target

func dock_selection(pilot: int):
	if pilot<0: return null
	if pilot_menu_buttons.is_empty():
		var focused=get_viewport().gui_get_focus_owner()
		return focused if focused in buttons else null
	var controls=pilot_menu_buttons[pilot]
	return controls[dock_cursor[pilot]] if not controls.is_empty() else null

func select_dock_button(pilot: int,control: Button):
	dock_cursor[pilot]=pilot_menu_buttons[pilot].find(control)
	select_pilot_row(pilot,0)

func navigate_dock(pilot: int,direction_key: Vector2):
	if reveal_dock_pilot(pilot): return
	var selected=dock_selection(pilot)
	if pilot_menu_buttons.is_empty():
		if selected==null or not menu_control_available(selected):
			focus_menu(int(direction_key.y) if direction_key.y!=0 else 1)
			return
		var neighbor=dock_neighbor(selected,buttons,direction_key)
		neighbor.grab_focus()
	elif selected!=null and not selected.disabled:
		select_dock_button(pilot,dock_neighbor(selected,pilot_menu_buttons[pilot],direction_key))

func dock_shortcut(pilot: int,action_name: String):
	if pilot<0 or reveal_dock_pilot(pilot) or dock[pilot].ready: return
	var item=""
	if action_name=="lock":
		var selected=dock_selection(pilot)
		var target=selected.get_meta("dock_action",[]) if selected!=null else []
		if state!="shop" or target.is_empty() or target[0]!=pilot or target[1] not in ["buy","lock"]: return
		item=target[2]
	for control in buttons:
		if not control.disabled and control.get_meta("dock_action",[])==[pilot,action_name,item]:
			control.pressed.emit()
			break

func toggle_item_lock(key,pilot=0):
	if state!="shop": return
	var entry=dock[pilot]
	var q=pilots[pilot]
	if entry.ready or key not in entry.stock or q.cargo.get(key,0)>=2: return
	var locked_items=q.get("locked_items",[])
	if key in locked_items:
		locked_items.erase(key)
		entry.note="%s unlocked"%key
	else:
		locked_items.append(key)
		entry.note="%s locked for later"%key
	q.locked_items=locked_items
	cue("select")
	show_shop()

func buy(key,pilot=0):
	if state!="shop": return
	if Collection.PETS.has(key):
		buy_pet(key,pilot)
		return
	var q=pilots[pilot]
	var entry=dock[pilot]
	if entry.ready or not GOODS.has(key) or (key not in entry.stock and key!=entry.get("delivery","")): return
	if not equipment_available(key,pilot): return
	var price=price_for(key,pilot)
	if q.wallet<price or q.cargo.get(key,0)>=2: return
	entry.note="%s installed  /  %d scrap spent"%[key,price]
	q.wallet-=price
	q.exchange_voucher=0
	if key==entry.get("discount_item",""):
		entry.discount_item=""
		entry.discount_used=true
	entry.stock.erase(key)
	if key==entry.get("delivery",""): entry.erase("delivery")
	q.get("locked_items",[]).erase(key)
	q.cargo[key]=q.cargo.get(key,0)+1
	collection_count(q,"purchases")
	refresh_fittings(q)
	q.gear_modifiers=Catalog.modifiers(q.cargo)
	apply_base_gear(key,pilot,1)
	if GOODS[key].size()>2:
		apply_item_effect(GOODS[key][2],pilot,1,"gear/"+key)
		resolve_evolutions(pilot)
	cue("select")
	show_shop()

func apply_base_gear(key: String, pilot: int, count: int):
	match key:
		"Ballast plate": apply_item_effect({"hull":2},pilot,count)
		"Glass lens": apply_item_effect({"power":1},pilot,count,"gear/"+key)
		"Salvage tether": apply_item_effect({"pull":45},pilot,count)
		"Anchor plating": apply_item_effect({"shield":.30,"speed":.94},pilot,count)
		"Siphon coil": apply_item_effect({"income":2,"rate":1.15},pilot,count)
		"Focusing iris": apply_item_effect({"pierce":1,"reach":-30},pilot,count)

func trade_in(key: String, pilot: int):
	if state!="shop" or not GOODS.has(key) or not pilots[pilot].cargo.has(key): return
	var q: Dictionary = pilots[pilot]
	var refund := maxi(1,int(GOODS[key][0]*.55))
	q.wallet+=refund
	q.cargo[key]-=1
	if q.cargo[key]<=0: q.cargo.erase(key)
	refresh_fittings(q)
	q.gear_modifiers=Catalog.modifiers(q.cargo)
	apply_base_gear(key,pilot,-1)
	if GOODS[key].size()>2: apply_item_effect(GOODS[key][2],pilot,-1,"gear/"+key)
	for family in Catalog.SETS:
		var count := set_count(family[0],pilot)
		for tier in 3:
			var token: String = family[0]+str(tier)
			if count<[2,3,5][tier] and q.links.erase(token):
				var effect: String = family[4].split("|")[tier]
				apply_item_effect(Catalog.EFFECTS[effect][1],pilot,-1,"link/"+token)
	for name_key in SIGNATURE_FUSIONS:
		var fusion: Array = SIGNATURE_FUSIONS[name_key]
		if not q.links.has(fusion[0]+"2") or not q.links.has(fusion[1]+"2"): q.links.erase(name_key)
	dock[pilot].note="Traded %s / +%d scrap" % [key,refund]

func can_patch_hull(pilot: int) -> bool:
	var q=pilots[pilot]
	return not dock[pilot].ready and q.hp>0 and q.hp<q.maxhp and q.wallet>=DOCK_REPAIR_COST

func patch_hull(pilot=0):
	if state!="shop" or not can_patch_hull(pilot): return
	var q=pilots[pilot]
	q.wallet-=DOCK_REPAIR_COST
	repair_hull(q,DOCK_REPAIR_HULL)
	dock[pilot].note="Hull patched  /  %d scrap spent"%DOCK_REPAIR_COST
	show_shop()

func can_reroll(pilot: int) -> bool:
	var entry=dock[pilot]
	if entry.ready: return false
	if state=="upgrade":
		if entry.get("module_rerolled",false) and pilots[pilot].get("bonus_rerolls",0)<=0: return false
		var total=0
		for pool in module_groups(pilots[pilot]): total+=pool.size()
		return total>entry.choices.size()
	var q=pilots[pilot]
	return state=="shop" and q.wallet>=entry.cost and q.get("locked_items",[]).size()<DOCK_OFFER_LIMIT

func reroll(pilot=0):
	if not at_dock() or not can_reroll(pilot): return
	var q=pilots[pilot]
	var entry=dock[pilot]
	if state=="upgrade":
		entry.choices=roll_modules(q,entry.choices)
		if entry.get("module_rerolled",false): q.bonus_rerolls-=1
		entry.module_rerolled=true
		entry.note="New module choices"
		cue("select")
		show_upgrade()
		return
	entry.note="New stock  /  %d scrap spent"%entry.cost
	q.wallet-=entry.cost
	entry.cost+=2
	restock(pilot)
	show_shop()

func set_count(family,pilot=0) -> int:
	var count=0
	for key in pilots[pilot].cargo:
		if GOODS.has(key) and GOODS[key].size()>2 and GOODS[key][3]==family: count+=1
	return count

func apply_item_effect(effect,pilot,multiplier := 1,tag := ""):
	var q=pilots[pilot]
	q.income+=effect.get("income",0)*multiplier
	for stat in effect:
		match stat:
			"income": pass
			"hull":
				q.maxhp+=int(effect[stat])*multiplier
				if q.hp>0: q.hp=minf(q.maxhp,q.hp+repair_strength(q,maxi(0,int(effect[stat])*multiplier)))
			"shield": q["dash_shield"]=q.get("dash_shield",0.0)+effect[stat]*multiplier
			"power":
				var mapped: Dictionary = q.get("gear_power",{})
				var applied: Array = mapped.get(tag,[])
				if multiplier>0:
					q.power+=effect[stat]
					if not tag.is_empty():
						applied.append(effect[stat])
						mapped[tag]=applied
						q.gear_power=mapped
				else:
					q.power-=applied.pop_back() if not applied.is_empty() else effect[stat]*pow(SPLIT_RAIL_DAMAGE,split_rail_rank(q))
					if applied.is_empty(): mapped.erase(tag)
			"rate": q.rate=maxf(.1,q.rate*pow(effect[stat],multiplier))
			"speed", "recovery": q[stat]*=pow(effect[stat],multiplier)
			_: q[stat]=q.get(stat,0)+effect[stat]*multiplier

func resolve_evolutions(pilot=0):
	for family in Catalog.SETS:
		var count=set_count(family[0],pilot)
		var evolutions=pilots[pilot].links
		for tier in 3:
			var threshold=[2,3,5][tier]
			var token=family[0]+str(tier)
			if count>=threshold and not evolutions.has(token):
				evolutions[token]=true
				var stat=family[4].split("|")[tier]
				apply_item_effect(Catalog.EFFECTS[stat][1],pilot,1,"link/"+token)
				dock[pilot].note+="  /  "+family[0]+[" Link"," Overdrive"," Evolution"][tier]
				cue("streak",-13)
	var links: Dictionary = pilots[pilot].links
	for name_key in SIGNATURE_FUSIONS:
		var fusion: Array = SIGNATURE_FUSIONS[name_key]
		if links.has(fusion[0]+"2") and links.has(fusion[1]+"2") and not links.has(name_key):
			links[name_key]=true
			dock[pilot].note+="  /  "+name_key+" fusion"
			cue("streak",-13,1.2)

func item_benefits(key: String, extras: Array, compact := false) -> String:
	var item: Array = GOODS[key]
	var benefit := localized("+25% crystal income" if compact and item.size()>4 and item[4]=="income" else item[1])
	if not extras.is_empty() and not extras[0].is_empty():
		benefit=localized(extras[0])+"  /  "+benefit
	return benefit

func item_description(key: String,pilot: int) -> String:
	var item: Array = GOODS[key]
	var extras := Catalog.extras(key)
	var description := item_benefits(key,extras)
	if not extras.is_empty() and not extras[1].is_empty(): description+="\n"+localized(extras[1])
	if item.size()>3 and item[3]!="Collection":
		var family: String = item[3]
		description+="\n%s %d/5"%[localized(family),set_count(family,pilot)]
	if Collection.DRONE_NOTES.has(key): description+="\n"+Collection.DRONE_NOTES[key]
	return description

func manifest(page=0):
	state="manifest"
	var lines=[]
	var line_icons={}
	var q=pilots[active_pilot]
	var cargo=q.cargo
	if not q.get("pet","").is_empty():
		var wing: Dictionary=Collection.wing_link_progress(q,GOODS)
		lines.append("%s / WING LINK %s / %s"%[wing.pet,"ACTIVE" if wing.active else "%d/2"%wing.count,wing.ability])
		lines.append("Matching %s parts: %s"%[wing.category,", ".join(wing.items) if not wing.items.is_empty() else "none"])
	for name_key in SIGNATURE_FUSIONS:
		if q.links.has(name_key):
			lines.append(name_key+"  /  "+SIGNATURE_FUSIONS[name_key][2])
	for key in q.modules:
		if key==q.hardpoint:
			line_icons[lines.size()]=key
			lines.append(localized("%s   /   Rank %d   /   %s")%[localized(key),q.modules[key],localized(HARDPOINTS[key])])
			continue
		line_icons[lines.size()]=key
		lines.append("%dx %s   /   %s"%[q.modules[key],localized(key),localized(MODULES[key])])
	for family in Catalog.SETS:
		var count=set_count(family[0],active_pilot)
		if count==0: continue
		lines.append(localized("%s: %d/5 different pieces (copies do not advance links)")%[localized(family[0]),count])
		for tier in 3:
			var threshold=[2,3,5][tier]
			var effect=Catalog.EFFECTS[family[4].split("|")[tier]][0]
			lines.append(localized("  %s %d pieces: %s")%[localized("ACTIVE" if count>=threshold else "NEED"),threshold,localized(effect)])
		for piece in family[2].split("|"):
			line_icons[lines.size()]=piece
			lines.append("  %s %s"%[localized("OWNED" if cargo.has(piece) else "FIND"),localized(piece)])
	for key in cargo:
		line_icons[lines.size()]=key
		lines.append("%dx %s  /  %s"%[cargo[key],localized(key),item_description(key,active_pilot).replace("\n","  /  ")])
	var pages=maxi(1,int(ceil(lines.size()/6.0)))
	page=clampi(page,0,pages-1)
	var far_side: bool = active_pilot>=2 and not online.running
	var heading := panel(localized("%s   /   Manifest")%pilot_display_name(active_pilot,true),
		localized("%s   /   %d scrap   /   Page %d of %d")%[localized(q.track),q.wallet,page+1,pages],false,far_side)
	heading.clip_text=true
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.size.x=SIZE.x-heading.position.x-56
	heading.tooltip_text=heading.text
	if squad>1: action("View other pilot",switch_manifest)
	action("Back to pause menu",back_to_pause)
	action("Previous page",manifest.bind((page-1+pages)%pages))
	action("Next page",manifest.bind((page+1)%pages))
	if lines.is_empty(): lines.append("Empty hold. Buy matching set pieces at the salvage exchange.")
	for idx in range(page*6,mini(lines.size(),page*6+6)):
		if line_icons.has(idx):
			var icon=TextureRect.new()
			icon.texture=icons[line_icons[idx]]
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.position=Vector2(250,panel_y)
			icon.size=Vector2(22,22)
			menu_parent.add_child(icon)
		var line=caption(lines[idx],Vector2(279,panel_y),14)
		line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		line.size.x=SIZE.x-307
		line.tooltip_text=lines[idx]
		panel_y+=26
	menu_parent=ui

func switch_manifest():
	active_pilot=(active_pilot+1)%squad
	manifest()

func finish(won,pilot_index=0):
	if result_recorded: return
	result_recorded=true
	var earned_ship_cards := award_flight_ship_cards(won)
	var mission_rewards: Array=[]
	if ship_card_run_allowed() and daily_missions!=null and not run_card_token.is_empty() and not run_mission_day.is_empty():
		var qualification:=card_mission_result(won)
		var cleared: bool=qualification.cleared
		if cleared or qualification.genuine_defeat:
			for seat in (1 if online.mode==online.HOST else pilots.size()):
				var collection: Dictionary=pilots[seat].get("collection_stats",{})
				if daily_missions.complete_mission(seat,{"score":score,"kills":kills,"crystals":int(collection.get("crystals",0)),"won":cleared},run_card_token): mission_rewards.append("P%d"%(seat+1))
	if online.mode!=online.GUEST and run_mode!="Test Range":
		FlightSave.remove(settings_path,not run_crew.is_empty())
	var unlocked_before=unlocked_danger
	var nightmare_before=danger_unlocked(6)
	if run_mode!="Test Range" and won and boss_arrived and not swarm.any(func(e): return e.kind=="warden" and e.hp>0):
		if run_danger<5: unlocked_danger=maxi(unlocked_danger,run_danger+1)
		if run_danger==5:
			# Local co-op uses the lead hull. Online, each profile credits its own hull.
			danger5_clears[pilots[pilot_index].rig+"|"+run_map]=true
		save_settings()
	state="results"
	var new_rig=run_mode!="Test Range" and best<750 and score>=750
	var new_best=run_mode!="Test Range" and score>best
	if new_best:
		best=score
		save_settings()
	archive.result(won,pilot_index)
	result_view={"won":won,"unlocked_before":unlocked_before,"nightmare_before":nightmare_before,
		"new_rig":new_rig,"new_best":new_best,"earned_ship_cards":earned_ship_cards,"mission_rewards":mission_rewards}
	if run_mode==ChallengeCards.MODE and squad==1 and online.mode!=online.GUEST and run_crew.is_empty():
		result_view["new_card_best"]=ChallengeCards.try_record(settings_path,run_challenge,score)
	show_results()
	if online.mode!=online.GUEST: cue("clear" if won else "alarm")
	flight_network.capture_result(won)
	flight_network.sync_phase()

func challenge_goal_label(card: Dictionary) -> String:
	var goal := localized("%d points")%card.score
	if card.clear: goal+=localized(" + Warden clear")
	if card.has("chain"): goal+="  /  "+localized("%d-kill chain")%int(card.chain)
	if card.has("crystals"): goal+="  /  "+localized("%d crystals")%int(card.crystals)
	if card.has("max_hits"): goal+="  /  "+localized("Max %d hits")%int(card.max_hits)
	return goal

func challenge_crystals() -> int:
	if pilots.is_empty(): return 0
	var stats = pilots[0].get("collection_stats",{})
	return maxi(0,int(stats.get("crystals",0))) if stats is Dictionary else 0

func challenge_hits() -> int:
	if pilots.is_empty(): return 0
	var stats = pilots[0].get("collection_stats",{})
	return maxi(0,int(stats.get("hits",0))) if stats is Dictionary else 0

func challenge_goal_status(warden_cleared: bool) -> String:
	var card: Dictionary=ChallengeCards.CARDS[run_challenge]
	var remaining := maxi(0,int(card.score)-maxi(0,score))
	var status := localized("Score goal reached") if remaining==0 else (localized("1 point remaining") if remaining==1 else localized("%d points remaining")%remaining)
	if card.clear:
		status+="  /  "+localized("Warden cleared" if warden_cleared else "Warden still required")
	if card.has("chain"):
		status+="  /  "+(localized("Chain goal reached") if best_chain>=int(card.chain) else localized("Best chain: %d / %d")%[best_chain,int(card.chain)])
	if card.has("crystals"):
		status+="  /  "+(localized("Crystal goal reached") if challenge_crystals()>=int(card.crystals) else localized("Crystals: %d / %d")%[challenge_crystals(),int(card.crystals)])
	if card.has("max_hits"):
		status+="  /  "+(localized("Hit limit exceeded") if challenge_hits()>int(card.max_hits) else localized("Hits: %d / %d")%[challenge_hits(),int(card.max_hits)])
	return status

func show_results():
	state="results"
	var won: bool = result_view.get("won",false)
	var new_best: bool = result_view.get("new_best",false)
	draw_menu_background(.88)
	caption("Sector cleared" if won else "Signal lost",Vector2(53,48),58,ICE if won else WHITE)
	var difficulty := localized("NIGHTMARE") if run_danger==6 else localized("DANGER %d")%run_danger
	var format_name: String=localized(run_mode)
	if run_mode=="Boss Circuit": format_name+=" / "+localized(FlightModes.CIRCUIT_NAMES[run_circuit])
	if run_mode==ChallengeCards.MODE:
		format_name=localized(ChallengeCards.CARDS[run_challenge].title)
	caption("  /  ".join([localized(run_map),format_name,difficulty]),Vector2(56,133),17,MUTED,false)
	menu_card(Rect2(56,184,438,220),ICE)
	menu_card(Rect2(514,184,582,220),GOLD)
	var is_card := run_mode==ChallengeCards.MODE
	var score_title := "NEW PERSONAL BEST" if new_best else "SCORE"
	if is_card:
		score_title="NEW CARD BEST" if result_view.get("new_card_best",false) else "SCORE"
	caption(score_title,Vector2(80,210),16,ICE)
	caption("%07d"%score,Vector2(76,232),68)
	if is_card:
		var card_best := ChallengeCards.best_score(settings_path,run_challenge)
		if card_best>=0: caption(localized("Card best: %d")%card_best,Vector2(80,346),15,MUTED,false)
	elif not new_best:
		caption(localized("PERSONAL BEST")+"   %07d"%best,Vector2(80,346),15,MUTED,false)
	var metrics=[
		["TIME SURVIVED","%d:%02d"%[int(age)/60,int(age)%60]],
		["TARGETS","%d"%kills],
		["LEVEL","%02d"%level],
		["ROUND","%02d"%maxi(1,active_round)],
		["BEST CHAIN","%d"%best_chain],
		["CONTRACTS","%d"%contracts_cleared]
	]
	if run_mode=="Boss Circuit": metrics=CircuitJournal.metrics(archive.result_record,run_circuit)
	for i in metrics.size():
		var position=Vector2(538+i%3*184,208+int(i/3)*91)
		caption(metrics[i][0],position,13,MUTED)
		caption(metrics[i][1],position+Vector2(0,20),30)
		if run_mode=="Boss Circuit":
			var comparison:=CircuitJournal.comparison(archive.result_record,i)
			if not comparison.is_empty():
				caption(comparison,position+Vector2(0,55),13,GOLD if comparison.begins_with("+") else ICE,false)
	if run_mode==ChallengeCards.MODE:
		var met := ChallengeCards.complete(run_challenge,score,won,best_chain,challenge_crystals(),challenge_hits())
		var progress := challenge_goal_status(won)
		caption(localized("CARD COMPLETE") if met else localized("CARD NOT COMPLETE"),Vector2(538,425),17,ICE if met else GOLD,false)
		caption(progress,Vector2(538,456),15,MUTED,false)
	var earned_cards: Array=result_view.get("earned_ship_cards",[])
	if not earned_cards.is_empty():
		caption("SHIP CARDS EARNED",Vector2(538,425),17,ICE)
		caption("  /  ".join(earned_cards.slice(0,2)),Vector2(538,456),15,GOLD,false)
		if earned_cards.size()>2: caption("  /  ".join(earned_cards.slice(2)),Vector2(538,480),15,GOLD,false)
	var mission_rewards: Array=result_view.get("mission_rewards",[])
	if not mission_rewards.is_empty(): caption("Daily mission credits earned: "+" / ".join(mission_rewards),Vector2(538,504),15,ICE,false)
	if unlocked_danger>result_view.get("unlocked_before",unlocked_danger): caption(localized("DANGER %d UNLOCKED")%unlocked_danger,Vector2(56,432),17,GOLD)
	elif not result_view.get("nightmare_before",true) and danger_unlocked(6): caption("NIGHTMARE UNLOCKED",Vector2(56,432),17,GOLD)
	elif run_danger==5: caption(localized("NIGHTMARE PROGRESS: %d / 10 UNIQUE CLEARS")%mini(10,nightmare_progress()),Vector2(56,432),17,GOLD)
	if result_view.get("new_rig",false): caption("INTERCEPTOR UNLOCKED    /    Select it in the crew hangar.",Vector2(56,466),17,ICE)
	if not online.running:
		if is_card:
			button("Retry card",Vector2(56,544),280,retry_challenge_card,true).set_meta("challenge_retry_result",true)
		else:
			button("Launch again",Vector2(56,544),280,launch_again,true)
		button("Return to hangar",Vector2(352,544),280,hangar)
	elif online.mode==online.HOST:
		button("Launch again",Vector2(56,544),280,launch_again,true)
		button("Return to lobby",Vector2(352,544),280,flight_network.to_lobby)
	else:
		caption("The host can launch again or return to the lobby.",Vector2(56,504),16,MUTED)
	if not archive.new_rewards.is_empty():
		var new_label: String = "Unlocked: "+archive.new_rewards[0]
		if archive.new_rewards.size()>1: new_label+="  +%d more"%[archive.new_rewards.size()-1]
		caption(new_label,Vector2(350 if result_view.get("new_rig",false) and online.mode==online.GUEST else 56,503 if online.mode!=online.GUEST else 478),16,GOLD)
		archive.receipt_button()
	if supported_share():
		var share_button: Button = button("Copy flight code",Vector2(647,544),215,share_flight)
		share_button.set_meta("share_flight",true)
	if not won and not archive.result_record.is_empty():
		button("Damage report",Vector2(647,595),215,archive.damage_report.bind(archive.result_record,show_results))
	if archive.recent.size()>1:
		button("Save and watch replay",Vector2(875,544),221,save_result_replay)
	setup_spatial_menu()

func save_result_replay():
	if archive.save_clip(): archive.open_replay(0,true)

