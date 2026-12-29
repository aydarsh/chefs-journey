extends "res://tests/ui_support.gd"

const First = preload("res://chapters/01-carrot/attempt.gd")
const Size := Vector2(360,800)

class SwitchFault extends Storage:
	var deny := false
	var calls := 0
	var writes := 0
	var before_publish := false
	var lose_ack := false
	var deny_read := false
	func _read(file: String) -> Dictionary:
		if file==_path and deny_read:
			return _invalid("unavailable")
		return super._read(file)
	func _publish(next: Dictionary) -> bool:
		if before_publish:
			before_publish = false
			deny_read = true
			_fail("unavailable")
			return false
		if lose_ack:
			lose_ack = false
			deny_read = true
		return super._publish(next)
	func save_chapter(id: String, data: Dictionary) -> bool:
		writes += 1
		if deny:
			calls += 1
			return false
		return super.save_chapter(id,data)

func arrive_two(app: Control, target: String) -> void:
	app.walk(Vector2.ZERO,target)
	app._process(10)
	app._process(1)
	app._process(1)
	check(not app.motion.moving,"arrive "+target)

func run() -> void:
	var slot := SwitchFault.new("user://switch-"+str(randi())+".json")
	var first := First.new()
	check(first.restore(First._completion("original",12,true)),"completed")
	first.new_attempt()
	for cmd in ["mentor","a","open","close","shelf","move_dill","grab"]:
		check(first.apply(cmd,first.state.attempt_id,first.state.revision),"setup "+cmd)
	check(first.state.collection==["carrot"] and slot.save(first.state),"repeat with carrot")
	var app = boot(slot,Size)
	var prior := slot.profile.duplicate(true)
	slot.deny = true
	press(app,"dessert")
	check(app.modal=="error" and not app.shared.active and slot.profile==prior and slot.calls==1,"cannot start")
	press(app,"back")
	slot.deny = false
	press(app,"dessert")
	arrive_two(app,"mentor")
	press(app,"accept")
	arrive_two(app,"table")
	var piece: Vector2 = app.hud.art_zones.mash_0.get_center()
	finger(app,piece,true)
	finger(app,piece,false)
	app._process(1)
	check(slot.chapter_attempt("pear_dessert").mashed==1,"progress at table")
	app.act("back")
	var accepted: Dictionary = app.shared.rules.state.duplicate(true)
	var stamp: Array = app.router.token(accepted,app.motion.route_id)
	press(app,"exit")
	await process_frame
	await process_frame
	slot.deny = true
	press(app,"leave")
	check(app.modal=="error" and app.shared.active and slot.calls==2,"failed switch stays")
	slot.deny = false
	press(app,"retry")
	check_controls(app.hud,["dessert","continue","diary"])
	var committed_profile := slot.profile.duplicate(true)
	press(app,"diary")
	check(app.modal=="old_diary" and not app.hud.zones.has("replay"),"read only")
	press(app,"back")
	check(slot.profile==committed_profile,"read does not write")
	app.free()
	app = boot(slot,Size)
	check_controls(app.hud,["dessert","continue","diary"])
	for id in ["dessert","continue","dessert"]:
		press(app,id)
		check(app.shared.active==(id=="dessert"),"selected scene")
		check(slot.load_profile()==first.state and slot.chapter_attempt("pear_dessert")==accepted,"both attempts preserved")
		if id=="dessert":
			check(app.router.token(app.shared.rules.state,app.motion.route_id)!=stamp,"old event invalid")
			app.router.arrival = stamp
			check(not app.router.consume(app.shared.rules.state,app.motion.route_id),"reject stale event")
			check(app.shared.rules.state==accepted,"pear checkpoint")
		else:
			check(app.rules.state.collection==["carrot"],"carrot")
		app.act("exit")
		app.act("leave")
	press(app,"dessert")
	app.act("exit")
	slot.lose_ack = true
	app.act("leave")
	verify_unknown(app,slot)
	check(slot.chapter_attempt("pear_dessert")==accepted,"switch retained both attempts")
	press(app,"dessert")
	app.act("exit")
	app.act("reset")
	app.act("stay")
	check(app.modal=="exit" and slot.chapter_attempt("pear_dessert")==accepted,"cancel reset")
	app.act("reset")
	slot.before_publish = true
	app.act("leave")
	verify_unknown(app,slot,false)
	check(slot.chapter_attempt("pear_dessert")==accepted,"reset not published, retain attempt")
	app.act("back")
	check(app.modal=="reset" and app.shared.active,"return to pending reset")
	slot.lose_ack = true
	app.act("leave")
	verify_unknown(app,slot)
	check(slot.chapter_attempt("pear_dessert").is_empty() and slot.load_profile()==first.state,"only chapter 2 reset")
	app.free()
	print("Chapter switch failures ", failures)
	quit(failures)

func verify_unknown(app: Control, slot: SwitchFault, published := true) -> void:
	var writes := slot.writes
	check(slot.unreadable and app.hud.zones.keys()==["retry"],"unknown has only verify")
	app.act("back")
	check(slot.unreadable and app.modal=="error","back cannot dismiss")
	app.act("retry")
	check(slot.unreadable and app.hud.zones.keys()==["retry"],"still unknown")
	slot.deny_read = false
	app.act("retry")
	check(not slot.unreadable and slot.writes==writes and not app.verifying,"verify without resubmitting")

	check(app.modal==("continue" if published else "error"),"verified outcome")
