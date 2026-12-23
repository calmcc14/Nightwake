extends RefCounted

const SHEET = preload("res://assets/equipment.svg")

static func build(goods, modules, catalog):
	var keys = ["Ballast plate","Glass lens","Slip fins","Static spool","Wake battery","Scrap prism","Patch drone","Salvage tether"]
	for family in catalog.ORIGINAL_SETS:
		keys.append_array(family[2].split("|"))
	keys.append_array(["Split rail","Pulse drive","Ion core","Orbit blades","Tractor array","Long lens","Afterburner","Piercing rail","Repair bay","Arc coil","Seeker rack","Pulse emitter","Lance beam","Shard fan","Rift mine"])
	for family in catalog.PROTOTYPE_SETS:
		keys.append_array(family[2].split("|"))
	var icons = {}
	for index in keys.size():
		var sprite = AtlasTexture.new()
		sprite.atlas = SHEET
		sprite.region = Rect2((index % 13)*32, int(index/13)*32, 32, 32)
		icons[keys[index]] = sprite
	var shared_art := {
		"Afterimage Decoy":"Afterburner","Drift Shot":"Piercing rail","Redline":"Pulse drive",
		"Shard Press":"Shard fan","Hot Chamber":"Ion core","Magnet Launcher":"Tractor array",
		"Return Blade":"Orbit blades","Scrap Cannon":"Lance beam","Cold Snap":"Rift mine",
		"Lens drone":"Long lens","Anchor plating":"Grudge shield","Siphon coil":"Scrap prism","Focusing iris":"Piercing rail","Interdictor drone":"Guardian drone","Cryo drone":"Cold Snap","Wing Salvage":"Tractor array","Wing Guard":"Repair bay","Wing Rescue":"Pulse emitter"
	}
	for key in shared_art:
		icons[key]=icons[shared_art[key]]
	for family in catalog.MASTERY_SETS:
		for piece in family[2].split("|"):
			icons[piece]=icons.get(family[1],icons["Ion core"])
	var collection_art := {"Sunspike":"Ion core","Doubletap":"Split rail","Ghost plating":"Ballast plate",
		"Harvest net":"Tractor array","Slipstream vane":"Afterburner","Pulse jewel":"Pulse emitter",
		"Relay drone":"Patch drone","Ember reactor":"Lance beam","Jackpot spool":"Scrap prism","Thorn engine":"Shard fan"}
	for key in collection_art:
		if goods.has(key): icons[key]=icons[collection_art[key]]
	assert(icons.size() == goods.size() + modules.size())
	return icons
