extends SceneTree
const Art=preload("res://scripts/ship_card_art.gd")
const Deck=preload("res://FlightDeck.tscn")
var checks:=0
var failures:=0
var draws:=0
func _initialize():
	call_deferred("run_checks")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func run_checks():
	var display=Deck.instantiate()
	var game=display.get_node("GameViewport/FlightGame")
	game.settings_path="user://card-art-%d.cfg"%OS.get_process_id()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound=false
	game.music=false
	check(game.state=="hangar","Actual game entry")
	var seen:Dictionary={}
	for model in Art.HULLS:
		var a=Art.new()
		a.position=Vector2(10+140*Art.HULLS.find(model),80)
		a.size=Vector2(120,100)
		a.hull_name=model
		a.unlocked=false
		game.add_child(a)
		a.draw.connect(func():draws+=1)
		check(a.mouse_filter==Control.MOUSE_FILTER_IGNORE and a.focus_mode==Control.FOCUS_NONE,"Decoration cannot capture input")
		check(a.art_bounds()==Rect2(Vector2.ZERO,Art.ART_SIZE),"Full status art uses supplied rect")
		var geometry:Dictionary=Art.hull_geometry(model)
		seen[str(geometry)]=true
		check(a.art_color()==Art.CLOSED,"Locked neutral art")
		a.unlocked=true
		check(a.art_color()==Art.HULL_ACCENTS[model],"Owned hull accent")
		a.size=Vector2(100,80)
		var b:Rect2=a.art_bounds()
		check(Rect2(Vector2.ZERO,a.size).encloses(b) and is_equal_approx(b.size.x/b.size.y,1.2),"Uniform scaled compact art fits")
		a.unlocked=false
		a.queue_redraw()
		await process_frame
		a.unlocked=true
		await process_frame
		check(a.is_visible_in_tree(),"Card remains visible on update")
	check(seen.size()==4,"All four actual silhouettes distinct")
	var badge=Art.new()
	badge.badge=true
	badge.unlocked=true
	badge.size=Vector2(180,100)
	game.add_child(badge)
	badge.draw.connect(func():draws+=1)
	check(badge.art_color()==Art.HULL_ACCENTS.Anvil,"Distinct collection badge accent")
	check(Rect2(Vector2.ZERO,badge.size).encloses(badge.art_bounds()),"Wide badge bounds")
	await process_frame
	await process_frame
	check(draws>0,"Canvas draw callbacks completed")
	print("Card artwork: %d checks, %d failures"%[checks,failures])
	display.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)