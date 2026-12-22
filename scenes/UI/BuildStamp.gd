extends CanvasLayer

## Lightweight global overlay showing the current dev build number and date
## in the bottom-left corner of the viewport without intercepting input.

const BUILD_INFO_PATH: String = "res://build_info.json"

@onready var el_label: Label = $Overlay/BuildLabel


func _ready() -> void:
	el_label.text = _load_build_stamp()


## Formats the build stamp from `res://build_info.json` (updated automatically
## on every export by the `addons/build_info` EditorExportPlugin).
func _load_build_stamp() -> String:
	if !FileAccess.file_exists(BUILD_INFO_PATH):
		return "dev local"
	var raw: String = FileAccess.get_file_as_string(BUILD_INFO_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if !(parsed is Dictionary):
		return "dev local"
	var data: Dictionary = parsed as Dictionary
	var code: int = int(data.get("build_code", 0))
	var vname: String = str(data.get("version_name", "")).strip_edges()
	var bdate: String = str(data.get("build_date", "")).strip_edges()
	var parts: PackedStringArray = PackedStringArray()
	if !vname.is_empty():
		parts.append("v%s" % vname)
	if code > 0:
		parts.append("#%d" % code)
	if !bdate.is_empty():
		parts.append(bdate)
	if parts.is_empty():
		return "dev local"
	return "dev " + " · ".join(parts)
