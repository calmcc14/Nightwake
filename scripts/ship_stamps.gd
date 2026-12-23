extends RefCounted
## Hand-drawn pixel decals. Requirements use stable Pilot Archive achievement keys.
const Livery := preload("res://scripts/ship_livery.gd")
const SHELF := {
	"Star":["",["..#..",".###.","#####",".###.","#...#"]],
	"Chevrons":["",["#..#...","##.##..",".##.##.","..##.##",".##.##.","##.##..","#..#..."]],
	"Heart":["",[".#.#.","#####","#####",".###.","..#.."]],
	"Moon":["",["..###",".##..","##...","##...",".##..","..###"]],
	"Spark":["First sparks",["...#...","...#...",".#.#.#.","..###..","#######","..###..",".#.#.#."]],
	"Patch Kit":["Scratched paint",["..###..","..###..","#######","#######","#######","..###..","..###.."]],
	"Crystal":["Shiny things",["..###..",".#####.","#######","##.#.##",".#.#.#.","..###..","...#..."]],
	"Comet":["Breakaway",["....##.","...####","..#####","#.####.","...##..",".#.....","#......"]],
	"Flame":["Into the oven",["....#..","..#.#..","..####.",".#####.","###.###","##...##",".#####."]],
	"Frostflake":["Icebreaker",["#..#..#",".#.#.#.","..###..","#######","..###..",".#.#.#.","#..#..#"]],
	"Twin Wings":["Power in numbers",["#.....#","##...##","###.###",".#####.","..###..","...#..."]],
	"Lightning":["Never coast",["...###.","..###..",".###...","######.","...###.","..###..","..#...."]],
	"Warden Crest":["Warden hunter",["#..#..#","##.#.##","#######",".#.#.#.",".#####.","..###..","...#..."]],
	"Black Hole":["Beyond the veil",["..###..",".##.##.","##...##","#..#..#","##...##",".##.##.","..###.."]]
}

const MISSION_STAMP := "Aurora Crest"
const MISSION_ROWS := ["...#...",".#.#.#.","..###..","###.###",".#####.","..#.#..","...#..."]
const MISSION_ART := {
	MISSION_STAMP:MISSION_ROWS,
	"Constellation":["#.....#",".#...#.","..#.#..","...#...","....#..",".....##",".....#."]}

static func names() -> Array:
	return SHELF.keys()+MISSION_ART.keys()

static func rows_for(name: String) -> Array:
	return MISSION_ART[name] if MISSION_ART.has(name) else SHELF[name][1] if SHELF.has(name) else []

static func requirement(name: String) -> String:
	return String(SHELF[name][0]) if SHELF.has(name) else ""

static func unlocked(name: String, achievements: Dictionary) -> bool:
	return SHELF.has(name) and (requirement(name).is_empty() or achievements.has(requirement(name)))

static func points(name: String, center: Vector2i, rotation: int, scale: int, mirror: bool, model: String) -> Array[Vector2i]:
	var result: Array[Vector2i]=[]
	var rows:=rows_for(name)
	if rows.is_empty(): return result
	var origin := Vector2i(floori(rows[0].length()*.5),floori(rows.size()*.5))
	var used := {}
	var length := clampi(scale,1,2)
	for y in rows.size():
		var row: String=rows[y]
		for x in row.length():
			if row[x]!="#": continue
			var p:=Vector2i(x,y)-origin
			for _i in posmod(rotation,4): p=Vector2i(-p.y,p.x)
			for dx in length:
				for dy in length:
					var q:=center+p*length+Vector2i(dx,dy)
					used[q]=true
					if mirror: used[Vector2i(q.x,Livery.SIZE-1-q.y)]=true
	for q in used:
		if Livery.on_hull(q,model): result.append(q)
	return result

static func icon(name: String, earned: bool) -> ImageTexture:
	var rows:=rows_for(name)
	var image := Image.create_empty(24,24,false,Image.FORMAT_RGBA8)
	var ink := Color("#87f1e7") if earned else Color("#737e95")
	for y in rows.size():
		var row: String=rows[y]
		for x in row.length():
			if row[x]=="#": image.fill_rect(Rect2i(Vector2i(2+x*3,2+y*3),Vector2i(3,3)),ink)
	return ImageTexture.create_from_image(image)
