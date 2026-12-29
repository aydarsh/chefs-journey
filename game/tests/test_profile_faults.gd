extends "res://tests/ui_support.gd"

const First = preload("res://chapters/01-carrot/attempt.gd")
const Size := Vector2(360,800)

class Fault extends Storage:
	var deny_publish := false
	func _publish(next: Dictionary) -> bool:
		if deny_publish:
			return false
		return super._publish(next)
	var deny_mirror := false
	var deny_temp := false
	var deny_repair_once := false
	var hits := 0

	func _copy(source: String, dest: String, expected: Dictionary) -> bool:
		if deny_repair_once and source==_path+".bak" and dest==_path:
			deny_repair_once = false
			hits += 1
			return false
		# Distinguish the final mirror from the rotation before publication.
		if deny_mirror and dest==_path+".bak" and expected==profile and not profile.chapters.cold_kitchen.page.is_empty():
			hits += 1
			return false
		return super._copy(source,dest,expected)

	func _read(path: String) -> Dictionary:
		if deny_temp and path==_path+".tmp":
			hits += 1
			return _invalid("unavailable")
		return super._read(path)

func put(path: String, data: Dictionary) -> void:
	var payload := JSON.stringify(data,"",true,true)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload":payload,"checksum":payload.sha256_text()}))
	file.close()

func mirror(path: String, id: String) -> void:
	var first := Fixtures.handoff(id)
	var slot := Fault.new(path)
	check(slot.save(first.state),"seed handoff")
	slot.deny_mirror = true
	check(first.apply("submit",id,first.state.revision) and slot.save(first.state),"publish submission")
	var done := slot.profile.duplicate(true)
	if id=="F1b":
		var other := path+"-unpublished"
		var aborted := Fault.new(other)
		var original := slot._read(path+".bak")
		var handoff := Storage.Profile.project(original.chapters.cold_kitchen)
		check(aborted.save(handoff),"seed unconfirmed")
		aborted.deny_publish = true
		check(not aborted.save(first.state) and not FileAccess.file_exists(other+".receipt"),"no receipt before publication")
		put(other,{"schema":1})
		aborted = Fault.new(other)
		check(aborted.load_profile()==handoff,"unpublished attempt stays at handoff")
		var foreign := First.new()
		foreign.restore(handoff)
		foreign.state.attempt_id="other"
		check(not slot._matches_submission(Storage.Profile.initial(foreign.state),done),"ignore foreign receipt")
	var stale := slot._read(path+".bak")
	check(slot.hits==1 and slot.problem=="mirror" and stale.chapters.cold_kitchen.page.is_empty(),"exact final mirror fault")
	if id=="F1b":
		slot = Fault.new(path)
		slot.deny_mirror = true
		var warning := boot(slot,Size)
		check(slot.hits==1 and slot.problem=="mirror" and warning.hud.modal=="warning" and warning.hud.zones.has("ack"),"F1b warning after repeated repair fault")
		check(slot._read(path)==done and slot._read(path+".bak")==stale,"F1b preserve both copies")
		warning.free()
	else:
		slot = Fault.new(path)
		check(slot.load_profile()==first.state and slot.problem=="" and slot._read(path+".bak")==done,id+" repair before damage")
	put(path,{"schema":1})
	slot = Fault.new(path)
	var app := boot(slot,Size)
	check(app.hud.modal=="recovered","recovery notification")
	press(app,"tasks")
	check(slot.profile==done and app.rules.state==first.state and app.rules.state.diary.size()==1,id+" one confirmed page")
	check(app.hud.zones.has("dessert") and app.hud.zones.has("diary"),id+" chapter 2 and diary visible")
	if app.hud.zones.has("dessert"):
		press(app,"dessert")
		check(app.shared.active and slot.profile.chapters.cold_kitchen==done.chapters.cold_kitchen,id+" enter chapter 2 once")
	app.free()

func reset_fault(path: String) -> void:
	var first := First.new()
	first.new_attempt("resume")
	var slot := Fault.new(path)
	check(slot.save(first.state),"seed reset")
	first.abandon(true)
	var reset := slot.candidate_one(first.state)
	put(path+".tmp",reset)
	put(path+".bak",reset)
	DirAccess.remove_absolute(path)
	var digest := FileAccess.get_sha256(path+".bak")
	slot = Fault.new(path)
	slot.deny_temp = true
	var app := boot(slot,Size)
	var changed := slot.save(first.state)
	var intact := not FileAccess.file_exists(path) and FileAccess.get_sha256(path+".tmp")==digest and FileAccess.get_sha256(path+".bak")==digest
	check(slot.hits==1 and slot.unreadable and slot.problem=="unavailable" and not changed and intact,"F2 block uncertain reset without mutations")
	check(app.hud.modal=="damaged" and app.hud.zones.has("retry_read"),"F2 offer retry")
	app.free()
	slot = Fault.new(path)
	check(slot.load_profile().is_empty() and slot.unreadable,"F2 readable staged copy still ambiguous")

func missing_position(path: String) -> void:
	var first := First.new()
	check(first.restore(First._completion("original",12,true)),"seed page")
	first.new_attempt("next")
	for action in ["mentor","a","open","close"]:
		check(first.apply(action,"next",first.state.revision),"seed "+action)
	first.move_to(Vector2(230,680),-1)
	var slot := Fault.new(path)
	check(slot.save(first.state) and slot.save_chapter("pear_dessert",preload("res://chapters/02-pear/rules.gd").new().start()),"two attempts")
	var valid := slot.profile.duplicate(true)
	var invalid := valid.duplicate(true)
	invalid.chapters.cold_kitchen.attempt.erase("position")
	put(path+".bak",valid)
	put(path,invalid)
	var digest := FileAccess.get_sha256(path)
	var probe := invalid.duplicate(true)
	check(not Storage.Profile.validate(probe) and probe==invalid,"F3 reject before mutating")
	slot = Fault.new(path)
	var app := boot(slot,Size)
	var archived := FileAccess.file_exists(path+".corrupt") and FileAccess.get_sha256(path+".corrupt")==digest
	check(slot.recovered and slot.profile==valid and archived and FileAccess.get_sha256(path)==digest,"F3 raw bytes and whole backup")
	check(app.hud.modal=="recovered" and app.motion.position==Vector2(230,680),"F3 restored real position")
	app.free()

func interrupted_repair(path: String) -> void:
	var first := Fixtures.handoff("repair")
	var slot := Fault.new(path)
	check(slot.save(first.state) and first.apply("submit","repair",first.state.revision) and slot.save(first.state),"F4 submit")
	var done := slot.profile.duplicate(true)
	check(slot._read(path+".bak")==done and not FileAccess.file_exists(path+".receipt"),"F4 confirmed backup only")
	check(DirAccess.remove_absolute(path)==OK,"F4 missing primary")
	slot = Fault.new(path)
	slot.deny_repair_once = true
	var app := boot(slot,Size)
	check(app.hud.modal=="recovered","F4 loaded backup")
	press(app,"tasks")
	if app.hud.zones.has("dessert"):
		press(app,"dessert")
	check(slot.hits==1 and not app.verifying and app.shared.operation=="","F4 no pending operation during repair")
	check(not FileAccess.file_exists(path) and slot._read(path+".bak")==done,"F4 preserve backup")
	check(app.hud.zones.has("retry_read"),"F4 offer another read")
	if app.hud.zones.has("retry_read"):
		press(app,"retry_read")
		press(app,"tasks")
		check(not slot.recovered and slot._read(path)==done,"F4 restore exact primary before chapter selection")
		press(app,"dessert")
		check(app.shared.active and slot.profile.revision==done.revision+1 and slot.profile.chapters.cold_kitchen==done.chapters.cold_kitchen,"F4 one start with original diary")
	app.free()

func run() -> void:
	var dir := "user://profile-faults-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_absolute(dir)
	for id in ["F1","F1b"]:
		mirror(dir.path_join(id),id)
	reset_fault(dir.path_join("reset"))
	missing_position(dir.path_join("position"))
	interrupted_repair(dir.path_join("repair"))
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	print("Profile fault failures=",failures)
	quit(failures)
