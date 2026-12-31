extends GutTest
## Sichert die Grundeinstellungen, von denen der Web-Export abhängt.


func test_uses_compatibility_renderer() -> void:
	for key in ["rendering_method", "rendering_method.mobile"]:
		assert_eq(ProjectSettings.get_setting("rendering/renderer/" + key), "gl_compatibility")


func test_web_export_needs_no_special_headers() -> void:
	var preset := ConfigFile.new()
	assert_eq(preset.load("res://export_presets.cfg"), OK)
	assert_eq(preset.get_value("preset.0", "platform"), "Web")
	assert_false(preset.get_value("preset.0.options", "variant/thread_support"))
	assert_false(preset.get_value("preset.0.options", "variant/extensions_support"))


func test_web_export_leaves_out_tests() -> void:
	var preset := ConfigFile.new()
	preset.load("res://export_presets.cfg")
	var excluded: String = preset.get_value("preset.0", "exclude_filter")
	assert_string_contains(excluded, "addons/gut/*")
	assert_string_contains(excluded, "tests/*")
