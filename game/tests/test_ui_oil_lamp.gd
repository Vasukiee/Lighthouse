extends PlayCase
## Il prezzo della luce sotto ogni pulsante, e "Accendi" quando l'olio non basta.

const NIGHT := 102


func test_prices_and_the_button() -> void:
	var play := await _at(5, 30, &"larga")
	eq(_prices(play), [["gratis", "", false], ["20", "poi 29", false], ["40", "poi 58", true]])
	eq(_ignite_text(play), "Accendi la Media")
	play._choose_light(&"media")
	eq(_ignite_text(play), "Accendi")
	# Un acquisto può togliere l'olio alla luce.
	play._buy(&"riserva", 0)
	eq([play.controller.state.oil, _ignite_text(play)], [15, "Accendi la Stretta"])
	_ignite(play)
	eq([play.controller.state.light_mode, play.controller.state.oil], [&"stretta", 15])
	_free()


func test_last_round_has_no_next_price() -> void:
	var play := await _at(10, 200, &"larga")
	eq(_prices(play), [["gratis", "", false], ["80", "", false], ["160", "", false]])
	_free()


func test_elsewhere_there_is_no_price() -> void:
	var play := await _play(5)
	for button: Button in _panel(play).light_buttons.values():
		eq([button.get_node("Price").visible, button.custom_minimum_size.y], [false, 48.0])
	eq(_ignite_text(play), "Accendi")
	_free()


## Il prezzo sta dentro il pulsante, anche il più lungo e sullo schermo più basso.
func test_price_fits() -> void:
	for canvas: Vector2i in CANVASES:
		var play := await _at(9, 200, &"larga", canvas)
		play.controller.state.upgrades[&"lente"] = 5
		play._refresh()
		await _settle_frames()
		for button: Button in _panel(play).light_buttons.values():
			var row: Control = button.get_node("Price")
			var parts := row.get_children().filter(func(part: Control) -> bool: return part.visible)
			var left: float = parts[0].get_global_rect().position.x
			var right: float = parts[-1].get_global_rect().end.x
			var box := button.get_global_rect()
			ok(left >= box.position.x + 2.0 and right <= box.end.x - 2.0, "%s: %s in %s" % [canvas, [left, right], box])
		_free()


## Con la Veggente il Bordo prende il posto del Centro, e la riga spenta non dice che perde qualcosa.
func test_centre_row() -> void:
	var play := await _at(8, 130, &"media")
	var rows: Array = _panel(play).band_rows.map(func(row: BandRow) -> String:
		var label: Label = row.get_node("%Who").get_child(0)
		return label.text if label.visible else "")
	eq(rows, ["Becchino: Mani dalla terra", "", "Veggente: danno +45% e barra"])
	_free()


## Cambiando pagina, e accendendo, il faro resta dov'è.
func test_lighthouse_stays_still() -> void:
	var play := await _at(3, 60, &"media")
	var places := []
	for tab: String in ["", "%TowerTab", "%HeroTab"]:
		if tab != "":
			_panel(play).get_node(tab).button_pressed = true
		await _settle_frames()
		places.append(play.arena.global_position)
	_ignite(play)
	await _settle_frames()
	places.append(play.arena.global_position)
	for place: Vector2 in places:
		eq(place, places[0], str(places))
	_free()


## La scheda di chi combatte segue l'Ampolla, quella di chi aiuta no.
func test_sheet_with_the_ampolla() -> void:
	var play := await _at(3, 60, &"stretta")
	play.controller.state.char_order.assign([&"guardiano", &"becchino"])
	_ignite(play)
	var c := play.controller.combat
	c.spawn(&"naufrago", 0.0, 7.0)
	var sheet: CharacterSheet = play.get_node("%Sheet")
	sheet.open(play.controller.state, &"guardiano", c)
	eq(sheet._band_state(&"bordo"), "spenta")
	eq(c.use_artifact(), true)
	c.step()
	sheet.open(play.controller.state, &"guardiano", c)
	eq(sheet._band_state(&"bordo"), "accesa")
	sheet.open(play.controller.state, &"becchino", c)
	eq(sheet._band_state(&"bordo"), "spenta")
	eq([sheet._list(["Centro"]), sheet._list(["Centro", "Bordo"]), sheet._list(["Centro", "Bordo", "Cuore"])],
			["Centro", "Centro e Bordo", "Centro, Bordo e Cuore"])
	_free()


func _at(round_number: int, oil: int, mode: StringName, canvas := CANVASES[1]) -> Play:
	var c := RunController.new()
	c.start(3, NIGHT)
	c.choose_order([&"becchino", &"veggente"] as Array[StringName])
	c.choose_card(c.state.offered[0])
	if round_number > 5:
		c.state.char_card = &"sguardo_lungo"
	c.state.round = round_number
	c.state.oil = oil
	c.state.light_mode = mode
	return await _play_with(c, canvas)


func _settle_frames() -> void:
	for i in 3:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _panel(play: Play) -> ControlPanel:
	return play.get_node("%Panel")


func _ignite_text(play: Play) -> String:
	return _panel(play).get_node("%Ignite").text


## Per ogni luce: il prezzo di adesso, quello dopo e se è troppo.
func _prices(play: Play) -> Array:
	return _panel(play).light_buttons.values().map(func(button: Button) -> Array:
		var row := button.get_node("Price")
		var next: Label = row.get_node("Next")
		return [row.get_node("Now").text, next.text if next.visible else "", row.get_node("Now").theme_type_variation == &"Price"])
