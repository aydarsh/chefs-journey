extends "res://tests/ui_support.gd"

const State = preload("res://chapters/01-carrot/attempt.gd")
const SIZE := Vector2(360, 800)

class ReadFault extends "res://platform/local_save.gd":
	var fail_read := false
	var armed := true

	func save(data: Dictionary) -> bool:
		var ok := super.save(data)
		if armed and ok and data.step == "complete":
			armed = false
			fail_read = true
		return ok

	func load_profile() -> Dictionary:
		if fail_read:
			fail_read = false
			unreadable = true
			return {}
		return super.load_profile()

class ResetFault extends "res://platform/local_save.gd":
	var deny_backup_read := false
	var deny_primary_swap := false

	func _read(path: String) -> Dictionary:
		if deny_backup_read and path == _path + ".bak":
			return {}
		var data := super._read(path)
		if deny_primary_swap and path == _path + ".bak.tmp" and data.get("chapters",{}).get("cold_kitchen",{}).get("idle",{}).get("step") == "intro":
			deny_primary_swap = false
			DirAccess.rename_absolute(_path + ".tmp", _path + ".held")
		return data

class BrokenBackup extends "res://platform/local_save.gd":
	var armed := true

	func _read(path: String) -> Dictionary:
		var data := super._read(path)
		if armed and path.ends_with(".bak.tmp") and data.get("chapters",{}).get("cold_kitchen",{}).get("idle",{}).get("step") == "intro":
			armed = false
			DirAccess.rename_absolute(path, path + ".held")
		return data

func put(path: String, data: Dictionary, corrupt := false) -> void:
	var payload := JSON.stringify(data, "", true, true)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload":payload, "checksum":"0".repeat(64) if corrupt else payload.sha256_text()}))
	file.close()

func handoff(path: String, backup_only: bool, cancel_backup := false) -> Dictionary:
	var game := Fixtures.handoff("submit")
	var slot := ReadFault.new(path)
	check(slot.save(game.state),"write")
	var app = boot(slot,SIZE)
	press(app,"continue")
	var before := slot.profile.duplicate(true)
	press(app,"submit")
	var disk := slot.load_profile()
	var complete := slot.profile.duplicate(true)
	check(disk.step=="complete" and app.modal=="submit_error","fault applied")
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	slot.fail_read = true
	app.act("back")
	check(app.modal=="submit_error" and app.pending==disk,"unresolved handoff protected")
	if backup_only:
		check(slot._read(path+".bak")==complete,"completed mirror")
		put(path,complete,true)
		app.act("cancel_submit" if cancel_backup else "retry")
	else:
		put(path+".bak",before)
		put(path,complete,true)
		app.act("cancel_submit")
		check(app.modal=="submit_error" and app.pending==disk,"stale backup cannot authorize cancel")
		put(path,complete)
		put(path+".bak",complete)
		app.act("cancel_submit")
	check(app.rules.state==disk and app.modal=="","reconcile committed page")
	app.act("back")
	app.free()
	var restart = boot(Storage.new(path),SIZE)
	check(restart.rules.state==disk and restart.modal=="tasks" and disk.diary.size()==1,"cold diary")
	restart.free()
	return disk

func run() -> void:
	var prefix := "user://persistence-%d-%d-" % [OS.get_process_id(),Time.get_ticks_usec()]
	var completed := handoff(prefix+"cancel",false)
	handoff(prefix+"retry",true)
	handoff(prefix+"cancel-mirror",true,true)
	var other := State.new()
	check(other.restore(completed),"restore result")
	other.new_attempt()
	var invalid := other.state.duplicate(true)
	invalid.position = [194.0,435.0]
	var slot := Storage.new(prefix+"furniture")
	check(slot.save(completed) and not slot.save(invalid),"reject invalid pose")
	put(slot._path,Storage.Profile.initial(invalid))
	var bad := FileAccess.get_sha256(slot._path)
	var app = boot(slot,SIZE)
	check(app.modal=="recovered" and app.rules.state==completed,"recover valid diary")
	check(FileAccess.get_sha256(slot._path+".corrupt")==bad,"archive pose")
	app.free()
	var reset := BrokenBackup.new(prefix+"reset")
	check(reset.save(other.state) and reset.save(other.state),"prior attempt")
	put(reset._path,other.state,true)
	bad = FileAccess.get_sha256(reset._path)
	check(reset.load_profile()==other.state and reset.recovered,"checksum")
	check(FileAccess.get_sha256(reset._path+".corrupt")==bad,"checksum archive")
	var before := other.state
	other.abandon(true)
	check(not reset.save(other.state) and not reset.armed,"backup swap fault")
	check(reset.load_profile()==before and reset._read(reset._path+".bak")==reset.profile,"failed exit retains attempt")
	check(reset.save(other.state) and reset.load_profile()==other.state,"retry reset")
	put(reset._path,before,true)
	check(reset.load_profile()==other.state and reset.recovered and other.state.diary.size()==1,"no resurrection")
	var flaky := ResetFault.new(prefix+"flaky")
	check(flaky.save(before) and flaky.save(before),"flaky setup")
	put(flaky._path,before,true)
	check(flaky.load_profile()==before and flaky.recovered,"flaky recovery")
	flaky.deny_backup_read = true
	check(not flaky.save(other.state),"unreadable reserve must survive")
	flaky.deny_backup_read = false
	check(flaky.load_profile()==before and flaky.recovered,"prior reserve retained")
	flaky.deny_primary_swap = true
	check(not flaky.save(other.state) and not flaky.deny_primary_swap,"failed primary swap")
	check(flaky.load_profile()==before and flaky._read(flaky._path+".bak")==flaky.profile,"previous pair preserved")
	var walk := Storage.new(prefix+"redirect")
	check(walk.save(before),"initial")
	app = boot(walk,SIZE)
	press(app,"continue")
	app.walk(Vector2.ZERO,"mentor")
	app._process(0.35)
	var coord: Vector2 = app.motion.position
	var old_id: int = app.motion.route_id
	check(app.motion.moving and [coord.x,coord.y]!=before.position,"left spawn")
	app.walk(Vector2.ZERO,"shelf")
	check(app.motion.moving and app.motion.route_id!=old_id,"changed route")
	app.free()
	app = boot(walk,SIZE)
	press(app,"continue")
	app._process(10)
	check(app.motion.position==coord and not app.motion.moving and app.rules.state.step=="kitchen","cold redirect")
	app.free()
	print("Persistence failures: ",failures)
	quit(failures)
