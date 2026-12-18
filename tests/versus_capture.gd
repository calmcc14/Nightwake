extends SceneTree
func _initialize():
	capture.call_deferred()
func capture():
	var view=load("res://FlightDeck.tscn").instantiate()
	root.add_child(view)
	await process_frame
	view.set_tape_display(false,false)
	view.game.launch_versus()
	await process_frame
	var race=view.game.ui.get_node("ScoreRace")
	race.set_physics_process(false)
	DirAccess.make_dir_recursive_absolute("user://versus-captures")
	for i in 3:await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("user://versus-captures/Versus-Setup.png")==OK)
	race.setup_action(3)
	race.integrate(3.01,[Vector2.ZERO,Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[false,false])
	for i in 260:
		race.integrate(1.0/60,[Vector2(1,.25) if i<55 else Vector2.ZERO,Vector2.LEFT if i<40 else Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[i==6,i==21])
	race.queue_redraw()
	for i in 3:await RenderingServer.frame_post_draw
	var frame = root.get_texture().get_image()
	assert(frame.get_width()>400)
	assert(frame.save_png("user://versus-captures/Versus-Gameplay.png")==OK)
	race.remaining=.01
	race.integrate(.025,[Vector2.ZERO,Vector2.ZERO],[Vector2.ZERO,Vector2.ZERO],[false,false])
	race.queue_redraw()
	for i in 3:await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("user://versus-captures/Versus-Results.png")==OK)
	view.queue_free()
	await process_frame
	quit()
