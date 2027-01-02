extends PlayCase
## La luce nel pannello: i tre pulsanti e la pagina che dice cosa accende quella scelta.

const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const PAGES: Array[String] = ["%LightPage", "%TowerPage", "%HeroPage"]


## Quello scelto ha il quadratino pieno, gli altri vuoto: non serve distinguere i colori.
func test_chosen_button_has_a_mark() -> void:
	var play := await _light_play(1)
	var buttons := _panel(play).light_buttons
	for mode: StringName in [&"stretta", &"larga", &"media"]:
		_tap_on(buttons[mode])
		for other in buttons:
			var mark: Control = buttons[other].get_node("Mark")
			ok(mark.is_visible_in_tree(), "il quadratino c'è sempre")
			eq(mark.get_node("Fill").visible, other == mode, "scelta %s, pulsante %s" % [mode, other])
	_free()


## Ogni tocco avvisa la grafica, anche sulla luce già scelta, quando la luce è già cambiata.
func test_every_choice_is_previewed() -> void:
	var play := await _light_play(1)
	var previewed := []
	_panel(play).light_previewed.connect(func(mode: StringName) -> void:
		previewed.append([mode, play.controller.state.light_mode, _circle(play)]))
	for mode: StringName in [&"stretta", &"stretta", &"larga"]:
		previewed.clear()
		_tap_on(_panel(play).light_buttons[mode])
		eq(previewed.map(func(p: Array) -> Array: return p.slice(0, 2)), [[mode, mode]], mode)
		near(previewed[0][2], play.controller.state.light_radius(mode) * Arena.PX_PER_M)
	previewed.clear()
	_ignite(play)
	_panel(play).light_buttons[&"media"].pressed.emit()
	eq(previewed, [], "in combattimento non si sceglie")
	_free()


## Per ogni luce e per ogni eroe attivo: quali fasce si accendono, quanto sono forti e a chi servono.
func test_rows_tell_what_the_light_does() -> void:
	const HANDS := "Becchino: Mani dalla terra"
	const MARK := "Veggente: Marchio"
	const WAVE := "Guardiano: Risacca"
	const NO_HANDS := "Becchino: niente Mani dalla terra"
	const NO_MARK := "Veggente: niente Marchio"
	const NO_WAVE := "Guardiano: niente Risacca"
	# Round → luce → chi si legge accanto a Cuore, Centro e Bordo. %s è il bonus al danno.
	var expected := {
		1: {&"stretta": ["Becchino: danno +%s%% e barra", NO_MARK, NO_WAVE],
			&"media": ["Becchino: danno +%s%% e barra", NO_MARK, WAVE],
			&"larga": ["Becchino: danno +%s%% e barra", MARK, WAVE]},
		6: {&"stretta": [HANDS, "Veggente: barra ferma, no bonus", NO_WAVE],
			&"media": [HANDS, "Veggente: barra ferma, no bonus", WAVE],
			&"larga": [HANDS, "Veggente: danno +%s%% e barra", WAVE]},
		11: {&"stretta": [HANDS, NO_MARK, "Guardiano: barra ferma, no bonus"],
			&"media": [HANDS, NO_MARK, "Guardiano: danno +%s%% e barra"],
			&"larga": [HANDS, MARK, "Guardiano: danno +%s%% e barra"]},
	}
	ok(NO_HANDS not in str(expected), "ogni luce accende il Cuore")
	for number: int in expected:
		var play := await _light_play(number)
		play.controller.state.char_card = &""
		for mode: StringName in expected[number]:
			_tap_on(_panel(play).light_buttons[mode])
			var bonus := Db.number(Db.rules().fasce.bonus_danno * Bands.strength(mode) * 100.0)
			var rows := _rows(play)
			eq(rows.map(func(row: Array) -> String: return row[0]), _band_names(mode), mode)
			eq(rows.map(func(row: Array) -> Array: return row.slice(1)), expected[number][mode].map(
					func(text: String) -> Array: return [text % bonus if "%s" in text else text]), "%d %s" % [number, mode])
		_free()


## La carta "anche" aggiunge chi combatte alla sua seconda fascia, dopo chi ci sta di casa.
func test_card_adds_the_active_hero_to_a_second_row() -> void:
	# Round, carta, luce → riga, chi si legge lì.
	var cases := [
		[1, &"fame_di_terra", &"media", 2, ["Guardiano: Risacca", "Becchino: danno +%s%% e barra"]],
		[1, &"fame_di_terra", &"stretta", 2, ["Guardiano: niente Risacca", "Becchino: niente bonus"]],
		[6, &"presagio", &"media", 1, ["Veggente: niente bonus"]],
		[6, &"presagio", &"stretta", 1, ["Veggente: barra ferma, no bonus"]],
		[6, &"presagio", &"media", 2, ["Guardiano: Risacca", "Veggente: danno +%s%% e barra"]],
		[11, &"stoppino_corto", &"stretta", 0, ["Becchino: Mani dalla terra", "Guardiano: danno +%s%% e barra"]],
	]
	for case: Array in cases:
		var play := await _light_play(case[0])
		play.controller.state.char_card = case[1]
		_tap_on(_panel(play).light_buttons[case[2]])
		var bonus := Db.number(Db.rules().fasce.bonus_danno * Bands.strength(case[2]) * 100.0)
		eq(_rows(play)[case[3]].slice(1), case[4].map(func(text: String) -> String:
			return text % bonus if "%s" in text else text), "%s %s" % [case[1], case[2]])
		_free()


## La barra è ferma solo se non può salire da nessuna parte: con Nome sulla lapide sale anche da fuori. La
## riga e la scheda dicono la stessa cosa.
func test_stopped_bar_agrees_with_the_sheet() -> void:
	# Carta di Veggente, altra carta, luce → ferma.
	for case: Array in [
		[&"", &"", &"media", true], [&"", &"", &"stretta", true],
		[&"", &"nome_sulla_lapide", &"media", false], [&"", &"nome_sulla_lapide", &"stretta", false],
		[&"presagio", &"", &"media", false], [&"presagio", &"", &"stretta", true],
		[&"presagio", &"nome_sulla_lapide", &"stretta", false],
	]:
		var play := await _light_play(6)
		var s := play.controller.state
		s.char_card = case[0]
		s.cards.assign([] if case[1] == &"" else [case[1]])
		_tap_on(_panel(play).light_buttons[case[2]])
		await _settle()
		var row: BandRow = _panel(play).band_rows[1]
		eq(_texts(row), ["Centro spento", "Veggente: barra ferma, no bonus" if case[3] else "Veggente: niente bonus"], str(case))
		_check_controls(row, row.get_global_rect(), str(case))
		var sheet: CharacterSheet = play.get_node("%Sheet")
		sheet.open(s, &"veggente")
		eq("barra ferma" in sheet.get_node("%Growth").get_node("%Status").text, case[3], "scheda " + str(case))
		_free()


## Una fascia spenta si riconosce anche dal riquadro, e resta leggibile.
func test_unlit_rows_look_different() -> void:
	var play := await _light_play(1)
	for mode in Db.LIGHT_MODES:
		_tap_on(_panel(play).light_buttons[mode])
		for i in Bands.ALL.size():
			var on := Bands.ALL[i] in Bands.lit_in(mode)
			var row: BandRow = _panel(play).band_rows[i]
			eq(row.theme_type_variation, &"LitBand" if on else &"DarkBand", "%s %s" % [mode, Bands.ALL[i]])
			ok(row.get_node("%Who").modulate.a >= 0.6)
			var label: Label = row.get_node("%Name")
			var needed := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					label.get_theme_font_size("font_size")).x
			ok(label.custom_minimum_size.x > needed, "la colonna non si allarga per '%s': %.0f" % [label.text, needed])
	_free()


## In preparazione si comincia da lì. Le linguette portano alle loro pagine, toccare una luce ci riporta.
func test_light_page_opens_and_closes() -> void:
	var play := await _light_play(7)
	eq(_page(play), "%LightPage")
	eq(_pressed_tabs(play), [], "nessuna delle due pagine è aperta")
	for tab: String in ["%TowerTab", "%HeroTab"]:
		_tap_on(_panel(play).get_node(tab))
		eq([_page(play), _pressed_tabs(play)], [tab.replace("Tab", "Page"), [tab]])
		_tap_on(_panel(play).light_buttons[play.controller.state.light_mode])
		eq([_page(play), _pressed_tabs(play)], ["%LightPage", []], "anche la luce già scelta")
	_free()


## In combattimento la luce non si sceglie: si rivede la pagina di prima, e finito il round resta quella.
func test_fight_goes_back_to_the_last_page() -> void:
	for tab: String in ["", "%TowerTab", "%HeroTab"]:
		var play := await _light_play(7)
		if tab != "":
			_tap_on(_panel(play).get_node(tab))
			_tap_on(_panel(play).light_buttons[&"larga"])
		var expected := "%HeroPage" if tab == "%HeroTab" else "%TowerPage"
		_ignite(play)
		eq(_page(play), expected)
		eq(_panel(play).get_node("%LightRow").is_visible_in_tree(), false)
		_run(play, Play.START_S + 0.1)
		_win(play)
		_run(play, Play.END_S + 0.1)
		_decline_artifacts(play)
		eq(_page(play), expected, "la pagina non cambia da sola")
		_free()
	var controller := Play.debug_controller(7)
	controller.ignite()
	var resumed := await _play_with(controller)
	eq(_page(resumed), "%TowerPage", "ripresa in combattimento")
	_free()


## Mentre si guarda la luce, il segno sulle linguette dice dove si può comprare.
func test_marks_on_both_tabs() -> void:
	var play := await _light_play(7)
	var s := play.controller.state
	for case: Array in [[0, 0], [999, 0], [0, 999], [999, 999]]:
		s.oil = case[0]
		s.eyes = case[1]
		play.controller.changed.emit()
		eq(["%TowerMark", "%HeroMark"].map(func(name: String) -> bool:
			return _panel(play).get_node(name).is_visible_in_tree()), [case[0] > 0, case[1] > 0], str(case))
	_free()


## Con ogni luce, eroe e carta niente è tagliato, e le righe stanno sempre negli stessi posti.
func test_layout() -> void:
	for canvas in CANVASES:
		for number: int in [1, 6, 11]:
			var play := await _light_play(number, canvas)
			play.apply_safe_margins(PHONE_MARGINS)
			var s := play.controller.state
			s.upgrades[&"lente"] = 5
			var rows := []
			var frames := []
			var area := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
			for card: StringName in [&"", &"fame_di_terra", &"presagio", &"stoppino_corto"]:
				if card != &"" and Db.card(card).di != [s.active()]:
					continue
				s.char_card = card
				for mode in Db.LIGHT_MODES:
					_panel(play).light_buttons[mode].pressed.emit()
					await _settle()
					_check_controls(play.get_node("%Safe"), area, "%s %d %s %s" % [canvas, number, card, mode])
					rows.append(_places(_panel(play).band_rows))
					frames.append(_frame(play))
			eq(rows.count(rows[0]), rows.size(), "%s: le righe restano ferme" % canvas)
			ok(rows[0][0].position.y >= _panel(play).light_buttons[&"media"].get_global_rect().end.y, "sotto i pulsanti")
			_tap_on(_panel(play).get_node("%TowerTab"))
			await _settle()
			var upgrades := _places(_panel(play).buttons.values())
			_tap_on(_panel(play).light_buttons[&"larga"])
			_ignite(play)
			await _settle()
			_check_controls(play.get_node("%Safe"), area, "%s %d combattimento" % [canvas, number])
			eq(_places(_panel(play).buttons.values()), upgrades, "%s: i potenziamenti restano fermi" % canvas)
			frames.append(_frame(play))
			eq(frames.count(frames[0]), frames.size(), "%s: non si sposta nulla" % canvas)
			_free()


## Nella scelta dell'ordine si legge la fascia di ognuno, tutta su una riga.
func test_order_screen_names_the_bands() -> void:
	for canvas in CANVASES:
		_open_viewport(canvas)
		var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
		screen.state = RunState.new_run(1)
		screen.late = [&"pescatore", &"cieco"]
		_viewport.add_child(screen)
		await _settle()
		for id in Db.ids(&"personaggi"):
			screen.tiles[id].pressed.emit()
			await _settle()
			var tag: Label = screen.entries[id].get_node("%Tag")
			var band := Db.text("fascia.%s" % Db.character(id).fascia)
			ok("\nFascia: %s · danno %s ·" % [band, Db.number(Db.character(id).danno)] in tag.text, tag.text)
			eq(tag.get_line_count(), 2, "%s: %s" % [canvas, tag.text])
		_viewport.free()


func _places(controls: Array) -> Array:
	return controls.map(func(control: Control) -> Rect2: return control.get_global_rect())


## I posti di ciò che si vede sempre: campo, personaggi, linguette e pagina.
func _frame(play: Play) -> Array:
	return _places([play.get_node("%Space"), play.get_node("%Crew"), _panel(play).get_node("%TowerTab"),
			_panel(play).get_node("%HeroTab"), _panel(play).get_node("Pages")])


## Per ogni fascia, dall'alto: il suo nome e poi chi la usa.
func _rows(play: Play) -> Array:
	return _panel(play).band_rows.map(func(row: BandRow) -> Array: return _texts(row))


func _band_names(mode: StringName) -> Array:
	return Bands.ALL.map(func(band: StringName) -> String:
		var name: String = {&"cuore": "Cuore", &"centro": "Centro", &"bordo": "Bordo"}[band]
		return "%s ×%s" % [name, Db.number(Bands.strength(mode))] if band in Bands.lit_in(mode) else name + " spento")


## L'unica pagina che si vede.
func _page(play: Play) -> String:
	var shown := PAGES.filter(func(page: String) -> bool: return _panel(play).get_node(page).is_visible_in_tree())
	eq(shown.size(), 1, str(shown))
	return shown[0]


func _pressed_tabs(play: Play) -> Array:
	return ["%TowerTab", "%HeroTab"].filter(func(tab: String) -> bool: return _panel(play).get_node(tab).button_pressed)


func _panel(play: Play) -> ControlPanel:
	return play.get_node("%Panel")


## La schermata appena aperta, passato il riparo dai doppi tocchi.
func _light_play(number: int, canvas := CANVASES[1]) -> Play:
	var play := await _play(number, canvas)
	_run(play, Play.GUARD_S + FRAME_S)
	return play


func _tap_on(control: Control) -> void:
	_tap(control.get_global_rect().get_center())
