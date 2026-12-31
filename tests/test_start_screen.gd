extends GutTest


func test_shows_version_and_storage_state() -> void:
	var screen: Control = load("res://ui/start_screen.tscn").instantiate()
	add_child_autofree(screen)
	var text: String = screen.get_node("%Status").text
	assert_string_contains(text, "Version " + str(ProjectSettings.get_setting("application/config/version")))
	assert_string_contains(text, "Speichern: funktioniert")


func test_storage_check_reports_unwritable_path() -> void:
	assert_false(StartScreen.can_store("user://gibt/es/nicht.txt"))
