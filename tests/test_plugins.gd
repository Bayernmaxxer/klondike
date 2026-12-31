extends GutTest
## Prüft, dass die eingebauten Erweiterungen mit dieser Godot-Version laufen.


func test_dialogue_manager_reads_german_dialogue() -> void:
	var resource: Resource = DialogueManager.create_resource_from_text(
		"~ start\nHändler: Kalt heute.\n- Was kostet die Pfanne?\n\tHändler: Zwei Dollar.\n- Auf Wiedersehen => END\n=> END\n")
	var line: DialogueLine = await DialogueManager.get_next_dialogue_line(resource, "start")
	assert_eq(line.character, "Händler")
	assert_eq(line.text, "Kalt heute.")
	assert_eq(line.responses.size(), 2)


func test_gloot_stores_and_restores_items() -> void:
	var goods := JSON.new()
	goods.parse('{"pan": {"name": "Goldpfanne"}}')
	var inventory: Inventory = autofree(Inventory.new())
	inventory.protoset = goods
	assert_not_null(inventory.create_and_add_item("pan"))
	var copy: Inventory = autofree(Inventory.new())
	copy.protoset = goods
	assert_true(copy.deserialize(inventory.serialize()))
	assert_true(copy.has_item_with_prototype_id("pan"))


func test_sky3d_scripts_load() -> void:
	for file: String in ["Sky3D", "SkyDome", "TimeOfDay"]:
		var script: GDScript = load("res://addons/sky_3d/src/%s.gd" % file)
		assert_true(script != null and script.can_instantiate(), file)


func test_license_texts_of_shipped_addons_are_shown() -> void:
	var text := Licenses.build_text()
	assert_string_contains(text, "Nathan Hoad")
	assert_string_contains(text, "Peter Kish")
