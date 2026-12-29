# Глава 1. В конце файла перечислены 12 способов собрать овощи и сдать поднос.
extends SceneTree

const Rules := preload("res://chapters/01-carrot/attempt.gd")
const Profile := preload("res://core/profile.gd")
const ANSWERS := {"onion":"shape_rings","carrot":"shape_rounds","potato":"shape_wedges"}
var failures := 0
var paths := 0
var scenario := ""

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(scenario + " — " + label)

func apply(r, key: String, expect := true) -> void:
	var before: Dictionary = r.state.duplicate(true)
	var changed: bool = r.apply(key,before.attempt_id,before.revision)
	check(changed==expect,"action "+key+" step "+before.step)
	if changed:
		check(r.state.revision==before.revision+1,"one revision "+key)
		check(not r.apply(key,before.attempt_id,before.revision),"stale "+key)
		check(Rules.new().restore(r.state),"valid "+key)
	else:
		check(r.state==before,"atomic "+key)

func visit(r, key: String) -> void:
	apply(r,key)
	apply(r,"back")

func find_hint(r, hint: String, read_note_first: bool) -> void:
	apply(r,"shelf",false)
	apply(r,"table",false)
	visit(r,"colleague")
	apply(r,"mentor")
	apply(r,"b")
	visit(r,"colleague")
	apply(r,"colleague")
	apply(r,"check_together",false)
	apply(r,"back")
	apply(r,"fridge")
	apply(r,"inspect_fridge",false)
	check(not r.state.hinted,"visits alone are not help")
	apply(r,"open_drawer")
	apply(r,"open_drawer",false)
	check(not r.state.hinted and r.state.first.get("fridge_stage")=="empty","empty drawer alone")
	if hint=="fridge" or read_note_first:
		apply(r,"inspect_fridge")
		apply(r,"inspect_fridge",false)
		check(r.state.first.hint=="fridge","read transfer note")
	apply(r,"back")
	if hint=="colleague":
		apply(r,"colleague")
		apply(r,"check_together")
		check(r.state.drawer_open and r.state.step=="shelf" and r.state.collection.is_empty(),"help only reveals")
		apply(r,"check_together",false)
		apply(r,"release_dill")
		apply(r,"back")
		apply(r,"fridge")
		apply(r,"inspect_fridge",not read_note_first)
		apply(r,"back")
	check(r.state.first.hint==hint,"help outranks note")

func collect(r, search: PackedStringArray, hint: String) -> void:
	for id in search:
		if id=="potato":
			apply(r,"table")
			apply(r,"take_potato",false)
			apply(r,"drawer")
			apply(r,"take_potato")
			apply(r,"drawer",false)
		else:
			apply(r,"shelf")
			if id=="carrot":
				apply(r,"grab",false)
				var earlier: Array = r.state.collection.duplicate()
				apply(r,"release_dill",false)
				apply(r,"move_dill")
				apply(r,"release_dill")
				check(not r.state.drawer_open and r.state.collection==earlier,"release keeps onions")
				apply(r,"grab",false)
				apply(r,"move_dill")
				apply(r,"move_dill",false)
				check(r.state.drawer_open and r.state.collection==earlier,"reveal alone")
				apply(r,"grab")
				apply(r,"release_dill",false)
				apply(r,"grab",false)
			else:
				apply(r,"take_onion")
				apply(r,"take_onion",false)
		apply(r,"board",false)
		apply(r,"back")
	apply(r,"fridge")
	apply(r,"inspect_fridge",hint=="")
	apply(r,"back")
	apply(r,"colleague")
	apply(r,"check_together",false)
	apply(r,"back")
	check(r.state.first.hint==hint,"frozen at grab")
	apply(r,"call_mentor")
	visit(r,"help_onion")
	apply(r,"table")
	check(r.state.first.placed==(search[-1]=="potato"),"auto-place")
	apply(r,"place",search[-1]!="potato")
	for id in search:
		apply(r,"board",false)
		apply(r,"unload_"+id)
		apply(r,"unload_"+id,false)
	apply(r,"board")

func prepare(r, cuts: PackedStringArray) -> void:
	for id in cuts:
		apply(r,"take_tray",false)
		apply(r,"pick_"+id)
		var other := "potato" if id!="potato" else "carrot"
		apply(r,ANSWERS[other])
		apply(r,"cut",false)
		apply(r,ANSWERS[id])
		apply(r,"change_shape")
		apply(r,"cut",false)
		apply(r,ANSWERS[id])
		apply(r,"cut")
		apply(r,"cut",false)
		apply(r,"bowl_"+other)
		check(r.state.first.wrong and r.state.active==id,"wrong bowl")
		apply(r,"bowl_"+id)
		apply(r,"bowl_"+id,false)
		apply(r,"pick_"+id,false)

func deliver(r, target: String, hint: String) -> void:
	apply(r,"back")
	apply(r,"mentor")
	apply(r,"submit",false)
	apply(r,"back")
	apply(r,"table")
	apply(r,"take_tray")
	apply(r,target)
	apply(r,"submit")
	var pages: Dictionary = r.state.diary
	var clue: String = {"":"кончик","colleague":"мойки","fridge":"холодильника"}[hint]
	check(pages.size()==1 and clue in pages.cold_kitchen,"confirmed clue "+hint)
	check(Profile.project(Profile.entry(r.state))==r.state,"profile round trip")
	r.new_attempt("next")
	r.begin_first(true)
	check(r.state.diary==pages and r.state.collection.is_empty() and r.state.first.hint=="","preserved page")
	r.abandon(true)
	check(Profile.project(Profile.entry(r.state)).diary==pages,"abandon preserves page")
	paths += 1

func play(search: String, cuts: String, hint: String, target: String, note_first := false) -> void:
	scenario = "%s → %s (%s, %s)" % [search, cuts, hint, target]
	var r := Rules.new()
	r.new_attempt("first")
	find_hint(r, hint, note_first)
	collect(r, search.split(" "), hint)
	prepare(r, cuts.split(" "))
	deliver(r, target, hint)

func invalid_save() -> void:
	scenario = "Повреждённая попытка"
	var r := Rules.new()
	r.new_attempt("invalid")
	check(r.state.first.fridge_stage=="unseen","start without hint")
	for invalid in ["drawer","hint","unloaded","shape","wrong","placed"]:
		var broken := r.state.duplicate(true)
		broken.first[invalid] = 1.0
		check(not Rules.new().restore(broken),"reject "+invalid)
	for stage in ["unknown",0,null,true,["note"]]:
		var broken := r.state.duplicate(true)
		broken.first.fridge_stage = stage
		check(not Rules.new().restore(broken),"reject invalid stage "+str(stage))
	var extra := r.state.duplicate(true)
	extra.first.other = "empty"
	check(not Rules.new().restore(extra),"reject unexpected key")

func _initialize() -> void:
	# Сбор, нарезка, источник подсказки, способ сдачи.
	# Самостоятельно. Картофель последним ставит корзину на стол автоматически.
	play("onion carrot potato", "onion carrot potato", "", "mentor")
	play("carrot onion potato", "potato onion carrot", "", "call_mentor")
	play("potato onion carrot", "carrot potato onion", "", "mentor")
	play("potato carrot onion", "onion potato carrot", "", "call_mentor")

	# Записка в холодильнике. Морковь берут в начале, середине или конце.
	play("carrot potato onion", "carrot onion potato", "fridge", "mentor")
	play("onion carrot potato", "potato carrot onion", "fridge", "call_mentor")
	play("onion potato carrot", "potato onion carrot", "fridge", "mentor")
	play("potato onion carrot", "onion carrot potato", "fridge", "call_mentor")

	# Помощь сотрудницы важнее записки при обоих порядках чтения.
	play("carrot onion potato", "onion potato carrot", "colleague", "mentor", true)
	play("onion potato carrot", "carrot potato onion", "colleague", "call_mentor")
	play("potato carrot onion", "potato carrot onion", "colleague", "mentor", true)
	play("carrot potato onion", "carrot onion potato", "colleague", "call_mentor")
	invalid_save()
	print("First chapter paths ", paths, " failures ", failures)
	quit(failures)
