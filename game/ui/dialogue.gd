extends RefCounted

const Load := preload("res://ui/props.gd")
const MENTOR := preload("res://characters/sprites/talk_mentor.png")
const STUDENT := preload("res://characters/sprites/talk_student.png")
const ART := Color("f1faf6")

static func backdrop(h, title: String, back := true) -> void:
	if not h.measuring:
		h.draw_rect(Rect2(Vector2.ZERO,h.size),ART)
	if back:
		h.button("back","←",Rect2(10,10,52,52),h.INK)
	h.words(title,Rect2(66,4,h.size.x-132,64),h.TEAL,17)

static func pair(h, frame: Rect2) -> void:
	var mentor := Load.fit(Rect2(frame.position,frame.size*Vector2(.53,1)),MENTOR.get_size())
	var student := Load.fit(Rect2(frame.position,frame.size*Vector2(.39,1)),STUDENT.get_size())
	var gap := frame.size.x*.05
	mentor.position = Vector2(frame.get_center().x-(mentor.size.x+student.size.x+gap)*.5,frame.end.y-mentor.size.y)
	student.position = Vector2(mentor.end.x+gap,frame.end.y-student.size.y)
	h.draw_texture_rect(MENTOR,mentor,false)
	h.draw_texture_rect(STUDENT,student,false)
