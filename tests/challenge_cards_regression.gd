extends SceneTree
const Deck=preload("res://FlightDeck.tscn")
const Cards=preload("res://scripts/challenge_cards.gd")
var g
var checks:=0
var failures:=0

func _initialize(): call_deferred("run")

func expect(ok: bool, why: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func labels() -> Array:
	return g.ui.get_children().filter(func(n): return n is Label).map(func(n): return n.text)

func control(meta: String, value) -> Button:
	for b in g.buttons:
		if b.has_meta(meta) and b.get_meta(meta)==value: return b
	return null

func run():
	var deck=Deck.instantiate()
	g=deck.get_node("GameViewport/FlightGame")
	g.settings_path="user://challenge-cards-%d.cfg"%OS.get_process_id()
	root.add_child(deck)
	await process_frame
	g.set_physics_process(false)
	g.set_process(false)
	g.sound=false
	g.music=false
	expect(Cards.best_score(g.settings_path,"slipstream")==-1,"Missing record is not a zero")
	expect(not Cards.try_record(g.settings_path,"invalid",100) and not Cards.try_record(g.settings_path,"slipstream",-1),"Unknown card and invalid score are refused")
	var old := ConfigFile.new()
	old.set_value("record","version",Cards.RECORD_VERSION-1)
	old.set_value("record","score",99999)
	old.save(Cards.record_path(g.settings_path,"slipstream"))
	expect(Cards.best_score(g.settings_path,"slipstream")==-1,"Stale rules version is ignored")
	g.mode_screen(1,false)
	expect(control("challenge_cards",true)!=null,"Flight Modes opens the separate Challenge Cards library")
	control("challenge_cards",true).pressed.emit()
	expect(g.state=="challenge_cards","The button opens the card library")
	var furnace := Cards.config("furnace")
	expect(furnace.map=="Ember Reach" and furnace.seed==710304 and furnace.remix==1,"Furnace Stand has the fixed vent route and charge opening")
	expect(furnace.loadouts==[["Anvil","Guardian","Rift mine"]],"Furnace Stand equips the fixed mine-defense loaner")
	expect(not Cards.complete("furnace",2600,false) and not Cards.complete("furnace",2599,true) and Cards.complete("furnace",2600,true),"Furnace Stand requires 2,600 and the Warden")
	var challenge_buttons: Array=Cards.CARDS.keys().map(func(key): return control("challenge_card",key))
	for i in range(challenge_buttons.size()-1):
		expect(challenge_buttons[i].get_rect().end.y<challenge_buttons[i+1].position.y,"Adjacent card buttons do not overlap")
	expect(challenge_buttons.back().get_rect().end.y<580,"The last card fits above Back")
	for node in g.ui.get_children():
		if node is Label and node.position.y>=143 and node.position.y<580:
			expect(node.position.x+node.get_minimum_size().x<=1096 and node.position.y+node.get_minimum_size().y<=575,"Card text fits within the library: "+node.text)
	for key in Cards.CARDS:
		var card: Dictionary=Cards.CARDS[key]
		expect(control("challenge_card",key)!=null,"Card present: "+key)
		control("challenge_card",key).pressed.emit()
		expect(g.state=="difficulty" and g.difficulty_crew==1,"Card opens solo launch briefing")
		var preview := labels()
		expect("Fixed rental loadout" in preview and "Solo / Danger 0 / Eight waves" in preview,"Briefing displays fixed rental and route rules")
		expect(["Hull","Path","Secondary"].all(func(label): return label in preview),"Each rental slot is named")
		expect(card.loadout.all(func(item): return item in preview),"Briefing previews the exact fixed rental")
		expect(control("launch_flight",true).has_focus(),"Launch keeps controller focus on the rental briefing")
		expect(not g.locker.allowed(0),"Locker cannot replace a card preset")
		g.cycle_map()
		g.cycle_remix()
		g.select_danger(1)
		g.launch(3)
		var preset := Cards.config(key)
		expect(g.squad==1 and g.launch_loadouts==preset.loadouts,"Card always launches its exact solo loadout")
		expect(g.run_map==preset.map and g.run_danger==preset.danger and g.run_remix==preset.remix and g.run_seed==preset.seed,"Card launches fixed stage, difficulty, Warden and seed")
		expect(g.survival_waves()==8 and g.boss_start_time()==176.0,"Card is an eight-wave route")
		expect(not g.supported_share() and not g.pets_allowed(),"NW1 sharing and account-dependent pets are not part of a challenge")
		var checkpoint: Dictionary=g.FlightSave.read(g.settings_path,false)
		expect(checkpoint.get("run_challenge")==key,"Checkpoint preserves card identity")
		var invalid:=checkpoint.duplicate(true)
		invalid.run_seed+=1
		expect(not Cards.valid_checkpoint(invalid,false) and not Cards.valid_checkpoint(checkpoint,true),"Mismatched or online challenge checkpoints are rejected")
		g.hangar()
		g.restore_flight(checkpoint)
		expect(g.run_challenge==key and g.run_mode==Cards.MODE,"Restoring from the on-disk checkpoint retains challenge identity")
		expect(not Cards.complete(key,card.score-1,true),"Below-threshold result is never a completion")
		if key=="slipstream":
			const sentinel := 73
			expect(Cards.try_record(g.settings_path,key,sentinel),"Existing card record fixture")
			g.score=35
			g.show_pause()
			var checkpoint_before: Dictionary=g.FlightSave.read(g.settings_path,false)
			control("challenge_retry",true).pressed.emit()
			expect(g.state=="challenge_retry_confirm" and control("challenge_retry_cancel",true).has_focus(),"Retry needs confirmation and defaults to Cancel")
			control("challenge_retry_cancel",true).pressed.emit()
			expect(g.state=="pause" and g.score==35 and g.FlightSave.read(g.settings_path,false)==checkpoint_before,"Cancel preserves active score and checkpoint")
			expect(Cards.best_score(g.settings_path,key)==sentinel,"Cancel leaves the existing record unchanged")
			control("challenge_retry",true).pressed.emit()
			g.menu_back(-1)
			expect(g.state=="pause" and g.score==35 and g.FlightSave.read(g.settings_path,false)==checkpoint_before,"Back also cancels without mutating the checkpoint")
			control("challenge_retry",true).pressed.emit()
			control("challenge_retry_accept",true).pressed.emit()
			expect(g.state=="flight" and g.score==0 and g.run_challenge==key and g.run_seed==preset.seed and g.launch_loadouts==preset.loadouts,"Confirmed retry starts a fresh run with the exact card kit and seed")
			expect(Cards.best_score(g.settings_path,key)==sentinel,"Confirmed retry does not bank the discarded attempt")
			expect(g.FlightSave.read(g.settings_path,false).get("score",-1)==0,"Confirmed retry writes the fresh checkpoint")
		g.score=card.score-1
		if key=="relay": g.best_chain=4
		if key=="reef":
			expect(g.challenge_crystals()==0,"Fresh Reef Harvest has zero crystals")
			var q = g.pilots[0]
			for i in range(39): g.salvage.append({"p":q.p,"used":false})
			g.salvage.append({"p":q.p,"used":false,"scrap":true})
			g.collect(.016)
			expect(g.challenge_crystals()==39,"Actual pickups count crystals, not ore")
			g.save_flight()
			var saved: Dictionary=g.FlightSave.read(g.settings_path,false)
			g.restore_flight(saved)
			expect(g.challenge_crystals()==39,"Crystal count persists across checkpoint restore")
			g.score=card.score-1
		g.show_pause()
		var pause_text := "1 point remaining  /  Warden still required" if card.clear else "1 point remaining"
		if key=="relay": pause_text+="  /  Best chain: 4 / 5"
		if key=="reef": pause_text+="  /  Crystals: 39 / 40"
		if key=="precision": pause_text+="  /  Hits: 0 / 2"
		expect(labels().any(func(label): return label.ends_with(pause_text)),"Pause shows the remaining goal before the score threshold")
		g.score=card.score
		if key=="relay":
			expect(not Cards.complete(key,card.score,true,4),"Relay requires a five-kill chain, even after a clear")
			expect(not Cards.complete(key,card.score-1,false,5),"A chain alone does not complete Relay")
			g.best_chain=5
		if key=="reef":
			expect(not Cards.complete(key,card.score,true,0,39) and not Cards.complete(key,card.score-1,true,0,40),"Both Reef goals are required")
			g.salvage.append({"p":g.pilots[0].p,"used":false})
			g.collect(.016)
			expect(g.challenge_crystals()==40,"Actual final crystal reaches goal")
			g.score=card.score
		g.show_pause()
		var threshold_text := "Score goal reached  /  Warden still required" if card.clear else "Score goal reached"
		if key=="relay": threshold_text+="  /  Chain goal reached"
		if key=="reef": threshold_text+="  /  Crystal goal reached"
		if key=="precision": threshold_text+="  /  Hits: 0 / 2"
		expect(labels().any(func(label): return label.ends_with(threshold_text)),"Pause distinguishes the met score goal from the Warden condition")
		g.resume()
		g.finish(false)
		expect(threshold_text in labels(),"Results retain the independent score and Warden progress")
		expect(("CARD NOT COMPLETE" if card.clear else "CARD COMPLETE") in labels(),"Results evaluate score and Warden condition separately")
		expect(Cards.best_score(g.settings_path,key)==card.score and "NEW CARD BEST" in labels(),"Finished card persists and displays its own record")
		expect(not Cards.try_record(g.settings_path,key,card.score-1) and not Cards.try_record(g.settings_path,key,card.score),"Lower and tied scores cannot replace a record")
		expect(Cards.try_record(g.settings_path,key,card.score+1) and Cards.best_score(g.settings_path,key)==card.score+1,"A strictly higher score overwrites and reloads")
		expect(Cards.best_score(g.settings_path+"-other",key)==-1,"Different settings profile does not share the record")
		control("challenge_retry_result",true).pressed.emit()
		expect(g.run_challenge==key and g.run_seed==preset.seed and g.launch_loadouts==preset.loadouts,"Retry uses the same card and fixed seed")
		if key=="reef": expect(g.challenge_crystals()==0,"Retry starts an empty crystal count")
		if card.clear:
			g.score=card.score-1500
			g.age=175.99
			g.next_dock=198.0
			g.advance(.02)
			expect(g.swarm.any(func(e): return e.kind=="warden"),"The real short-flight path spawns the Warden after wave eight")
			for e in g.swarm:
				if e.kind=="warden": e.hp=0.0
			g.advance(.016)
			expect(g.state=="results" and "CARD COMPLETE" in labels(),"The real Warden clear plus score reaches the selected card objective")
			expect(("Score goal reached  /  Warden cleared"+("  /  Hits: 0 / 2" if key=="precision" else "")) in labels(),"Results confirm both goals after a real Warden clear")
		if key=="precision":
			expect(Cards.complete(key,card.score,true,0,0,2) and not Cards.complete(key,card.score,true,0,0,3),"Precision Patrol permits two hits, not three")
			control("challenge_retry_result",true).pressed.emit()
			expect(g.challenge_hits()==0,"Retry clears hit history")
			var q = g.pilots[0]
			for hit in range(3):
				q.shield=0
				g.damage(q,1.0)
			expect(g.challenge_hits()==3,"Actual unshielded hits increment the flight's hit count")
			g.save_flight()
			var saved: Dictionary=g.FlightSave.read(g.settings_path,false)
			g.restore_flight(saved)
			expect(g.challenge_hits()==3,"Hit count persists through checkpoint restore")
			g.show_pause()
			expect(labels().any(func(s): return s.ends_with("Hit limit exceeded")),"Pause exposes an irreversibly failed hit limit")
			g.score=card.score+100
			g.age=175.99
			g.next_dock=198.0
			g.advance(.02)
			for e in g.swarm:
				if e.kind=="warden": e.hp=0.0
			g.advance(.016)
			expect(g.state=="results" and "CARD NOT COMPLETE" in labels(),"Real clear with three hits fails the precision objective")
			expect(labels().any(func(s): return s.ends_with("Hit limit exceeded")),"Result explains why a clear failed the objective")
			control("challenge_retry_result",true).pressed.emit()
			expect(g.challenge_hits()==0,"Precision retry resets the violation")
			g.hangar()
			expect(Cards.best_score(g.settings_path,key)>=card.score+100,"Finished failed objective still stores existing score-only record semantics")
		g.hangar()
		g.challenge_screen()
		expect(("Card best: %d"%(Cards.best_score(g.settings_path,key) if key=="precision" else card.score+1)) in labels(),"Library surfaces the record next to the corresponding card")
	for key in Cards.CARDS:
		DirAccess.remove_absolute(Cards.record_path(g.settings_path,key))
	g.FlightSave.remove(g.settings_path,false)
	g.mode_screen(1,false)
	var line: LineEdit=g.ui.get_children().filter(func(x): return x is LineEdit)[0]
	line.text=g.FlightModes.share_code(101,"Heliopause",0,0,[["Scout","Railgunner","Magnet Launcher"]])
	var feedback:=Label.new()
	g.use_seed_code(line,feedback)
	feedback.free()
	g.launch(1)
	expect(g.run_mode=="Seeded Flight" and g.run_challenge=="" and g.run_seed==101 and g.supported_share(),"Existing NW1 codes remain ordinary shareable seeded flights")
	g.FlightSave.remove(g.settings_path,false)
	deck.queue_free()
	await process_frame
	print("Challenge Cards: ",checks-failures,"/",checks," checks passed.")
	quit(1 if failures else 0)
