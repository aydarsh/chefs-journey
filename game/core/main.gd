extends "res://core/game_root.gd"

# The board graphic sits above the table edge. Leave enough room for the hat.
const BENCH := Vector2(194,620)
const ZOOM_TIME := 0.48
const TURN_TIME := 0.60
var first := preload("res://chapters/01-carrot/play.gd").new()
var music := preload("res://audio/music_director.gd").new()
var pear_play := preload("res://chapters/02-pear/play.gd").new()
var zoom_left := 0.0

func _ready() -> void:
	add_child(music)
	room.size = Kitchen.ART
	motion.service_bench = BENCH
	hud.set_meta("pear_play",pear_play)
	hud.set_meta("when_play",third.play)
	hud.set_meta("trace_play",finale.trace_play)
	hud.morning.play = finale.morning_play
	super._ready()

func refresh() -> void:
	var session := current_session()
	room.shared = session!=null and session.active
	room.live = not room.shared
	room.finale = finale.rules.state if finale.active and not finale.reading else {}
	room.has_tray = room.live and not rules.state.tray.is_empty()
	room.collected = rules.state.collection if room.live else []
	room.at_board = not motion.moving and motion.position.distance_to(BENCH)<1.0 and not room.has_load()
	room.queue_redraw()
	hud.live = room.live
	hud.sound_on = music.enabled
	super.refresh()
	if music.is_node_ready():
		var cue: String = {"morning_table":"work","morning_shelf":"work",
			"morning_note":"note","morning_done":"done","morning_diary":"diary",
			"trace_table":"work","trace_note":"note","trace_done":"done","trace_diary":"diary",
			"when_table":"work","when_note":"note","when_done":"done","when_diary":"diary",
			"pear_table":"table","pear_note":"note","pear_done":"done","pear_diary":"diary"}.get(hud.modal,hud.modal)
		music.follow(hud.state.get("step",""),cue,hud.state.get("chapter",""))
	room.tick(0.0,kitchen_data(),true)

func kitchen_data() -> Dictionary:
	if room.live:
		return rules.state
	var session := current_session()
	return {} if session.reading else session.rules.state

func layout(dp: Vector2, factor: float) -> void:
	first.cancel()
	finale.trace_play.cancel()
	finale.cancel_morning(self)
	third.play.cancel()
	pear_play.cancel(hud)
	super.layout(dp,factor)

func _notification(what: int) -> void:
	if is_node_ready() and what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		first.cancel()
		room.mentor_turn = -1.0
		third.play.cancel()
		finale.trace_play.cancel()
		if finale.morning_play.busy():
			finale.cancel_morning(self)
			refresh()
		pear_play.cancel(hud)
		if zoom_left>0:
			restore_camera()
			refresh()
	# Godot dispatches the inherited notification too.

func _input(event: InputEvent) -> void:
	if hud.about.visible:
		hud.about.input_event(hud,event)
		return
	if room.mentor_turn>=0:
		if event.is_action_pressed("ui_cancel"):
			act("back")
		return
	if zoom_left>0:
		return
	if hud.live and first.input_event(self,event):
		return
	if shared.active and pear_play.input_event(self,event):
		return
	if third.active and third.play.read(self,event):
		return
	if finale.active and finale.trace_play.read(self,event):
		return
	super._input(event)

func _process(delta: float) -> void:
	if room.mentor_turn>=0:
		if modal!="" or hud.modal!="" or not room.live or rules.state.step!="kitchen" or rules.state.tray.is_empty():
			room.mentor_turn = -1.0
		else:
			room.mentor_turn += delta/TURN_TIME
			if room.mentor_turn<1:
				return
			room.mentor_turn = -1.0
			if transition("call_mentor"):
				persist()
				refresh()
			return
	if shared.active:
		pear_play.tick(self,delta)
	elif room.live:
		hud.slicing.advance(hud,delta)
	elif third.active:
		third.play.advance(self,delta)
	elif finale.active:
		finale.tick(self,delta)
	var data := kitchen_data()
	room.tick(delta,data,hud.modal!="" or data.get("step")!="kitchen")
	if zoom_left==0 and motion.at_station() and not room.has_load():
		room.at_board = true
		room.queue_redraw()
		hud.hide()
		zoom_left = ZOOM_TIME
	if zoom_left>0:
		zoom_left = maxf(0,zoom_left-delta)
		var t := smoothstep(0.08,ZOOM_TIME,ZOOM_TIME-zoom_left)
		var normal := hud.scale*hud.size/Kitchen.ART
		room.scale = normal*(1.0+0.48*t)
		room.position = hud.position+(normal-room.scale)*Vector2(195,458)
		if zoom_left==0:
			restore_camera()
			if motion.at_station():
				super._process(delta)
		return
	super._process(delta)

func restore_camera() -> void:
	zoom_left = 0.0
	room.position = hud.position
	room.scale = hud.scale*hud.size/Kitchen.ART
	hud.show()

func act(action: String) -> void:
	if hud.about.visible or action=="about":
		hud.about.act(hud,action)
		return
	if room.mentor_turn>=0:
		if action in ["back","stop","exit"]:
			room.mentor_turn = -1.0
		return
	if zoom_left>0:
		if action in ["back","stop","exit"]:
			restore_camera()
			if motion.at_station():
				super.act("stop")
			refresh()
		return
	if action=="music" and hud.zones.has(action):
		music.toggle()
		refresh()
		return
	if hud.live and first.handle(self,action):
		return
	if hud.live and hud.modal=="" and modal=="":
		if rules.state.step=="note":
			if hud.sample>=0:
				if action=="back":
					hud.sample = -1
					refresh()
				return
			if action.begins_with("sample:") and hud.zones.has(action):
				hud.sample = hud.Board.IDS.find(action.trim_prefix("sample:"))
				refresh()
				return
	super.act(action)
