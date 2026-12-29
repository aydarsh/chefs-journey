extends SceneTree

const Save = preload("res://platform/local_save.gd")
const Rules = preload("res://chapters/01-carrot/attempt.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func put(path: String, data: PackedByteArray) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_buffer(data)
	file.close()

func _initialize() -> void:
	var dir := "user://archive-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(dir)!=OK:
		quit(1)
		return
	var path := dir.path_join("profile.json")
	var archive := path+".corrupt"
	var store := Save.new(path)
	var game := Rules.new()
	check(store.load_profile().is_empty() and not store.unreadable,"new profile")
	check(store.save(game.state),"initial")
	var original := game.state
	var backup := FileAccess.get_sha256(path+".bak")
	DirAccess.remove_absolute(path)
	check(store.load_profile()==original and store.recovered and not FileAccess.file_exists(archive),"missing primary")
	var bad := PackedByteArray([0,1,2,3])
	put(path,bad)
	check(store.load_profile()==original and store.recovered,"recovered")
	check(FileAccess.file_exists(archive) and FileAccess.get_file_as_bytes(archive)==bad,"byte copy")
	check(store.load_profile()==original and DirAccess.get_files_at(dir).size()==3,"no duplicate")
	game.new_attempt()
	check(store.save(game.state) and store.load_profile()==game.state and not store.recovered,"commit")
	check(FileAccess.get_sha256(path+".bak")==backup,"good backup")
	var other := "broken".to_utf8_buffer()
	put(path,other)
	var second := archive+"."+FileAccess.get_sha256(path)
	check(not store.save(original),"do not commit on top of a different revision")
	store = Save.new(path)
	check(store.save(original),"direct save without loading")
	check(store.load_profile()==original,"new revision has the same chapter projection")
	backup = FileAccess.get_sha256(path+".bak")
	check(FileAccess.file_exists(second) and FileAccess.get_file_as_bytes(second)==other,"second archive")
	check(FileAccess.file_exists(archive) and FileAccess.get_file_as_bytes(archive)==bad,"first retained")
	put(path,PackedByteArray())
	DirAccess.make_dir_absolute(archive+"."+FileAccess.get_sha256(path))
	check(store.load_profile()==original and store.recovered,"backup readable despite archive error")
	check(not store.save(game.state),"no overwrite on failure")
	check(FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).is_empty() and FileAccess.get_sha256(path+".bak")==backup,"both slots intact")
	DirAccess.remove_absolute(archive+"."+FileAccess.get_sha256(path))
	check(store.save(game.state),"retry after failure")
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	print("Archive failures: ",failures)
	quit(failures)
