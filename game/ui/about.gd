extends RefCounted

const Notices = preload("res://licenses/notices.gd")
const ICON = preload("res://assets/launcher/main.png")
enum Page { CLOSED, ABOUT, LICENSES, TEXT }
var page := Page.CLOSED
var visible: bool:
	get: return page != Page.CLOSED
var section := 0
var reader: RichTextLabel
var dragging := false
var last_y := 0.0

func act(h, action: String) -> void:
	dragging = false
	if action == "back" and visible:
		page -= 1
		if reader:
			reader.hide()
			reader.text = ""
	elif not h.zones.has(action):
		return
	elif action == "about":
		page = Page.ABOUT
	elif action == "licenses":
		page = Page.LICENSES
	elif action.begins_with("license_"):
		section = int(action.trim_prefix("license_"))
		page = Page.TEXT
		if not reader:
			reader = RichTextLabel.new()
			reader.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			reader.add_theme_color_override("default_color",h.INK)
			h.add_child(reader)
		reader.show()
		reader.text = Notices.text(section)
		reader.get_v_scroll_bar().value = 0
	else:
		return
	h.chapter_list.cancel()
	h.show_state(h.state,h.modal,h.walking,h.hint,h.backup)

func input_event(h, event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		act(h,"back")
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if touch:
		if event.index != 0:
			return
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		if OS.get_name()=="Android" or event.device==InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
			return # Native wheel scrolling in RichTextLabel.
	else:
		return
	var p: Vector2 = (event.position-h.position)/h.scale
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if dragging:
			reader.get_v_scroll_bar().value += (last_y-p.y)/reader.scale.y
			last_y = p.y
		return
	dragging = false
	if event.pressed and not event.canceled:
		if page == Page.TEXT and reader.get_global_rect().has_point(event.position):
			dragging = true
			last_y = p.y
		else:
			act(h,h.hit(p))

func draw(h) -> void:
	var w: float = h.size.x
	var height: float = h.size.y
	var title: String = "Об игре" if page == Page.ABOUT else "Лицензии"
	if page == Page.TEXT:
		title = Notices.TITLES[section]
	h.Menu.tint(h,h.Menu.MINT)
	h.button("back","←",Rect2(10,10,52,52),h.INK)
	h.words(title,Rect2(66,0,w-132,76),h.INK,16 if page == Page.TEXT else 20)
	if page == Page.TEXT:
		h.box(Rect2(10,78,w-20,height-94),h.WHITE)
		if h.measuring:
			reader.position = Vector2(22,92)
			# Shape at screen resolution, just like the other HUD text.
			reader.scale = Vector2.ONE/h.scale.x
			reader.size = Vector2(w-44,height-122)*h.scale.x
			var px := ceili(16*h.factor*h.scale.x)
			if px != reader.get_theme_font_size("normal_font_size"):
				reader.add_theme_font_size_override("normal_font_size",px)
	elif page == Page.LICENSES:
		var y := (height-216)*0.5
		for i in Notices.TITLES.size():
			h.button("license_%d" % i,Notices.TITLES[i],Rect2(22,y+i*72,w-44,58))
	else:
		var y := maxf(76,(height-402)*0.5)
		h.box(Rect2(16,y,w-32,320),h.WHITE)
		if not h.measuring:
			h.draw_texture_rect(ICON,Rect2((w-124)*0.5,y+22,124,124),false)
		h.words(ProjectSettings.get_setting("application/config/name"),Rect2(24,y+150,w-48,60),h.INK,24)
		h.words("Версия "+ProjectSettings.get_setting("application/config/version"),Rect2(24,y+206,w-48,40),h.TEAL)
		h.words("Создано на Godot Engine",Rect2(24,y+246,w-48,62))
		h.button("licenses","Лицензии",Rect2(22,y+342,w-44,58))
