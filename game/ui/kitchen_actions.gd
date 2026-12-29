extends RefCounted

static func draw(h) -> void:
	var w: float = h.size.x
	var accepted: bool = h.state.stage!="intro"
	var y: float = h.size.y*.92
	h.button("exit","×",Rect2(w-62,10,52,52),h.INK)
	if accepted:
		h.button("note","Задание" if h.state.get("task")=="morning" else "Записка",Rect2(w-132,y-29,120,58))
	var bar := Rect2(12,y-31,w-(152 if accepted else 24),62)
	if h.walking:
		h.button("stop","Стоп",bar,h.INK)
	else:
		h.box(bar,h.PAPER if accepted else h.WHITE,20)
		var next := "Поговори с наставником" if not accepted else "Коснись стола"
		if h.state.get("task")=="morning" and h.state.stage in ["parcel","shelf","blocked","found"]:
			next = "Коснись холодильника"
		h.words(h.hint if h.hint!="" else next,bar.grow_individual(-4,0,-4,0))
