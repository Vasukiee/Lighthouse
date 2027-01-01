extends FlowCase
## La finestra larga del computer: testi e pulsanti stanno in una colonna al centro, il mare e il campo arrivano ai lati.
## Sul telefono non cambia niente.

const WIDE := Vector2i(1422, 800)


func test_every_screen_stays_in_the_column() -> void:
	_canvas = WIDE
	_opens_ships = true
	await _open()
	await _check_column("menu")
	for page: Array in [["%Settings", "%Close"], ["%Bestiary", "%Close"], ["%Achievements", "%Close"], ["%Campaign", "%Back"]]:
		await _tap_on(_main.screen.get_node(page[0]))
		await _check_column(page[0])
		await _tap_on(_main.screen.get_node(page[1]))
	await _tap_on(_main.screen.get_node("%Free"))
	await _check_column("ordine")
	await _choose_order()
	await _check_column("carte")
	await _choose_card()
	await _check_column("preparazione")
	_ignite()
	_run_play(Play.START_S + 1.0)
	await _check_column("combattimento")
	_main.screen.get_node("%Crew").opened.emit(ORDER[0])
	await _settle()
	# La scheda copre il resto: si guarda da sola.
	_check_inside(_main.screen.get_node("%Sheet").get_node("%Safe"), "scheda")
	await _close()


## L'artefatto, le navi e il resoconto, con ciò che ci sta attorno.
func test_screens_inside_a_match() -> void:
	_open_viewport(WIDE)
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = Play.debug_controller(6)
	play.controller.state.offered_artifacts.assign(Db.ids(&"artefatti").slice(0, 3))
	_viewport.add_child(play)
	play.set_process(false)
	await _settle()
	_check_inside(play, "artefatto")
	var offer: ArtifactOffer = play.get_node("%Offer")
	eq(offer.is_visible_in_tree(), true)
	_viewport.free()


## Un tocco sul mare accanto alla colonna vale come uno sul campo, ma solo lì: accanto ai pulsanti non fa niente.
func test_the_field_goes_on_beside_the_column() -> void:
	for canvas: Vector2i in [WIDE, PHONE]:
		_open_viewport(canvas)
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = Play.debug_controller(3, [&"guardiano", &"becchino", &"veggente"] as Array[StringName])
		_viewport.add_child(play)
		play.set_process(false)
		await _settle()
		play.controller.ignite()
		play.show_phase()
		for i in 200:
			play.advance(0.02)
		var combat := play.controller.combat
		combat.enemies.clear()
		var middle := play.arena.global_position
		eq(middle.x, floorf(canvas.x / 2.0), "il faro sta al centro")
		var far := canvas.x / 2.0 - 20.0
		for spot: Array in [[Vector2(far, 0.0), 0.0], [Vector2(-far, 0.0), PI], [Vector2(0.0, -100.0), -PI / 2.0]]:
			_tap(middle + spot[0])
			play.advance(0.05)
			near(absf(angle_difference(_aim(combat), spot[1])), 0.0, 0.05, "%s, tocco a %s" % [canvas, spot[0]])
		var before := _aim(combat)
		if canvas == WIDE:
			_tap(Vector2(40.0, play.get_node("%Bottom").get_global_rect().get_center().y))
			_tap(Vector2(40.0, play.get_node("%Hud").get_global_rect().get_center().y))
			play.advance(0.05)
			eq(_aim(combat), before, "accanto ai pulsanti niente")
		_viewport.free()


## La bottiglia attraversa tutto il mare che si vede, da un lato all'altro della finestra.
func test_the_bottle_crosses_the_whole_sea() -> void:
	for canvas: Vector2i in [WIDE, PHONE]:
		_canvas = canvas
		await _open()
		var bottle: Bottle = _main.screen.get_node("%Bottle")
		bottle.start(func() -> float: return 0.0)
		bottle.is_free = true
		var seen: Array[float] = []
		for i in 6000:
			bottle.advance(0.05)
			if bottle.visible:
				seen.append(bottle.global_position.x)
		ok(seen.min() < 0.0 and seen.max() > canvas.x - 20.0, "%s: da %s a %s" % [canvas, seen.min(), seen.max()])
		await _close()


func test_the_phone_is_the_same() -> void:
	for canvas in CANVASES:
		_open_viewport(canvas)
		var screen := Control.new()
		_viewport.add_child(screen)
		eq(Play.device_margins(screen), Vector4.ZERO, str(canvas))
		_viewport.free()


func _check_column(label: String) -> void:
	await _settle()
	_check_inside(_main.screen, label)


func _check_inside(screen: Control, label: String) -> void:
	_check_controls(screen, Rect2(Vector2.ZERO, WIDE), label)
	var column := Rect2((WIDE.x - Play.WIDEST_PX) / 2.0, 0.0, Play.WIDEST_PX, WIDE.y)
	for control: Control in screen.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and (control is Button or control is Slider or control is Label and not control.text.is_empty()):
			ok(column.grow(0.5).encloses(control.get_global_rect()) or _scroll_of(control) != null, "%s: %s fuori dalla colonna %s" % [label, _describe(control), control.get_global_rect()])


func _aim(combat: Combat) -> float:
	return combat.state.standing_order.get("angle", INF)
