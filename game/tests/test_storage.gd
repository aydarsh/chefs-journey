extends "res://tests/save_support.gd"

# Faults are injected at the intended boundary, not inferred from a UI step.
class StorageFault extends Save:
	var deny := ""
	var hits := 0

	func reject(stage: String) -> bool:
		if deny==stage and not stage.is_empty():
			hits += 1
			return true
		return false

	func _read(path: String) -> Dictionary:
		if path==_path and reject("read"):
			return _invalid("unavailable")
		return super._read(path)

	func _copy(source: String, dest: String, expected: Dictionary) -> bool:
		if dest==_path+".bak":
			if reject("mirror") or (operation=="reset" and reject(operation)):
				return false
		return super._copy(source,dest,expected)

	func _publish(next: Dictionary) -> bool:
		if reject("publish") or (operation in ["leave","select"] and reject(operation)):
			return false
		return super._publish(next)

func corrupt_cases(dir: String, valid: Dictionary) -> void:
	for reason in ["selected","other","unknown","version","oversize","read","both"]:
		var path := dir.path_join(reason)
		var invalid := valid.duplicate(true)
		put(path+".bak",valid)
		match reason:
			"selected": invalid.chapters.pear_dessert.attempt.position = [190.0,432.0]
			"other": invalid.chapters.cold_kitchen.attempt.position = [190.0,432.0]
			"unknown": invalid.schema = 99
			"version": invalid.chapters.pear_dessert.task_version = 99
			"oversize": invalid.padding = "z".repeat(65536)
			"both":
				invalid.chapters.pear_dessert.attempt.position = [190.0,432.0]
				put(path+".bak",invalid)
		put(path,invalid)
		var bad := FileAccess.get_sha256(path)
		var backup := FileAccess.get_sha256(path+".bak")
		var slot := StorageFault.new(path)
		slot.deny = reason
		var result := slot.load_profile()
		if reason in ["selected","other"]:
			check(slot.recovered and not result.is_empty() and slot.profile==valid,"T21-18 recover whole copy "+reason)
			check(FileAccess.get_sha256(path+".corrupt")==bad,"T21-18 archive exact bytes "+reason)
			check(not slot.save_chapter("pear_dessert",invalid.chapters.pear_dessert.attempt) if reason=="selected" else not slot.save(result.merged({"position":[190,432]},true)),"T21-18 do not rotate invalid state")
		else:
			var expected: String = {"unknown":"unsupported","version":"unsupported","read":"unavailable","oversize":"oversize","both":"corrupt"}[reason]
			check(result.is_empty() and slot.unreadable and slot.problem==expected,"T21-19/20 "+reason)
			check(not slot.save(Rules.new().state),"T21-19/20 block overwrite "+reason)
		check(FileAccess.get_sha256(path)==bad and FileAccess.get_sha256(path+".bak")==backup,"source retained "+reason)

func two_attempts(dir: String) -> void:
	var path := dir.path_join("pair")
	var slot := StorageFault.new(path)
	var second := preload("res://chapters/02-pear/rules.gd").new()
	var first := Rules.new()
	var orders := second.start()
	check(slot.save(first.state) and not slot.save_chapter("pear_dessert",orders),"locked")
	path = dir.path_join("replay-two")
	slot = StorageFault.new(path)
	check(first.restore(Rules._completion("older",12,true)),"seed old page")
	check(slot.save(first.state) and slot.load_profile()==first.state,"first page")
	check(slot.save_chapter("pear_dessert",orders),"T21-45 enter chapter 2")
	orders = second.candidate(orders,"accept")
	check(slot.save_chapter("pear_dessert",orders),"T21-45 accept pear")
	check(slot.load_profile()==first.state and slot.profile.revision>first.state.revision,"complete still restores")
	first.new_attempt("new")
	check(first.state.revision==14,"new replay advances local revision")
	for action in ["mentor","a","open","close","shelf","move_dill","grab"]:
		check(first.apply(action,"new",first.state.revision),"replay "+action)
	check(slot.save(first.state) and slot.select_chapter("pear_dessert"),"T21-45 save two attempts")
	var original := slot.profile.duplicate(true)
	for reason in ["leave","select","reset"]:
		slot.operation = reason
		slot.deny = reason
		slot.hits = 0
		var ok := false
		match reason:
			"leave": ok = slot.save_chapter("pear_dessert",orders)
			"select": ok = slot.select_chapter("cold_kitchen")
			"reset":
				var next := Rules.new()
				check(next.restore(first.state),"prepare reset")
				next.abandon(true)
				ok = slot.save(next.state)
		check(not ok and slot.hits==1 and slot.load_profile()==first.state and slot.profile==original,"T21-15/44 "+reason)
	slot = StorageFault.new(path)
	check(slot.load_profile()==first.state and slot.chapter_attempt("pear_dessert")==orders,"T21-15 reload after save before scene")
	for chapter in ["pear_dessert","cold_kitchen","pear_dessert"]:
		check(slot.select_chapter(chapter) and slot.load_profile()==first.state and slot.chapter_attempt("pear_dessert")==orders and slot.profile.chapters==original.chapters,"T21-45 preserve both "+chapter)
	corrupt_cases(dir,slot.profile)
	var fixture := second.candidate(orders,"mash_0")
	check(slot.save_chapter("pear_dessert",fixture) and slot.load_profile()==first.state and slot.chapter_attempt("pear_dessert").mashed==1,"restore marks")
	first.abandon(true)
	slot.operation="reset"
	check(slot.save(first.state) and slot.load_profile()==first.state and slot.chapter_attempt("pear_dessert")==fixture,"T21-43 reset first only")
	check(slot.save_chapter("pear_dessert",{}) and slot.load_profile()==first.state and slot.chapter_attempt("pear_dessert").is_empty(),"reset second only")

func mirror_cases(dir: String) -> void:
	var path := dir.path_join("reset-order")
	var first := Rules.new()
	first.new_attempt("resume")
	var slot := Save.new(path)
	check(slot.save(first.state),"seed reset-order")
	var primary := slot.profile.duplicate(true)
	var prior := first.state
	first.abandon(true)
	var reset := slot.candidate_one(first.state)
	put(path+".bak",reset)
	put(path+".tmp",reset)
	check(slot.load_profile()==prior and slot._read(path+".bak")==primary,"interrupted reset preserves primary")
	put(path+".bak",reset)
	put(path+".tmp",reset)
	DirAccess.remove_absolute(path)
	check(slot.load_profile().is_empty() and slot.unreadable,"cannot infer reset outcome from staged backup alone")

func _initialize() -> void:
	var dir := "user://profile-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_absolute(dir)
	two_attempts(dir)
	mirror_cases(dir)
	print("Storage failures ",failures)
	quit(1 if failures else 0)
