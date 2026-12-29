extends RefCounted

static func metrics(viewport_size: Vector2) -> Dictionary:
	var density := 1.0
	var factor := 1.0
	var safe := Rect2(Vector2.ZERO,viewport_size)
	if OS.get_name()=="Android":
		var runtime = Engine.get_singleton("AndroidRuntime")
		if runtime:
			var resources = runtime.getActivity().getResources()
			density = resources.getDisplayMetrics().density
			factor = resources.getConfiguration().fontScale
		else:
			density = DisplayServer.screen_get_dpi()/160.0
		var area := Rect2(DisplayServer.get_display_safe_area())
		if area.has_area():
			safe = safe.intersection(area)
	return {"area":safe,"density":density,"font":factor}
