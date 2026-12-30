extends FlowCase
## Il controllo degli aggiornamenti, con risposte finte: nessuna prova usa la rete.

const NEW := "100.0.0"
const DOWNLOADS := "https://github.com/Vasukiee/Lighthouse/releases/download/"


func _body(tag: Variant, urls: Array) -> String:
	return JSON.stringify({tag_name = tag, name = "testo da non mostrare",
			assets = urls.map(func(url: Variant) -> Dictionary: return {name = "x", browser_download_url = url})})


func _apk(version: String) -> String:
	return DOWNLOADS + "v%s/lighthouse-%s.apk" % [version, version]


func _reply(body: String, code := 200, result := HTTPRequest.RESULT_SUCCESS) -> void:
	_main.updates._receive(result, code, [], body.to_utf8_buffer())
	await _settle()


func _shown() -> bool:
	return _main.screen.get_node("%Update").visible


func test_versions_are_numbers() -> void:
	for pair: Array in [["0.8.10", "0.8.9"], ["0.9.0", "0.8.99"], ["1.0.0", "0.99.99"]]:
		eq(Updates.is_newer(pair[0], pair[1]), true, str(pair))
		eq(Updates.is_newer(pair[1], pair[0]), false, str(pair))
	eq(Updates.is_newer("0.8.3", "0.8.3"), false)
	for wrong: String in ["", "0.8", "0.8.4.1", "v0.8.4", "0.8.x", "0.8.-4", " 0.8.4", "0.8.4\n", "0.8.1000", "9.9.9 ciao"]:
		eq(Updates.numbers(wrong), [] as Array[int], wrong)
		eq(Updates.is_newer(wrong, "0.0.1"), false, wrong)
	ok(not Updates.numbers(Updates.current()).is_empty(), "quella del gioco")


func test_good_release() -> void:
	eq(Updates.read_release(_body("v0.8.4", [DOWNLOADS + "v0.8.4/note.txt", _apk("0.8.4")])),
			{version = "0.8.4", url = _apk("0.8.4")})


func test_bad_answers() -> void:
	for body: String in ["", "<html>", "[]", "null", "{", "{}", '{"tag_name": "v0.8.4"}', '{"tag_name": "v0.8.4", "assets": [1, null, {}]}',
			_body(4, [_apk("0.8.4")]), _body("0.8.4", [_apk("0.8.4")]), _body("v0.8.4", []), _body("v0.8.4", [7])]:
		eq(Updates.read_release(body), {}, body)
	for url: String in ["http" + _apk("0.8.4").trim_prefix("https"), _apk("0.8.5"),
			"https://github.com.example.com/Vasukiee/Lighthouse/releases/download/v0.8.4/a.apk",
			"https://github.com@example.com/Vasukiee/Lighthouse/releases/download/v0.8.4/a.apk",
			"https://github.com/altri/Lighthouse/releases/download/v0.8.4/a.apk",
			DOWNLOADS + "v0.8.4/../../../../../altri/a.apk", DOWNLOADS + "v0.8.4/a.apk?x=1", DOWNLOADS + "v0.8.4/a.apk\n",
			DOWNLOADS + "v0.8.4/a.zip", DOWNLOADS + "v0.8.4/.apk"]:
		eq(Updates.read_release(_body("v0.8.4", [url])), {}, url)


func test_notice_and_download() -> void:
	await _open()
	eq(_asked, [Updates.LATEST_URL] as Array[String])
	eq(_shown(), false)
	var before: Vector2 = _main.screen.get_node("%Campaign").global_position
	await _reply(_body("v" + NEW, [_apk(NEW)]))
	eq(_shown(), true)
	eq(_main.screen.get_node("%Campaign").global_position, before, "sotto il dito non si sposta niente")
	var texts := _texts(_main.screen)
	ok("C'è la versione %s" % NEW in texts, str(texts))
	ok(not "testo da non mostrare" in str(texts))
	_main.updates.on_phone = false
	await _tap_on(_main.screen.get_node("%Download"))
	_main.updates.on_phone = true
	await _tap_on(_main.screen.get_node("%Download"))
	eq(_browsed, ["https://github.com/Vasukiee/Lighthouse/releases/tag/v" + NEW, _apk(NEW)] as Array[String])
	await _close()


## Si chiede una volta a ogni apertura, non a ogni ritorno nel menu.
func test_once_per_opening() -> void:
	await _open()
	await _reply(_body("v" + NEW, [_apk(NEW)]))
	_main.show_menu()
	eq([_asked.size(), _shown()], [1, true], "tornando al menu")
	await _reopen()
	eq([_asked.size(), _shown()], [2, false], "riaperto")
	await _reply("", 0, HTTPRequest.RESULT_TIMEOUT)
	_main.show_menu()
	eq([_asked.size(), _shown()], [2, false], "anche se è andata male")
	await _reopen()
	await _reply(_body("v" + Updates.current(), [_apk(Updates.current())]))
	eq(_shown(), false, "è già questa")
	await _close()


func test_failures_are_silent() -> void:
	await _open()
	await _reply("", 0, HTTPRequest.RESULT_CANT_RESOLVE)
	await _reply('{"message": "Not Found"}', 404)
	await _reply(_body("v" + NEW, [_apk(NEW)]), 500)
	await _reply("<html>")
	await _reply(_body("v0.0.1", [_apk("0.0.1")]))
	eq(_shown(), false)
	await _close()


func test_can_be_turned_off() -> void:
	await _open()
	await _reply(_body("v" + NEW, [_apk(NEW)]))
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Updates"))
	await _back()
	eq(_shown(), false)
	await _reply(_body("v" + NEW, [_apk(NEW)]))
	eq(_shown(), false, "una risposta in ritardo")
	await _reopen()
	eq([_asked.size(), _shown()], [1, false], "spento non chiede")
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Updates"))
	await _back()
	eq(_asked.size(), 2, "riacceso")
	await _reply(_body("v" + NEW, [_apk(NEW)]))
	eq(_shown(), true)
	await _close()


## La risposta arriva mentre si è altrove: la si trova tornando al menu.
func test_answer_outside_the_menu() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Settings"))
	await _reply(_body("v" + NEW, [_apk(NEW)]))
	await _back()
	eq(_shown(), true)
	await _close()


func test_steps_aside_for_the_question() -> void:
	await _open()
	await _to_first_preparation()
	await _reopen()
	await _reply(_body("v" + NEW, [_apk(NEW)]))
	await _tap_on(_main.screen.get_node("%Free"))
	eq(_shown(), false)
	await _tap_on(_main.screen.get_node("%Cancel"))
	eq(_shown(), true)
	await _close()
