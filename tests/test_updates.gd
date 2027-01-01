extends GutTest
## Benachrichtigung über neue Versionen.


func after_each() -> void:
	Updates.found = ""
	Updates._panel.hide()


func test_news_belong_to_this_version() -> void:
	var news: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Updates.NEWS))
	assert_eq(news["version"], Updates.current(), "data/news.json bei jeder neuen Version anpassen")
	assert_gt((news["text"] as String).length(), 10)


func test_only_newer_versions_are_offered() -> void:
	assert_true(Updates.is_newer("0.15.0", "0.14.2"))
	assert_true(Updates.is_newer("0.100.0", "0.15.0"))
	assert_false(Updates.is_newer("0.14.0", "0.14.0"))
	assert_false(Updates.is_newer("0.9.9", "0.14.0"))
	Updates.offer(Updates.current(), "alt")
	Updates.offer("", "kaputt")
	assert_false(Updates._panel.visible)


func test_answer_from_the_page_shows_the_notice_once() -> void:
	Updates._answered(0, 404, [], "<html>".to_utf8_buffer())
	assert_false(Updates._panel.visible)
	var body := JSON.stringify({"version": "99.0.0", "text": "Etwas Neues"}).to_utf8_buffer()
	Updates._answered(0, 200, [], body)
	assert_true(Updates._panel.visible)
	assert_string_contains(Updates._title.text, "99.0.0")
	assert_string_contains(Updates._text.text, "Etwas Neues")
	Updates._panel.hide()
	Updates._answered(0, 200, [], body)
	assert_false(Updates._panel.visible)
