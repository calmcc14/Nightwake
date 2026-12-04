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
	"Solar Tide": ["Bands of solar wind push ships sideways.", Color("#ffbe77")],
	"Broken Moon": ["New cracks open paths through the rock each wave.", Color("#d7af9a")],
	"Aurora Veil": ["Moving ribbons throw off enemy and pilot targeting.", Color("#89e3be")]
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
				sites.append(site("tide",Vector2(size.x*.5,size.y*(row+1)/4.0),76.0,row))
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

static func vent_phase(object: Dictionary, age: float) -> float:
	return fposmod(age+object.index*1.51,8.0)

static func wind(sites: Array, point: Vector2, age: float) -> Vector2:
	for object in sites:
		if object.kind=="tide" and absf(point.y-position(object,age).y)<object.r:
			return Vector2(85.0 if object.index%2==0 else -85.0,0)
	return Vector2.ZERO

static func in_aurora(sites: Array, point: Vector2, age: float) -> bool:
	for object in sites:
		if object.kind=="aurora" and absf(point.y-position(object,age).y)<object.r:
			return true
	return false
