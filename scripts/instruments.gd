extends Node2D

const ExpeditionDisplay := preload("res://scripts/expedition_display.gd")
const ChickenSignal := preload("res://scripts/chicken_signal.gd")
const Collection := preload("res://scripts/flight_collection.gd")
const ShipLivery := preload("res://scripts/ship_livery.gd")
var livery_cache: Array[Dictionary]=[]
## The camera projects world coordinates into the design viewport. HUD and menus stay fixed during shake.

const PolishNightmare = preload("res://scripts/polish_nightmare.gd")
const SeasonalEvents = preload("res://scripts/seasonal_events.gd")
const StageLayout = preload("res://scripts/stage_layout.gd")
const Encounters = preload("res://scripts/flight_encounters.gd")
const FlightContracts = preload("res://scripts/flight_contracts.gd")
const FlightModes = preload("res://scripts/flight_modes.gd")
const MAP_BACKDROP_PATHS = {
	"Heliopause": "res://assets/heliopause.png",
	"Ember Reach": "res://assets/ember_reach.png",
	"Graveyard Grid": "res://assets/graveyard_grid.webp",
	"Ring Station": "res://assets/ring_station.webp",
	"Darkside Array": "res://assets/darkside_array.webp",
	"Glass Reef": "res://assets/glass_reef.webp",
	"Twin Gates": "res://assets/twin_gates.webp",
	"Solar Tide": "res://assets/solar_tide.webp",
	"Broken Moon": "res://assets/broken_moon.webp",
	"Aurora Veil": "res://assets/aurora_veil.webp",
	"Frostline": "res://assets/frostline.svg",
	"Cinder Vault": "res://assets/cinder_vault.svg",
}
const BOSS_TIME = 570 # Nineteen 30-second survival rounds, then the round-20 boss.
const SIZE = Vector2(1152,648)
const ARENA_SIZE = SIZE * 4.0
const ARENA_MIN = Vector2(16, 71)
const ARENA_MAX = ARENA_SIZE - Vector2(16, 17)
const EDGE_FOG_DEPTH = 216.0
const EDGE_FOG_FEATHER = 94.0
const EDGE_FOG_GRACE = 3.0
const EDGE_FOG_BLAST_TIME = .6
const BATTLEFIELD = Rect2(ARENA_MIN+Vector2.ONE*EDGE_FOG_DEPTH,ARENA_MAX-ARENA_MIN-Vector2.ONE*EDGE_FOG_DEPTH*2)
const COMBAT_SCREEN = Rect2(0, 52, 1152, 596)
const ICE = Color("#83f1e7")
const REPAIR_TINT = Color("#a6f08e")
const GOLD = Color("#ffca81")
const PILOT_COLORS = [ICE, GOLD, Color("#c6adff"), Color("#b9ee86")]
const ROSE = Color("#ff829b")
const WHITE = Color("#f0f3ff")
const MUTED = Color("#abb5d0")
const INK = Color("#10182d")
const RIFT_TRIGGER_RADIUS = 38.0
const RIFT_TINT = Color("#c3abff")
const HUD_PANEL = Color("#0e182b")
const METER_TRACK = Color("#303d54")
const WARDEN_TINT = Color("#d4a0ff")
const CONTRACT_SCRAP = 2
const CRYSTALS_PER_BURST = 4
const RELAY_RADIUS = 54.0
const FOG_RADIUS = 347.4 # 90 clear pixels plus the distance to 78% opacity.
const WARDEN_PHASE_TINTS = [WARDEN_TINT,GOLD,ROSE]
const WARDEN_THRESHOLDS = [2.0/3.0,1.0/3.0]
enum WardenAttack { FAN, RING, CHARGE, SPLIT, NOVA }
const WARDEN_ATTACKS = [
	[WardenAttack.FAN,WardenAttack.RING],
	[WardenAttack.CHARGE,WardenAttack.SPLIT,WardenAttack.RING],
	[WardenAttack.CHARGE,WardenAttack.NOVA,WardenAttack.SPLIT,WardenAttack.NOVA]
]
const WARDEN_WINDUP = [.7,.6,.85,.65,.75]
const WARDEN_FAN = [-.36,-.18,0,.18,.36]
const WARDEN_SPLIT = [-.68,-.52,-.36,-.20,.20,.36,.52,.68]
const WARDEN_MIN = Vector2(45,100)
const WARDEN_MAX = ARENA_SIZE-Vector2(45,45)
const WARDEN_CHARGE_DISTANCE = 480.0
var map_backdrops: Dictionary = {}
var arena_vignette: GradientTexture2D
var nightmare_fog: GradientTexture2D
var blackout_fog: GradientTexture2D
var edge_fog: ImageTexture
var clock = 0.0
var state = "hangar"
var pilots = []
var swarm = []
var ore_deposits = []
var rounds = []
var threats = []
var salvage = []
var dust = []
var missiles = []
var rift_mines = []
var return_blades: Array = []
var pilot_pings: Array = []
var weapon_traces = []
var chain = 0
const CHAIN_WINDOW = 4.0
var chain_left = 0.0
var best_chain = 0
var contract: Dictionary = {}
var contracts_cleared = 0
var age = 0.0
var score = 0
var level = 1
var xp = 0
var boss_arrived = false
var run_danger = 0
var run_map = "Heliopause"
var run_remix := 0
var run_mode := "Standard"
var active_round := 0
var next_dock := 30
var wave_delay := 0
var endless_started := false
var circuit_step := 0
var run_bounty := 0
var radio_line := ""
var radio_left := 0.0
var radio_enabled := true
var hazard_shapes := false
var hud_layout := 0
var ghost_enabled := true
var ghost_route: PackedVector3Array = []
var replay_frame: Dictionary = {}
var replay_caption := ""
var replay_map := ""
var dock_map := "Heliopause"
var stage_sites: Array = []
var active_lamps: Dictionary = {}
var environment_warnings = []
var reduced_motion = false
var shake = 0.0
var announcement = ""
var announcement_left = 0.0
var squad = 1
var best = 0
var online_pilot = -1
var polish_nightmare = PolishNightmare.is_active(Time.get_date_dict_from_system())
var seasonal_event := SeasonalEvents.selected(Time.get_date_dict_from_system(),OS.get_cmdline_user_args())
var camera_origin := Vector2.ZERO
var camera_zoom := 1.0
var world_offset := Vector2.ZERO
# Split rendering owns no gameplay: each viewport paints a read-only snapshot of the one arena.
const COOP_SPLIT_OUT := Vector2(920, 428)
const COOP_SPLIT_IN := Vector2(702, 324)
const CAMERA_GUTTER := 6.0
const REVIVE_RANGE := 58.0
const REVIVE_SECONDS := 2.0
const DRAW_SNAPSHOT := [
	"map_backdrops", "arena_vignette", "nightmare_fog", "blackout_fog", "edge_fog",
	"clock", "state", "pilots", "swarm", "ore_deposits", "rounds", "threats",
	"salvage", "dust", "missiles", "rift_mines", "return_blades", "pilot_pings",
	"weapon_traces", "chain", "chain_left", "best_chain", "contract", "contracts_cleared",
	"age", "score", "level", "xp", "boss_arrived", "run_danger", "run_map", "run_remix",
	"run_mode", "active_round", "next_dock", "wave_delay", "endless_started", "circuit_step",
	"run_bounty", "radio_line", "radio_left", "radio_enabled", "hazard_shapes", "hud_layout",
	"ghost_enabled", "ghost_route", "stage_sites", "active_lamps", "environment_warnings",
	"reduced_motion", "shake", "squad", "polish_nightmare", "seasonal_event",
]
var coop_split_active := false
var coop_panes: Array[Dictionary] = []
# Only the read-only pane renderers set these properties.
var coop_view_slot := -1
var coop_view_size := Vector2.ZERO

func coop_camera_spread() -> Vector2:
	if pilots.size()<2: return Vector2.ZERO
	var bounds := Rect2(pilots[0].p,Vector2.ZERO)
	for pilot in pilots: bounds=bounds.expand(pilot.p)
	return bounds.size

func coop_pane_bounds(slot: int, count: int) -> Rect2:
	var frame := combat_screen()
	var half := (frame.size-Vector2.ONE*CAMERA_GUTTER)*.5
	var right := float(slot%2)*(half.x+CAMERA_GUTTER)
	if count==2: return Rect2(frame.position+Vector2(right,0),Vector2(half.x,frame.size.y))
	if count==3 and slot==2: return Rect2(frame.position,Vector2(frame.size.x,half.y))
	# Match touch multiplayer's existing P1/P2 bottom and P3/P4 top layout.
	var below := half.y+CAMERA_GUTTER if slot<2 else 0.0
	return Rect2(frame.position+Vector2(right,below),half)

func sync_coop_cameras(offline_play: bool) -> void:
	var count := pilots.size()
	var allowed := offline_play and online_pilot<0 and count>=2 and count<=4 and state in ["flight","pause","pause_help","manifest"]
	allowed = allowed and pilots.any(func(p): return p.hp>0)
	var was_split := coop_split_active
	if not allowed:
		coop_split_active=false
	elif state=="flight":
		var spread := coop_camera_spread()
		if coop_split_active:
			coop_split_active=spread.x>COOP_SPLIT_IN.x or spread.y>COOP_SPLIT_IN.y
		else:
			coop_split_active=spread.x>=COOP_SPLIT_OUT.x or spread.y>=COOP_SPLIT_OUT.y
	if was_split!=coop_split_active: queue_redraw()
	if not coop_split_active:
		if was_split:
			for pane in coop_panes:
				pane.display.hide()
				pane.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	for slot in count:
		if slot>=coop_panes.size(): add_coop_pane(slot)
		var pane: Dictionary = coop_panes[slot]
		var bounds := coop_pane_bounds(slot,count)
		var old_size: Vector2 = pane.renderer.coop_view_size
		if old_size!=bounds.size:
			pane.viewport.size=Vector2i(bounds.size)
			pane.renderer.coop_view_size=bounds.size
		pane.display.position=bounds.position
		pane.display.size=bounds.size
		for property in DRAW_SNAPSHOT: pane.renderer.set(property,get(property))
		pane.renderer.queue_redraw()
		if not pane.display.visible:
			pane.display.show()
			pane.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for slot in range(count,coop_panes.size()):
		var pane: Dictionary = coop_panes[slot]
		pane.display.hide()
		pane.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func add_coop_pane(slot: int) -> void:
	var viewport := SubViewport.new()
	viewport.name="CoopCameraViewport%d"%(slot+1)
	viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(viewport)
	# Use the render-only base class rather than spawning an additional FlightGame.
	var renderer := (load("res://scripts/instruments.gd") as Script).new() as Node2D
	renderer.set("coop_view_slot",slot)
	viewport.add_child(renderer)
	var display := TextureRect.new()
	display.name="CoopCameraView%d"%(slot+1)
	display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	display.texture=viewport.get_texture()
	display.show_behind_parent=true
	display.hide()
	add_child(display)
	coop_panes.append({"viewport":viewport,"renderer":renderer,"display":display})

func crew_center() -> Vector2:
	var center := Vector2.ZERO
	var living := 0
	for pilot in pilots:
		if pilot.hp <= 0: continue
		center += Vector2(pilot.p)
		living += 1
	return center / living if living > 0 else ARENA_SIZE * .5

func wave_length() -> int:
	return FlightModes.FORMATS[run_mode][1]

func survival_waves() -> int:
	return FlightModes.FORMATS[run_mode][0]

func update_flight_camera():
	var focus := crew_center()
	var scale_factor := 1.0
	if coop_view_slot>=0 and coop_view_slot<pilots.size():
		focus=pilots[coop_view_slot].p
		if coop_view_size.y<400.0: scale_factor=.78
	elif online_pilot >= 0 and online_pilot < pilots.size():
		var local = pilots[online_pilot]
		if local.hp > 0: focus = local.p
	elif pilots.size() > 1 and pilots.any(func(pilot): return pilot.hp>0):
		var bounds := Rect2(pilots[0].p,Vector2.ZERO)
		for pilot in pilots: bounds=bounds.expand(pilot.p)
		var visible := combat_screen().size - Vector2(160, 140)
		scale_factor = minf(1.0, minf(visible.x / maxf(1.0, bounds.size.x), visible.y / maxf(1.0, bounds.size.y)))
		scale_factor = maxf(minf(visible.x / ARENA_SIZE.x, visible.y / ARENA_SIZE.y), scale_factor)
		focus = bounds.get_center()
	if not pilots.is_empty() and pilots.all(func(pilot): return pilot.hp<=0):
		for trace in weapon_traces:
			if trace.get("fog_blast",false): focus=trace.p
	camera_zoom = scale_factor
	var screen := combat_screen()
	var span := screen.size / camera_zoom
	var lower := Vector2(0, screen.position.y)
	var upper := (ARENA_SIZE - span).max(lower)
	camera_origin = (focus - span * .5).clamp(lower, upper)
	world_offset = screen.position - camera_origin * camera_zoom

func combat_screen() -> Rect2:
	if coop_view_slot>=0: return Rect2(Vector2.ZERO,coop_view_size)
	return Rect2(0,0,1152,596) if hud_layout==2 else COMBAT_SCREEN

func world_to_screen(point: Vector2) -> Vector2:
	return point * camera_zoom + world_offset

func covers_wingmate(pilot: Dictionary) -> bool:
	if pilots.size()!=2 or pilot.hp<=0 or pilot.shield<=0: return false
	for wing in pilots:
		if not is_same(wing,pilot) and wing.hp>0 and wing.p.distance_squared_to(pilot.p)<116.0*116.0:
			return true
	return false

func gravity_wells() -> Array[Vector2]:
	return [ARENA_SIZE*Vector2(.37,.28),ARENA_SIZE*Vector2(.64,.69),
		ARENA_SIZE*Vector2(.20,.66),ARENA_SIZE*Vector2(.82,.33)]

func draw_world_transform(position := Vector2.ZERO, angle := 0.0, scale_factor := 1.0):
	draw_set_transform(world_to_screen(position), angle, Vector2.ONE * camera_zoom * scale_factor)

# Distance is relative to the pilot viewing the arena, not the camera's
# clamped center. Shared views have no single observer and retain the ID.
func pilot_navigation_marker(slot: int) -> String:
	var pilot: Dictionary = pilots[slot]
	var marker := ("SOS P%d" if pilot.hp<=0 else "P%d") % (slot+1)
	# A wingmate outside the pane still needs visible tactical context.
	# Do not show stale cargo or tow flags on a disabled ship.
	if pilots.size()>1 and pilot.hp>0:
		if hull_is_critical(pilot.hp):
			marker += " !ALARM" if polish_nightmare else " !LOW"
		if contract.get("kind")=="jettison" and not contract.get("failed",false) and contract.get("progress",0)<contract.get("goal",0) and contract.get("carrier",-1)==slot:
			marker += " LAD" if polish_nightmare else " CARGO"
		var tow_target: int = pilot.get("tow_target",-1)
		if pilot.get("towing",false) and tow_target>=0 and tow_target<pilots.size() and pilots[tow_target].hp<=0:
			marker += " HOL P%d"%(tow_target+1) if polish_nightmare else " TOW P%d"%(tow_target+1)
	var observer := coop_view_slot if coop_view_slot>=0 else int(online_pilot)
	if observer>=0 and observer<pilots.size() and observer!=slot:
		var distance := roundi(Vector2(pilots[observer].p).distance_to(pilot.p))
		marker += " %du" % distance
	return marker

func offscreen_badge_rect(base: Vector2, direction: Vector2, width: float, screen: Rect2) -> Rect2:
	var badge := Rect2(base-direction*13-Vector2(width*.5,9),Vector2(width,18))
	badge.position=badge.position.clamp(screen.position+Vector2.ONE*4,screen.end-badge.size-Vector2.ONE*4)
	return badge

func draw_offscreen_marker(point: Vector2, tint: Color, marker := ""):
	var projected := world_to_screen(point)
	var screen := combat_screen()
	if screen.has_point(projected): return
	var top := 63 if far_side_hud() or (hud_layout==0 and pilots.size()>2) else 27
	if coop_view_slot>=0: top=34
	var available := screen.grow_individual(-26,-top,-26,-56 if coop_view_slot>=0 else -80)
	var center := available.get_center()
	var delta := projected-center
	var half := available.size*.5
	var edge := center+delta/maxf(absf(delta.x)/half.x,absf(delta.y)/half.y)
	var direction := delta.normalized()
	var base := edge - direction * 10
	var wing := direction.orthogonal() * 6
	draw_polyline(PackedVector2Array([base - wing, edge, base + wing]), Color(INK,.94), 5, true)
	draw_polyline(PackedVector2Array([base - wing, edge, base + wing]), tint, 2, true)
	if marker.is_empty(): return
	var font := ThemeDB.fallback_font
	var width := maxf(20,font.get_string_size(marker,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+10)
	var badge := offscreen_badge_rect(base,direction,width,screen)
	draw_rect(badge,Color(HUD_PANEL,.94))
	draw_string(font,badge.position+Vector2(0,13),marker,HORIZONTAL_ALIGNMENT_CENTER,width,12,tint)

func localized(source: String) -> String:
	return PolishNightmare.translate(source) if polish_nightmare else source

func pilot_display_name(slot: int, compact := false) -> String:
	var display_name: String = pilots[slot].get("display_name","")
	if not display_name.is_empty(): return display_name
	return ("P%d" if compact else localized("Pilot %d")) % (slot+1)

func split_rail_rank(pilot: Dictionary) -> int:
	return pilot.get("modules",{}).get("Split rail",0)

func gear_modifier(pilot: Dictionary, stat: String, fallback := 0.0) -> float:
	return pilot.get("gear_modifiers",{}).get(stat,fallback)

func rail_reach(pilot: Dictionary) -> float:
	return maxf(90.0,pilot.reach)+(55.0 if pilot.get("pet_reach_until",0.0)>age else 0.0)

func dash_interval(pilot: Dictionary) -> float:
	return pilot.recovery*pow(.82,pilot.cargo.get("Wake battery",0))

func xp_cost():
	return 4+3*level

func load_sky():
	var falloff=Gradient.new()
	falloff.offsets=PackedFloat32Array([0,.57,1])
	falloff.colors=PackedColorArray([Color(INK,0),Color(INK,.05),Color("#070b18a8")])
	arena_vignette=GradientTexture2D.new()
	arena_vignette.gradient=falloff
	arena_vignette.width=256
	arena_vignette.height=144
	arena_vignette.fill=GradientTexture2D.FILL_RADIAL
	arena_vignette.fill_from=Vector2(.5,.49)
	arena_vignette.fill_to=Vector2(.99,.90)
	var fog_falloff=Gradient.new()
	fog_falloff.offsets=PackedFloat32Array([0,90.0/FOG_RADIUS,1])
	fog_falloff.colors=PackedColorArray([Color(.09,.11,.17,0),Color(.09,.11,.17,0),Color(.09,.11,.17,.78)])
	nightmare_fog=GradientTexture2D.new()
	nightmare_fog.gradient=fog_falloff
	nightmare_fog.width=256
	nightmare_fog.height=256
	nightmare_fog.fill=GradientTexture2D.FILL_RADIAL
	nightmare_fog.fill_from=Vector2(.5,.5)
	nightmare_fog.fill_to=Vector2(1,.5)
	blackout_fog=nightmare_fog.duplicate()
	var darkness := Gradient.new()
	darkness.offsets=PackedFloat32Array([0,.19,1])
	darkness.colors=PackedColorArray([Color(.015,.025,.045,0),Color(.015,.025,.045,0),Color(.015,.025,.045,.96)])
	blackout_fog.gradient=darkness
	var mist := Image.create(640,96,false,Image.FORMAT_RGBA8)
	var clouds := FastNoiseLite.new()
	clouds.frequency=.05
	var fog_shadow := Color("#10192c")
	var fog_light := Color("#667c93")
	for y in mist.get_height():
		var depth := lerpf(-EDGE_FOG_FEATHER,EDGE_FOG_DEPTH,float(y)/(mist.get_height()-1))
		var feather := smoothstep(-EDGE_FOG_FEATHER,-EDGE_FOG_FEATHER+32.0,depth)
		for x in mist.get_width():
			var cloud := clouds.get_noise_2d(float(x)*1.7,float(y)*2.8)
			var density := smoothstep(-EDGE_FOG_FEATHER,92.0,depth+cloud*64.0)
			var tint := fog_shadow.lerp(fog_light,clampf(.30+cloud*.60,0.0,1.0))
			tint.a=.94*feather*density
			mist.set_pixel(x,y,tint)
	edge_fog=ImageTexture.create_from_image(mist)

func map_backdrop(location: String) -> Texture2D:
	var path: String = MAP_BACKDROP_PATHS.get(location,MAP_BACKDROP_PATHS["Heliopause"])
	if not map_backdrops.has(path):
		map_backdrops[path]=load_backdrop(path)
	return map_backdrops[path]

func load_backdrop(path: String) -> Texture2D:
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path)
	var img = Image.new()
	return ImageTexture.create_from_image(img) if img.load(path) == OK else null

func label_at(pos, s, size=16, color=WHITE):
	draw_string(ThemeDB.fallback_font,pos,localized(str(s)),HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func poly(points, color):
	draw_colored_polygon(PackedVector2Array(points),color)

func ring(p,r,c,width=1.0):
	draw_arc(p,r,0,TAU,48,c,width,true)

func warden_attack(e) -> int:
	var attacks=WARDEN_ATTACKS[posmod(e.phase+e.get("remix",0),WARDEN_ATTACKS.size())]
	return attacks[e.pattern%attacks.size()]

func warden_charge_end(origin: Vector2, aim: float) -> Vector2:
	var ray=Vector2.from_angle(aim)
	var bounds=Vector2(WARDEN_MAX.x if ray.x>0 else WARDEN_MIN.x,WARDEN_MAX.y if ray.y>0 else WARDEN_MIN.y)
	var x_distance=(bounds.x-origin.x)/ray.x if not is_zero_approx(ray.x) else INF
	var y_distance=(bounds.y-origin.y)/ray.y if not is_zero_approx(ray.y) else INF
	return origin+ray*clampf(minf(x_distance,y_distance),0,WARDEN_CHARGE_DISTANCE)

func hull(p, angle, tint, scale_factor=1.0, thrust=1.0, model="Scout", trail := Color.TRANSPARENT, fittings: Array = [], pixels: Dictionary = {}):
	draw_world_transform(p,angle,scale_factor)
	var tail = -15-6*thrust
	if not reduced_motion: tail-=3*sin(clock*28)*thrust
	var exhaust: Color = trail if trail!=Color.TRANSPARENT else tint
	poly([Vector2(-9,-6),Vector2(tail-8,0),Vector2(-9,6)],Color(exhaust,.17))
	poly([Vector2(-10,-4),Vector2(tail,0),Vector2(-10,4)],exhaust)
	poly([Vector2(-10,-2),Vector2(tail+6,0),Vector2(-10,2)],WHITE)
	var nose=19.0
	var wing_tip=Vector2(-12,15)
	match model:
		"Anvil": wing_tip=Vector2(-16,14)
		"Needle":
			nose=28.0
			wing_tip=Vector2(-13,11)
		"Moth": wing_tip=Vector2(1,22)
		"Interceptor":
			nose=22.0
			wing_tip=Vector2(-20,15)
		"Firefly":
			nose=17.0
			wing_tip=Vector2(5,25)
		"Bastion":
			nose=24.0
			wing_tip=Vector2(-21,20)
	var armor=Color("#24364e")
	var plating=Color("#a6b7cd")
	for side in [-1,1]:
		var tip=wing_tip*Vector2(1,side)
		var leading=Vector2(9,side*3)
		var trailing=Vector2(-13,side*6)
		poly([leading,tip+Vector2(3,0),tip-Vector2(3,0),trailing],armor)
		poly([leading,tip+Vector2(2,0),tip.lerp(trailing,.50)],plating)
		draw_line(tip+Vector2(2,0),tip.lerp(trailing,.49),tint,1.8,true)
		if model=="Anvil":
			draw_rect(Rect2(-14,side*9-2,24,4),armor)
			draw_line(Vector2(-13,side*9),Vector2(6,side*9),tint,1.6,true)
		elif model=="Interceptor":
			draw_line(tip,Vector2(12,side*6),tint,2,true)
	poly([Vector2(nose,0),Vector2(3,-6),Vector2(-11,-5),Vector2(-14,0),Vector2(-11,5),Vector2(3,6)],plating)
	poly([Vector2(nose,0),Vector2(3,-6),Vector2(-11,-5),Vector2(-7,0)],WHITE)
	poly([Vector2(12,0),Vector2(2,-3.5),Vector2(-6,0),Vector2(2,3.5)],armor)
	draw_line(Vector2(1,-1.2),Vector2(7,-.3),tint,1.2,true)
	draw_line(Vector2(-10,0),Vector2(-13,0),tint,1.6,true)
	if not pixels.is_empty():
		draw_texture_rect(livery_texture(pixels),Rect2(ShipLivery.ORIGIN,Vector2.ONE*64),false)
	draw_equipment(fittings)
	if polish_nightmare:
		PolishNightmare.draw_flag(self,Rect2(-11,-12,8,5))
		PolishNightmare.draw_flag(self,Rect2(-11,7,8,5))
	draw_world_transform()

func livery_texture(pixels: Dictionary) -> ImageTexture:
	for entry in livery_cache:
		if entry.pixels==pixels: return entry.texture
	var texture := ShipLivery.paint_texture(pixels)
	livery_cache.append({"pixels":pixels.duplicate(),"texture":texture})
	if livery_cache.size()>12: livery_cache.pop_front()
	return texture

func draw_equipment(fittings: Array):
	# One small physical fitting per item. Duplicate copies add a second lit panel.
	var bays := {}
	for fitting in fittings:
		var category: int = fitting[0]
		var seed_value: int = fitting[1]
		var copies: int = fitting[2]
		var stat: String = Collection.STATS[category]
		var tint := Collection.tint(stat)
		var mount: int = bays.get(category,0)
		bays[category]=mount+1
		var side := -1.0 if (category+mount)%2==0 else 1.0
		var x := 15.0-posmod(category*7+mount*8,33)+(seed_value%5-2)
		var y := side*(6.0+float(category%3)*4.1+float(mount%3)*2.4)
		var base := Vector2(x,y)
		if fitting.size()>3 and fitting[3] is Vector2:
			base=fitting[3]
			x=base.x
			side=-1.0 if base.y<0 else 1.0
		var tip := base+Vector2(2.0+(seed_value%4),side*(3.5+seed_value%3))
		draw_line(Vector2(x*.7,side*3),base,tint.darkened(.35),2.2,true)
		match stat:
			"power","pierce","dash_lance","reach":
				draw_line(base-Vector2(3,0),tip+Vector2(6,0),Color("#172138"),5.5,true)
				draw_line(base,tip+Vector2(6,0),tint,2.6,true)
			"hull","shield","reprisal":
				poly([base+Vector2(-4,0),base+Vector2(1,-side*3),tip+Vector2(4,0),tip-Vector2(4,0)],tint.darkened(.2))
				draw_line(base+Vector2(-1,0),tip+Vector2(3,0),tint.lightened(.35),1.3,true)
			"speed","recovery","rate":
				poly([base+Vector2(3,0),tip+Vector2(-7,0),base+Vector2(-5,-side*1.5)],tint)
			_:
				poly([base+Vector2(-3,0),base+Vector2(2,-side*2.8),tip+Vector2(4,0),tip-Vector2(4,0)],tint.darkened(.3))
				draw_circle(base+Vector2(1,side*1.5),2.25,tint)
		draw_circle(tip,1.5,tint.lightened(.4))
		if copies>1: draw_circle(tip+Vector2(3.6,0),1.65,tint.lightened(.48))

func draw_expedition_cards(cards: Array, selected: int, number: int, bounds: Rect2, dock_note: String):
	ExpeditionDisplay.add(self,cards,selected,number,bounds,dock_note)

func companion_display_position(q: Dictionary,index: int,at: float) -> Vector2:
	# The orbit is real simulation position: freezing it would misplace attacks.
	return Collection.orbit_position(q,index,at)

func draw_companions(q: Dictionary, offset: Vector2, at: float):
	var slots: Array = q.get("companions",[])
	for index in slots.size():
		var buddy: Array = slots[index]
		var point := companion_display_position(q,index,at)+offset
		var tint := Collection.tint(buddy[1])
		# Aim-independent skins stay upright in reduced motion instead of spinning with the pilot.
		draw_world_transform(point,0.0 if reduced_motion else q.a)
		if buddy[2]:
			poly([Vector2(-7,0),Vector2(-5,-7),Vector2(0,-5),Vector2(5,-7),Vector2(8,0),Vector2(4,6),Vector2(-5,5)],Color("#192139"))
			draw_circle(Vector2.ZERO,5.5,tint.darkened(.13))
			draw_circle(Vector2(2,-2.3),1.4,WHITE)
			draw_circle(Vector2(2,2.3),1.4,WHITE)
			draw_line(Vector2(-7,0),Vector2(-11,2),tint,2,true)
		else:
			poly([Vector2(9,0),Vector2(1,-6),Vector2(-6,-5),Vector2(-7,5),Vector2(1,6)],Color("#263850"))
			draw_line(Vector2(-5,-7),Vector2(3,-5),tint,2.7,true)
			draw_line(Vector2(-5,7),Vector2(3,5),tint,2.7,true)
			draw_circle(Vector2(3.5,0),2.5,tint.lightened(.36))
		match buddy[1]:
			"hull":
				draw_line(Vector2(-3,0),Vector2(3,0),INK,1.8,true)
				draw_line(Vector2(0,-3),Vector2(0,3),INK,1.8,true)
			"shield":
				draw_arc(Vector2.ZERO,8.6,-1.25,1.25,10,tint,1.5,true)
			"cryo":
				for angle in [0.0,PI/3.0,2.0*PI/3.0]:
					var arm:=Vector2.RIGHT.rotated(angle)*5.5
					draw_line(-arm,arm,WHITE,1.6,true)
			"intercept":
				draw_line(Vector2(5,-8),Vector2(9,-3),tint,1.8,true)
				draw_line(Vector2(9,3),Vector2(5,8),tint,1.8,true)
				draw_line(Vector2(9,-3),Vector2(9,3),WHITE,1.3,true)
			"pull":
				draw_arc(Vector2(-1,0),3.5,-PI*.5,PI*.5,8,WHITE,1.3,true)
			"spread":
				for n in [-1,0,1]:
					draw_line(Vector2(4,n),Vector2(8,n*2.3),tint.lightened(.5),1.2,true)
			"blade":
				draw_line(Vector2(-2,-6),Vector2(6,-10),WHITE,1.4,true)
				draw_line(Vector2(-2,6),Vector2(6,10),WHITE,1.4,true)
			"pierce":
				draw_line(Vector2(1,0),Vector2(11,0),WHITE,1.5,true)
		draw_world_transform()

func enemy_art(e,offset,visible: Rect2):
	var p = e.p+offset
	if e.kind=="chicken":
		ChickenSignal.hazards(self,e,offset)
		if visible.grow(e.r*2.0+28).has_point(p): ChickenSignal.body(self,e,p)
		draw_world_transform()
		return
	var r = e.r
	var angle = e.face
	var tint = ROSE
	if e.kind=="lancer": tint=GOLD
	if e.kind=="raider": tint=Color("#afdb75")
	if e.kind=="bomber": tint=Color("#f19d65")
	if e.kind=="sentinel": tint=ICE
	if e.kind=="stalker": tint=Color("#ec5fe7")
	if e.kind=="disruptor": tint=Color("#74afff")
	if e.kind=="elite": tint=Color("#ff533d")
	if e.kind=="warden": tint=WARDEN_PHASE_TINTS[e.phase]
	if Encounters.ENEMIES.has(e.kind): tint=Encounters.ENEMIES[e.kind][4]
	var featured: bool = e.kind in Encounters.ELITES or e.kind in ["courier","black_box"]
	var body_visible := visible.grow(r*1.6+16.0).has_point(p)
	if body_visible:
		draw_world_transform(p,angle)
		if e.kind=="warden":
			draw_warden_hull(r,tint,e.flash>0)
		else:
			draw_enemy_hull(e.kind,r,tint,e.flash>0)
		draw_world_transform()
		if e.kind!="warden" and (featured or (e.hp<e.maxhp and (e.flash>0 or e.kind=="elite"))):
			draw_meter(Rect2(p+Vector2(-r,-r-8),Vector2(r*2,3)),e.hp/float(e.maxhp),tint)
	# Telegraphs can extend into view from an enemy outside the viewport.
	if featured: draw_encounter(e,p,tint,offset)
	if e.get("bounty",false):
		draw_arc(p,e.r+10,0,TAU,20,GOLD,2.5,true)
		label_at(p-Vector2(29,e.r+14),"BOUNTY",12,GOLD)
	if e.get("ping",{}).get("life",0.0)>0: draw_pilot_ping(e.p+offset,e.ping)
	draw_set_transform(Vector2.ZERO)
	draw_offscreen_marker(p,tint,"!" if featured else "")
	draw_world_transform()
	if e.kind=="warden":
		draw_warden_warning(e,tint,offset)
	elif e.warn>0:
		if e.kind=="lancer":
			draw_dashed_line(p,p+Vector2.from_angle(e.aim)*820,Color(1,.72,.47,.72),1.6,10)
		else:
			ring(p,r+7+8*e.warn,tint,2)
		draw_arc(p,r+5,-PI/2,-PI/2+TAU*clampf(1-e.warn/.9,0,1),44,WHITE,2,true)

func draw_encounter(e: Dictionary, p: Vector2, tint: Color, offset: Vector2):
	var title: String = Encounters.ENEMIES[e.kind][0]
	if e.kind=="false_dock" and age<e.get("open_after",0.0): title="DOCK BEACON"
	if e.kind=="courier": title+=" %d/3" % e.get("jumps",0)
	draw_string(ThemeDB.fallback_font,p-Vector2(82,e.r+15),localized(title),HORIZONTAL_ALIGNMENT_CENTER,164,12,tint)
	match e.kind:
		"bulwark":
			draw_arc(p,e.r+8,e.face-.96,e.face+.96,18,tint,4,true)
		"anchor":
			for partner in swarm:
				if partner.kind=="anchor" and partner.get("encounter",-1)==e.get("encounter",-2) and not is_same(partner,e):
					draw_line(p,partner.p+offset,Color(tint,.46),7,true)
					draw_line(p,partner.p+offset,tint,1.5,true)
					break
		"lighthouse":
			if e.get("sweep",0.0)>0:
				var end := p+Vector2.from_angle(e.get("sweep_angle",0.0))*570.0
				if e.get("sweep_active",false):
					draw_line(p,end,Color(tint,.32),25,true)
					draw_line(p,end,tint,3,true)
				else: draw_dashed_line(p,end,Color(tint,.47),2,16)
		"furnace":
			draw_furnace_warning(e,p,tint,offset)
		"weak_point":
			draw_circle(Encounters.weak_point(e,age)+offset,6,tint)
			ring(Encounters.weak_point(e,age)+offset,7.5,WHITE,1.8)
		"switchback":
			if e.get("turn_soon",false): ring(p,e.r+8,tint,2.5)
		"false_dock":
			if age<e.get("open_after",0.0):
				draw_circle(p,25,INK)
				ring(p,24,ICE,2)
				draw_line(p-Vector2(9,0),p+Vector2(9,0),ICE,3,true)
				draw_line(p-Vector2(0,9),p+Vector2(0,9),ICE,3,true)

# The Furnace's armor is determined by its real hot timer, not the vent cycle.
func furnace_armor_text(e: Dictionary) -> String:
	return "ARMOR OPEN" if e.get("hot",0.0)>0 else "ARMOR ON"

# The existing encounter uses the same four-second period and 2.9s damage threshold.
func furnace_vent_charge(e: Dictionary, at: float) -> float:
	var phase:=fposmod(at-float(e.get("birth",0.0)),4.0)
	return clampf((phase-2.25)/.65,0.0,1.0)

func furnace_vent_active(e: Dictionary, at: float) -> bool:
	return fposmod(at-float(e.get("birth",0.0)),4.0)>=2.9

func draw_furnace_warning(e: Dictionary,p: Vector2,tint: Color,offset: Vector2):
	var charge:=furnace_vent_charge(e,age)
	var active:=furnace_vent_active(e,age)
	for vent in e.get("vents",PackedVector2Array()):
		var site:Vector2=vent+offset
		ring(site,53.0,Color(tint,.88 if charge>0 else .28),2)
		if active:
			draw_circle(site,53.0,Color(tint,.23))
			draw_line(site-Vector2(31,31),site+Vector2(31,31),WHITE,3,true)
			draw_line(site-Vector2(31,-31),site+Vector2(31,-31),WHITE,3,true)
		elif charge>0:
			draw_arc(site,47.0,-PI/2,-PI/2+TAU*charge,32,WHITE,3,true)
	if e.get("hot",0.0)<=0: ring(p,e.r+5,Color(MUTED,.72),3)
	# Stable outlined text differentiates vulnerability without relying on color.
	var title:String=localized(furnace_armor_text(e))
	var font:=ThemeDB.fallback_font
	var width:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+14.0
	var top:=p+Vector2(-width*.5,float(e.r)+8.0)
	draw_rect(Rect2(top,Vector2(width,20)),Color(HUD_PANEL,.96))
	draw_rect(Rect2(top,Vector2(width,20)),tint,false,1)
	draw_string(font,top+Vector2(7,14),title,HORIZONTAL_ALIGNMENT_LEFT,-1,13,WHITE)

func draw_enemy_hull(kind: String, r: float, tint: Color, hit: bool):
	var nose=1.0
	var wing=Vector2(-.9,1)
	match kind:
		"raider":
			nose=1.3
			wing=Vector2(-1.12,.62)
		"lancer":
			nose=1.55
			wing=Vector2(-.32,.72)
		"sentinel", "elite": wing=Vector2(.1,.92)
		"spitter", "bomber", "disruptor": wing=Vector2(-.42,1.04)
	for side in [-1,1]:
		var tip=wing*Vector2(r,r*side)
		var tip_inner=tip+Vector2(r*.42,-r*.08*side)
		poly([Vector2(-r*.8,side*r*.38),tip,tip_inner,Vector2(r*.66,side*r*.32)],tint.darkened(.49))
		draw_line(tip,tip_inner,tint,2,true)
	poly([Vector2(r*nose,0),Vector2(0,-r*.55),Vector2(-r*.85,0),Vector2(0,r*.55)],WHITE if hit else tint.darkened(.36))
	poly([Vector2(r*nose,0),Vector2(0,r*.55),Vector2(-r*.85,0)],Color(INK,.55))
	draw_circle(Vector2(r*.25,0),r*.23,tint)
	draw_circle(Vector2(r*.28,-r*.06),r*.078,WHITE)
	if kind=="elite":
		ring(Vector2.ZERO,r+6,GOLD,3)
		for i in 6: draw_circle(Vector2.from_angle(i*TAU/6)*r,4,GOLD)
	if kind=="disruptor":
		for i in 4: ring(Vector2.from_angle(i*TAU/4)*r*.7,4,ICE,2)
	if kind=="stalker":
		poly([Vector2(r+12,0),Vector2(0,-5),Vector2(0,5)],tint)
	if kind=="sentinel":
		draw_arc(Vector2.ZERO,r,-1.2,1.2,16,tint,4,true)
	if kind=="bomber":
		for i in 4: draw_circle(Vector2.from_angle(i*TAU/4)*r*.8,4,GOLD)

func draw_warden_hull(r: float, tint: Color, hit: bool):
	draw_circle(Vector2.ZERO,r*.76,Color(tint,.13))
	for side in [-1,1]:
		var prow=Vector2(r*.94,side*r*.61)
		var tip=Vector2(-r*.12,side*r*1.08)
		var stern=Vector2(-r*.96,side*r*.68)
		var joint=Vector2(-r*.42,side*r*.36)
		poly([prow,tip,stern,joint],tint.darkened(.58))
		poly([prow,tip,stern,Vector2(-r*.48,side*r*.74)],tint.darkened(.15))
		draw_line(prow.lerp(tip,.18),tip,tint,2.4,true)
		draw_line(stern,stern.lerp(tip,.45),WHITE,1.6,true)
	var nose=Vector2(r*.78,0)
	poly([nose,Vector2(0,-r*.47),Vector2(-r*.76,0),Vector2(0,r*.47)],WHITE if hit else tint.darkened(.49))
	poly([nose,Vector2(0,r*.47),Vector2(-r*.76,0)],Color(INK,.54))
	ring(Vector2.ZERO,r*.27,tint,2.1)
	draw_circle(Vector2.ZERO,r*.13,tint.lightened(.34))
	var spin=0.0 if reduced_motion else clock*.4
	for i in 3:
		var bearing=spin+i*TAU/3
		draw_arc(Vector2.ZERO,r+8,bearing,bearing+1.12,16,Color(tint,.67),1.8,true)

# These cues describe the actual attack selected by the same pattern bank as combat.
func warden_warning_text(e: Dictionary) -> String:
	if e.has("charge_to"): return "CHARGE ACTIVE"
	if e.get("shift",0.0)>0: return "PHASE SHIFT"
	if e.get("warn",0.0)<=0: return ""
	return ["FAN SHOTS","RING SHOTS","CHARGE LANE","SPLIT SHOTS","NOVA BURST"][warden_attack(e)]

func draw_warden_warning_tag(e: Dictionary,p: Vector2,tint: Color):
	var warning := warden_warning_text(e)
	if warning.is_empty(): return
	var title: String=localized(warning)
	var font:=ThemeDB.fallback_font
	var width:=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+14.0
	var top:=p+Vector2(-width*.5,-float(e.r)-25.0)
	draw_rect(Rect2(top,Vector2(width,20)),Color(HUD_PANEL,.96))
	draw_rect(Rect2(top,Vector2(width,20)),tint,false,1)
	draw_string(font,top+Vector2(7,14),title,HORIZONTAL_ALIGNMENT_LEFT,-1,13,WHITE)

func draw_warden_warning(e,tint,shake_offset):
	var p: Vector2=e.p+shake_offset
	var r: float=e.r
	if e.has("charge_to"):
		draw_line(p-Vector2.from_angle(e.aim)*r*2.4,p,tint,r*.8,true)
	elif e.get("shift",0.0)>0:
		ring(p,r+12,Color(tint,.9),3)
		ring(p,r+21,Color(tint,.55),2)
	elif e.warn>0:
		var attack=warden_attack(e)
		match attack:
			WardenAttack.CHARGE:
				var end=warden_charge_end(p-shake_offset,e.aim)+shake_offset
				var radius=r+8
				var edge=Vector2.from_angle(e.aim+PI/2)*radius
				if p.distance_squared_to(end)>1:
					var lane=[p-edge]
					for step in 13:
						lane.append(end+Vector2.from_angle(e.aim-PI/2+PI*step/12)*radius)
					lane.append(p+edge)
					poly(lane,Color(tint,.19))
					for side in [-1,1]:
						draw_dashed_line(p+edge*side,end+edge*side,Color(tint,.85),2,10)
					draw_arc(end,radius,e.aim-PI/2,e.aim+PI/2,16,Color(tint,.85),2,true)
				else:
					ring(p,radius,tint,2)
			WardenAttack.FAN,WardenAttack.SPLIT:
				for offset in WARDEN_FAN if attack==WardenAttack.FAN else WARDEN_SPLIT:
					draw_dashed_line(p,p+Vector2.from_angle(e.aim+offset)*820,Color(tint,.64),1.6,10)
			WardenAttack.RING,WardenAttack.NOVA:
				ring(p,r+14+14*e.warn,tint,2)
				if attack==WardenAttack.NOVA: ring(p,r+24+14*e.warn,Color(tint,.7),2)
		draw_arc(p,r+5,-PI/2,-PI/2+TAU*clampf(1-e.warn/WARDEN_WINDUP[attack],0,1),44,WHITE,2,true)
	draw_warden_warning_tag(e,p,tint)

func ore_art(ore, p: Vector2):
	draw_world_transform(p)
	poly([Vector2(-24,8),Vector2(-21,-9),Vector2(-13,-19),Vector2(10,-20),
		Vector2(22,-9),Vector2(24,8),Vector2(15,19),Vector2(-10,21)],Color("#8994ae"))
	poly([Vector2(-22,7),Vector2(-17,-10),Vector2(-9,-16),Vector2(12,-16),
		Vector2(20,-7),Vector2(22,7),Vector2(14,17),Vector2(-10,19)],Color("#353e54"))
	poly([Vector2(-22,7),Vector2(-7,8),Vector2(12,3),Vector2(22,7),
		Vector2(14,17),Vector2(-10,19)],Color("#1d2436"))
	var crystal_tint=WHITE if ore.flash>0 else GOLD
	poly([Vector2(-17,4),Vector2(-14,-7),Vector2(-9,-11),Vector2(-5,4),Vector2(-9,9)],crystal_tint.darkened(.22))
	poly([Vector2(4,8),Vector2(10,-5),Vector2(16,-6),Vector2(18,3),Vector2(11,11)],crystal_tint.darkened(.22))
	poly([Vector2(-6,2),Vector2(-5,-12),Vector2(1,-23),Vector2(9,-15),Vector2(10,0),Vector2(2,10)],crystal_tint)
	poly([Vector2(1,-23),Vector2(9,-15),Vector2(10,0),Vector2(2,10),Vector2(4,-2)],
		crystal_tint.darkened(.35))
	draw_line(Vector2(1,-18),Vector2(0,-9),WHITE,1.4,true)
	draw_meter(Rect2(-13,25,26,3),ore.hp/float(ore.maxhp),GOLD)
	draw_world_transform()

func _draw():
	if coop_view_slot>=0:
		draw_coop_pane()
		return
	if coop_split_active and state in ["flight","pause","pause_help","manifest"]:
		draw_coop_chrome()
		draw_flight_hud()
		return
	if state=="replay":
		draw_replay_frame()
		return
	var in_hangar = state in ["hangar","options","guide","online","online_lobby","modes","archive","damage_report"]
	var outfitting = state in ["crew","difficulty"]
	var display_map: String = dock_map if state=="shop" else run_map
	var ember = display_map == "Ember Reach" and not (in_hangar or outfitting)
	var stage_tint: Color = StageLayout.STAGES.get(display_map,StageLayout.STAGES["Heliopause"])[1]
	var sky := map_backdrop("Heliopause" if in_hangar or outfitting else display_map)
	if sky:
		var tint = Color(.66,.56,.57) if ember else Color.WHITE if in_hangar else Color(.72,.77,.89)
		if not (in_hangar or outfitting or ember): tint = tint.lerp(stage_tint,.24)
		draw_texture_rect(sky,Rect2(Vector2.ZERO,SIZE),false,tint)
	if not polish_nightmare: SeasonalEvents.draw_background(self,seasonal_event,SIZE,0.0 if reduced_motion else clock,in_hangar)
	if in_hangar:
		camera_zoom = 1.0
		world_offset = Vector2.ZERO
		draw_hangar_backdrop()
		return
	if outfitting: return
	if state in ["shop","upgrade"]:
		draw_quiet_dock(display_map,stage_tint)
		return
	if arena_vignette: draw_texture_rect(arena_vignette,Rect2(Vector2.ZERO,SIZE),false)
	update_flight_camera()
	draw_flight_world()
	draw_flight_navigation()
	draw_flight_hud()

func draw_coop_pane():
	var target := Rect2(Vector2.ZERO,coop_view_size)
	var sky := map_backdrop(run_map)
	if sky:
		var stage_tint: Color = StageLayout.STAGES.get(run_map,StageLayout.STAGES["Heliopause"])[1]
		var tint := Color(.66,.56,.57) if run_map=="Ember Reach" else Color(.72,.77,.89).lerp(stage_tint,.24)
		draw_texture_rect(sky,target,false,tint)
	if not polish_nightmare: SeasonalEvents.draw_background(self,seasonal_event,coop_view_size,0.0 if reduced_motion else clock,false)
	if arena_vignette: draw_texture_rect(arena_vignette,target,false)
	update_flight_camera()
	draw_flight_world()
	draw_flight_navigation()

func draw_coop_chrome():
	var frame := combat_screen()
	var half := (frame.size-Vector2.ONE*CAMERA_GUTTER)*.5
	var center_line := frame.position.x+half.x
	if pilots.size()>2:
		draw_rect(Rect2(frame.position+Vector2(0,half.y),Vector2(frame.size.x,CAMERA_GUTTER)),INK)
		var high := 0.0 if pilots.size()==4 else half.y+CAMERA_GUTTER
		draw_rect(Rect2(center_line,frame.position.y+high,CAMERA_GUTTER,frame.size.y-high),INK)
	else:
		draw_rect(Rect2(center_line,frame.position.y,CAMERA_GUTTER,frame.size.y),INK)
	for slot in pilots.size():
		var pane := coop_pane_bounds(slot,pilots.size())
		var tint: Color = pilots[slot].color
		draw_rect(pane.grow(-1),Color(tint,.34),false,1.0)
		var badge := Rect2(pane.position+Vector2(pane.size.x-50,8),Vector2(42,25))
		draw_rect(badge,Color(HUD_PANEL,.94))
		draw_string(ThemeDB.fallback_font,badge.position+Vector2(0,18),"P%d"%(slot+1),HORIZONTAL_ALIGNMENT_CENTER,badge.size.x,15,tint)

func draw_flight_world():
	draw_world_transform()
	draw_arena_boundary()
	draw_stage()
	if ghost_enabled and state=="flight": draw_ghost()
	if polish_nightmare:
		PolishNightmare.draw_flag(self,Rect2(Vector2(0,52),ARENA_SIZE-Vector2(0,52)),.17)
		for x in [0,ARENA_SIZE.x-4]:
			PolishNightmare.draw_flag(self,Rect2(x,52,4,ARENA_SIZE.y-52),.78)
		for x in [24,ARENA_SIZE.x-80]:
			for y in [69,ARENA_SIZE.y-52]:
				PolishNightmare.draw_flag(self,Rect2(x,y,56,35),.52)
	var offset := Vector2.ZERO
	if not reduced_motion:
		offset=Vector2(sin(clock*94),cos(clock*73))*shake
	var extent := coop_view_size if coop_view_slot>=0 else SIZE
	var visible := Rect2(-world_offset/camera_zoom,extent/camera_zoom)
	var near_view := visible.grow(44.0)
	if contract.has("site") and contract.progress < contract.goal and state in ["flight","pause","pause_help","manifest"]:
		draw_relay(contract.site+offset,contract.progress/contract.goal)
	draw_contract_objects(offset)
	for ore in ore_deposits:
		var p: Vector2 = ore.p+offset
		if near_view.has_point(p): ore_art(ore,p)
	for g in salvage:
		var p=g.p+offset
		if not near_view.has_point(p): continue
		if g.get("key",false):
			poly([p+Vector2(0,-10),p+Vector2(8,0),p+Vector2(0,10),p+Vector2(-8,0)],RIFT_TINT)
			ring(p,14,Color(RIFT_TINT,.55))
		elif g.get("repair",false):
			var pulse=0.0 if reduced_motion else .5+.5*sin(clock*4.5)
			draw_circle(p,19,Color(REPAIR_TINT,.10+.07*pulse))
			draw_circle(p,12,INK)
			ring(p,12,REPAIR_TINT,1.6)
			draw_line(p-Vector2(5,0),p+Vector2(5,0),REPAIR_TINT,3,true)
			draw_line(p-Vector2(0,5),p+Vector2(0,5),REPAIR_TINT,3,true)
		elif g.has("transmission"):
			var wreck := PackedVector2Array([p+Vector2(-31,9),p+Vector2(-18,-13),p+Vector2(2,-11),p+Vector2(16,5),p+Vector2(29,13)])
			draw_colored_polygon(wreck,Color(INK,.92))
			draw_polyline(wreck,Color(MUTED,.57),2,true)
			draw_line(p,p+Vector2(0,-13),GOLD,2,true)
			ring(p+Vector2(0,-16),5,GOLD,2)
		elif g.get("scrap",false):
			draw_circle(p,8,INK)
			draw_circle(p,6,GOLD.darkened(.28))
			ring(p,6,GOLD,1.7)
			draw_line(p+Vector2(0,-3),p+Vector2(0,3),GOLD.lightened(.35),1.6,true)
		else:
			draw_circle(p,8,Color(ICE,.13))
			poly([p+Vector2(0,-6),p+Vector2(4,0),p+Vector2(0,6),p+Vector2(-4,0)],ICE)
			poly([p+Vector2(0,-5),p,p+Vector2(-3,0)],WHITE)
		if hazard_shapes:
			if g.get("repair",false): draw_rect(Rect2(p-Vector2.ONE*15,Vector2.ONE*30),REPAIR_TINT,false,1.5)
			elif not g.has("transmission"): ring(p,11,GOLD if g.get("scrap",false) else ICE,1.1)
	for e in swarm:
		enemy_art(e,offset,visible)
	for b in threats:
		var p=b.p+offset
		if not near_view.has_point(p): continue
		var tint=ICE if b.get("ice",0.0)>0 else GOLD if b.gold else ROSE
		var trail=b.v.limit_length(360)*.043
		draw_line(p-trail,p,Color(tint,.27),6,true)
		draw_line(p-trail*.55,p,tint,2,true)
		draw_circle(p,5.5,INK)
		draw_circle(p,3.6,tint)
		draw_circle(p,1.4,WHITE)
		if b.get("ice",0.0)>0: ring(p,8,ICE,1.5)
		if hazard_shapes:
			draw_polyline(PackedVector2Array([p+Vector2(0,-7),p+Vector2(7,5),p+Vector2(-7,5),p+Vector2(0,-7)]),tint,1.7,true)
	for b in rounds:
		var p=b.p+offset
		if not visible.grow(4.0+b.v.length()*.032).has_point(p): continue
		draw_line(p-b.v*.032,p,Color(b.color,.26),5,true)
		draw_line(p-b.v*.021,p,b.color,2,true)
		draw_line(p-b.v*.006,p,WHITE,1.4,true)
		if hazard_shapes: draw_line(p+Vector2(-4,0),p+Vector2(4,0),WHITE,1.4,true)
	for missile in missiles:
		var p=missile.p+offset
		var dir=missile.dir
		draw_line(p-dir*14,p,missile.color,3,true)
		poly([p+dir*6,p-dir*4+dir.orthogonal()*3,p-dir*4-dir.orthogonal()*3],WHITE)
	for mine in rift_mines:
		var p=mine.p+offset
		var armed=mine.arm<=0
		var tint=RIFT_TINT if armed else Color(RIFT_TINT,.46)
		if armed: ring(p,RIFT_TRIGGER_RADIUS,Color(tint,.26),1.2)
		poly([p+Vector2(0,-9),p+Vector2(9,0),p+Vector2(0,9),p+Vector2(-9,0)],tint)
		draw_circle(p,3,INK)
	for blade in return_blades:
		var p := Vector2(blade.p)+offset
		var spin := 0.0 if reduced_motion else float(age)*12.0
		draw_arc(p,12,spin,spin+PI*1.58,14,blade.color,3,true)
		draw_circle(p,3,WHITE)
	for ping in pilot_pings: draw_pilot_ping(ping.p+offset,ping)
	for trace in weapon_traces:
		if trace.get("fog_blast",false): continue
		var tint=trace.color
		if trace.has("path"):
			tint.a=clampf(trace.life/.18,0,1)
			if trace.has("width"):
				draw_line(trace.path[0]+offset,trace.path[1]+offset,tint,trace.width,true)
				draw_line(trace.path[0]+offset,trace.path[1]+offset,Color(WHITE,tint.a),2,true)
			else:
				draw_world_transform(offset)
				draw_polyline(trace.path,tint,2.5,true)
				draw_world_transform()
		else:
			tint.a=clampf(trace.life/.30,0,1)
			var progress=1-tint.a
			ring(trace.p+offset,trace.radius*(1 if reduced_motion else .2+.8*progress),tint,2.5)
	for i in pilots.size():
		var q=pilots[i]
		var p=q.p+offset
		if q.get("beacon_left",0.0)>0:
			var beacon: Vector2 = q.beacon+offset
			ring(beacon,19,Color(RIFT_TINT,.64),1.5)
			draw_arc(beacon,15,-PI/2,-PI/2+TAU*q.beacon_left/4.5,34,q.color,2,true)
		if q.get("decoy",{}).get("left",0.0)>0:
			var shadow: Dictionary = q.decoy
			hull(shadow.p+offset,shadow.a,Color(q.color,.41),1.0,.8,q.rig)
			ring(shadow.p+offset,22,Color(q.color,.35))
		if q.hp<=0:
			draw_revive_marker(p,q,i)
			continue
		if pilots.size()>1:
			var badge=p+Vector2(-12,-42)
			draw_rect(Rect2(badge,Vector2(24,15)),Color(HUD_PANEL,.92))
			draw_string(ThemeDB.fallback_font,badge+Vector2(0,11),"P%d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,24,10,q.color)
		for tick in 8:
			var bearing=tick*TAU/8
			draw_arc(p,rail_reach(q),bearing-.045,bearing+.045,5,Color(q.color,.32),1.4,true)
		if q.boost>0 and not reduced_motion:
			var wake=Vector2.from_angle(q.a)*44
			var flank=wake.orthogonal()*.22
			var trail_color: Color = q.get("trail",q.color)
			poly([p-flank,p+flank,p-wake*1.65],Color(trail_color,.19))
			draw_line(p-wake,p,Color(trail_color,.72),3,true)
		hull(p,q.a,q.get("paint",q.color),1.0,2.5 if q.boost>0 else .7,q.rig,q.get("trail",q.color),q.get("fittings",[]),q.get("workshop",{}).get("pixels",{}))
		draw_companions(q,offset,age)
		if q.shield>0:
			var shield_tint=ROSE if q.get("impact_flash",0.0)>0 else q.color
			var shield_radius := 26.0 if covers_wingmate(q) else 22.0
			draw_circle(p,shield_radius,Color(shield_tint,.13))
			ring(p,shield_radius,shield_tint,2)
		var tow: int = q.get("tow_target",1-i)
		if q.get("towing",false) and tow>=0 and tow<pilots.size() and pilots[tow].hp<=0:
			draw_dashed_line(p,pilots[tow].p+offset,Color(q.color,.7),2,8)
		if q.cool>0:
			var cooldown=dash_interval(q)
			var charged=clampf(1-q.cool/cooldown,0,1)
			draw_arc(p,26,PI*.2,PI*.2+PI*.6,14,Color(q.color,.24),2,true)
			if charged>0: draw_arc(p,26,PI*.2,PI*(.2+.6*charged),14,q.color,2,true)
		if q.get("crystal_burst",0)>0:
			for charge in CRYSTALS_PER_BURST:
				var pip=p+Vector2((charge-1.5)*7,32)
				var tint=RIFT_TINT if charge<q.get("crystal_charge",0) else Color(RIFT_TINT,.25)
				draw_circle(pip,2.1,tint)
		if q.blade>0:
			var spin=0.0 if reduced_motion else age*7
			for copy in 1+split_rail_rank(q):
				var angle=spin+copy*.65
				var radius=44-copy*5
				draw_arc(p,radius,angle,angle+2.3,22,ICE,4,true)
				draw_arc(p,radius,angle+PI,angle+PI+2.3,22,ICE,2,true)
	if not reduced_motion:
		for f in dust:
			var p: Vector2 = f.p+offset
			var tail: Vector2 = f.v*.044
			if not visible.grow(tail.length()+2.0).has_point(p): continue
			var c=f.color
			c.a=clampf(f.life/f.maxlife,0,1)
			draw_line(p,p-tail,c,2,true)
	if (run_danger==6 or run_map=="Darkside Array" or run_mode=="Blackout Run") and state in ["flight","pause","pause_help","manifest"]:
		draw_nightmare_fog(offset)
	for warning in environment_warnings:
		var origin: float = warning.get("x",0.0)
		var end: float = warning.get("end",ARENA_SIZE.x)
		draw_rect(Rect2(origin,warning.y-34,end-origin,68),Color(1,.55,.1,.12))
		draw_dashed_line(Vector2(origin,warning.y),Vector2(end,warning.y),GOLD,2,12)
		label_at(Vector2(maxf(origin,camera_origin.x)+30,warning.y-40),"SOLAR CROSSING",13,GOLD)
		if hazard_shapes:
			for x in range(int(origin),int(end),66):
				draw_line(Vector2(x,warning.y+31),Vector2(x+34,warning.y-31),Color(GOLD,.45),2,true)
	draw_edge_fog()
	for trace in weapon_traces:
		if not trace.get("fog_blast",false): continue
		var opacity := clampf(float(trace.life)/EDGE_FOG_BLAST_TIME,0.0,1.0)
		var radius := 44.0 if reduced_motion else lerpf(106.0,16.0,opacity)
		var point: Vector2 = trace.p+offset
		draw_circle(point,radius*.62,Color(GOLD,.32*opacity))
		draw_circle(point,radius*.34,Color(WHITE,opacity*opacity))
		ring(point,radius,Color(GOLD,opacity),3.5)
		ring(point,radius*.76,Color(ROSE,.8*opacity),2.0)
	draw_set_transform(Vector2.ZERO)

func draw_flight_navigation():
	if state == "flight":
		var targets := navigation_targets()
		draw_navigation(targets)
		for i in pilots.size():
			var pilot: Dictionary = pilots[i]
			draw_offscreen_marker(pilot.p,ROSE if pilot.hp<=0 else pilot.color,pilot_navigation_marker(i))
			if pilot.get("beacon_left",0.0)>0:
				draw_offscreen_marker(pilot.beacon,RIFT_TINT,"R")
		for target in targets: draw_offscreen_marker(target.p,target.tint,target.marker)
		for ping in pilot_pings: draw_offscreen_marker(ping.p,ping.color,"!")
		if run_mode=="Blackout Run":
			for warning in environment_warnings:
				draw_offscreen_marker(Vector2(camera_origin.x+200,warning.y),GOLD,"HAZARD")
func draw_flight_hud():
	draw_hud()
	for e in swarm:
		if e.kind=="chicken":
			ChickenSignal.hud(self,e)
			break
	if state=="flight": draw_edge_fog_warning()
	if not contract.is_empty() and state == "flight":
		if hud_layout==2: draw_set_transform(Vector2(0,-56))
		draw_contract()
		draw_set_transform(Vector2.ZERO)

func draw_nightmare_fog(offset: Vector2):
	var visible := Rect2(camera_origin,combat_screen().size/camera_zoom)
	var bounds := PackedVector2Array([visible.position,Vector2(visible.end.x,visible.position.y),visible.end,Vector2(visible.position.x,visible.end.y)])
	var centers: Array[Vector2]=[]
	for pilot in pilots:
		if pilot.hp>0: centers.append(pilot.p+offset)
	if run_map=="Darkside Array":
		for object in stage_sites:
			if object.kind=="lamp" and active_lamps.has(object.index) and visible.grow(FOG_RADIUS).has_point(object.p):
				centers.append(object.p)
	if centers.is_empty():
		draw_rect(visible,Color(.09,.11,.17,.78))
	else:
		# Partition the screen by its nearest light so overlapping lights keep the fog soft.
		for i in centers.size():
			var region := bounds
			for j in centers.size():
				if i==j: continue
				if centers[i].is_equal_approx(centers[j]):
					if j<i:
						region=PackedVector2Array()
						break
					continue
				region=clip_fog_region(region,(centers[i]+centers[j])*.5,centers[i].direction_to(centers[j]))
				if region.size()<3: break
			draw_fog_region(region,centers[i])

func draw_stage():
	var tint: Color = StageLayout.STAGES.get(run_map,StageLayout.STAGES["Heliopause"])[1]
	var visible := Rect2(camera_origin,combat_screen().size/camera_zoom).grow(80)
	for well in gravity_wells():
		if not visible.has_point(well): continue
		draw_circle(well,42,Color(RIFT_TINT,.07))
		ring(well,42,Color(RIFT_TINT,.4),2)
		var orbit_phase := 0.0 if reduced_motion else float(age)*.82
		draw_arc(well,88,orbit_phase,orbit_phase+PI*1.53,32,Color(RIFT_TINT,.34),1.6,true)
	for object in stage_sites:
		var p := StageLayout.position(object,age)
		var r: float = object.r
		if object.kind in ["tide","aurora"]:
			if p.y+r<visible.position.y or p.y-r>visible.end.y: continue
			draw_rect(Rect2(0,p.y-r,ARENA_SIZE.x,r*2),Color(tint,.12))
			for side in [-1,1]:
				draw_dashed_line(Vector2(0,p.y+side*r),Vector2(ARENA_SIZE.x,p.y+side*r),Color(tint,.47),2,21)
			for x in range(80,int(ARENA_SIZE.x),180):
				var direction := -1.0 if object.index%2==1 else 1.0
				var arrow := Vector2(x,p.y)
				var gust: bool = object.kind=="tide" and StageLayout.gust_active(object,age)
				var charge := StageLayout.gust_charge(object,age) if object.kind=="tide" else 0.0
				draw_polyline(PackedVector2Array([arrow+Vector2(-8*direction,-7),arrow,arrow+Vector2(-8*direction,7)]),Color(tint,.9 if gust else .48),2,true)
				if gust:
					var second := arrow+Vector2(15*direction,0)
					draw_polyline(PackedVector2Array([second+Vector2(-8*direction,-7),second,second+Vector2(-8*direction,7)]),Color(tint,.9),2,true)
				elif charge>0:
					draw_rect(Rect2(arrow+Vector2(-15,13),Vector2(30,5)),Color(tint,.62),false)
					draw_rect(Rect2(arrow+Vector2(-15,13),Vector2(30*charge,5)),Color(tint,.9))
			continue
		if not visible.has_point(p): continue
		match object.kind:
			"debris","wreck","moon","core","ring":
				if not StageLayout.solid(object,age):
					ring(p,r,Color(tint,.25))
					continue
				var points := PackedVector2Array()
				for side in 7:
					var shape := 1.0 if object.kind in ["core","ring"] else .75+.25*sin(side*2.3+object.index)
					points.append(p+Vector2.from_angle(side*TAU/7.0)*r*shape)
				draw_colored_polygon(points,Color(tint.darkened(.8),.93))
				points.append(points[0])
				draw_polyline(points,Color(tint,.66),2,true)
			"vent":
				var flare := StageLayout.vent_erupting(object,age)
				var charge := StageLayout.vent_charge(object,age)
				ring(p,r,Color(tint,.9 if flare else .54 if charge>0 else .19),2)
				draw_circle(p,r*(1.0 if flare else .48),Color(tint,.32 if flare else .09))
				# Shape and progress communicate urgency without color or flashing.
				if flare:
					for diagonal in [-1.0,1.0]:
						var offset := Vector2(1.0,diagonal)*r*.53
						draw_line(p-offset,p+offset,Color(tint,.94),5,true)
				else:
					for slit in [-1,0,1]:
						draw_line(p+Vector2(-17,slit*8),p+Vector2(17,slit*8),Color(tint,.45),3,true)
					if charge>0.0:
						draw_arc(p,r-5,-PI*.5,-PI*.5+TAU*charge,32,Color(tint,.95),4,true)
						var marker := Vector2.from_angle(-PI*.5+TAU*charge)*(r-5)
						draw_circle(p+marker,3.5,tint)
			"lamp":
				var active := active_lamps.has(object.index)
				ring(p,r,Color(tint,.78 if active else .3),2)
				draw_circle(p,9,tint if active else INK)
				draw_line(p-Vector2(6,0),p+Vector2(6,0),tint,2,true)
				draw_line(p-Vector2(0,6),p+Vector2(0,6),tint,2,true)
			"prism":
				var crystal := PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)])
				draw_colored_polygon(crystal,Color(tint,.16))
				crystal.append(crystal[0])
				draw_polyline(crystal,tint,2,true)
				draw_line(p-Vector2(r,0),p+Vector2(r,0),Color(tint,.52),2,true)
			"gate":
				var gate_tint := tint if object.index<2 else ICE
				draw_circle(p,r,Color(gate_tint,.14))
				ring(p,r,gate_tint,2.5)
				ring(p,r-7,Color(gate_tint,.48),2)
				label_at(p+Vector2(-6,5),"A" if object.index<2 else "B",17,gate_tint)

func clip_fog_region(bounds: PackedVector2Array, midpoint: Vector2, normal: Vector2) -> PackedVector2Array:
	var region=PackedVector2Array()
	for i in bounds.size():
		var from=bounds[i]
		var to=bounds[(i+1)%bounds.size()]
		var start_distance=(from-midpoint).dot(normal)
		var end_distance=(to-midpoint).dot(normal)
		if start_distance<=0: region.append(from)
		if start_distance*end_distance<0:
			region.append(from.lerp(to,start_distance/(start_distance-end_distance)))
	return region

func draw_fog_region(region: PackedVector2Array, center: Vector2):
	if region.size()<3: return
	var uvs=PackedVector2Array()
	var radius := FOG_RADIUS*.72 if run_mode=="Blackout Run" else FOG_RADIUS
	for point in region:
		uvs.append((point-center)/(radius*2)+Vector2(.5,.5))
	draw_polygon(region,PackedColorArray([Color.WHITE]),uvs,blackout_fog if run_mode=="Blackout Run" else nightmare_fog)

func draw_arena_boundary():
	var tint=Color(ICE if run_map=="Heliopause" else GOLD,.19)
	draw_rect(Rect2(ARENA_MIN,ARENA_MAX-ARENA_MIN),tint,false,2)
	var visible := Rect2(camera_origin,combat_screen().size/camera_zoom).grow(4)
	var first := (visible.position/128.0).ceil()*128.0
	var grid := PackedVector2Array()
	for x in range(int(first.x),ceili(visible.end.x),128):
		for y in range(maxi(128,int(first.y)),ceili(visible.end.y),128):
			var point := Vector2(x,y)
			grid.append_array([point-Vector2(3,0),point+Vector2(3,0),point-Vector2(0,3),point+Vector2(0,3)])
	if not grid.is_empty(): draw_multiline(grid,Color(tint,.4))
	for x in [12,ARENA_SIZE.x-12]:
		for y in [73,ARENA_SIZE.y-13]:
			var corner=Vector2(x,y)
			var horizontal=Vector2(28 if x==12 else -28,0)
			var vertical=Vector2(0,22 if y==73 else -22)
			draw_polyline(PackedVector2Array([corner+horizontal,corner,corner+vertical]),tint,1.5,true)

func draw_edge_fog():
	if edge_fog==null: return
	var visible := Rect2(camera_origin,combat_screen().size/camera_zoom)
	var inner := BATTLEFIELD.grow(-EDGE_FOG_FEATHER)
	if inner.encloses(visible): return
	if visible.position.x<inner.position.x:
		draw_world_transform(Vector2(inner.position.x,0),PI/2)
		draw_texture_rect(edge_fog,Rect2(0,0,ARENA_SIZE.y,inner.position.x),false)
	if visible.end.x>inner.end.x:
		draw_world_transform(Vector2(inner.end.x,ARENA_SIZE.y),-PI/2)
		draw_texture_rect(edge_fog,Rect2(0,0,ARENA_SIZE.y,ARENA_SIZE.x-inner.end.x),false)
	if visible.position.y<inner.position.y:
		draw_world_transform(Vector2(ARENA_SIZE.x,inner.position.y),PI)
		draw_texture_rect(edge_fog,Rect2(0,0,ARENA_SIZE.x,inner.position.y),false)
	if visible.end.y>inner.end.y:
		draw_world_transform(Vector2(0,inner.end.y))
		draw_texture_rect(edge_fog,Rect2(0,0,ARENA_SIZE.x,ARENA_SIZE.y-inner.end.y),false)
	draw_world_transform()
	draw_rect(BATTLEFIELD,Color(ROSE,.41),false,2)

func draw_edge_fog_warning():
	var online_view: bool = online_pilot>=0
	var top := combat_screen().position.y+55
	for i in pilots.size():
		if online_view and i!=online_pilot: continue
		var pilot: Dictionary = pilots[i]
		var time_left: float = pilot.get("fog_left",0.0)
		if pilot.hp<=0 or time_left<=0.0: continue
		var text := localized("return to battle field in %d...")%ceili(time_left)
		if not online_view and pilots.size()>1: text="P%d  ·  %s"%[i+1,text]
		var bounds := Rect2((SIZE.x-460)*.5,top,460,53)
		draw_rect(bounds,Color("#101523f5"))
		draw_rect(bounds,Color(ROSE,.78),false,1.5)
		draw_string(ThemeDB.fallback_font,bounds.position+Vector2(0,34),text,
			HORIZONTAL_ALIGNMENT_CENTER,bounds.size.x,25,WHITE)
		draw_meter(Rect2(bounds.position+Vector2(1,48),Vector2(bounds.size.x-2,4)),time_left/EDGE_FOG_GRACE,ROSE)
		top+=bounds.size.y+7

func navigation_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	var active: bool = not contract.is_empty() and not contract.get("failed",false) and contract.progress<contract.goal
	if active and contract.has("site"):
		targets.append({"p":contract.site,"tint":ICE,"marker":"+"})
	if active:
		for objective in contract.get("objects",[]):
			if objective.used or objective.objective=="cache": continue
			if objective.objective in ["node","slipgate"] and objective.order!=int(contract.progress)+1: continue
			if objective.objective=="cargo" and contract.carrier>=0: continue
			if objective.objective=="drop" and contract.carrier<0: continue
			if objective.objective=="egg":
				targets.append({"p":objective.p,"tint":SeasonalEvents.EGG_COLORS[objective.egg_kind],"marker":str(objective.points)})
				continue
			var marker := str(objective.order) if objective.objective in ["node","slipgate"] else "S" if objective.objective=="scanner" else "D" if objective.objective=="capacitor" else "+"
			targets.append({"p":objective.p,"tint":ICE,"marker":marker})
		for enemy in swarm:
			if enemy.get("bounty",false): targets.append({"p":enemy.p,"tint":GOLD,"marker":"!"})
	for enemy in swarm:
		match enemy.kind:
			"warden", "black_box", "chicken":
				targets.append({"p":enemy.p,"tint":WARDEN_TINT,"marker":"!"})
			"courier":
				targets.append({"p":enemy.p,"tint":GOLD,"marker":"$"})
	var origin := crew_center()
	var needs_repair := pilots.any(func(pilot): return pilot.hp>0 and pilot.hp<pilot.maxhp)
	var observer := coop_view_slot if coop_view_slot>=0 else int(online_pilot)
	if observer>=0 and observer<pilots.size() and pilots[observer].hp>0:
		var pilot: Dictionary = pilots[observer]
		origin=pilot.p
		needs_repair=pilot.hp<pilot.maxhp
	var repair: Dictionary = {}
	var ore_target: Dictionary = {}
	for pickup in salvage:
		if needs_repair and pickup.get("repair",false):
			if repair.is_empty() or origin.distance_squared_to(pickup.p)<origin.distance_squared_to(repair.p):
				repair=pickup
		elif active and contract.kind=="ore" and pickup.get("scrap",false):
			if ore_target.is_empty() or origin.distance_squared_to(pickup.p)<origin.distance_squared_to(ore_target.p):
				ore_target=pickup
	if not repair.is_empty(): targets.append({"p":repair.p,"tint":REPAIR_TINT,"marker":"+"})
	if ore_target.is_empty():
		for deposit in ore_deposits:
			if ore_target.is_empty() or origin.distance_squared_to(deposit.p)<origin.distance_squared_to(ore_target.p):
				ore_target=deposit
	if not ore_target.is_empty(): targets.append({"p":ore_target.p,"tint":GOLD,"marker":"◆"})
	return targets

# A four-by-four sector grid gives wingmates a location they can call out
# without relying on pilot colors. Clamp arena edges to the final sector.
func nav_sector(point: Vector2) -> String:
	var cell := Vector2i((point / ARENA_SIZE * 4.0).floor()).clamp(Vector2i.ZERO, Vector2i(3,3))
	return "%s%d" % [String.chr(65+cell.x),1+cell.y]

func nav_origin() -> Vector2:
	if coop_view_slot>=0 and coop_view_slot<pilots.size():
		return pilots[coop_view_slot].p
	if online_pilot>=0 and online_pilot<pilots.size():
		return pilots[online_pilot].p
	return crew_center()

func draw_navigation(targets: Array[Dictionary]):
	var y := 55 if far_side_hud() or (hud_layout==0 and pilots.size()>2) else 17
	if coop_view_slot>=0: y=60 if coop_view_slot>=2 else 32
	var map_size := Vector2(100,56) if coop_view_slot>=0 and coop_view_size.y<400 else Vector2(126,71)
	var map_bounds := Rect2(Vector2(16,combat_screen().position.y+y),map_size)
	var scale_factor := map_bounds.size / ARENA_SIZE
	draw_rect(map_bounds,Color(HUD_PANEL,.90))
	for k in range(1,4):
		var corner := map_bounds.position+map_bounds.size*float(k)*.25
		draw_line(Vector2(corner.x,map_bounds.position.y),Vector2(corner.x,map_bounds.end.y),Color(MUTED,.16))
		draw_line(Vector2(map_bounds.position.x,corner.y),Vector2(map_bounds.end.x,corner.y),Color(MUTED,.16))
	draw_rect(map_bounds,Color(MUTED,.45),false)
	draw_rect(Rect2(map_bounds.position+BATTLEFIELD.position*scale_factor,BATTLEFIELD.size*scale_factor),
		Color(ROSE,.55),false)
	var visible := Rect2(map_bounds.position+camera_origin*scale_factor,combat_screen().size/camera_zoom*scale_factor)
	visible = visible.intersection(map_bounds)
	draw_rect(visible,Color(WHITE,.22),false)
	for enemy in swarm:
		if enemy.kind=="elite" or enemy.kind in Encounters.ELITES:
			draw_circle(map_bounds.position+Vector2(enemy.p).clamp(Vector2.ZERO,ARENA_SIZE)*scale_factor,2,ROSE)
	for target in targets:
		var point := map_bounds.position+Vector2(target.p).clamp(Vector2.ZERO,ARENA_SIZE)*scale_factor
		if target.tint==REPAIR_TINT:
			draw_line(point-Vector2(3,0),point+Vector2(3,0),target.tint,2)
			draw_line(point-Vector2(0,3),point+Vector2(0,3),target.tint,2)
		elif target.marker=="!":
			poly([point+Vector2(0,-4),point+Vector2(4,3),point+Vector2(-4,3)],target.tint)
		else:
			poly([point+Vector2(0,-3),point+Vector2(3,0),point+Vector2(0,3),point+Vector2(-3,0)],target.tint)
	for pilot in pilots:
		var point := map_bounds.position+Vector2(pilot.p).clamp(Vector2.ZERO,ARENA_SIZE)*scale_factor
		if pilot.hp>0:
			var nose := Vector2.from_angle(pilot.a)
			var tail := point-nose*2.0
			poly([point+nose*4.5,tail+nose.orthogonal()*2.5,tail-nose.orthogonal()*2.5],pilot.color)
		else:
			draw_circle(point,4.6,INK)
			ring(point,4.4,ROSE,1.3)
			draw_line(point-Vector2(2,2),point+Vector2(2,2),WHITE,1.4)
			draw_line(point-Vector2(2,-2),point+Vector2(2,-2),WHITE,1.4)
	var stage := "%s  /  %s" % [localized(run_map),nav_sector(nav_origin())]
	var font := ThemeDB.fallback_font
	var width := maxf(map_bounds.size.x,font.get_string_size(stage,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+16)
	var origin := Vector2(map_bounds.position.x,map_bounds.end.y+2)
	draw_rect(Rect2(origin,Vector2(width,22)),Color(HUD_PANEL,.94))
	draw_string(font,origin+Vector2(8,16),stage,HORIZONTAL_ALIGNMENT_LEFT,-1,13,ICE)

func draw_ghost():
	if ghost_route.size()<2 or age<ghost_route[0].z or age>ghost_route[-1].z: return
	var lower := 0
	var upper := ghost_route.size()-1
	while upper-lower>1:
		var middle := (upper+lower)/2
		if ghost_route[middle].z>age: upper=middle
		else: lower=middle
	var before := ghost_route[lower]
	var after := ghost_route[upper]
	var start := Vector2(before.x,before.y)
	var end := Vector2(after.x,after.y)
	var point := start.lerp(end,clampf(inverse_lerp(before.z,after.z,age),0.0,1.0))
	var tint := Color(ICE,.34)
	ring(point,15,tint,1.5)
	draw_dashed_line(point,start-Vector2.from_angle(start.angle_to_point(end))*16.0,tint,2,6)
	label_at(point+Vector2(-11,-21),"PB",11,tint)

func draw_quiet_dock(location: String, tint: Color):
	if state=="shop" and squad==1 and not pilots.is_empty():
		var q: Dictionary = pilots[0]
		var previous_zoom := camera_zoom
		var previous_offset := world_offset
		camera_zoom=1.0
		world_offset=Vector2.ZERO
		var point := Vector2(142,347)
		draw_circle(point,74.0,Color(INK,.85))
		ring(point,74.0,Color(tint,.35),1.5)
		hull(point,-PI/2,q.get("paint",q.color),2.1,.4,q.rig,q.get("trail",q.color),q.get("fittings",[]),q.get("workshop",{}).get("pixels",{}))
		label_at(Vector2(94,442),"SHIP FITTINGS",12,tint)
		camera_zoom=previous_zoom
		world_offset=previous_offset
		draw_set_transform(Vector2.ZERO)
	var gradient := PackedVector2Array([Vector2(0,510),Vector2(397,484),Vector2(717,523),Vector2(1152,471),SIZE,Vector2(0,648)])
	draw_colored_polygon(gradient,Color(tint.darkened(.89),.58))
	draw_polyline(gradient.slice(0,4),Color(tint,.58),2,true)
	for index in 11:
		var base := Vector2(index*112.0,498.0+sin(index*.7)*26.0)
		draw_line(base,base+Vector2(0,80),Color(tint,.22),2,true)
		if index%2==0:
			draw_circle(base,2.8,tint)
			draw_circle(base,10.0,Color(tint,.13))
	var view := Rect2(782,25,314,73)
	draw_rect(view,Color(INK,.57))
	draw_rect(view,Color(tint,.41),false)
	for object in StageLayout.layout(location,ARENA_SIZE,active_round+1):
		var point := view.position+Vector2(object.p)/ARENA_SIZE*view.size
		var radius: float = minf(5.0,float(object.r)*.08)
		if object.kind in ["tide","aurora"]:
			draw_line(Vector2(view.position.x,point.y),Vector2(view.end.x,point.y),Color(tint,.49),radius)
		else:
			draw_circle(point,radius,Color(tint,.47))

func frame_replay_camera(frame: Dictionary):
	var center: Vector2 = frame.center
	camera_zoom=.84
	# Online clips follow their own viewport; local clips frame every wingmate.
	if frame.get("observer",-1)<0 and frame.ships.size()>1:
		var bounds := Rect2(Vector2(frame.ships[0][0]),Vector2.ZERO)
		for ship in frame.ships: bounds=bounds.expand(ship[0])
		center=bounds.get_center()
		camera_zoom=minf(.84,minf(980.0/maxf(1.0,bounds.size.x),470.0/maxf(1.0,bounds.size.y)))
	world_offset=Vector2(576,347)-center*camera_zoom

func draw_replay_frame():
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("#0a1224"))
	var sky := map_backdrop(replay_map)
	if sky: draw_texture_rect(sky,Rect2(Vector2.ZERO,SIZE),false,Color(.51,.57,.70))
	if replay_frame.is_empty(): return
	frame_replay_camera(replay_frame)
	draw_world_transform()
	draw_rect(Rect2(ARENA_MIN,ARENA_MAX-ARENA_MIN),Color(ICE,.33),false,2)
	for bullet in replay_frame.bullets:
		var position: Vector2 = bullet[0]
		var tint := GOLD if bullet[2] else ROSE
		draw_line(position,position-Vector2(bullet[1])*.034,Color(tint,.5),3,true)
		draw_circle(position,3.6,tint)
	for shot in replay_frame.rails:
		var position: Vector2 = shot[0]
		draw_line(position,position-Vector2(shot[1])*.025,shot[2],3,true)
	for enemy in replay_frame.enemies:
		draw_world_transform(enemy[0],enemy[1])
		var tint: Color = Encounters.ENEMIES.get(enemy[3],["",0,0,0,ROSE])[4]
		if enemy[3]=="warden": draw_warden_hull(enemy[2],WARDEN_TINT,false)
		else: draw_enemy_hull(enemy[3],enemy[2],tint,false)
	for ship in replay_frame.ships:
		if ship[4]<=0: continue
		hull(ship[0],ship[1],ship[2],1.0,.82,ship[3],Color.TRANSPARENT,ship[5] if ship.size()>5 else [])
		if ship.size()>6: draw_companions({"p":ship[0],"a":ship[1],"companions":ship[6]},Vector2.ZERO,replay_frame.time)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,0,1152,62),HUD_PANEL)
	label_at(Vector2(257,38),replay_caption,16,MUTED)

func draw_pilot_ping(point: Vector2, ping: Dictionary):
	var tint := Color(ping.color,clampf(ping.life,0.0,1.0))
	ring(point,23.0,tint,2.3)
	draw_line(point-Vector2(0,26),point-Vector2(0,43),tint,2)
	draw_string(ThemeDB.fallback_font,point-Vector2(42,48),localized(ping.label),HORIZONTAL_ALIGNMENT_CENTER,84,13,tint)

func draw_relay(p: Vector2, progress: float):
	draw_circle(p,RELAY_RADIUS,Color(ICE,.09))
	ring(p,RELAY_RADIUS,Color(ICE,.40),1.4)
	for i in 4:
		var bearing=i*PI/2
		draw_arc(p,RELAY_RADIUS,bearing-.08,bearing+.08,6,ICE,2.5,true)
	if progress>0:
		draw_arc(p,RELAY_RADIUS-5,-PI/2,-PI/2+TAU*progress,40,ICE,3,true)
	var antenna=p+Vector2(0,-5)
	for radius in [8,13]:
		draw_arc(antenna,radius,PI*1.15,PI*1.85,12,ICE,1.6,true)
	draw_circle(antenna,2.5,ICE)
	draw_line(antenna,p+Vector2(0,6),ICE,1.6,true)
	var label=localized("RELAY")
	draw_string(ThemeDB.fallback_font,p+Vector2(-44,22),label,HORIZONTAL_ALIGNMENT_CENTER,88,11,ICE)

func contract_guidance() -> String:
	if contract.get("failed",false): return localized("No contract bonus this dock")
	if contract.progress>=contract.goal: return localized("Bonus secured at next dock")
	var detail: String
	match contract.kind:
		"ore": detail=localized("Recover both gold ore pickups")
		"chain": detail=localized("Build a %d-kill chain")%int(contract.goal)
		"relay": detail=localized("Hold inside the relay for %ds")%int(contract.goal)
		"crystals": detail=localized("Collect %d crystals")%int(contract.goal)
		"bounty": detail=localized(FlightContracts.DETAILS.bounty)%localized(contract.weapon)
		"signal": detail=signal_strength()
		"tug":
			if contract.get("objects",[]).is_empty(): return localized(FlightContracts.DETAILS.tug)
			var tug: Dictionary = contract.objects[0]
			detail=localized("Tug HP %d/8 | ETA %ds")%[ceili(tug.hp),ceili(Vector2(tug.p).distance_to(tug.destination)/31.0)]
		"antenna":
			if contract.get("objects",[]).is_empty(): return localized(FlightContracts.DETAILS.antenna)
			detail=localized("Protect antenna | HP %d/9")%ceili(contract.objects[0].hp)
		"jettison":
			var carrier: int = contract.get("carrier",-1)
			if carrier<0 or carrier>=pilots.size() or pilots[carrier].hp<=0:
				detail=localized("Pick up cargo, then reach DROP")
			else:
				detail=localized("P%d carries cargo: reach DROP")%(carrier+1)
		_: detail=localized(FlightContracts.DETAILS.get(contract.kind,""))
	return detail

func contract_reward_text() -> String:
	if contract.get("failed",false): return localized("NO BONUS")
	var reward := localized("+%d SCRAP EACH AT DOCK")%int(contract.get("reward_scrap",CONTRACT_SCRAP))
	if contract.get("reward")=="reroll": reward=localized("MODULE REROLL EACH")
	elif contract.kind=="clean": reward=localized("SCRAP + DISCOUNT")
	elif contract.kind=="last_call": reward=localized("SCRAP + RARE OFFER")
	return reward

func draw_contract():
	var complete=contract.progress>=contract.goal
	var failed: bool = contract.get("failed",false)
	var tint=ROSE if failed else ICE if complete else GOLD
	var title: String=localized("CONTRACT FAILED") if failed else localized("CONTRACT COMPLETE") if complete else localized(FlightContracts.TITLES.get(contract.kind,"FLIGHT CONTRACT"))
	var detail := contract_guidance()
	var reward := contract_reward_text()
	draw_rect(Rect2(784,576,352,56),Color(HUD_PANEL,.96))
	draw_rect(Rect2(784,576,2,56),tint)
	label_at(Vector2(796,593),title,11,tint)
	draw_string(ThemeDB.fallback_font,Vector2(980,593),reward,HORIZONTAL_ALIGNMENT_RIGHT,144,10,MUTED)
	var detail_line := TextLine.new()
	detail_line.add_string(detail,ThemeDB.fallback_font,14)
	detail_line.width=252
	detail_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_line.draw(get_canvas_item(),Vector2(796,614-detail_line.get_line_ascent()),WHITE)
	var progress: String="%.1f / %d"%[contract.progress,contract.goal] if contract.kind in ["relay","split_relays"] else "%d / %d"%[contract.progress,contract.goal]
	if polish_nightmare: progress=progress.replace(".",",")
	draw_string(ThemeDB.fallback_font,Vector2(1054,614),progress,HORIZONTAL_ALIGNMENT_RIGHT,70,12,tint)
	draw_meter(Rect2(796,621,328,3),contract.progress/contract.goal,tint)

func signal_strength() -> String:
	if contract.get("objects",[]).is_empty(): return localized("Find the radio cache")
	var cache: Vector2 = contract.objects[0].p
	var distance := INF
	for i in pilots.size():
		if pilots[i].hp<=0 or (online_pilot>=0 and i!=online_pilot): continue
		distance=minf(distance,cache.distance_to(pilots[i].p))
	if distance<84: return localized("Radio signal: Very strong")
	if distance<170: return localized("Radio signal: Strong")
	if distance<300: return localized("Radio signal: Weak")
	return localized("Radio signal: Faint")

func draw_contract_objects(offset: Vector2):
	if contract.get("failed",false): return
	for objective in contract.get("objects",[]):
		var p: Vector2 = objective.p+offset
		var r: float = objective.r
		var dim := Color(ICE,.30)
		if objective.used: continue
		match objective.objective:
			"egg":
				if not objective.get("used",false):
					SeasonalEvents.egg(self,p,objective.egg_kind,1.2)
					label_at(p+Vector2(-12,-24),"+%d"%objective.points,12,WHITE)
			"slipgate", "scanner", "capacitor":
				FlightContracts.draw_dispatch_marker(self,objective,offset)
			"tug":
				draw_dashed_line(p,objective.destination+offset,dim,2,15)
				hull(p,p.angle_to_point(objective.destination+offset),REPAIR_TINT,.82,.9,"Anvil")
				draw_meter(Rect2(p+Vector2(-18,-25),Vector2(36,3)),objective.hp/8.0,REPAIR_TINT)
			"node":
				var next: bool = objective.order==int(contract.progress)+1
				draw_circle(p,r,Color(ICE,.14))
				ring(p,r,ICE if next else dim,2)
				label_at(p+Vector2(-5,5),str(objective.order),16,ICE)
			"cargo":
				draw_rect(Rect2(p-Vector2.ONE*11,Vector2.ONE*22),INK)
				draw_rect(Rect2(p-Vector2.ONE*11,Vector2.ONE*22),GOLD,false,2)
			"drop":
				draw_circle(p,r,Color(GOLD,.10))
				ring(p,r,GOLD,2)
				label_at(p+Vector2(-15,5),"DROP",12,GOLD)
			"cache":
				if pilots.any(func(pilot): return pilot.hp>0 and pilot.p.distance_squared_to(objective.p)<84.0*84.0):
					ring(p,r,GOLD,2)
					draw_circle(p,6,GOLD)
			"pod":
				poly([p+Vector2(0,-r),p+Vector2(10,0),p+Vector2(0,r),p+Vector2(-10,0)],REPAIR_TINT)
				ring(p,r+4,dim,2)
			"antenna":
				draw_relay(p,objective.hp/9.0)
			"relay":
				draw_relay(p,contract.progress/contract.goal)

func draw_hangar_backdrop():
	var shade=Color("#070d1e")
	if polish_nightmare:
		PolishNightmare.draw_flag(self,Rect2(Vector2.ZERO,SIZE),.22)
		var flag=Rect2(638,166,450,281.25)
		draw_rect(flag.grow(8),Color("#260d19"))
		PolishNightmare.draw_flag(self,flag,.92)
	draw_rect(Rect2(0,0,516,SIZE.y),shade)
	draw_polygon(
		PackedVector2Array([Vector2(516,0),Vector2(755,0),Vector2(755,SIZE.y),Vector2(516,SIZE.y)]),
		PackedColorArray([shade,Color(shade,0),Color(shade,0),shade])
	)
	var motion=0.0 if reduced_motion else clock
	var hero=Vector2(846,396+4*sin(motion*.9))
	var heading=Vector2.from_angle(-.39)
	var tint=PolishNightmare.FLAG_RED if polish_nightmare else SeasonalEvents.accent(seasonal_event)
	if not polish_nightmare:
		var center=Vector2(854,380)
		var faint=Color(tint,.15)
		ring(center,151,faint)
		ring(center,157,Color(tint,.08))
		for i in 32:
			var direction=Vector2.from_angle(i*TAU/32)
			draw_line(center+direction*158,center+direction*(166 if i%4==0 else 162),faint,1,true)
		for i in 4:
			var radial=i*PI/2+motion*.10
			draw_arc(center,151,radial-.14,radial+.14,10,Color(tint,.30),1.8,true)
	for i in 34:
		var t=fmod(i/34.0+motion*.18,1.0)
		var spread=sin(i*9)*t*22
		var spark=hero-heading*(84+248*t)+heading.orthogonal()*spread
		draw_circle(spark,1.5+(1-t)*2,Color(tint,(1-t)*.68))
	hull(hero,-.39,tint,4.5)
	if state=="hangar":
		if polish_nightmare: PolishNightmare.draw_flag(self,Rect2(56,40,48,30))
		else: draw_line(Vector2(56,66),Vector2(102,66),SeasonalEvents.accent(seasonal_event),3)
		draw_line(Vector2(56,239),Vector2(486,239),METER_TRACK)
		draw_line(Vector2(56,574),Vector2(486,574),METER_TRACK)

func revive_marker_status(slot: int) -> String:
	var downed: Dictionary = pilots[slot]
	var nearby := false
	for i in pilots.size():
		var wing: Dictionary = pilots[i]
		if wing.hp<=0: continue
		if wing.get("towing",false) and wing.get("tow_target",1-i)==slot:
			return localized("BEING TOWED")
		if Vector2(wing.p).distance_to(downed.p)<REVIVE_RANGE: nearby=true
	var progress := mini(99,floori(downed.revive/REVIVE_SECONDS*100.0))
	if nearby: return "%s %d%%" % [localized("REVIVING"),progress]
	if progress>0: return "%s %d%%" % [localized("FADING"),progress]
	return localized("PILOT DOWN")

# Mirrors the revive rule without touching simulation or networking. The
# label identifies the closest available helper, not the viewer, and rounds
# up so it never promises a shorter hold or approach than the real threshold.
func revive_assist_hint(slot: int) -> String:
	var downed: Dictionary = pilots[slot]
	var helper := -1
	var closest := INF
	for i in pilots.size():
		var wing: Dictionary = pilots[i]
		if wing.hp<=0: continue
		if wing.get("towing",false) and wing.get("tow_target",1-i)==slot:
			return "P%d %s"%[i+1,localized("RELEASE TOW")]
		var distance := Vector2(wing.p).distance_to(downed.p)
		if distance<closest:
			closest=distance
			helper=i
	if helper<0:return localized("NO WINGMATE")
	if closest<REVIVE_RANGE:
		var remaining := maxf(.1,ceilf((REVIVE_SECONDS-float(downed.revive))*10.0)/10.0)
		return "P%d %s %.1fs"%[helper+1,localized("HOLD"),remaining]
	var approach:=floori(closest-REVIVE_RANGE)+1
	return "P%d %s %du"%[helper+1,localized("CLOSE"),approach]

func draw_revive_marker(p,q,pilot):
	# The marked perimeter is the actual range for a wingmate to revive you.
	for k in 8:
		draw_arc(p,REVIVE_RANGE,k*TAU/8.0-.18,k*TAU/8.0+.18,8,Color(REPAIR_TINT,.77),1.7,true)
	draw_circle(p,21,Color(.04,.07,.13,.88))
	ring(p,22,Color(q.color,.45),2)
	if q.revive>0:
		draw_arc(p,22,-PI/2,-PI/2+TAU*clampf(q.revive/REVIVE_SECONDS,0,1),40,q.color,3,true)
	label_at(p+Vector2(-8,4),"P%d"%(pilot+1),11,q.color)
	var status := revive_marker_status(pilot)
	var hint:=revive_assist_hint(pilot)
	var font:=ThemeDB.fallback_font
	var font_size:=10 if polish_nightmare else 11
	var width:=maxf(98.0,maxf(font.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x,font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+10.0)
	var badge=p+Vector2(-width*.5,27)
	draw_rect(Rect2(badge,Vector2(width,36)),HUD_PANEL)
	draw_string(font,badge+Vector2(0,14),status,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,WHITE)
	draw_string(font,badge+Vector2(0,29),hint,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,REPAIR_TINT)

func draw_meter(bounds: Rect2, fraction: float, tint: Color):
	draw_rect(bounds,METER_TRACK)
	if fraction>0:
		draw_rect(Rect2(bounds.position,Vector2(bounds.size.x*minf(fraction,1),bounds.size.y)),tint)

func far_side_hud() -> bool:
	return online_pilot<0 and pilots.size()>2

func pilot_hud_transform(slot: int) -> Transform2D:
	var shift := SIZE.y-52 if hud_layout==2 else 0.0
	if slot>=2 and far_side_hud():
		var x := 16.0 if slot==2 else SIZE.x-173
		var y := 0.0 if hud_layout==2 else 52.0
		return Transform2D(PI,Vector2(x+157,y+52))
	var x := (471 if hud_layout==1 else 16)+(slot%2)*164
	var row := int(slot*.5)
	var y := shift+row*(-46 if hud_layout==2 else 52)
	return Transform2D(0.0,Vector2(x,y))

static func hull_is_critical(hp: float) -> bool:
	return hp > 0.0 and hp <= 1.0

func low_hull_badge() -> String:
	return "! ALARM" if polish_nightmare else "! LOW"

func draw_hud_pilot_identity(slot: int, tint: Color, wallet: int, critical := false):
	var font := ThemeDB.fallback_font
	var scrap := localized("%d SCRAP")%wallet
	var scrap_x := 149-font.get_string_size(scrap,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	var marker := localized(" · YOU") if slot==online_pilot else ""
	var marker_width := font.get_string_size(marker,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	var name_x := 9.0
	var badge_text := low_hull_badge() if critical else ""
	var badge_width := font.get_string_size(badge_text,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+8 if critical else 0.0
	var badge_x := scrap_x-badge_width-6.0
	var name_end := badge_x if critical else scrap_x
	var width := maxf(1,name_end-name_x-marker_width-7)
	var name_line := TextLine.new()
	name_line.add_string(pilot_display_name(slot,true),font,12)
	var marker_x := name_x+minf(width,name_line.get_line_width())
	name_line.width=width
	name_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name_line.draw(get_canvas_item(),Vector2(name_x,21-name_line.get_line_ascent()),tint)
	draw_string(font,Vector2(marker_x,21),marker,HORIZONTAL_ALIGNMENT_LEFT,-1,12,tint)
	if critical:
		var badge := Rect2(badge_x,10,badge_width,14)
		draw_rect(badge,WHITE)
		draw_string(font,Vector2(badge_x,21),badge_text,HORIZONTAL_ALIGNMENT_CENTER,badge_width,10,INK)
	draw_string(font,Vector2(scrap_x,21),scrap,HORIZONTAL_ALIGNMENT_LEFT,-1,12,WHITE)

func draw_hud():
	var shifted := hud_layout==2
	var centered := hud_layout==1
	if shifted: draw_set_transform(Vector2(0,SIZE.y-52))
	draw_rect(Rect2(0,0,SIZE.x,52),Color("#080f1d"))
	draw_line(Vector2(0,51.5),Vector2(SIZE.x,51.5),METER_TRACK)
	if polish_nightmare:
		PolishNightmare.draw_flag(self,Rect2(984,11,46,28.75))
	for i in pilots.size():
		var q=pilots[i]
		draw_set_transform_matrix(pilot_hud_transform(i))
		draw_rect(Rect2(0,6,157,40),HUD_PANEL)
		draw_rect(Rect2(0,6,2,40),q.color)
		var critical := hull_is_critical(q.hp)
		var hull_tint=ROSE if critical else q.color
		if critical: draw_rect(Rect2(2,26,155,20),Color(ROSE,.075))
		draw_hud_pilot_identity(i,q.color,q.wallet,critical)
		var segments=mini(6,q.maxhp)
		var segment_width=43.0/segments
		var filled=float(q.hp)/q.maxhp*segments
		for j in segments:
			draw_meter(Rect2(9+j*segment_width,31,segment_width-2,6),filled-j,hull_tint)
		var hull_text="%d/%d"%[q.hp,q.maxhp] if is_equal_approx(q.hp,roundf(q.hp)) else "%.1f/%d"%[q.hp,q.maxhp]
		if polish_nightmare: hull_text=hull_text.replace(".",",")
		label_at(Vector2(53,37),hull_text,10,ROSE if critical else WHITE)
		var status="DASH READY"
		var status_color=q.color
		if q.hp<=0:
			status="DOWN"
			status_color=ROSE
		elif q.cool>0:
			status=localized("DASH %.1fs")%(ceilf(q.cool*10)/10)
			if polish_nightmare: status=status.replace(".",",")
			status_color=MUTED
		draw_string(ThemeDB.fallback_font,Vector2(83,37),localized(status),HORIZONTAL_ALIGNMENT_RIGHT,68,10,status_color)
	draw_set_transform(Vector2(0,SIZE.y-52 if shifted else 0))
	var round_x := 16 if centered else 352
	label_at(Vector2(round_x,20),"ROUND",11,MUTED)
	label_at(Vector2(round_x+52,20),"NIGHTMARE" if run_danger==6 else localized("DANGER %d")%run_danger,11,ROSE)
	var round_label := "%02d / %02d" % [maxi(1,active_round),survival_waves()+1]
	if endless_started: round_label="%02d / ∞" % active_round
	elif run_mode=="Bounty Board": round_label="BOUNTY"
	elif run_mode=="Boss Circuit": round_label="%02d / %02d" % [circuit_step+1,FlightModes.CIRCUIT.size()]
	elif run_mode=="Test Range": round_label="PRACTICE"
	label_at(Vector2(round_x,40),round_label,18)
	var level_x=143 if centered else 496 if polish_nightmare else 480
	label_at(Vector2(level_x,20),localized("LEVEL %02d")%level,12,ICE)
	var cost=xp_cost()
	var meter_width=107 if polish_nightmare else 116
	draw_meter(Rect2(level_x,28,meter_width,5),float(xp)/cost,ICE)
	label_at(Vector2(level_x,45),"%d / %d XP"%[xp,cost],10,MUTED)
	var meter_x := 273 if centered else 617
	if boss_arrived and not endless_started:
		draw_warden_health(meter_x,centered)
	elif run_mode!="Test Range":
		var seconds_left := maxf(0.0,next_dock-age)
		var clock_tint := ROSE if seconds_left<=5.0 else GOLD
		var time_limit := wave_length()+10 if contract.get("kind")=="last_call" else wave_length()
		label_at(Vector2(meter_x,20),"TIME LEFT" if run_mode=="Bounty Board" else "NEXT DOCK",11,MUTED)
		label_at(Vector2(meter_x,40),localized("%02ds")%ceili(seconds_left),18,clock_tint)
		draw_meter(Rect2(meter_x+59,31,82,4),seconds_left/time_limit,clock_tint)
	if chain>=2 and chain_left>0:
		label_at(Vector2(884,20),localized("%d CHAIN")%chain,12,GOLD)
		draw_meter(Rect2(884,29,83,7),chain_left/CHAIN_WINDOW,GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(990,20),localized("SCORE"),HORIZONTAL_ALIGNMENT_RIGHT,146,11,MUTED)
	draw_string(ThemeDB.fallback_font,Vector2(990,41),"%07d"%score,HORIZONTAL_ALIGNMENT_RIGHT,146,21,WHITE)
	draw_set_transform(Vector2.ZERO)
	var log_offset := 46 if shifted and pilots.size()>2 and not far_side_hud() else 0
	if announcement_left>0:
		var message=PolishNightmare.translate_notification(announcement) if polish_nightmare else announcement
		var width=ThemeDB.fallback_font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+26
		var y := 542-log_offset if shifted else 598
		draw_rect(Rect2(16,y,width,34),Color(HUD_PANEL,.96))
		draw_rect(Rect2(16,y,2,34),GOLD)
		label_at(Vector2(29,y+23),message,17,GOLD)
	if radio_enabled and radio_left>0 and state=="flight":
		var line := localized(radio_line)
		var width := minf(708,ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+23)
		var y := 507-log_offset if shifted else 563
		draw_rect(Rect2(16,y,width,28),Color(HUD_PANEL,.91))
		draw_rect(Rect2(16,y,2,28),ICE)
		label_at(Vector2(27,y+19),line,14,ICE)

func draw_warden_health(x := 617, compact := false):
	var wardens=swarm.filter(func(enemy): return enemy.kind=="warden")
	if wardens.is_empty():
		var elite_bosses=swarm.filter(func(enemy): return enemy.kind=="black_box" or (run_mode=="Boss Circuit" and (enemy.kind in Encounters.ELITES or enemy.kind=="split_half")))
		if not elite_bosses.is_empty():
			var encounter: Dictionary = elite_bosses[0]
			var title: String = Encounters.ENEMIES[encounter.kind][0]
			label_at(Vector2(x,20),title,11,RIFT_TINT)
			draw_meter(Rect2(x,30,130,7),float(encounter.hp)/encounter.maxhp,RIFT_TINT)
	for i in wardens.size():
		var e=wardens[i]
		var y=26 if wardens.size()==1 else 16+i*20
		var tint=WARDEN_PHASE_TINTS[e.phase]
		var width := 115 if compact else 125
		label_at(Vector2(x,y+4),"WARDEN",11,tint)
		draw_meter(Rect2(x+58,y-4,width,8),float(e.hp)/e.maxhp,tint)
		for threshold in WARDEN_THRESHOLDS:
			var marker=x+58+width*threshold
			draw_line(Vector2(marker,y-4),Vector2(marker,y+4),HUD_PANEL)
		if not compact: label_at(Vector2(x+191,y+4),localized("PHASE %d / 3")%(e.phase+1),11,tint)

