extends RefCounted

const Rules = preload("res://chapters/01-carrot/attempt.gd")
const Profile = preload("res://core/profile.gd")
const MAX_BYTES := 65536
var recovered := false
var unreadable := false
var problem := ""
var profile: Dictionary = {}
var operation := ""
var _path: String
var _read_problem := ""

func _init(path: String = "user://progress.json") -> void:
	_path = path

func _fail(reason: String) -> Dictionary:
	unreadable = true
	problem = reason
	return {}

func _invalid(reason: String) -> Dictionary:
	_read_problem = reason
	return {}

func _read(path: String) -> Dictionary:
	_read_problem = ""
	if not FileAccess.file_exists(path):
		return _invalid("unavailable" if DirAccess.dir_exists_absolute(path) else "missing")
	var file := FileAccess.open(path,FileAccess.READ)
	if not file:
		return _invalid("unavailable")
	var length := file.get_length()
	if length>MAX_BYTES:
		return _invalid("oversize")
	var raw := file.get_buffer(length)
	if raw.size()!=length:
		return _invalid("unavailable")
	var json := JSON.new()
	if json.parse(raw.get_string_from_utf8())!=OK or not json.data is Dictionary:
		return _invalid("corrupt")
	var payload: Variant = json.data.get("payload")
	if not payload is String or json.data.get("checksum") not in [payload.sha256_text()]:
		return _invalid("corrupt")
	if json.parse(payload)!=OK or not json.data is Dictionary:
		return _invalid("corrupt")
	var data: Dictionary = json.data
	if not Profile.valid_revision(data.get("schema")):
		return _invalid("corrupt")
	if data.schema!=Profile.SCHEMA:
		return _invalid("unsupported")
	if data.get("chapters") is Dictionary:
		for chapter in data.chapters.values():
			if chapter is Dictionary and _incompatible_content(chapter):
				return _invalid("unsupported")
	return data if Profile.validate(data) else _invalid("corrupt")

func _incompatible_content(chapter: Dictionary) -> bool:
	if chapter.get("task_version",1) not in [1,1.0]:
		return true
	for field in ["attempt","page"]:
		if chapter.get(field) is Dictionary and chapter[field].get("task_version",1) not in [1,1.0]:
			return true
	return false

func _copy(source: String, dest: String, expected: Dictionary) -> bool:
	var temp := dest+".repair.tmp" if dest==_path else dest+".tmp"
	if DirAccess.copy_absolute(source,temp)!=OK or _read(temp)!=expected:
		return false
	return DirAccess.rename_absolute(temp,dest)==OK

func _mirror(expected: Dictionary) -> bool:
	if _copy(_path,_path+".bak",expected):
		return true
	problem = "mirror"
	return false

# Only an already published submission may produce a receipt. A staged
# profile or an interrupted reset must never unlock the next chapter.
func _protect_submission(done: Dictionary) -> bool:
	var receipt := _path+".receipt"
	if _mirror(done):
		if FileAccess.file_exists(receipt):
			DirAccess.remove_absolute(receipt)
		return true
	if _read(receipt)==done or _copy(_path,receipt,done):
		return true
	_fail("unavailable")
	return false

func _matches_submission(previous: Dictionary, receipt: Dictionary) -> bool:
	if previous.is_empty() or receipt.is_empty():
		return false
	var id: String = receipt.selected_chapter_id
	if id!=Profile.FIRST:
		return Profile.delivery(previous,id)==receipt
	var state := Profile.project(previous.chapters[Profile.FIRST])
	if state.get("step")!="handoff":
		return false
	var game := Rules.new()
	if not game.restore(state) or not game.apply("submit",state.attempt_id,state.revision):
		return false
	return Profile.with_first(previous,game.state)==receipt

func _can_submit(disk: Dictionary) -> bool:
	if disk.chapters[Profile.FIRST].attempt.get("step")=="handoff":
		return true
	for id in Profile.MODELS:
		if Profile.MODELS[id].ready(disk.chapters[id].attempt):
			return true
	return false

func load_profile() -> Dictionary:
	recovered = false
	unreadable = false
	problem = ""
	var disk := _read(_path)
	if disk.is_empty():
		var primary_error := _read_problem
		if primary_error not in ["missing","corrupt"]:
			return _fail(primary_error)
		disk = _read(_path+".bak")
		if disk.is_empty():
			if primary_error=="missing" and _read_problem=="missing":
				profile = {}
				return {}
			return _fail(_read_problem if _read_problem!="missing" else primary_error)
		# Reset publishes the backup first. If the identical uncommitted
		# temporary file is still present, that backup alone is inconclusive.
		var staged := _read(_path+".tmp")
		if staged==disk or (staged.is_empty() and _read_problem!="missing"):
			return _fail("unavailable")
		recovered = true
		if not _archive_primary():
			problem = "archive"
		var receipt := _read(_path+".receipt")
		if _matches_submission(disk,receipt):
			if problem=="archive" or not _copy(_path+".receipt",_path,receipt):
				return _fail("unavailable")
			disk = receipt
		elif receipt.is_empty() and _read_problem!="missing" and _can_submit(disk):
			return _fail("unavailable")
	profile = disk
	if not recovered and not _check_backup():
		return {}
	return Profile.project(profile.chapters[Profile.FIRST])

func _check_backup() -> bool:
	var backup := _read(_path+".bak")
	if backup.is_empty():
		if _read_problem not in ["missing","corrupt"]:
			problem = "mirror"
			return true
	elif backup.revision>profile.revision:
		# A reset publishes the backup first. Never replay an interrupted reset.
		if _read(_path+".tmp")!=backup:
			_fail("unavailable")
			return false
		_mirror(profile)
		return true
	# Keep the previous revision unless it lacks a confirmed page.
	for id in Profile.CHAPTERS:
		var key: String = profile.chapters[id].last_operation
		if key!="" and (backup.is_empty() or key!=backup.chapters[id].last_operation):
			return _protect_submission(profile)
	return true

func candidate_one(data: Dictionary) -> Dictionary:
	return Profile.with_first(profile,data)

func select_chapter(id: String) -> bool:
	if not _prepare():
		return false
	return _commit(Profile.select(profile,id),false,false)

func chapter_attempt(id: String) -> Dictionary:
	if profile.is_empty() or id not in Profile.MODELS:
		return {}
	return profile.chapters[id].attempt.duplicate(true)

func candidate_chapter(id: String, data: Dictionary) -> Dictionary:
	return Profile.with_attempt(profile,id,data)

func save_chapter(id: String, data: Dictionary) -> bool:
	if not _prepare():
		return false
	var next := candidate_chapter(id,data)
	return not next.is_empty() and _commit(next,data.is_empty(),false)

func candidate_finish(id: String) -> Dictionary:
	return Profile.delivery(profile,id)

func finish(id: String) -> bool:
	if not _prepare():
		return false
	var next := candidate_finish(id)
	return not next.is_empty() and _commit(next,false,true)

# A temporary file may offer a retry, but cannot confirm the delivery.
func refused_delivery(id: String) -> Dictionary:
	if unreadable or recovered:
		return {}
	var next := candidate_finish(id)
	return next if not next.is_empty() and next==_read(_path+".tmp") else {}

func save(data: Dictionary) -> bool:
	if not _prepare():
		return false
	var next := candidate_one(data)
	if next.is_empty():
		return false
	var reset: bool = operation=="reset" or (operation=="" and data.step=="intro")
	return _commit(next,reset,data.step=="complete")

func _prepare() -> bool:
	if unreadable:
		return false
	if profile.is_empty() and (FileAccess.file_exists(_path) or FileAccess.file_exists(_path+".bak")):
		load_profile()
	return not unreadable

func _stage(next: Dictionary) -> bool:
	var payload := JSON.stringify(next,"",true,true)
	var bytes := JSON.stringify({"payload":payload,"checksum":payload.sha256_text()}).to_utf8_buffer()
	if bytes.size()>MAX_BYTES:
		return false
	var temp := _path+".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(bytes)
	file.flush()
	var error := file.get_error()
	file.close()
	return error==OK and _read(temp)==next

func _publish(next: Dictionary) -> bool:
	if DirAccess.rename_absolute(_path+".tmp",_path)!=OK:
		return false
	if _read(_path)!=next:
		unreadable = true
		problem = "unavailable"
		return false
	profile = next
	recovered = false
	problem = ""
	return true

# Repair only the precise backup loaded by this instance. Never authorize a
# rollback from an inaccessible or unsupported primary.
func repair() -> bool:
	if profile.is_empty() or not recovered or unreadable:
		return false
	var primary := _read(_path)
	if primary==profile:
		recovered = false
		return true
	if _read_problem not in ["missing","corrupt"] or not _archive_primary():
		return false
	if _read(_path+".bak")!=profile or not _copy(_path+".bak",_path,profile) or _read(_path)!=profile:
		return false
	recovered = false
	problem = ""
	return true

func _commit(next: Dictionary, reset: bool, mirror: bool) -> bool:
	if not Profile.validate(next):
		return false
	var primary := _read(_path)
	if primary.is_empty():
		if _read_problem not in ["missing","corrupt"] or not _archive_primary():
			return false
		var backup := _read(_path+".bak")
		if backup.is_empty():
			if _read_problem!="missing" or not profile.is_empty():
				return false
		else:
			if backup!=profile or not _copy(_path+".bak",_path,backup):
				return false
			primary = backup
	if primary!=profile:
		return false
	var prior := _read(_path+".bak")
	if _read_problem in ["oversize","unavailable","unsupported"]:
		return false
	if not prior.is_empty() and prior.revision>profile.revision:
		if _read(_path+".tmp")!=prior or not _mirror(primary):
			return false
	if not _stage(next):
		return false
	if reset:
		if not _copy(_path+".tmp",_path+".bak",next):
			return false
	elif not primary.is_empty() and prior!=primary and not _mirror(primary):
		return false
	if not _publish(next):
		if reset and not primary.is_empty() and _read(_path)==primary:
			_mirror(primary)
		return false
	if mirror:
		return _protect_submission(next)
	return true

# Called only for a missing or invalid primary. A temporary copy cannot
# shadow the profile, the backup, or an earlier diagnostic archive.
func _archive_primary() -> bool:
	if not FileAccess.file_exists(_path):
		return true
	var digest := FileAccess.get_sha256(_path)
	if digest.is_empty():
		return false
	var archive := _path + ".corrupt"
	if FileAccess.file_exists(archive):
		if FileAccess.get_sha256(archive) == digest:
			return true
		archive += "." + digest
		if FileAccess.file_exists(archive):
			return FileAccess.get_sha256(archive) == digest
	if DirAccess.dir_exists_absolute(archive):
		return false
	var temp := _path + ".corrupt.tmp"
	if DirAccess.copy_absolute(_path, temp) != OK or FileAccess.get_sha256(temp) != digest:
		return false
	return DirAccess.rename_absolute(temp, archive) == OK
