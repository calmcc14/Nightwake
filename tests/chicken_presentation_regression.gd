extends SceneTree
## Exercises the shipped scene, not an alternative demo. Optional raster checks verify actual art and telegraphs.
const Deck = preload("res://FlightDeck.tscn")
const Art = preload("res://scripts/chicken_signal.gd")
const Score = preload("res://scripts/synth_score.gd")
class Recorder extends Node:
	var notes: Array=[]
	func cue(key,db=-9.0,pitch=1.0):
		notes.append([key,db,pitch])
var failures:=0
func check(ok: bool, message: String):
	if not ok:
		failures+=1
		push_error(message)
func _initialize(): call_deferred("run")
func run():
	var display=Deck.instantiate()
	var game=display.get_node("GameViewport/FlightGame")
	game.settings_path="user://roost-test-%d.cfg"%OS.get_process_id()
	game.online.profile_path="user://roost-online-%d.cfg"%OS.get_process_id()
	root.add_child(display)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound=false
	game.music=false
	game.polish_nightmare=false
	game.launch(1)
	game.swarm.clear()
	game.contract={}
	game.pilots[0].p=game.ARENA_SIZE*.5+Vector2(0,120)
	var p: Vector2=game.crew_center()-Vector2(0,105)
	var e={"kind":"chicken","p":p,"r":45.0,"hp":340.0,"maxhp":1175.0,"phase":9,"face":0.0,"clock":4.0,"flash":0.0,"accepted":true,"hazards":[]}
	for k in ["mine","egg","fuse","scratch","beam","ring"]:
		var j: int=e.hazards.size()
		e.hazards.append({"kind":k,"p":p+Vector2(-150+65*j,-75 if j%2==0 else 65),"dir":.3,"r":42.0 if k=="ring" else 9.0,"length":92.0,"width":5.0,"gap":.55,"warn":1.0,"life":2.0,"t":.45 if j%2 else 1.1,"armed":k=="fuse","blast":55.0})
	game.swarm.append(e)
	game.reduced_motion=true
	check(Art.PORTRAIT.get_width()>=160 and Art.PORTRAIT.get_height()>=160,"Original chicken illustration imported")
	check(game.navigation_targets().any(func(t):return t.marker=="!" and t.p==p),"Side encounter can be located on navigation panel")
	var recorder=Recorder.new()
	var counts: Array=[]
	for phase in [0,1,6,12,13]:
		recorder.notes.clear()
		for n in 8: Score.play_chicken(recorder,n,phase)
		counts.append(recorder.notes.size())
		for note in recorder.notes:
			check(game.audio.clips.has(note[0]) and note[1]<=-20.0 and note[2]>0,"All score notes use real bounded synth voices")
	check(counts[0]<counts[1] and counts[1]<counts[2] and counts[2]<counts[3] and counts[4]<counts[1],"Opening, fight and last stand have different arrangements")
	check(Score.chicken_interval(1)>Score.chicken_interval(6) and Score.chicken_interval(6)>Score.chicken_interval(12),"Tempo ramps toward the finale")
	recorder.free()
	var opening: AudioStreamWAV=game.audio.clips["chicken_scream"]
	var finale: AudioStreamWAV=game.audio.clips["chicken_finale"]
	check(finale.get_length()>opening.get_length()*1.65 and opening.get_length()>.6,"Original finale call is substantially longer")
	var samples:=finale.data
	var peak:=0
	for n in range(0,samples.size(),6):peak=maxi(peak,absi(samples.decode_s16(n)))
	check(peak>2000 and peak<30000,"Synthesized finale audible and not clipped")
	check(game.audio.IMPORTANT_KEYS.has("chicken_scream") and game.audio.IMPORTANT_KEYS.has("chicken_finale"),"Crow cues have priority over routine sounds")
	game.polish_nightmare=true
	check(game.localized("PING TO INVESTIGATE")!="PING TO INVESTIGATE" and game.localized("THE LAST CHICKEN")!="THE LAST CHICKEN","Boss invitation and title localized")
	game.polish_nightmare=false
	game.queue_redraw()
	await process_frame
	await process_frame
	if "--capture-roost" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var image: Image=display.game_viewport.get_texture().get_image()
		var center: Vector2=game.world_to_screen(p)
		var cream:=0
		var salmon:=0
		for y in range(int(center.y)-64,int(center.y)+64):
			for x in range(int(center.x)-64,int(center.x)+64):
				var c:=image.get_pixel(x,y)
				if c.r>.74 and c.g>.65 and c.b<c.r*.92: cream+=1
				if c.r>.6 and c.r>c.g*1.48 and c.r>c.b*1.2: salmon+=1
		check(cream>300 and salmon>25,"Live GPU image contains both cream plumage and red comb pixels")
		check(image.save_png("res://.build/tactical-test/chicken-combat.png")==OK,"Screenshotted real boss, hazards, and HUD")
	display.free()
	await process_frame
	print("Chicken presentation regression: ", "PASS" if failures==0 else "FAIL")
	quit(failures)
