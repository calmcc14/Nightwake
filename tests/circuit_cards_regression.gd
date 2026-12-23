extends SceneTree
## Controller/mouse-selectable cards, real four-encounter game loop, and comparison records.
const Deck=preload("res://FlightDeck.tscn")
var g
var checks:=0
var failures:=0

func _initialize(): call_deferred("run")

func expect(ok: bool, why: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func clear_fight():
	# Resolve actual game death transitions, including both halves and escorts.
	for frame in 8:
		if g.state!="flight": return
		for e in g.swarm: e.hp=0.0
		g.advance(.016)

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://boss-cards-%d.cfg"%OS.get_process_id()
	root.add_child(deck)
	g.set_physics_process(false)
	g.sound=false
	g.music=false
	g.selected_mode="Boss Circuit"
	g.difficulty_screen(1)
	var buttons: Array=g.buttons.filter(func(b): return b.has_meta("circuit_card"))
	expect(buttons.size()==3,"All three cards appear in the actual Flight Setup screen")
	for course in 3:
		g.selected_mode="Boss Circuit"
		g.difficulty_screen(1)
		var control=g.buttons.filter(func(b): return b.get_meta("circuit_card",-1)==course)[0]
		control.pressed.emit()
		expect(g.selected_destination().get("circuit",-1)==course and g.get_viewport().gui_get_focus_owner().get_meta("circuit_card",-1)==course,"Card selection changes destination and retains focus")
		g.launch(1)
		var bosses: Array=g.FlightModes.circuit_lineup(course)
		for i in 4:
			g.advance(.016)
			expect(g.swarm.any(func(e): return e.kind==bosses[i]) and g.radio_line==g.FlightModes.circuit_tell(bosses[i]),"Correct encounter and tactical tell: "+bosses[i])
			# Simulate three six-second approaches. Age is the authoritative flight clock.
			g.age+=6.0+i
			if i==0:
				g.age=59.99
				g.advance(.02)
				expect("SECTOR 02" not in g.announcement,"Campaign radio never interrupts a Circuit")
				g.missiles.append({"p":g.pilots[0].p,"dir":Vector2.RIGHT,"target":g.swarm[0],"life":1.5,"rank":1,"color":Color.WHITE,"power_scale":1.0})
				g.rift_mines.append({"p":g.pilots[0].p,"arm":20.0,"life":30.0,"radius":30.0,"power":1.0})
			clear_fight()
			expect(g.circuit_splits.size()==i+1 and g.circuit_splits[i]>0,"A fight adds one positive split only")
			if i<3:
				expect(g.state=="upgrade" and g.missiles.is_empty() and g.rift_mines.is_empty() and g.return_blades.is_empty() and g.threats.is_empty(),"Clean, one-upgrade intermission")
				g.install_module(g.dock[0].choices[0],0)
			else:
				var data: Dictionary=g.archive.result_record
				expect(g.state=="results" and data.won and data.circuit==course and data.circuit_record and data.circuit_splits==g.circuit_splits,"Result records all four splits and fastest time")
				var total:=0.0
				for split in g.circuit_splits: total+=split
				expect(is_equal_approx(total,data.circuit_total) and is_equal_approx(total,data.circuit_best),"PB equals measured fight times, not a survival score")
				expect(g.archive.profile.circuit_bests.size()==course+1,"Courses have separate personal bests")
				var bests: Dictionary=g.archive.profile.circuit_bests.duplicate()
				var saved: Array=g.circuit_splits.duplicate()
				g.circuit_splits[0]+=4.0
				expect(not g.CircuitJournal.summarize(g,true,bests).circuit_record and bests==g.archive.profile.circuit_bests,"Slower repeat cannot overwrite the faster record")
				g.circuit_splits=saved
				g.run_danger+=1
				expect(g.CircuitJournal.summarize(g,true,bests).circuit_record,"Different dangers get independent records")
				g.run_danger-=1
				var reference:Dictionary=g.archive.profile.circuit_best_splits.duplicate(true)
				expect(reference.size()==course+1 and g.CircuitJournal.comparison(data,0).is_empty(),"First clear records real splits but no fictional previous PB")
				g.circuit_splits[0]+=4.0
				g.circuit_splits[1]-=1.0
				bests=g.archive.profile.circuit_bests.duplicate()
				var repeat:Dictionary=g.CircuitJournal.summarize(g,true,bests,reference)
				expect(g.CircuitJournal.comparison(repeat,0)=="+0:04.000 vs PB" and g.CircuitJournal.comparison(repeat,1)=="-0:01.000 vs PB" and g.CircuitJournal.comparison(repeat,4)=="+0:03.000 vs PB","Real signed fight/total differences compare to previous best")
				expect(reference==g.archive.profile.circuit_best_splits,"Slower repeat preserves exact best-split reference")
				var legacy:Dictionary=g.CircuitJournal.summarize(g,true,bests,{})
				expect(g.CircuitJournal.comparison(legacy,0).is_empty() and g.CircuitJournal.comparison(legacy,4)=="+0:03.000 vs PB","Legacy course best supports total delta only")
				g.circuit_splits[0]-=8.0
				var faster:Dictionary=g.CircuitJournal.summarize(g,true,bests,reference)
				expect(faster.circuit_record and g.CircuitJournal.comparison(faster,0)=="-0:04.000 vs PB" and g.CircuitJournal.comparison(faster,4)=="-0:05.000 vs PB" and reference!=g.archive.profile.circuit_best_splits,"New record compares to old best then saves its own splits")
				# Exercise the actual result screen, not just the string helper.
				g.archive.result_record=faster
				g.show_results()
				var labels:Array=g.menu_parent.get_children().filter(func(node): return node is Label)
				expect(labels.any(func(node): return node.text=="-0:04.000 vs PB") and labels.any(func(node): return node.text=="-0:05.000 vs PB"),"Result screen displays measured per-fight and total comparisons")
				for node in labels:
					if " vs PB" in node.text:
						expect(node.get_combined_minimum_size().x<=178,"Delta fits within its result metric column")
				g.archive.result_record=data
				g.circuit_splits=saved
	g.selected_mode="Test Range"
	g.launch(1)
	g.age=119.99
	g.advance(.02)
	expect("SECTOR 03" not in g.announcement,"Campaign radio never announces in practice")
	g.FlightSave.remove(g.settings_path,false)
	print("Boss Circuit cards: ",checks-failures,"/",checks," checks passed.")
	quit(1 if failures else 0)
