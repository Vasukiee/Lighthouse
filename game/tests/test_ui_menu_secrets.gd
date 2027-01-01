extends FlowCase
## Gli Easter egg del menu: la lampada, la bottiglia, i giorni di festa.


func _lamp() -> LampPrank:
	return _main.screen.get_node("%Lamp")


func _bottle() -> Bottle:
	return _main.screen.get_node("%Bottle")


func _arena() -> Arena:
	return _main.screen.get_node("Arena")


## Quanto è accesa la lanterna della scritta, come la vede chi guarda.
func _title_burning() -> float:
	var title: Headline = _main.screen.get_node("%Title")
	title.advance(0.0)
	return title.material.get_shader_parameter("burning")


func _discover(ids: Array) -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	for id: StringName in ids:
		profile.bestiary[id] = {seen = 3, kills = 0, read = 1}
	store.save_profile(profile)


## Il menu con il tempo fermo: lo si fa scorrere a mano.
func _open_menu() -> void:
	await _open()
	_hold()


func _hold() -> void:
	for node: Node in [_main.screen, _lamp(), _bottle()]:
		node.set_process(false)


func _run(seconds: float) -> void:
	for i in roundi(seconds / FRAME_S):
		_main.screen.advance(FRAME_S)
		_lamp().advance(FRAME_S)
		_bottle().advance(FRAME_S)


func _tap_lamp(times: int, gap_s := 0.2) -> void:
	for i in times:
		_tap(_arena().global_position)
		_run(gap_s)


func test_insisting_puts_the_lamp_out() -> void:
	_discover([&"naufrago", &"levriero"])
	await _open_menu()
	_tap_lamp(LampPrank.TAPS - 1)
	eq(_lamp().is_on(), false, "un tocco in meno non basta")
	_tap_lamp(1, 0.0)
	ok(_lamp().is_on())
	_run(1.0)
	near(_lamp().burning(), 0.0)
	eq(_lamp().open_eyes().size(), 0, "prima è solo buio")
	eq(_arena().tower.texture, _arena().upgrades.tower_image(&"buio"), "anche la lanterna è spenta")
	_run(1.5)
	var eyes := _lamp().open_eyes()
	ok(eyes.size() >= LampPrank.LEAST_EYES and eyes.size() <= LampPrank.MOST_EYES, str(eyes.size()))
	for view in eyes:
		ok(view.kind in [&"naufrago", &"levriero"], "solo chi è già scoperto")
		ok(not view.body.visible)
	_run(2.0)
	eq([_lamp().is_on(), _lamp().burning(), _lamp().open_eyes().size()], [false, 1.0, 0])
	eq(_arena().tower.texture, TowerUpgrades.PLAIN)
	_tap_lamp(LampPrank.TAPS)
	eq(_lamp().is_on(), false, "per un po' non succede più")
	_run(LampPrank.REST_S)
	_tap_lamp(LampPrank.TAPS, 0.1)
	ok(_lamp().is_on(), "poi sì")
	await _close()


## Anche il piccolo faro della scritta si spegne e si riaccende, pure se nel frattempo si continua a toccare.
func test_the_title_goes_out_too() -> void:
	await _open_menu()
	_run(0.1)
	eq(_title_burning(), 1.0)
	_tap_lamp(LampPrank.TAPS, 0.1)
	_run(1.0)
	eq(_title_burning(), 0.0, "spento con la lampada")
	_tap_lamp(LampPrank.TAPS, 0.1)
	eq(_title_burning(), 0.0, "insistere al buio non cambia niente")
	_run(LampPrank.END_S)
	eq(_title_burning(), 1.0, "torna con la lampada")
	await _close()


func test_slow_taps_do_nothing() -> void:
	await _open_menu()
	_tap_lamp(LampPrank.TAPS * 2, LampPrank.GAP_S + 0.1)
	eq(_lamp().is_on(), false)
	await _close()


## Chi non ha ancora visto nessuno non vede niente: solo il buio.
func test_nobody_watches_a_new_player() -> void:
	await _open_menu()
	_tap_lamp(LampPrank.TAPS, 0.1)
	_run(2.0)
	ok(_lamp().is_on())
	eq(_lamp().open_eyes().size(), 0)
	await _close()


## Uscendo al buio, chi viene dopo trova la luce accesa.
func test_leaving_in_the_dark() -> void:
	_discover([&"naufrago"])
	await _open_menu()
	_tap_lamp(LampPrank.TAPS, 0.1)
	_run(1.5)
	eq(_title_burning(), 0.0)
	await _tap_on(_main.screen.get_node("%Settings"))
	ok(_main.screen is SettingsScreen, "i pulsanti si usano")
	await _back()
	_hold()
	var material: ShaderMaterial = _arena().fog.material
	eq([material.get_shader_parameter("burning"), _lamp().is_on()], [1.0, false])
	eq(EnemyView.BODY_MATERIAL.get_shader_parameter("burning"), 1.0)
	eq(_title_burning(), 1.0, "e anche la scritta")
	await _close()


func test_bottle_passes_and_opens() -> void:
	luck = 0.0
	await _open_menu()
	var menu := _main.screen
	_run(Bottle.WAIT_S - 1.0)
	eq(_bottle().visible, false, "prima si fa aspettare")
	_run(Bottle.CROSSING_S / 2.0)
	ok(_bottle().visible)
	var box := _bottle().get_global_rect()
	for other: Control in [menu.get_node("%Motto"), menu.get_node("%Campaign")]:
		ok(not box.intersects(other.get_global_rect()), "non passa su %s" % other.name)
	_tap(box.get_center())
	ok(menu.get_node("%Note").visible)
	var notes := range(1, Bottle.NOTES + 1).map(func(note: int) -> String: return Db.text("menu.biglietto.%d" % note))
	ok(menu.get_node("%NoteText").text in notes, "è uno dei biglietti")
	eq(_bottle().visible, false)
	_tap(box.get_center())
	ok(menu.get_node("%Note").visible, "lo stesso dito non lo richiude")
	_run(MenuScreen.NOTE_GUARD_S + 0.1)
	_tap(menu.get_node("%Settings").get_global_rect().get_center())
	eq([menu.get_node("%Note").visible, _main.screen == menu], [false, true], "un tocco ovunque lo chiude e basta")
	await _close()


func test_back_closes_the_note() -> void:
	luck = 0.0
	var quits := [0]
	await _open_menu()
	_main.quit = func() -> void: quits[0] += 1
	_run(Bottle.WAIT_S + 5.0)
	_tap(_bottle().get_global_rect().get_center())
	ok(_main.screen.get_node("%Note").visible)
	await _back()
	eq([_main.screen.get_node("%Note").visible, quits[0]], [false, 0])
	await _close()


func test_bottle_leaves_if_nobody_touches_it() -> void:
	luck = 0.0
	await _open_menu()
	_run(Bottle.WAIT_S + Bottle.CROSSING_S - 1.0)
	ok(_bottle().visible)
	_run(2.0)
	eq(_bottle().visible, false)
	_run(60.0)
	eq(_bottle().visible, false, "una volta per apertura")
	await _close()


func test_bottle_is_rare() -> void:
	luck = Bottle.CHANCE
	await _open_menu()
	_run(Bottle.WAIT_S + 5.0)
	eq(_bottle().visible, false)
	await _close()


## Con una domanda o un avviso davanti la bottiglia non c'è.
func test_bottle_gives_way() -> void:
	luck = 0.0
	await _open_menu()
	_main.screen.update = "9.9.9"
	await _settle()
	_run(Bottle.WAIT_S + 5.0)
	eq(_bottle().visible, false, "aspetta")
	_main.screen.update = ""
	await _settle()
	_run(Bottle.WAIT_S + 5.0)
	ok(_bottle().visible)
	_main.screen.get_node("%Tutorial").open()
	_run(0.1)
	eq(_bottle().visible, false)
	await _close()


func test_notes_do_not_repeat() -> void:
	Bottle._left.clear()
	var seen: Array[int] = []
	for i in Bottle.NOTES:
		seen.append(Bottle.pick([0.99, 0.0, 1.0][i % 3]))
	seen.sort()
	eq(seen, range(1, Bottle.NOTES + 1) as Array[int])


## Ogni biglietto si legge tutto, sul foglio e con le lettere che ci sono. Se no lo si dice con il numero, mai con il testo.
func test_every_note_fits() -> void:
	_hide_texts = true
	await _open_menu()
	for note in range(1, Bottle.NOTES + 1):
		_main.screen._open_note(note)
		await _settle()
		var label: Label = _main.screen.get_node("%NoteText")
		_check_font(label, "biglietto %d" % note)
		ok(not label.text.is_empty() and label.get_line_count() <= 4, "biglietto %d: troppo lungo" % note)
	eq(Db._data[&"testi"].has("menu.biglietto.%d" % (Bottle.NOTES + 1)), false, "nessuno resta fuori")
	await _close()


func test_feast_lights() -> void:
	now = {month = 12, day = 25, hour = 3}
	await _open_menu()
	eq(_main.screen.get_node("%Motto").text, "Stanotte anche il mare fa festa.")
	var lights: FeastLights = _arena().tower.get_child(0)
	ok(lights.visible)
	_tap_lamp(LampPrank.TAPS, 0.1)
	_run(1.0)
	eq(lights.visible, false, "si spengono con la lampada")
	_run(4.0)
	ok(lights.visible)
	lights.advance(FeastLights.TURN_S)
	lights.gentle = true
	lights.advance(0.01)
	eq(lights.frame, 0, "con meno lampi restano ferme")
	await _close()


func test_no_lights_on_usual_days() -> void:
	now = {month = 6, day = 15, hour = 3}
	await _open_menu()
	eq(_main.screen.get_node("%Motto").text, "È tardi. Anche per te.")
	eq(_arena().tower.get_child_count(), 0)
	await _close()
