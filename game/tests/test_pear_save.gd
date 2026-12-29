# Глава 2. Возврат с полной ложкой, сохранение десерта и замена страницы при повторе.
extends SceneTree

const Save := preload("res://platform/local_save.gd")
const First := preload("res://chapters/01-carrot/attempt.gd")
const Profile := preload("res://core/profile.gd")
const Session := preload("res://chapters/02-pear/session.gd")
var failures := 0

class Slot extends Save:
	var fault := ""
	var hits := 0

	func _publish(next: Dictionary) -> bool:
		if fault=="deny":
			hits += 1
			fault = ""
			return false
		var ok := super._publish(next)
		if ok and fault in ["lost","unknown"]:
			hits += 1
			fault = "read" if fault=="unknown" else ""
			return false
		return ok

	func load_profile() -> Dictionary:
		if fault=="read":
			fault = ""
			return _fail("unavailable")
		return super.load_profile()

class Host:
	var store: Slot
	var motion := preload("res://core/motion_state.gd").new()
	var modal := "pear_table"
	var message := ""
	var failure_origin := ""
	var verifying := false
	var delivery_recovered := false
	func sync_position() -> void:
		motion.stop()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func round_trip(slot: Slot, backup: Dictionary, label: String) -> Slot:
	var reader := Slot.new(slot._path)
	check(reader._read(slot._path)==slot.profile,label+" primary")
	check(reader._read(slot._path+".bak")==backup,label+" backup")
	check(not FileAccess.file_exists(slot._path+".tmp"),label+" temporary")
	reader.load_profile()
	check(reader.profile==slot.profile and not reader.recovered and not reader.unreadable,label+" reload")
	return reader

func corrupt(path: String, data: Dictionary) -> void:
	var payload := JSON.stringify(data,"",true,true)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload":payload,"checksum":payload.sha256_text()}))
	file.close()

const Pear = preload("res://chapters/02-pear/rules.gd")
const TEXT := {
	"under":"Размял грушу ложкой. Спрятал пюре под яблоками в обеих мисках",
	"over":"Из одной груши сделал пюре и полил им обе порции яблок"
}

class PearSlot extends Slot:
	func _mirror(next: Dictionary) -> bool:
		if fault=="receipt" and next.chapters.pear_dessert.page.get("task")=="pear":
			hits += 1
			return false
		return super._mirror(next)

class Kitchen extends Host:
	var router := preload("res://core/chapter_router.gd").new()

	func enter() -> void:
		motion.stop()

	func entry_panel() -> String:
		return "tasks"

func seed_profile() -> PearSlot:
	var slot := PearSlot.new("user://pear-"+Crypto.new().generate_random_bytes(12).hex_encode()+".json")
	check(not slot.save_chapter("pear_dessert",Pear.new().start()),"locked")
	check(slot.save(First._completion("original",12,true)),"seed")
	return slot

func dessert(slot: Slot, route: String) -> void:
	var h := Kitchen.new()
	h.modal = "tasks"
	h.store = slot
	var session := Session.new()
	session.choose(h,"dessert")
	var s := slot.chapter_attempt("pear_dessert")
	check(s.task=="pear" and s.stage=="intro","pear from list")
	var page: Dictionary = slot.profile.chapters.pear_dessert.page
	var apples := ["apple_0","apple_1"]
	var puree := ["scoop","pour_1","scoop","pour_0"]
	var path := ["accept","mash_1","mash_3","mash_0","mash_2",route]
	path += (apples+puree if route=="over" else puree+apples)
	path.append("call")
	for key in path:
		h.modal = "pear_mentor" if key=="accept" else "pear_table"
		var old := slot.profile.duplicate(true)
		if key == "call":
			check(not slot.finish("pear_dessert"), "Нельзя завершить до пробы")
		session.act(h,key)
		s = Pear.candidate(s,key)
		check(slot.chapter_attempt("pear_dessert")==s and slot.profile.chapters.pear_dessert.page==page,"checkpoint "+key)
		# Уходим с полной ложкой, после первой порции и перед пробой.
		if key in ["scoop", "pour_1", "call"]:
			check(not slot.save_chapter("pear_dessert", old.chapters.pear_dessert.attempt), "Откат " + key)
			var reader := round_trip(slot, old, key)
			session = Session.new()
			session.active = true
			session.restore_attempt(reader.chapter_attempt("pear_dessert"))
			check(session.rules.state == s, "Возврат " + key)
	check(s.stage=="taste","explicit call")

func submit(slot: Slot, route: String, phase: String) -> void:
	var before := slot.profile.duplicate(true)
	var s := slot.chapter_attempt("pear_dessert")
	var h := Kitchen.new()
	h.store = slot
	h.modal = "pear_table"
	var session := Session.new()
	session.active = true
	session.restore_attempt(s)
	slot.fault = phase
	session.act(h,"taste")
	if phase=="deny":
		check(h.modal=="error" and not h.verifying and slot.profile==before,"no success before retry")
		check(slot._read(slot._path)==before and slot._read(slot._path+".bak")==before,"previous copies")
		check(slot._read(slot._path+".tmp")==session.expected,"only staged")
		var cold := Save.new(slot._path)
		cold.load_profile()
		check(cold.profile==before,"tmp cannot confirm submission")
		session.resolve(h,"retry")
	elif phase=="unknown":
		check(h.modal=="error" and h.verifying,"must verify")
		session.act(h,"leave")
		check(h.modal=="error","no exit while verifying")
		session.resolve(h,"retry")
	var result := slot.profile.duplicate(true)
	check(h.modal=="pear_done" and session.reading and session.operation=="","finish confirmed "+phase)
	check(slot.hits==int(phase!=""),"fault hit once "+phase)
	check(slot.chapter_attempt("pear_dessert").is_empty() and result.revision==before.revision+1,"one revision")
	var record: Dictionary = result.chapters.pear_dessert
	var key := "pear_dessert:%s:%d:deliver:%s"%[s.attempt_id,s.revision,route]
	check(record.last_operation==key and record.page.key==key and record.page.route==route,"exact key")
	check(record.page.task=="pear" and record.page.result==TEXT[route],"specific text")
	session.act(h,"taste")
	session.resolve(h,"retry")
	check(not slot.finish("pear_dessert") and result==slot.profile,"no duplicate")
	check(not Profile.select(result,"carrot").is_empty(),"chapter 3 unlocked")
	for id in before.chapters:
		if id!="pear_dessert":
			check(before.chapters[id]==result.chapters[id],"preserved "+id)
	session.act(h,"open_two")
	check(h.modal=="pear_diary" and session.view(h).result==TEXT[route],"diary")
	if phase=="receipt":
		check(slot._read(slot._path+".receipt")==result and slot._read(slot._path+".bak")==before,"fallback receipt")
		var other := before.duplicate(true)
		other.chapters.pear_dessert.attempt.revision += 1
		check(not slot._matches_submission(other,result),"receipt requires exact predecessor")
	else:
		round_trip(slot,result,phase)

func failure_case(route: String, phase: String) -> void:
	var slot := seed_profile()
	dessert(slot,route)
	submit(slot,route,phase)
	for field in ["key","result","route","extra","task","task_version"]:
		var invalid := slot.profile.duplicate(true)
		invalid.chapters.pear_dessert.page[field] = "unknown"
		check(not Profile.validate(invalid),"invalid page "+field)
		if field=="result":
			corrupt(slot._path,invalid)
	var cold := Save.new(slot._path)
	cold.load_profile()
	check(cold.recovered and cold.profile==slot.profile and cold.repair(),"repair from mirror or receipt "+phase)
	check(cold._read(slot._path)==slot.profile,"repaired primary")

func replay() -> void:
	var slot := seed_profile()
	dessert(slot,"under")
	submit(slot,"under","deny")
	var page: Dictionary = slot.profile.chapters.pear_dessert.page
	var h := Kitchen.new()
	h.store = slot
	h.modal = "tasks"
	var session := Session.new()
	session.choose(h,"dessert_page")
	session.act(h,"replay_two")
	check(slot.chapter_attempt("pear_dessert").stage=="intro" and slot.chapter_attempt("pear_dessert").task=="pear","replay")
	session.act(h,"exit")
	session.act(h,"reset")
	var before := slot.profile.duplicate(true)
	session.act(h,"stay")
	check(before==slot.profile,"cancel reset")
	session.act(h,"reset")
	session.act(h,"leave")
	check(slot.chapter_attempt("pear_dessert").is_empty() and slot.profile.chapters.pear_dessert.page==page,"reset preserves result")
	round_trip(slot,slot.profile,"reset")
	slot.hits = 0
	dessert(slot,"over")
	submit(slot,"over","")
	check(slot.profile.chapters.pear_dessert.page!=page,"new page replaces previous")

func _initialize() -> void:
	# Потеря ответа, ошибка повторного чтения и сбой резервной копии.
	# Обычную сдачу и отказ записи проверяет replay().
	failure_case("under", "lost")
	failure_case("over", "unknown")
	failure_case("under", "receipt")
	replay()
	print("Pear save failures ",failures)
	quit(failures)
