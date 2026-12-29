# Главы 2–5. В каждой функции сначала успешные пути, затем ошибки игрока.
extends SceneTree

const Pear = preload("res://chapters/02-pear/rules.gd")
const Portion = preload("res://chapters/03-portion/rules.gd")
const Sauce = preload("res://chapters/04-sauce/rules.gd")
const LabelTask = preload("res://chapters/05-label/rules.gd")

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

# Каждый шаг можно сохранить, восстановить и продолжить с него.
func play(rules, actions: String, route: String) -> void:
	var state: Dictionary = rules.new().start()
	for key in actions.split(" "):
		var before := state.duplicate(true)
		var next: Dictionary = rules.candidate(state, key)
		var step := "%s, %s → %s" % [route, state.stage, key]
		if next.is_empty():
			check(false, "Недоступный шаг " + step)
			return
		check(not rules.ready(state), "Преждевременная сдача " + step)
		check(state == before and rules.follows(state, next), "Переход " + step)
		var restored = rules.new()
		check(restored.restore(JSON.parse_string(JSON.stringify(next))) and restored.state == next, "Возврат " + step)
		state = next
	check(rules.ready(state) and state.route == route, "Окончание " + route)

# Остановимся перед ошибкой игрока и проверим, что она не меняет попытку.
func reject(rules, actions: String, mistake: String) -> void:
	var state: Dictionary = rules.new().start()
	for key in actions.split(" "):
		state = rules.candidate(state, key)
		if state.is_empty():
			check(false, "Недоступный шаг " + key)
			return
	var before := state.duplicate(true)
	check(rules.candidate(state, mistake).is_empty() and state == before, actions + " → " + mistake)

func two_desserts() -> void:
	var mashed := "accept mash_2 mash_0 mash_3 mash_1 "
	play(Pear, mashed + "under scoop pour_1 scoop pour_0 apple_0 apple_1 call", "under")
	play(Pear, mashed + "over apple_1 apple_0 scoop pour_0 scoop pour_1 call", "over")
	reject(Pear, "accept mash_2", "mash_2")
	reject(Pear, "accept mash_2", "over")
	reject(Pear, mashed + "under", "pour_0")
	reject(Pear, mashed + "under scoop pour_1 scoop", "pour_1")
	reject(Pear, mashed + "over apple_1", "call")

func carrot_portion() -> void:
	# Остановили рано, вовремя или поздно. Каждую порцию можно довести до образца.
	play(Portion, "accept enough move little move", "early")
	play(Portion, "accept move more move enough", "exact")
	play(Portion, "accept more more enough move move aside", "extra")
	reject(Portion, "accept enough", "enough")
	reject(Portion, "accept more more", "more")
	reject(Portion, "accept more move move enough", "little")
	reject(Portion, "accept more more enough move move", "move")

func sauce_sample() -> void:
	var pair := "accept left right sample "
	play(Sauce, pair + "small right left more left right apply", "gradual")
	play(Sauce, "accept right left sample large left right thicken right left apply", "corrected")
	reject(Sauce, "accept left", "left")
	reject(Sauce, "accept left", "sample")
	reject(Sauce, pair + "small left right", "thicken")
	reject(Sauce, pair + "large left right", "more")
	reject(Sauce, pair + "small right left more left", "apply")

func label_on_shelf() -> void:
	var parcel := "accept seal label "
	# Надпись видна сразу или её приходится открывать при наставнике.
	play(LabelTask, parcel + "wide turn call", "turn")
	play(LabelTask, parcel + "narrow copy call", "copy")
	play(LabelTask, parcel + "narrow call wide turn", "turn")
	play(LabelTask, parcel + "wide call copy", "copy")
	reject(LabelTask, "accept", "label")
	reject(LabelTask, parcel + "narrow", "turn")
	reject(LabelTask, parcel + "wide call", "call")

func invalid_attempts() -> void:
	for rules in [Pear, Portion, Sauce, LabelTask]:
		var model = rules.new()
		var start: Dictionary = model.start()
		var moved: Dictionary = model.at_point(Vector2(194, 620), -1)
		check(rules.follows(start, moved) and not rules.follows({}, moved), "Подход к столу")
		var accepted: Dictionary = rules.candidate(start, "accept")
		check(not rules.follows(start, rules.candidate(moved, "accept")), "Пропущен шаг")
		accepted.attempt_id = rules.new().start().attempt_id
		check(not rules.follows(start, accepted), "Чужая попытка")
		for patch in [{"position":[194,410]}, {"revision":1.5}, {"attempt_id":"bad"}, {"stage":"unknown"}, {"extra":1}]:
			check(not rules.validate(start.merged(patch, true)), start.task + " " + str(patch))
	check(not Pear.validate(Pear.new().start().merged({"loaded":true}, true)), "Ложка до начала")
	check(not Portion.validate(Portion.new().start().merged({"bowl":3}, true)), "Переполненная миска")
	check(not Sauce.validate(Sauce.new().start().merged({"marks":1}, true)), "След до начала")
	check(not LabelTask.validate(LabelTask.new().start().merged({"slot":"narrow"}, true)), "Свёрток до упаковки")

func _initialize() -> void:
	two_desserts()
	carrot_portion()
	sauce_sample()
	label_on_shelf()
	invalid_attempts()
	print("Chapter rules failures ", failures)
	quit(failures)
