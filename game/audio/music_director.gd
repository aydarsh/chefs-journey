extends Node

# The five approved, mastered recordings. Two voices share the same music
# setting and trade gain, including when a dialog interrupts a transition.
const FILES := {
	"welcome": preload("res://audio/welcome.mp3"),
	"room": preload("res://audio/kitchen.mp3"),
	"menu": preload("res://audio/menu.mp3"),
	"diary": preload("res://audio/diary.mp3"),
	"work": preload("res://audio/work.mp3"),
}
const SETTINGS := "user://sound.cfg"
var enabled := true
var current := ""
var quiet := false
var voices: Array[AudioStreamPlayer] = []
var active := 0
var gain := [0.0,0.0]
var suspended := false

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS)==OK:
		enabled = cfg.get_value("sound","music",true)==true
	for i in 2:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -80
		add_child(voice)
		voices.append(voice)

func toggle() -> void:
	enabled = not enabled
	var cfg := ConfigFile.new()
	cfg.set_value("sound","music",enabled)
	if cfg.save(SETTINGS)!=OK:
		push_warning("Не удалось сохранить настройку музыки")

func follow(step: String, panel: String, chapter: String) -> void:
	var cue := "room"
	if panel in ["continue","tasks"]:
		cue = "menu"
	elif panel in ["diary","old_diary","page","done","result","complete"] or step=="complete":
		cue = "diary"
	elif panel in ["exit","reset","warning","damaged","error","submit_error","note","recovered"] and current!="":
		cue = current
	elif step=="intro" and chapter=="cold_kitchen":
		cue = "welcome"
	elif step=="board" or panel in ["board","work"] or (chapter=="pear_dessert" and panel=="table"):
		cue = "work"
	quiet = step in ["question","answer","colleague","handoff","note"] or panel not in ["","tasks","continue","diary","old_diary","page","board","table","work"]
	if cue==current:
		return
	current = cue
	active = 1-active
	var voice := voices[active]
	if voice.stream!=FILES[cue]:
		gain[active] = 0.0
		voice.volume_db = -80
		voice.stream = FILES[cue]
		voice.stream.loop = true
	if not voice.playing and DisplayServer.get_name()!="headless":
		voice.play()
	voice.stream_paused = suspended

func _process(delta: float) -> void:
	if suspended or current.is_empty():
		return
	for i in 2:
		var voice := voices[i]
		var target := (0.25 if quiet else 0.58) if enabled and i==active else 0.0
		gain[i] = move_toward(gain[i],target,delta*(0.85 if enabled else 3.0))
		voice.volume_db = linear_to_db(maxf(0.0001,gain[i]))
		if gain[i]==0 and i!=active and voice.playing:
			voice.stop()
		if i==active:
			voice.stream_paused = not enabled and gain[i]==0

func _notification(what: int) -> void:
	if what not in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN]:
		return
	suspended = what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]
	for voice in voices:
		voice.stream_paused = suspended or not enabled

func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null
