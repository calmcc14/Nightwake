extends SceneTree
## Exercise real rolling flight frames, a full four-clip shelf, and interrupted Windows file replacement.
const Deck=preload("res://FlightDeck.tscn")
const Archive=preload("res://scripts/pilot_archive.gd")
var checks:=0
var failures:=0
func _initialize(): run.call_deferred()
func check(ok:bool,note:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(note)
func sample(g,index):
	g.age=float(index)*16.0
	g.archive.start_flight(false)
	for tick in 8:
		g.age+=.15
		g.pilots[0].p.x+=1.0
		g.archive.capture()
func put(path:String,data:PackedByteArray):
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_buffer(data);f.close()
func remove_file(path:String):
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
func run():
	var deck=Deck.instantiate()
	var g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://recorder-qa-%d.cfg"%OS.get_process_id()
	g.online.profile_path=g.settings_path+".network"
	root.add_child(deck)
	g.set_physics_process(false);g.sound=false;g.music=false
	g.launch(1)
	var path:String=g.archive.clip_path()
	check(not g.archive.save_clip() and not FileAccess.file_exists(path),"A run without a timeline cannot create a phantom clip")
	for i in range(1,5):
		sample(g,i)
		check(g.archive.save_clip(),"A real flight clip commits")
	var original:Array=g.archive.clips.duplicate(true)
	var backup_before=FileAccess.get_file_as_bytes(path+".previous")
	var main_before=FileAccess.get_file_as_bytes(path)
	check(original.size()==4 and main_before.size()>1024 and backup_before.size()>0,"Four real clips, with a separate verified prior generation")
	var latest:Dictionary=original.front()
	g.archive.recent[0].ships[0][0]=Vector2(-700,-700)
	check(g.archive.clips[0]==latest,"Continuing or mutating the rolling buffer never mutates an accepted clip")
	sample(g,5)
	# A directory occupying the private temporary-file name forces FileAccess.open() to fail.
	remove_file(path+".pending")
	check(DirAccess.make_dir_absolute(path+".pending")==OK,"Test-only pending obstruction created")
	check(not g.archive.save_clip(),"Failed replacement is reported, never presented as successful")
	check(g.archive.clips==original and FileAccess.get_file_as_bytes(path)==main_before and FileAccess.get_file_as_bytes(path+".previous")==backup_before,"A failed fifth save does not evict the oldest clip from RAM, primary, or backup")
	DirAccess.remove_absolute(path+".pending")
	check(g.archive.save_clip(),"The same fifth clip commits after its obstruction clears")
	check(g.archive.clips.size()==4 and g.archive.clips.slice(1)==original.slice(0,3),"Successful fifth save evicts exactly the old fourth clip and nothing else")
	check(Archive.new(g).clips==g.archive.clips,"New archive session loads exactly the accepted shelf")
	# Simulate power loss while recovering a damaged primary. Last known good must remain protected.
	var fifth=FileAccess.get_file_as_bytes(path)
	var safe=FileAccess.get_file_as_bytes(path+".previous")
	put(path,PackedByteArray([4,3,2,1]));put(path+".pending",fifth)
	check(Archive.new(g).clips==original,"A corrupt primary falls back to the committed backup, not a newer orphan .pending")
	remove_file(path+".pending");remove_file(path)
	check(DirAccess.make_dir_absolute(path)==OK,"Test-only primary rename obstruction created")
	g.archive=Archive.new(g)
	sample(g,6)
	check(not g.archive.save_clip() and g.archive.clips==original,"Interrupted recovery does not present uncommitted clip data or evict any original clip")
	check(FileAccess.get_file_as_bytes(path+".previous")==safe and Archive.new(g).clips==original,"Failed final rename preserves byte-identical committed recovery generation")
	DirAccess.remove_absolute(path)
	# Missing primary and backup, surviving uncommitted bytes are still not an accepted shelf.
	remove_file(path+".previous");put(path+".pending",fifth)
	check(Archive.new(g).clips.is_empty(),"Only a pending file cannot masquerade as a saved clip")
	for suffix in ["",".previous",".pending"]: remove_file(path+suffix)
	deck.free()
	print("Flight Recorder loss prevention: %s (%d checks, %d failures)"%["PASS" if failures==0 else "FAIL",checks,failures])
	quit(1 if failures else 0)
