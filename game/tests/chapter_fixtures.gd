extends RefCounted

const Rules := preload("res://chapters/01-carrot/attempt.gd")
const Profile := preload("res://core/profile.gd")
const Pear := preload("res://chapters/02-pear/rules.gd")
const When := preload("res://chapters/03-portion/rules.gd")
const Trace := preload("res://chapters/04-sauce/rules.gd")
const Morning := preload("res://chapters/05-label/rules.gd")
const CHAPTERS := ["cold_kitchen","pear_dessert","carrot","spoon","label"]
const MODELS := [Pear,When,Trace,Morning]
const PATHS := [
	"accept mash_1 mash_3 mash_0 mash_2 over apple_0 apple_1 scoop pour_1 scoop pour_0 call",
	"accept more enough move move",
	"accept right left sample small left right more right left apply",
	"accept seal label wide turn call",
]

static func handoff(id: String) -> Rules:
	var game := Rules.new()
	game.new_attempt(id)
	var path := "mentor a open close shelf take_onion move_dill grab back table drawer take_potato"
	path += " unload_potato unload_carrot unload_onion board pick_potato shape_wedges cut bowl_potato"
	path += " pick_onion shape_rings cut bowl_onion pick_carrot shape_rounds cut bowl_carrot take_tray mentor"
	for key in path.split(" "):
		if not game.apply(key,id,game.state.revision):
			push_error("Cannot prepare handoff at "+key)
			break
	return game

# Build each page through its own rules so an invalid predecessor fails the fixture.
static func completed(count: int) -> Dictionary:
	var game := handoff("first")
	if not game.apply("submit","first",game.state.revision):
		push_error("Cannot finish first chapter")
		return {}
	var base := Profile.initial(game.state)
	for i in range(count-1):
		var id: String = CHAPTERS[i+1]
		base = Profile.select(base,id)
		var attempt: Dictionary = MODELS[i].new().start()
		for key in PATHS[i].split(" "):
			attempt = MODELS[i].candidate(attempt,key)
			if attempt.is_empty():
				push_error("Cannot prepare "+id+" at "+key)
				return {}
		base.chapters[id].attempt = attempt
		base = Profile.delivery(base,id)
		if base.is_empty():
			push_error("Cannot finish "+id)
			return {}
	return base
