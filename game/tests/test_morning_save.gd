# Глава 5. Положение свёртка после перезапуска, поворот и вторая наклейка.
extends "res://tests/save_support.gd"

const Morning = preload("res://chapters/05-label/rules.gd")
const TEXT := {
	"turn":"Упаковал говяжью лопатку и повернул свёрток надписью к проходу.",
	"copy":"Упаковал говяжью лопатку и наклеил вторую этикетку на торец."
}

func fixture(base: Dictionary) -> Fault:
	var path := "user://morning-save-"+Crypto.new().generate_random_bytes(12).hex_encode()
	put(path,base)
	put(path+".bak",base)
	return restart(path,base,"fixture")

func checkpoint(slot: Fault, next: Dictionary, command: String) -> Fault:
	var previous := slot.profile.duplicate(true)
	var expected := Profile.select(previous,"label")
	expected.chapters.label.attempt = next.duplicate(true)
	check(not next.is_empty() and slot.save_chapter("label",next),command+" save")
	slot = restart(slot._path,expected,command)
	check(slot._read(slot._path+".bak")==previous and not FileAccess.file_exists(slot._path+".tmp"),command+" backup")
	check(slot.chapter_attempt("label")==next and slot.profile.schema==Profile.SCHEMA,command+" restore")
	return slot

func prepare(base: Dictionary, actions: Array) -> Fault:
	var slot := fixture(base)
	var model := Morning.new()
	slot = checkpoint(slot,model.start(),"start")
	check(not slot.save_chapter("spoon",Morning.new().start()),"wrong chapter")
	slot = checkpoint(slot,model.at_point(Vector2(194,620),-1),"move")
	for command in ["accept","seal","label"]+actions:
		var prior := slot.chapter_attempt("label")
		check(not slot.finish("label"),"premature finish before "+command)
		var next := Morning.candidate(prior,command)
		slot = checkpoint(slot,next,command)
		check(slot.candidate_chapter("label",prior).is_empty(),"no rollback "+command)
		check(not slot.candidate_chapter("label",next).is_empty(),"same snapshot "+command)
	return slot

func expected_delivery(before: Dictionary, route: String) -> Dictionary:
	var next := before.duplicate(true)
	next.revision += 1
	var record: Dictionary = next.chapters.label
	record.last_operation = "label:%s:%d:deliver:%s"%[record.attempt.attempt_id,record.attempt.revision,route]
	record.page = {"task":"morning","task_version":1,"route":route,"key":record.last_operation,"result":TEXT[route]}
	record.attempt = {}
	return next

func submission(slot: Fault, route: String, mode: String) -> Dictionary:
	var before := slot.profile.duplicate(true)
	var expected := expected_delivery(before,route)
	var path := slot._path
	check(slot.candidate_finish("label")==expected,"page and key "+route)
	var foreign := expected.duplicate(true)
	foreign.revision += 1
	put(path+".tmp",foreign)
	check(slot.refused_delivery("label").is_empty() and not slot._matches_submission(before,foreign),"ignore unrelated profile")
	slot.fault = "deny"
	check(not slot.finish("label") and slot.hits==1,"refusal once")
	check(slot._read(path)==before and slot._read(path+".bak")==before and slot._read(path+".tmp")==expected,"staged only")
	slot = restart(path,before,"refusal")
	check(slot.refused_delivery("label")==expected,"exact retry after restart")
	slot.fault = mode
	slot.target = expected
	var ok := slot.finish("label")
	check(ok==(mode!="lost") and slot.hits==int(mode!="normal"),"retry "+mode)
	check(slot._read(path)==expected and not FileAccess.file_exists(path+".tmp"),"published "+mode)
	if mode=="mirror":
		check(slot._read(path+".bak")==before and slot._read(path+".receipt")==expected,"protected receipt")
		put(path,{"schema":1})
	slot = restart(path,expected,mode)
	if mode=="mirror":
		check(slot.recovered and slot.repair() and slot._read(path)==expected,"recover receipt")
	else:
		check(slot._read(path+".bak")==expected,"mirror after reload")
	check(not slot.finish("label") and slot._read(path)==expected,"single finish")
	return slot.profile

func replay(done: Dictionary) -> void:
	var slot := fixture(done)
	var duplicate := Morning.new().start()
	duplicate.attempt_id = done.chapters.label.page.key.split(":")[1]
	check(not slot.save_chapter("label",duplicate),"cannot reuse page id")
	check(slot.save_chapter("label",Morning.new().start()),"repeat")
	check(slot.profile.chapters.label.page==done.chapters.label.page,"keep previous page")
	check(slot.save_chapter("label",{}),"reset")
	slot = restart(slot._path,slot.profile,"reset")
	check(slot.profile.chapters==done.chapters and slot._read(slot._path+".bak")==slot.profile,"reset keeps diary")

func invalid_pages(done: Dictionary) -> void:
	check_bad_page(done, "label")
	var mismatch := done.duplicate(true)
	mismatch.chapters.label.page.result = TEXT.copy if done.chapters.label.page.route=="turn" else TEXT.turn
	check(not Profile.validate(mismatch),"wrong result for route")

func _initialize() -> void:
	var base := Fixtures.completed(3)
	check(not fixture(base).save_chapter("label",Morning.new().start()),"locked without chapter 4")
	var previous := Fixtures.completed(4)
	var turn := submission(prepare(previous,["narrow","call","wide","turn"]),"turn","lost")
	invalid_pages(turn)
	replay(turn)
	var copy := submission(prepare(turn,["narrow","copy","call"]),"copy","mirror")
	invalid_pages(copy)
	check(copy.chapters.label.page!=turn.chapters.label.page,"replaced diary")
	for id in ["cold_kitchen","pear_dessert","carrot","spoon"]:
		check(copy.chapters[id]==previous.chapters[id],"preserved "+id)
	# На широкой полке надпись дублируют после замечания наставника.
	var done := submission(prepare(previous, ["wide", "call", "copy"]), "copy", "normal")
	check(done.chapters.spoon == previous.chapters.spoon, "Сохранилась запись о соусе")
	print("Morning save failures ", failures)
	quit(1 if failures else 0)
