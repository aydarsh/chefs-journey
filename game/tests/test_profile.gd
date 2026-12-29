extends "res://tests/save_support.gd"

const IDS := Fixtures.CHAPTERS

func verify_access(data: Dictionary, completed: int) -> void:
	check(Profile.validate(data),"valid profile after "+str(completed))
	check(data.schema==Profile.SCHEMA and data.chapters.size()==5,"one schema, five chapters")
	for i in IDS.size():
		var id: String = IDS[i]
		var chapter: Dictionary = data.chapters[id]
		check(chapter.page.is_empty()==(i>=completed),"page "+id)
		check(chapter.attempt.is_empty(),"idle "+id)
		check(Profile.select(data,id).is_empty()==(i>completed),"access "+id)
		var missing := data.duplicate(true)
		missing.chapters.erase(id)
		check(not Profile.validate(missing),"mandatory chapter "+id)
	var extra := data.duplicate(true)
	extra.chapters.unknown = data.chapters.label
	check(not Profile.validate(extra) and Profile.select(data,"unknown").is_empty(),"unknown chapter")

func play_all(slot: Save) -> void:
	var game := Rules.new()
	check(slot.save(game.state),"initial save")
	verify_access(slot.profile,0)
	for i in Fixtures.MODELS.size():
		var locked: Dictionary = Fixtures.MODELS[i].new().start()
		check(not slot.save_chapter(IDS[i+1],locked),"locked before first page")
	game = Fixtures.handoff("first")
	check(slot.save(game.state),"ready to submit")
	check(not slot.select_chapter("pear_dessert"),"no unlock before first submission")
	check(game.apply("submit","first",game.state.revision) and slot.save(game.state),"first submission")
	verify_access(slot.profile,1)
	for i in Fixtures.MODELS.size():
		var id: String = IDS[i+1]
		var model = Fixtures.MODELS[i]
		var before := slot.profile.duplicate(true)
		var attempt: Dictionary = model.new().start()
		check(slot.save_chapter(id,attempt),"start "+id)
		for key in Fixtures.PATHS[i].split(" "):
			check(not slot.finish(id),"no early finish "+key)
			attempt = model.candidate(attempt,key)
			check(slot.save_chapter(id,attempt),"checkpoint "+id+" "+key)
		var revision: int = slot.profile.revision
		check(slot.finish(id) and not slot.finish(id),"one finish "+id)
		check(slot.profile.revision==revision+1,"one revision "+id)
		var current: Dictionary = slot.profile.chapters[id]
		check(current.page.key==current.last_operation and current.page.task==attempt.task,"one matching page "+id)
		for other in IDS:
			if other!=id:
				check(before.chapters[other]==slot.profile.chapters[other],"unchanged "+other)
		var reader := Save.new(slot._path)
		reader.load_profile()
		check(reader.profile==slot.profile,"reload "+id)
		verify_access(reader.profile,i+2)

func simultaneous_replays(slot: Save) -> void:
	var done := slot.profile.duplicate(true)
	var first := Rules.new()
	check(first.restore(slot.load_profile()),"restore first page")
	first.new_attempt("repeat")
	first.begin_first(true)
	check(slot.save(first.state) and first.state.branch!="","repeat assignment")
	for i in Fixtures.MODELS.size():
		var id: String = IDS[i+1]
		var attempt: Dictionary = Fixtures.MODELS[i].new().start()
		check(slot.save_chapter(id,attempt),"replay "+id)
	var saved := slot.profile.duplicate(true)
	check(FileAccess.get_file_as_bytes(slot._path).size()<Save.MAX_BYTES,"five attempts and pages fit")
	for id in ["spoon","pear_dessert","label","cold_kitchen","carrot"]:
		check(slot.select_chapter(id),"switch "+id)
		check(slot.load_profile()==first.state and slot.profile.chapters==saved.chapters,"preserve attempts "+id)
		var record: Dictionary = slot.profile.chapters[id]
		check(not record.attempt.is_empty() and record.page==done.chapters[id].page,"preserve diary "+id)
	for i in range(1,IDS.size()):
		var id: String = IDS[i]
		var before := slot.profile.duplicate(true)
		check(slot.save_chapter(id,{}),"reset "+id)
		for other in IDS:
			var prior: Dictionary = done.chapters[other] if other==id else before.chapters[other]
			check(slot.profile.chapters[other]==prior,"reset preserved "+other)
	first.abandon(true)
	check(slot.save(first.state) and slot.load_profile()==first.state,"reset first")
	verify_access(slot.profile,5)

func _initialize() -> void:
	var slot := Save.new("user://profile-%d.json"%Time.get_ticks_usec())
	play_all(slot)
	if not failures:
		simultaneous_replays(slot)
	print("Five chapters failures ",failures)
	quit(1 if failures else 0)
