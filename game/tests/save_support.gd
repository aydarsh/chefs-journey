extends SceneTree

const Save = preload("res://platform/local_save.gd")
const Rules = preload("res://chapters/01-carrot/attempt.gd")
const Profile = preload("res://core/profile.gd")
const Fixtures = preload("res://tests/chapter_fixtures.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func put(path: String, data: Dictionary) -> void:
	var payload := JSON.stringify(data, "", true, true)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload":payload, "checksum":payload.sha256_text()}))
	file.close()

class Fault extends Save:
	var fault := ""
	var hits := 0
	var target := {}

	func _publish(next: Dictionary) -> bool:
		if fault=="deny":
			hits += 1
			return false
		var ok := super._publish(next)
		if ok and fault=="lost":
			hits += 1
			return false
		return ok

	func _mirror(expected: Dictionary) -> bool:
		if fault=="mirror" and expected==target:
			hits += 1
			problem = "mirror"
			return false
		return super._mirror(expected)

func restart(path: String, expected: Dictionary, label: String) -> Fault:
	var slot := Fault.new(path)
	slot.load_profile()
	check(not slot.unreadable and slot.profile==expected,label+" full snapshot")
	return slot

# Сцены третьей и четвёртой глав используют одинаковые отказы при сдаче.
const Game = preload("res://main.tscn")

class Slot extends Fault:
	var reads := 0
	var block_read := false

	func _publish(next: Dictionary) -> bool:
		if fault=="before":
			hits += 1
			unreadable = true
			return false
		return super._publish(next)

	func load_profile() -> Dictionary:
		reads += 1
		if block_read:
			return _fail("unavailable")
		return super.load_profile()

func slot_for(data: Dictionary) -> Slot:
	var slot := Slot.new("user://delivery-"+Crypto.new().generate_random_bytes(12).hex_encode()+".json")
	put(slot._path,data)
	put(slot._path+".bak",data)
	return slot

func launch(slot: Slot):
	var h = Game.instantiate()
	h.store = slot
	root.add_child(h)
	h.layout(Vector2(360,800),1.3)
	return h

func visit(h, dest: String) -> void:
	h.walk(Vector2.ZERO,dest)
	h._process(10)
	h._process(1)
	h._process(1)
	check(not h.motion.moving and h.zoom_left==0 and h.router.arrival.is_empty(),"arrived once "+dest)

func reopen(h, prior: Dictionary, label: String) -> Slot:
	var slot: Slot = h.store
	var reader := Slot.new(slot._path)
	reader.load_profile()
	check(reader.profile==slot.profile and not reader.recovered and not reader.unreadable,label+" full reload")
	check(reader._read(slot._path+".bak")==prior and not FileAccess.file_exists(slot._path+".tmp"),label+" backup and temp")
	return reader

func check_bad_page(profile: Dictionary, chapter: String) -> void:
	for field in ["result", "key", "route", "task", "task_version", "extra"]:
		var bad := profile.duplicate(true)
		var record: Dictionary = bad.chapters[chapter]
		record.page[field] = "unknown"
		if field == "key":
			record.last_operation = "unknown"
		check(not Profile.validate(bad), chapter + " — повреждённое поле " + field)

func check_receipt(slot: Slot, chapter: String, before: Dictionary, goal: Dictionary) -> void:
	check(slot._read(slot._path+".bak") == before and slot._read(slot._path+".receipt") == goal, "Резервная запись")
	var other := before.duplicate(true)
	other.chapters[chapter].attempt.revision += 1
	check(not slot._matches_submission(other, goal), "Чужая попытка")

func check_repair(slot: Slot, goal: Dictionary) -> void:
	put(slot._path, {"schema":1})
	var restored := restart(slot._path, goal, "Восстановление")
	check(restored.recovered and restored.repair() and restored._read(slot._path) == goal, "Восстановление основной копии")
