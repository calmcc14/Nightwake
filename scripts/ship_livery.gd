extends RefCounted
## Cosmetic-only data shared by the workshop and the flight renderer.
const SIZE := 32
const STEP := 2.0
const ORIGIN := Vector2(-32,-32)
const MAX_MOUNTS := 160
const MODELS := ["Scout","Anvil","Needle","Moth","Interceptor","Firefly","Bastion"]

static func cell_point(cell: Vector2i) -> Vector2:
	return ORIGIN+(Vector2(cell)+Vector2(.5,.5))*STEP

static func cell_index(cell: Vector2i) -> int: return cell.y*SIZE+cell.x

static func on_hull(cell: Vector2i, model: String) -> bool:
	if cell.x<0 or cell.y<0 or cell.x>=SIZE or cell.y>=SIZE: return false
	var p := cell_point(cell)
	var nose := 19.0
	var wing := Vector2(-12,15)
	match model:
		"Anvil": wing=Vector2(-16,14)
		"Needle": nose=28;wing=Vector2(-13,11)
		"Moth": wing=Vector2(1,22)
		"Interceptor": nose=22;wing=Vector2(-20,15)
		"Firefly": nose=17;wing=Vector2(5,25)
		"Bastion": nose=24;wing=Vector2(-21,20)
	p.y=absf(p.y)
	var wing_poly := PackedVector2Array([Vector2(9,3),wing+Vector2(3,0),wing-Vector2(3,0),Vector2(-13,6)])
	var core := PackedVector2Array([Vector2(nose,0),Vector2(3,6),Vector2(-11,5),Vector2(-14,0)])
	return Geometry2D.is_point_in_polygon(p,wing_poly) or Geometry2D.is_point_in_polygon(p,core) or (model=="Anvil" and Rect2(-14,7,24,4).has_point(p))

static func clean(raw: Variant, model: String) -> Dictionary:
	var result := {"pixels":{},"mounts":{}}
	if not raw is Dictionary or not MODELS.has(model): return result
	var pixels: Variant=raw.get("pixels",{})
	if pixels is Dictionary and pixels.size()<=SIZE*SIZE:
		for i in pixels:
			if not i is int or i<0 or i>=SIZE*SIZE or not pixels[i] is Color: continue
			var cell := Vector2i(i%SIZE,int(float(i)/SIZE))
			var c: Color=pixels[i]
			if on_hull(cell,model) and is_finite(c.r) and is_finite(c.g) and is_finite(c.b):
				c=c.clamp();c.a=1.0;result.pixels[i]=c
	var mounts: Variant=raw.get("mounts",{})
	if mounts is Dictionary and mounts.size()<=MAX_MOUNTS:
		for key in mounts:
			if not key is String or key.is_empty() or key.length()>80 or not mounts[key] is Vector2: continue
			var p: Vector2=mounts[key]
			if p.is_finite() and absf(p.x)<=30 and absf(p.y)<=27: result.mounts[key]=p
	return result

static func profile_path(settings_path: String) -> String:
	return settings_path.get_basename()+".livery.cfg"

static func load_profile(settings_path: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(profile_path(settings_path))
	return cfg

static func read(settings_path: String, seat: int, model: String) -> Dictionary:
	return clean(load_profile(settings_path).get_value("P%d"%seat,model,{}),model)

static func save_design(settings_path: String, seat: int, model: String, design: Dictionary) -> bool:
	if seat<0 or seat>3 or not MODELS.has(model): return false
	var cfg := load_profile(settings_path)
	cfg.set_value("P%d"%seat,model,clean(design,model))
	return save_profile(settings_path,cfg)

static func grid_visible(settings_path: String) -> bool:
	var value: Variant=load_profile(settings_path).get_value("editor","show_grid",true)
	return value if value is bool else true

static func save_grid(settings_path: String, visible: bool) -> bool:
	var cfg := load_profile(settings_path)
	cfg.set_value("editor","show_grid",visible)
	return save_profile(settings_path,cfg)

static func save_profile(settings_path: String, cfg: ConfigFile) -> bool:
	var path := profile_path(settings_path)
	var temp := path+".tmp"
	var result := cfg.save(temp)
	if result==OK: result=DirAccess.rename_absolute(temp,path)
	if result!=OK: DirAccess.remove_absolute(temp)
	return result==OK

static func paint_texture(pixels: Dictionary) -> ImageTexture:
	var im := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for i in pixels:
		if i is int and i>=0 and i<SIZE*SIZE and pixels[i] is Color:
			im.set_pixel(i%SIZE,int(float(i)/SIZE),pixels[i])
	return ImageTexture.create_from_image(im)

# Versioned, portable RGB8 artwork only. No inventory, mount or unlock metadata.
# Strict parsing rejects malformed, wrong-hull, duplicate and off-hull cells.
static func paint_code(model: String, design: Dictionary) -> String:
	if not MODELS.has(model): return ""
	var pixels: Dictionary=clean(design,model).pixels
	var indices:=pixels.keys()
	indices.sort()
	var code:="NWP1:"+model+":"
	for i in indices:
		code+="%03x"%i+pixels[i].to_html(false)
	return code

static func decode_paint(code: String, model: String) -> Dictionary:
	if not MODELS.has(model) or code.length()>9250: return {}
	var prefix:="NWP1:"+model+":"
	if not code.begins_with(prefix): return {}
	var body:=code.trim_prefix(prefix)
	if body.length()%9!=0: return {}
	var pixels: Dictionary={}
	for offset in range(0,body.length(),9):
		var part:=body.substr(offset,9)
		if not part.is_valid_hex_number(false): return {}
		var i:=part.substr(0,3).hex_to_int()
		if i>=SIZE*SIZE or pixels.has(i) or not on_hull(Vector2i(i%SIZE,int(float(i)/SIZE)),model): return {}
		pixels[i]=Color.html(part.substr(3))
	return {"pixels":pixels}


# A transferable copied rectangle, independent of hull and progression.
# Transparent margins are retained; the destination hull is checked on paste.
static func selection_code(size: Vector2i, pixels: Dictionary) -> String:
	if size.x<1 or size.y<1 or size.x>SIZE or size.y>SIZE or pixels.is_empty() or pixels.size()>size.x*size.y: return ""
	var indices: Array[int]=[]
	var colors: Dictionary={}
	for offset in pixels:
		if not offset is Vector2i or not Rect2i(Vector2i.ZERO,size).has_point(offset) or not pixels[offset] is Color: return ""
		var c: Color=pixels[offset]
		if not is_finite(c.r) or not is_finite(c.g) or not is_finite(c.b): return ""
		var i:=cell_index(offset)
		indices.append(i);colors[i]=c.clamp()
	indices.sort()
	var code:="NWS1:%02x%02x:"%[size.x,size.y]
	for i in indices:
		code+="%03x"%i+colors[i].to_html(false)
	return code

static func decode_selection(code: String) -> Dictionary:
	if code.length()<19 or code.length()>9250 or not code.begins_with("NWS1:") or code.substr(9,1)!=":": return {}
	var dimensions:=code.substr(5,4)
	if not dimensions.is_valid_hex_number(false): return {}
	var size:=Vector2i(dimensions.substr(0,2).hex_to_int(),dimensions.substr(2,2).hex_to_int())
	var body:=code.substr(10)
	if size.x<1 or size.y<1 or size.x>SIZE or size.y>SIZE or body.length()%9!=0 or body.length()/9.0>size.x*size.y: return {}
	var pixels: Dictionary={}
	for offset in range(0,body.length(),9):
		var part:=body.substr(offset,9)
		if not part.is_valid_hex_number(false): return {}
		var i:=part.substr(0,3).hex_to_int()
		var cell:=Vector2i(i%SIZE,int(float(i)/SIZE))
		if not Rect2i(Vector2i.ZERO,size).has_point(cell) or pixels.has(cell): return {}
		pixels[cell]=Color.html(part.substr(3))
	return {"size":size,"pixels":pixels}
