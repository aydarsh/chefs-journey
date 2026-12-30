extends RefCounted

const TITLES := ["Godot Engine", "Компоненты Godot", "Android"]

const CREDITS := """Игра создана на Godot Engine.
https://godotengine.org/license/

Логотип Godot Engine на заставке
© 2017 Andrea Calabró, CC BY 4.0
https://godotengine.org/press/
https://creativecommons.org/licenses/by/4.0/

Шрифт Open Sans
© 2020 The Open Sans Project Authors, SIL OFL 1.1

Игра использует FreeType.
Portions of this software are copyright © 1996–2026 The FreeType Project (https://freetype.org). All rights reserved.

Godot Engine · MIT
"""

static func text(index: int) -> String:
	match index:
		0:
			return CREDITS + "\n" + Engine.get_license_text()
		1:
			return components()
		2:
			return FileAccess.get_file_as_string("res://licenses/android.txt")
	return ""

static func components() -> String:
	# Keep the notices in sync with the shipped engine, including its font licenses.
	var lines := PackedStringArray(["Реестр компонентов Godot. Он также включает инструменты редактора."])
	for component in Engine.get_copyright_info():
		lines.append("\n" + component.name)
		for part in component.parts:
			lines.append("Files: " + ", ".join(part.files))
			for owner in part.copyright:
				lines.append("Copyright: " + owner)
			lines.append("License: " + part.license)
	var licenses := Engine.get_license_info()
	for key in licenses:
		lines.append("\n" + key + "\n")
		lines.append(licenses[key])
	# Godot 4.8 returns these UTF-8 characters as Latin-1 in some notices.
	return "\n".join(lines).replace("Â©", "©").replace("Ã³", "ó")
