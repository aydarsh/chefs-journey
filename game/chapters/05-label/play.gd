extends RefCounted

# A motion only illustrates an already saved change.
const DURATION := {"seal":.86,"label":1.15,"narrow":.9,"wide":.9,"turn":.86,
	"copy":.95}
var motion := ""
var progress := 1.0
var previous := ""

func committed(before: Dictionary, _after: Dictionary, action: String) -> void:
	cancel()
	if action in DURATION:
		previous = before.stage
		motion = action
		progress = 0.0

func busy() -> bool:
	return motion!=""

func cancel() -> void:
	motion = ""
	progress = 1.0
	previous = ""

func advance(h, delta: float) -> String:
	if not busy():
		return ""
	progress = minf(1,progress+delta/DURATION[motion])
	if progress<1:
		h.queue_redraw()
		return ""
	var completed := motion
	cancel()
	if completed!="label":
		h.show_state(h.state,h.modal,h.walking,h.hint,h.backup)
	return completed
