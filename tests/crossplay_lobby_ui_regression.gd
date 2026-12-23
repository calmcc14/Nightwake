extends "res://tests/online_regression.gd"

class BrowserMenu extends "res://scripts/online_menu.gd":
	func _browser_only() -> bool:
		return true

func _button(deck, value: String) -> Button:
	for b in deck.buttons:
		if b.text==value:return b
	return null

func _label_text(deck) -> String:
	var result := ""
	for n in deck.ui.get_children():
		if n is Label:result+=n.text+"\n"
	return result

func _run_checks():
	var deck=make_deck("CrossplayUI")
	check(_button(deck,"Host internet game")!=null and deck.buttons[0].text=="Host internet game","Existing native hosting remains default")
	var help:=_button(deck,"Cross-platform help")
	check(help!=null,"Compatibility help is accessible in native lobby")
	help.pressed.emit()
	var labels:=_label_text(deck)
	check(labels.contains("same Nightwake release") and labels.contains("UDP") and labels.contains("Older revisions"),"Help explains protocol, transport and supported editions")
	var back:=_button(deck,"Back to online co-op")
	check(back!=null,"Help has a return control")
	back.pressed.emit()
	check(_button(deck,"Host Wi-Fi game")!=null,"Returning preserves real native connect menu")
	_button(deck,"Manual hosting").pressed.emit()
	check(_button(deck,"Host private")!=null and _button(deck,"Host public")!=null,"Manual native hosting preserved")
	if deck.online.has_method("host_websocket"):
		check(_button(deck,"Host browser-compatible game")!=null,"Transport present enables separate WS host action")
	var simulated=BrowserMenu.new(deck,deck.online)
	simulated.show()
	check(_button(deck,"Join by invite")!=null and _button(deck,"Host internet game")==null and _button(deck,"Manual hosting")==null,"Browser-only menu shows invite but not native host controls")
	check(_button(deck,"Wi-Fi")==null and _button(deck,"Public servers")==null and _button(deck,"By address")==null,"Browser-only menu hides unsupported native discovery paths")
	check(_label_text(deck).contains("WSS") and _label_text(deck).contains("full browser-compatible invite"),"Browser instructions describe HTTPS endpoint and full invite")
	_done()
