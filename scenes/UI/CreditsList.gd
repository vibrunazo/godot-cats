class_name CreditsList
extends VBoxContainer

## Who made what is in the game, and the licenses that have to come with it. docs/release_plan.md lists where each
## track and sound came from. The licenses of the engine are read from the engine itself, so they fit its version.

## Heading (a translation) and what stands below it.
const CREDITS: Array[Array] = [
	["credits_game", "vibrunazo"],
	["credits_music", "Happy Memories, Opening Theme, Pause Menu Theme \u2014 One Man Symphony\nonemansymphony.bandcamp.com, CC BY 4.0\n\nMall \u2014 Komiku, CC0\n\nDistance \u2014 Anno Domini Beats"],
	["credits_sounds", "Iwan \u201cqubodup\u201d Gabovitch, rubberduck and StarNinjas\nof OpenGameArt.org, CC0\n\nHappy Soul Music Library, CC0"],
	["credits_fonts", "Permanent Marker \u2014 Font Diner, Apache License 2.0\n\nMerienda \u2014 Eduardo Tunni, SIL Open Font License 1.1"],
]

@export var heading_font: Font
@export var text_font: Font
@export var heading_color: Color = Color(0.45, 0.24, 0.07)
@export var text_color: Color = Color(0.27, 0.17, 0.09)


## Writes the list the first time it is needed. The licenses are long, so they follow piece by piece, one in a frame.
func fill() -> void:
	if get_child_count() > 0:
		return
	for part: Array in CREDITS:
		_add(part[0], heading_font, 32, heading_color)
		_add(part[1], text_font, 23, text_color)
	_add("credits_engine", heading_font, 32, heading_color)
	_add("Godot Engine %s\ngodotengine.org" % Engine.get_version_info()["string"], text_font, 23, text_color)
	await _next(Engine.get_license_text(), text_font, 16, text_color)
	_add("credits_parts", heading_font, 26, heading_color)
	for component: Dictionary in Engine.get_copyright_info():
		var lines: Array[String] = [component["name"]]
		for part: Dictionary in component["parts"]:
			for owner_name: String in part["copyright"]:
				lines.append("\u00a9 " + owner_name)
			lines.append(part["license"])
		await _next("\n".join(lines), text_font, 16, text_color)
	var licenses: Dictionary = Engine.get_license_info()
	for license: String in licenses:
		_add(license, heading_font, 22, heading_color)
		# Paragraph by paragraph, since the longest license alone would hold up a phone.
		for paragraph: String in String(licenses[license]).split("\n\n", false):
			await _next(paragraph, text_font, 14, text_color)


func _next(text: String, font: Font, font_size: int, color: Color) -> void:
	await get_tree().process_frame
	_add(text, font, font_size, color)


func _add(text: String, font: Font, font_size: int, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS if text.begins_with("credits_") else Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 0)
	add_child(label)
