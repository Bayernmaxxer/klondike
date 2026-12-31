class_name Licenses
extends RefCounted
## Stellt die Lizenztexte der Engine und ihrer Bestandteile zusammen.

const ADDONS := {
	"Dialogue Manager": "res://addons/dialogue_manager/LICENSE",
	"GLoot": "res://addons/gloot/LICENSE",
	"Schrift IM Fell English": "res://assets/fonts/OFL_IMFell.txt",
}


static func build_text() -> String:
	var parts := PackedStringArray([
		"Dieses Spiel nutzt die Godot Engine (https://godotengine.org/license).",
		Engine.get_license_text().strip_edges(),
		"Bestandteile der Engine",
	])
	for component: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray([component["name"]])
		for part: Dictionary in component["parts"]:
			for owner: String in part["copyright"]:
				lines.append("  © " + owner)
			lines.append("  Lizenz: " + part["license"])
		parts.append("\n".join(lines))
	var texts := Engine.get_license_info()
	for license_name: String in texts:
		parts.append("%s\n\n%s" % [license_name, texts[license_name]])
	for addon: String in ADDONS:
		parts.append("%s\n\n%s" % [addon, FileAccess.get_file_as_string(ADDONS[addon])])
	return "\n\n".join(parts)
