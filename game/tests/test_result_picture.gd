extends FlowCase
## L'isola sopra il resoconto: prima la scena, poi sale, poi le scritte. Un tocco salta.

const LONG: Array[StringName] = [&"epitaffio", &"occhio_nel_buio", &"fossa_luminosa", &"debito"]
const FIELD_AT := Vector2(180, 251)


## Una scena che dura quanto si vuole, al posto di quella vera.
class FakeEnding extends Ending:
	var left := 0.0

	func _init(seconds: float) -> void:
		left = seconds
		done = seconds <= 0.0

	func advance(delta: float) -> void:
		left -= delta
		done = done or left <= 0.0

	func finish() -> void:
		done = true


## Finita la partita, il campo resta dov'era finché dura la scena; poi sale piano, e le scritte vengono dopo.
func test_reveal_after_the_scene() -> void:
	var screen := await _with_field(1.0)
	var field := screen.field
	eq(field.get_parent(), screen)
	eq(field.get_index(), 0, "dietro a tutto")
	_run(screen, 0.9)
	eq([field.global_position, _recap(screen).modulate.a], [FIELD_AT, 0.0], "dura ancora la scena")
	var last := FIELD_AT.y
	var first_text := -1.0
	var home := -1.0
	for i in ceili((0.2 + ResultScreen.REVEAL_S) / FRAME_S):
		screen.advance(FRAME_S)
		var y := field.global_position.y
		eq(field.global_position.x, FIELD_AT.x)
		ok(y <= last, "sale e basta")
		eq(fposmod(FIELD_AT.y - y, ResultScreen.STEP_PX), 0.0, "a quadretti interi")
		if first_text < 0.0 and _recap(screen).modulate.a > 0.0:
			first_text = y
		last = y
		home = y
	ok(absf(home - _target(screen)) <= ResultScreen.STEP_PX, "%s, voluta %s" % [home, _target(screen)])
	ok(first_text < lerpf(FIELD_AT.y, home, 0.5), "prima si scosta l'isola")
	eq([_recap(screen).modulate.a, screen.is_shown(), _cover(screen).visible], [1.0, true, false])
	_viewport.free()


## Appena aperta un tocco non vale. Dopo salta tutto, ma il pulsante comparso sotto il dito per un attimo non sente.
func test_tap_skips() -> void:
	var screen := await _with_field(5.0)
	var said: Array[String] = []
	screen.retry_requested.connect(said.append.bind("riprova"))
	var button: Button = screen.get_node("%Retry")
	var at := button.get_global_rect().get_center()
	_run(screen, ResultScreen.GUARD_S - 0.1)
	_tap(at)
	eq(screen.is_shown(), false, "troppo presto")
	_run(screen, 0.2)
	_tap(at)
	eq([screen.is_shown(), screen.field.ending.done, _recap(screen).modulate.a], [true, true, 1.0])
	ok(absf(screen.field.global_position.y - _target(screen)) <= ResultScreen.STEP_PX, "l'isola è al suo posto")
	_tap(at)
	_run(screen, ResultScreen.GUARD_S - 0.1)
	_tap(at)
	eq(said, [], "il secondo di due tocchi non preme nulla")
	_run(screen, 0.2)
	_tap(at)
	eq(said, ["riprova"])
	screen.skip()
	eq(_cover(screen).visible, false, "già tutto visibile: niente da saltare")
	_viewport.free()


## Mentre affiora non si preme nulla: il tocco finisce di farlo comparire.
func test_no_button_works_while_it_appears() -> void:
	var screen := await _with_field(0.0)
	var said: Array[String] = []
	screen.menu_requested.connect(said.append.bind("menu"))
	_run(screen, ResultScreen.REVEAL_S - 0.1)
	eq(screen.is_shown(), false)
	_tap(screen.get_node("%Menu").get_global_rect().get_center())
	eq([said, screen.is_shown()], [[], true])
	_viewport.free()


## Senza un campo la schermata se ne fa uno, già com'è alla fine: l'isola non si muove, le scritte affiorano subito.
func test_makes_its_own_field() -> void:
	for phase: StringName in [&"won", &"lost"]:
		var screen := _result_screen({})
		screen.state.phase = phase
		_open_viewport(PHONE)
		_viewport.add_child(screen)
		screen.set_process(false)
		await _settle()
		var at := screen.field.global_position
		eq(at.x, floorf(PHONE.x / 2.0))
		ok(absf(at.y - _target(screen)) <= ResultScreen.STEP_PX, phase)
		eq(_recap(screen).modulate.a, 0.0)
		_run(screen, ResultScreen.QUICK_S + FRAME_S)
		eq([screen.is_shown(), screen.field.global_position], [true, at], phase)
		var title: Color = screen.get_node("%Title").get_theme_color("font_color")
		eq(title.r > title.b, phase == &"won", "caldo solo se vinta")
		_viewport.free()


## Con poco da leggere l'isola è alta quanto può, con molto si stringe. Titoli e pulsanti stanno sempre dentro, anche
## con la fotocamera; il campo e la pagina scura invece coprono tutto lo schermo.
func test_fits_everywhere() -> void:
	for canvas: Vector2i in CANVASES + ([Vector2i(1422, 800)] as Array[Vector2i]):
		for won: bool in [true, false]:
			var heights: Array[float] = []
			for long: bool in [false, true]:
				var label := "%s %s %s" % [canvas, "vinta" if won else "persa", "lunga" if long else "corta"]
				var screen := _result_screen({&"levriero": 100.0})
				screen.state.phase = &"won" if won else &"lost"
				if long:
					screen.state.artifact = &"lanterna_rossa"
					screen.state.stats.cards_taken = LONG.duplicate()
					screen.discoveries = Bestiary.ids()
					screen.achievements = Achievements.ids()
					screen.aid_available = not won
				_open_viewport(canvas)
				var box := MarginContainer.new()
				box.size = canvas
				Play.set_margins(box, PHONE_MARGINS)
				_viewport.add_child(box)
				box.add_child(screen)
				await _settle()
				_reveal(screen)
				var whole := Rect2(Vector2.ZERO, canvas)
				_check_controls(screen, whole.grow_individual(-PHONE_MARGINS.x, -PHONE_MARGINS.y, -PHONE_MARGINS.z,
						-PHONE_MARGINS.w), label)
				eq(screen.get_node("%PageFade").get_global_rect(), whole, label)
				eq(screen.field.fog.get_global_rect(), whole, label)
				var tower_y := screen.field.global_position.y
				heights.append(tower_y)
				ok(tower_y >= PHONE_MARGINS.y + ResultScreen.TOWER_Y.x - ResultScreen.STEP_PX, label)
				ok(tower_y + ResultScreen.CLIFF_PX <= screen.get_node("%Title").global_position.y, "%s: la scogliera si vede" % label)
				var scroll: ScrollContainer = screen.get_node("%Scroll")
				var scrolls: bool = scroll.get_node("%Rows").size.y > scroll.size.y + 1.0
				eq([screen.get_node("%ShadeAbove").visible, screen.get_node("%ShadeBelow").visible], [false, scrolls], label)
				eq(scroll.get_v_scroll_bar().visible, scrolls, "%s: niente barra se ci sta tutto" % label)
				if long:
					ok(scrolls, label)
					scroll.scroll_vertical = 100000
					await _settle()
					eq([screen.get_node("%ShadeAbove").visible, screen.get_node("%ShadeBelow").visible], [true, false], label)
				_viewport.free()
			ok(heights[1] <= heights[0], "%s: %s" % [canvas, heights])


## La finestra del computer cambia misura: l'isola resta in mezzo e al suo posto.
func test_follows_the_window() -> void:
	var screen := await _with_field(0.0)
	_reveal(screen)
	_viewport.size = Vector2i(900, 800)
	screen.size = _viewport.size
	await _settle()
	eq(screen.field.global_position.x, 450.0)
	ok(absf(screen.field.global_position.y - _target(screen)) <= ResultScreen.STEP_PX)
	eq(screen.get_node("%PageFade").size, Vector2(900, 800))
	_viewport.free()


## Il campo della partita muore con la schermata.
func test_frees_the_field() -> void:
	var screen := await _with_field(0.0)
	var field: WeakRef = weakref(screen.field)
	screen.free()
	eq(field.get_ref(), null)
	_viewport.free()


# --- Attrezzi ---

## Il resoconto di una partita appena finita: il campo viene dalla schermata di gioco, che non c'è più.
func _with_field(scene_s: float) -> ResultScreen:
	_open_viewport(PHONE)
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	_viewport.add_child(arena)
	arena.position = FIELD_AT
	arena.set_process(false)
	arena.ending = FakeEnding.new(scene_s)
	arena.add_child(arena.ending)
	await _settle()
	_viewport.remove_child(arena)
	var screen := _result_screen({})
	screen.field = arena
	_viewport.add_child(screen)
	screen.set_process(false)
	await _settle()
	return screen


func _run(screen: ResultScreen, seconds: float) -> void:
	for i in ceili(seconds / FRAME_S):
		screen.advance(FRAME_S)


func _recap(screen: ResultScreen) -> Control:
	return screen.get_node("%Recap")


func _cover(screen: ResultScreen) -> Control:
	return screen.get_node("%Cover")


## Dove il resoconto lascia posto al faro.
func _target(screen: ResultScreen) -> float:
	return screen.global_position.y + screen.get_node("%Picture").size.y - ResultScreen.CLIFF_PX - ResultScreen.STEP_PX
