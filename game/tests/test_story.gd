extends FlowCase
## La storia: i testi, la schermata che li racconta e il diario. I messaggi dicono solo notte e parte: chi
## gioca vuole scoprire il resto da sé.

const PARTS: Array[StringName] = [&"prima", &"dopo"]
const MAX_WORDS := {&"prima": 60, &"dopo": 90}
const MAX_TITLE := 24
## Una notte che dopo ha due pagine.
const TWO_PAGES := 6
## Anche al plurale il nome svela chi non si conosce.
const PLURALS: Array[String] = ["naufragh", "levrier", "grappol", "larv", "polen", "granch", "falen", "palombar"]
## Un foglio di fotogrammi non è un disegno.
const FRAMES: Array[String] = ["_corpo", "_occhi", "mani"]


func _init() -> void:
	_hide_texts = true


func test_messages_hide_what_is_written() -> void:
	var label := Label.new()
	label.name = "Text"
	label.text = "segreto"
	eq(_describe(label), "Text")
	label.free()


## Tutta la campagna, anche le notti che non si giocano ancora.
func test_every_night_has_its_story() -> void:
	eq(Story.nights(), range(1, Nights.total() + 1))
	for night in Story.nights():
		var title := Story.title(night)
		ok(not title.is_empty() and title.length() <= MAX_TITLE, "notte %d: titolo" % night)
		var chapter := Story.chapter_of(night)
		ok(not chapter.is_empty() and night >= chapter.notti[0] and night <= chapter.notti[1], "notte %d: capitolo" % night)
		for part in PARTS:
			var pages := Story.pages(night, part)
			var expected := 1
			if part == &"dopo" and night == chapter.notti[1]:
				expected = 3 if night == Nights.total() else 2
			eq(pages.size(), expected, "notte %d, %s: pagine" % [night, part])
			for page: Dictionary in pages:
				var words: int = page.testo.replace("\n", " ").split(" ", false).size()
				ok(words > 0 and words <= MAX_WORDS[part], "notte %d, %s: %d parole" % [night, part, words])


func test_nights_without_a_story() -> void:
	for night: int in [0, Nights.total() + 1]:
		eq([Story.title(night), Story.pages(night, &"prima"), Story.pages(night, &"dopo"), Story.chapter_of(night)], ["", [], [], {}])


func test_numbers_are_whole_and_nothing_can_be_changed() -> void:
	eq(Story.chapter_of(1).notti, [1, 6])
	eq(typeof(Story.chapter_of(1).notti[0]), TYPE_INT)
	ok(Story.chapter_of(1).is_read_only() and Story.pages(1, &"prima").is_read_only())
	ok(Story.pages(1, &"prima")[0].is_read_only())


func test_every_picture_exists() -> void:
	for place: Array in _all_pages():
		var id: String = place[2].immagine
		var label := "notte %d, %s: %s" % [place[0], place[1], id]
		if id.begins_with(StoryPicture.EYES):
			ok(StringName(id.trim_prefix(StoryPicture.EYES)) in Bestiary.ids(), label)
		else:
			ok(ResourceLoader.exists(StoryPicture.ART_PATH % id), label)
			ok(not FRAMES.any(func(end: String) -> bool: return id.ends_with(end)), label)


## Le creature si nominano solo nel bestiario, quando si sono viste. E niente numeri oltre 999.
func test_texts_name_no_creature() -> void:
	var names: Array[String] = PLURALS.duplicate()
	for kind in Bestiary.ids():
		names.append(Db.text(Db.creature_path(kind) + ".nome").to_lower())
	var number := RegEx.create_from_string("[0-9]{4,}")
	for place: Array in _all_pages():
		var text: String = (Story.title(place[0]) + " " + place[2].testo).to_lower()
		for name in names:
			ok(name not in text, "notte %d, %s: %s" % [place[0], place[1], name])
		ok(number.search(text) == null, "notte %d, %s: numero" % [place[0], place[1]])


## A ogni misura ogni pagina sta nello schermo, senza scorrere.
func test_layout() -> void:
	for canvas in CANVASES:
		for night in Story.nights():
			for part in PARTS:
				var screen := _story(night, part)
				await _open_in_safe_area(screen, canvas)
				eq(screen.find_children("*", "ScrollContainer", true, false), [])
				for i in Story.pages(night, part).size():
					eq(screen.page, i)
					ok(screen.get_node("%Text").text == Story.pages(night, part)[i].testo, "notte %d, %s: testo" % [night, part])
					_check_controls(screen, screen.get_global_rect(), "%s notte %d, %s, pagina %d" % [canvas, night, part, i + 1])
					ok(screen.get_node("%Picture").size.y >= screen.get_node("%Picture").picture_rect().size.y, "disegno intero")
					_pass_guard(screen)
					screen.get_node("%Tap").pressed.emit()
					await _settle()
				_viewport.free()


## Un tocco va avanti, ovunque sia; dopo l'ultima pagina è finita, una volta sola.
func test_tapping_through() -> void:
	var screen := _story(TWO_PAGES, &"dopo")
	await _open_alone(screen)
	var ends := _count_ends(screen)
	eq(screen.get_node("%Night").text, "Notte %d" % TWO_PAGES)
	ok(screen.get_node("%Title").text == Story.title(TWO_PAGES), "titolo")
	var last := Story.pages(TWO_PAGES, &"dopo").size() - 1
	eq(last, 1)
	_tap(Vector2(20, PHONE.y - 20))
	eq(screen.page, 0, "appena aperta non sente i tocchi")
	_pass_guard(screen)
	var text: Vector2 = screen.get_node("%Text").get_global_rect().get_center()
	_tap(text)
	_tap(text)
	eq([screen.page, ends[0]], [1, 0], "un doppio tocco gira una pagina")
	ok(screen.get_node("%Skip").is_visible_in_tree(), "Salta c'è anche all'ultima")
	_pass_guard(screen)
	_tap(Vector2(20, PHONE.y - 20))
	_tap(Vector2(20, PHONE.y - 20))
	_pass_guard(screen)
	_tap(text)
	screen.go_back()
	screen.get_node("%Skip").pressed.emit()
	eq([screen.page, ends[0]], [1, 1], "finita, non si muove più")
	_viewport.free()


func test_skipping() -> void:
	for pages_read: int in [0, 1]:
		var screen := _story(TWO_PAGES, &"dopo")
		await _open_alone(screen)
		var ends := _count_ends(screen)
		for i in pages_read:
			_pass_guard(screen)
			screen.get_node("%Tap").pressed.emit()
		_pass_guard(screen)
		var skip: Vector2 = screen.get_node("%Skip").get_global_rect().get_center()
		_tap(skip)
		_tap(skip)
		_pass_guard(screen)
		screen.get_node("%Tap").pressed.emit()
		_pass_guard(screen)
		screen.go_back()
		eq([screen.page, ends[0]], [pages_read, 1], "finita, non si muove più")
		_viewport.free()


## Il gesto torna alla pagina prima; dalla prima esce come Salta.
func test_going_back() -> void:
	var screen := _story(TWO_PAGES, &"dopo")
	await _open_alone(screen)
	var ends := _count_ends(screen)
	_pass_guard(screen)
	screen.get_node("%Tap").pressed.emit()
	screen.go_back()
	eq(screen.page, 1, "subito dopo un tocco non vale")
	_pass_guard(screen)
	screen.go_back()
	screen.go_back()
	eq([screen.page, ends[0]], [0, 0], "due gesti di fila sono uno")
	_pass_guard(screen)
	screen.go_back()
	screen.go_back()
	_pass_guard(screen)
	screen.go_back()
	eq([screen.page, ends[0]], [0, 1])
	_viewport.free()


## Ogni pagina affiora dal buio in un attimo; con "Meno lampi" c'è subito.
func test_fading() -> void:
	for fewer: bool in [false, true]:
		var screen := _story(TWO_PAGES, &"dopo")
		screen.fewer_flashes = fewer
		await _open_alone(screen)
		screen.set_process(false)
		_pass_guard(screen)
		var page: Control = screen.get_node("%Page")
		near(page.modulate.a, 1.0)
		screen.get_node("%Tap").pressed.emit()
		near(page.modulate.a, 1.0 if fewer else 0.0)
		screen._process(StoryScreen.GUARD_S / 2.0)
		near(page.modulate.a, 1.0 if fewer else 0.5)
		_pass_guard(screen)
		near(page.modulate.a, 1.0)
		_viewport.free()


## Di ciò che non è letto non c'è nulla, nemmeno nascosto: né frasi, né parole che stanno solo lì.
func test_diary_keeps_the_rest_secret() -> void:
	for read: Dictionary in [{}, {1: [&"prima"]}, {1: PARTS, 2: [&"prima"]}, {1: PARTS, 2: PARTS, 3: PARTS, 4: [&"prima"]},
			{4: [&"dopo"]}, _all_read()]:
		var diary := _diary(read)
		await _open_alone(diary)
		var shown := _everything_written(diary)
		var known: Dictionary[String, bool] = {}
		for word in _words(shown):
			known[word] = true
		var allowed: Dictionary[String, bool] = {}
		for label: String in ["diario.titolo", "diario.notte", "diario.chiudi"]:
			for word in _words(Db.text(label)):
				allowed[word] = true
		# Una riga per il capitolo e per ogni notte chiusa, una per ogni parte che manca alle altre.
		var missing := _chapters().filter(func(chapter: Dictionary) -> bool:
			return not range(chapter.notti[0], chapter.notti[1] + 1).any(func(night: int) -> bool: return night in read)).size()
		var pictures: Array[String] = []
		for night in Story.nights():
			var parts: Array = read.get(night, [])
			if not parts.is_empty():
				for word in _words(Story.title(night) + " " + Story.chapter_of(night).nome):
					allowed[word] = true
			for part in PARTS:
				for page: Dictionary in Story.pages(night, part):
					eq(page.testo in shown, part in parts, "notte %d, %s" % [night, part])
					if part in parts:
						pictures.append(page.immagine)
						for word in _words(page.testo):
							allowed[word] = true
			missing += 1 if parts.is_empty() else PARTS.size() - parts.size()
			eq(Story.title(night) in shown, not parts.is_empty(), "notte %d: titolo" % night)
		for word in known:
			ok(word in allowed or word.is_valid_int(), "una parola non ancora letta, con %s" % read)
		eq(shown.count("???"), missing, "quante parti mancano, con %s" % read)
		var drawn := diary.get_node("%List").get_children().filter(func(node: Node) -> bool: return node is StoryPicture)
		ok(drawn.map(func(picture: StoryPicture) -> String: return picture.id) == pictures, "i disegni delle sole pagine lette")
		_viewport.free()


## Un profilo di una versione di prima, senza niente di letto o rovinato, si apre lo stesso.
func test_diary_with_an_older_or_broken_profile() -> void:
	for profile: Dictionary in [{}, {campagna = {}}, {campagna = {lette = {}}}, {campagna = null}, {campagna = []},
			{campagna = {lette = null}}, {campagna = {lette = []}}, {campagna = {lette = {1: null}}},
			{campagna = {lette = {1: "prima"}}}, {campagna = {lette = {1: {prima = true}}}}, {campagna = {lette = {1: [null, 3]}}}]:
		var diary: DiaryScreen = load("res://ui/diary.tscn").instantiate()
		diary.profile = profile
		await _open_alone(diary)
		eq(_everything_written(diary).count("???"), _chapters().size() + Nights.total(), "tutto chiuso con %s" % profile)
		_viewport.free()


func test_diary_layout_and_closing() -> void:
	for canvas in CANVASES:
		for read: Dictionary in [{}, {1: PARTS, 2: [&"prima"]}, _all_read()]:
			var diary := _diary(read)
			await _open_in_safe_area(diary, canvas)
			var scroll: ScrollContainer = diary.get_node("%Scroll")
			ok(scroll.get_child(0).size.x <= scroll.size.x + 0.5, "%s: troppo largo" % canvas)
			for at: int in [0, 700, 100000]:
				scroll.scroll_vertical = at
				await _settle()
				_check_controls(diary, diary.get_global_rect(), "%s diario" % canvas)
			var closed := [0]
			diary.closed.connect(func() -> void: closed[0] += 1)
			_tap(diary.get_node("%Close").get_global_rect().get_center())
			eq(closed[0], 1)
			_viewport.free()


func _story(night: int, part: StringName) -> StoryScreen:
	var screen: StoryScreen = load("res://ui/story.tscn").instantiate()
	screen.night = night
	screen.part = part
	return screen


func _diary(read: Dictionary) -> DiaryScreen:
	var diary: DiaryScreen = load("res://ui/diary.tscn").instantiate()
	diary.profile = {campagna = {vinte = {}, sconfitte = {}, lette = read}}
	return diary


func _chapters() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for night in Story.nights():
		if Story.chapter_of(night) not in result:
			result.append(Story.chapter_of(night))
	return result


## Tutto ciò che si può aver letto: una notte che non si gioca ancora non conta.
func _all_read() -> Dictionary:
	var read := {}
	for night in range(1, Nights.count() + 1):
		read[night] = PARTS
	return read


func _pass_guard(screen: StoryScreen) -> void:
	screen._process(StoryScreen.GUARD_S)


func _count_ends(screen: StoryScreen) -> Array[int]:
	var ends: Array[int] = [0]
	screen.finished.connect(func() -> void: ends[0] += 1)
	return ends


func _open_in_safe_area(screen: Control, canvas: Vector2i) -> void:
	_open_viewport(canvas)
	var box := MarginContainer.new()
	box.size = canvas
	Play.set_margins(box, PHONE_MARGINS)
	_viewport.add_child(box)
	box.add_child(screen)
	await _settle()


## [notte, parte, pagina] di ogni pagina.
func _all_pages() -> Array[Array]:
	var result: Array[Array] = []
	for night in Story.nights():
		for part in PARTS:
			for page: Dictionary in Story.pages(night, part):
				result.append([night, part, page])
	return result


func _everything_written(root: Node) -> String:
	var texts: Array[String] = []
	for node in root.find_children("*", "Control", true, false):
		if node is Label or node is Button:
			texts.append(node.text)
			texts.append(node.tooltip_text)
	return "\n".join(texts)


func _words(text: String) -> PackedStringArray:
	var result := PackedStringArray()
	for found in RegEx.create_from_string("[\\p{L}\\p{N}]+").search_all(text.to_lower()):
		result.append(found.get_string())
	return result
