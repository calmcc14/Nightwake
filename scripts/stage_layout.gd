extends RefCounted
## Shared stage geometry and timing for the simulation and the flight display.

const STAGES := {
	"Heliopause": ["Drifting debris blocks fire from both sides.", Color("#83f1e7")],
	"Ember Reach": ["Heat vents glow before they erupt.", Color("#ff9b65")],
	"Graveyard Grid": ["Wrecks form tight passages and open pockets.", Color("#b3c3d6")],
	"Ring Station": ["Rotating doors open paths through the station.", Color("#8fe9ff")],
	"Darkside Array": ["Fly through disabled lamps to restore visibility.", Color("#b4aaf4")],
	"Glass Reef": ["Fire through crystal prisms to split your rail shots.", Color("#c1b7ff")],
	"Twin Gates": ["Pilots and enemies can both use paired jump gates.", Color("#94afff")],
	"Solar Tide": ["Solar wind pushes ships sideways. Warning bars fill before stronger gusts.", Color("#ffbe77")],
	"Broken Moon": ["New cracks open paths through the rock each wave.", Color("#d7af9a")],
	"Aurora Veil": ["Moving ribbons throw off enemy and pilot targeting.", Color("#89e3be")],
	"Frostline": ["Ice prisms split shots. Crosswind pours between the floes.", Color("#94e8ff")],
	"Cinder Vault": ["Slalom through the vault walls and watch for erupting vents.", Color("#ff9569")]
}

static func layout(stage: String, size: Vector2, wave: int) -> Array:
	var sites: Array = []
	match stage:
		"Heliopause":
			for row in 3:
				for column in 5:
					var x := (column+.6+(.34 if row%2==0 else 0.0))/5.6
					var y := (row+.72)/3.44
					var p := size*Vector2(x,y)
					if p.distance_squared_to(size*.5)>340.0*340.0:
						sites.append(site("debris",p,33.0+8*((row+column)%3),sites.size()))
		"Ember Reach":
			for row in 4:
				for column in 5:
					sites.append(site("vent",size*Vector2((column+.5)/5.0,(row+.52)/4.0),56.0,sites.size()))
		"Graveyard Grid":
			for row in 4:
				for column in 6:
					if (column+row*2)%5==2: continue
					var p := size*Vector2((column+.5)/6.0,(row+.5)/4.0)
					for piece in [-1,0,1]:
						var offset: Vector2 = Vector2(39,19 if row%2==0 else -19)*piece
						sites.append(site("wreck",p+offset,26.0,sites.size()))
		"Ring Station":
			for center in [size*Vector2(.25,.32),size*Vector2(.74,.65)]:
				sites.append(site("core",center,64.0,sites.size()))
				for segment in 20:
					var wall := site("ring",center,25.0,segment)
					wall.bearing = TAU*segment/20.0
					sites.append(wall)
		"Darkside Array":
			for row in 4:
				for column in 5:
					sites.append(site("lamp",size*Vector2((column+.5)/5.0,(row+.5)/4.0),46.0,sites.size()))
		"Glass Reef":
			for row in 3:
				for column in 5:
					var x := (column+.53+(.24 if row%2==1 else 0.0))/5.3
					sites.append(site("prism",size*Vector2(x,(row+.58)/3.15),35.0,sites.size()))
		"Twin Gates":
			for fraction in [Vector2(.23,.26),Vector2(.77,.73),Vector2(.24,.73),Vector2(.76,.26)]:
				sites.append(site("gate",size*fraction,37.0,sites.size()))
		"Solar Tide":
			for row in 3:
				var band := site("tide",Vector2(size.x*.5,size.y*(row+1)/4.0),76.0,row)
				band.surges=true
				sites.append(band)
		"Broken Moon":
			var segments := maxi(18,roundi((size.y-130.0)/68.0)+1)
			for column in 2:
				var gap := 3+posmod(wave*3+column*5,segments-7)
				for segment in segments:
					if absi(segment-gap)<=1 or absi(segment-(segments-1-gap))<=1: continue
					var x := size.x*(column+1)/3.0+sin(segment*.66+column)*68
					var y := 92.0+segment*(size.y-130)/(segments-1)
					sites.append(site("moon",Vector2(x,y),42.0,sites.size()))
		"Aurora Veil":
			for row in 3:
				sites.append(site("aurora",Vector2(size.x*.5,size.y*(row+1)/4.0),59.0,row))
		"Frostline":
			for row in 4:
				for column in 6:
					if (row+column)%3==1: continue
					var position := size*Vector2((column+.55+(row%2)*.25)/6.25,(row+.57)/4.1)
					sites.append(site("prism" if (row+column)%2==0 else "wreck",position,37.0+float(column%3)*7.0,sites.size()))
			for row in 3: sites.append(site("tide",Vector2(size.x*.5,size.y*(row+1)/4.0),59.0,row))
		"Cinder Vault":
			for column in 3:
				for row in 12:
					if posmod(row+column*3+wave,6) in [0,1,2]: continue
					var position := size*Vector2((column+1)/4.0,(row+1)/13.0)
					for step in [-1,0,1]: sites.append(site("wreck",position+Vector2(14.0,step*41.0),37.0,sites.size()))
			for row in 5:
				for column in 4:
					var position := size*Vector2((column+.5)/4.0,(row+.62)/5.0)
					if position.distance_squared_to(size*.5)>195.0*195.0:
						sites.append(site("vent",position,73.0,sites.size()))
	return sites

static func site(kind: String, position: Vector2, radius: float, index: int) -> Dictionary:
	return {"kind":kind,"p":position,"r":radius,"index":index}

static func position(object: Dictionary, age: float) -> Vector2:
	match object.kind:
		"debris":
			return object.p+Vector2(sin(age*.29+object.index*2.0)*96,cos(age*.53+object.index)*42)
		"ring":
			return object.p+Vector2.from_angle(object.bearing)*148
		"tide","aurora":
			return object.p+Vector2(0.0,sin(age*.34+object.index*1.8)*104)
	return object.p

static func solid(object: Dictionary, age: float) -> bool:
	if object.kind == "ring":
		var door := fposmod(age*.76,PI)
		return absf(wrapf(float(object.bearing)-door,-PI*.5,PI*.5))>.48
	return object.kind in ["debris","wreck","core","moon"]

const VENT_WARNING := 5.65
const VENT_ERUPTION := 6.9
const VENT_PERIOD := 8.0

static func vent_phase(object: Dictionary, age: float) -> float:
	return fposmod(age+object.index*1.51,VENT_PERIOD)

## A single deterministic phase drives collision and presentation on every peer.
static func vent_erupting(object: Dictionary, age: float) -> bool:
	return vent_phase(object,age)>=VENT_ERUPTION

## Fraction of warning completed, 0 while idle and 1 while active.
static func vent_charge(object: Dictionary, age: float) -> float:
	return clampf((vent_phase(object,age)-VENT_WARNING)/(VENT_ERUPTION-VENT_WARNING),0.0,1.0)

const GUST_PERIOD := 10.0
const GUST_WARNING := 6.5
const GUST_START := 8.0

static func gust_phase(object: Dictionary, age: float) -> float:
	return fposmod(age+float(object.index)*3.0,GUST_PERIOD)

static func gust_active(object: Dictionary, age: float) -> bool:
	return object.get("surges",false) and gust_phase(object,age)>=GUST_START

static func gust_charge(object: Dictionary, age: float) -> float:
	if not object.get("surges",false): return 0.0
	return clampf((gust_phase(object,age)-GUST_WARNING)/(GUST_START-GUST_WARNING),0.0,1.0)

static func wind(sites: Array, point: Vector2, age: float) -> Vector2:
	for object in sites:
		if object.kind=="tide" and absf(point.y-position(object,age).y)<object.r:
			var speed := 135.0 if gust_active(object,age) else 85.0
			return Vector2(speed if object.index%2==0 else -speed,0)
	return Vector2.ZERO

static func in_aurora(sites: Array, point: Vector2, age: float) -> bool:
	for object in sites:
		if object.kind=="aurora" and absf(point.y-position(object,age).y)<object.r:
			return true
	return false
