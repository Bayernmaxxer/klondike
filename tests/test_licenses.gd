extends GutTest


func test_text_contains_engine_and_component_licenses() -> void:
	var text := Licenses.build_text()
	assert_string_contains(text, "Godot Engine")
	assert_string_contains(text, Engine.get_license_text().strip_edges().left(60))
	for license_name: String in Engine.get_license_info():
		assert_string_contains(text, license_name)


func test_button_opens_and_closes_the_panel() -> void:
	var screen: Control = load("res://ui/start_screen.tscn").instantiate()
	add_child_autofree(screen)
	var panel: Control = screen.get_node("%LicensePanel")
	assert_false(panel.visible)
	screen.get_node("%LicenseButton").pressed.emit()
	assert_true(panel.visible)
	assert_string_contains(screen.get_node("%LicenseText").text, "Godot Engine")
	screen.get_node("%LicenseClose").pressed.emit()
	assert_false(panel.visible)
