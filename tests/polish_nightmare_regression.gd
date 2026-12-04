extends SceneTree

const Edition = preload("res://scripts/polish_nightmare.gd")
const Deck = preload("res://FlightDeck.tscn")
var failures = 0

func _initialize():
	call_deferred("run_checks")

func check(condition: bool, message: String):
	if not condition:
		failures += 1
		push_error(message)

func has_label(game, content: String) -> bool:
	return game.ui.get_children().any(func(node): return node is Label and node.text.contains(content))

func run_checks():
	check(Edition.is_active({"year": 2027, "month": 4, "day": 1}), "April 1 activates Polish Nightmare")
	check(Edition.is_active({"year": 2028, "month": 4, "day": 1}), "Polish Nightmare recurs annually")
	check(not Edition.is_active({"month": 3, "day": 31}), "March 31 is off season")
	check(not Edition.is_active({"month": 4, "day": 2}), "April 2 is off season")
	check(not Edition.is_active({"month": 5, "day": 1}), "The first of other months is off season")

	var game = Deck.instantiate()
	var test_path = "user://polish-test-%d" % OS.get_process_id()
	game.settings_path = test_path + ".cfg"
	game.online.profile_path = test_path + "-online.cfg"
	game.polish_nightmare = true
	root.add_child(game)
	game.set_physics_process(false)
	game.sound = false
	game.music = false
	check(root.title == Edition.TITLE and has_label(game, "POLSKI KOSZMAR"), "The window and hangar show the Polish title")
	check(game.buttons[0].text == "Graj solo", "The hangar's flight action is in Polish")
	game.guide()
	check(has_label(game, "Wychyl prawy drążek"), "The flight guide is in Polish")
	game.options()
	check(game.buttons.any(func(button): return button.text.begins_with("Autocelowanie")), "Settings are in Polish")
	game.crew_screen(2)
	check(game.buttons[0].text.begins_with("Zwiadowca") and game.buttons[2].text == "Cewka łukowa", "Loadout names and stats are in Polish")
	game.difficulty_screen(2)
	check(game.buttons[7].text == "Mapa: Heliopauza" and game.buttons[6].tooltip_text.contains("10 różnych"), "Difficulty, map and tooltip text are in Polish")
	for key in game.GOODS:
		check(Edition.translate(key) != key, "Missing Polish equipment name for " + key)
		check(Edition.translate(game.GOODS[key][1]) != game.GOODS[key][1], "Missing Polish equipment effect for " + key)
		var tradeoff: Array = game.Catalog.tradeoff(key,game.GOODS[key])
		for line in tradeoff.slice(0,2):
			if not line.is_empty(): check(Edition.translate(line) != line, "Missing Polish tradeoff for " + key)
	for key in game.MODULES:
		check(Edition.translate(key) != key, "Missing Polish module name for " + key)
		check(Edition.translate(game.MODULES[key]) != game.MODULES[key], "Missing Polish module effect for " + key)

	game.launch(2)
	check(game.pilots[0].rig == "Scout" and game.run_map == "Heliopause", "Polish display names preserve saved and shared IDs")
	check(Edition.translate_notification(game.announcement) == "SEKTOR 01    /    ZAGROŻENIE 0", "Flight announcements are translated on display")
	check(Edition.translate_notification("ROUND 11 / HORDE INCOMING") == "RUNDA 11 / NADCIĄGA HORDA", "Round warnings include the translated event")
	game.start_exchange()
	game.dock[0].stock = ["Storm needle"]
	game.dock[0].note = "Arc capacitor installed  /  12 scrap spent  /  Storm circuit Link"
	game.show_shop()
	check(game.buttons[0].text.contains("Igła burzowa") and has_label(game, "Obwód burzowy – połączenie"), "The exchange translates old saved and online notifications")
	check(game.save_flight(), "The Polish edition can save a flight")
	var checkpoint = game.FlightSave.read(game.settings_path, false)
	check(checkpoint.get("run_map") == "Heliopause" and checkpoint.get("dock", []).size() == 2, "A saved flight retains the usual format")
	game.show_pause()
	game.manifest()
	check(has_label(game, "Spis ładunku") and has_label(game, "Cewka łukowa"), "The pause manifest translates equipped modules")
	game.finish(false)
	check(has_label(game, "Utracono sygnał"), "Results are in Polish")
	game.open_online()
	var name_field = game.ui.get_children().filter(func(node): return node is LineEdit)[0] as LineEdit
	var edit_menu = name_field.get_menu()
	check(edit_menu.get_item_text(edit_menu.get_item_index(LineEdit.MENU_PASTE)) == "Wklej", "The text field's context menu is in Polish")
	game.online.join_invite("invalid")
	check(has_label(game, "Wklej pełny kod zaproszenia"), "Online errors are in Polish")

	game.polish_nightmare = false
	game.hangar()
	check(has_label(game, "NIGHTWAKE") and game.buttons[0].text == "Launch solo", "Ordinary play uses the English hangar")
	for path in [game.settings_path, game.online.profile_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("Polish Nightmare regression checks: %s" % ("PASS" if failures == 0 else "FAIL (%d failures)" % failures))
	quit(0 if failures == 0 else 1)
