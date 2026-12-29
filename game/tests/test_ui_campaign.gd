extends CampaignCase
## La pagina della campagna da sola: la scala, il riquadro della notte scelta, la scorta e le conferme.

var _screen: CampaignScreen
## I segnali mandati dalla pagina, in ordine.
var _sent: Array = []


func test_first_time() -> void:
	await _page(0)
	eq(_screen.night, 1)
	eq(_screen.get_node("%Stair").steps.size(), Nights.total())
	_check_closed_from(2)
	eq([_screen.get_node("%News").visible, _screen.get_node("%Notice").visible, _screen.get_node("%AidRow").visible],
			[false, false, false])
	eq(_text("%Start"), "Comincia")
	await _press("%Start")
	eq(_sent, [[1, false]])
	_viewport.free()


## Ogni notte aperta racconta le sue regole, prese dai dati; quelle dopo solo il numero.
func test_every_night_tells_its_rules() -> void:
	for night in range(1, Nights.count() + 1):
		await _page(night - 1)
		eq(_screen.night, night, "si apre su quella da giocare")
		_check_closed_from(night + 1)
		ok(_step_title(night) == Story.title(night), "notte %d: titolo" % night)
		eq(_text("%Night"), "Notte %d · %d round" % [night, Nights.rounds(night)])
		eq(_screen.get_node("%Moons").count, Nights.moons(night))
		eq(_screen.get_node("%Moons").accessibility_name, "Difficoltà: %d su 5" % Nights.moons(night))
		eq(_screen.get_node("%Heroes").find_children("*", "TextureRect", false, false).size(), Nights.heroes(night).size())
		eq(_screen.get_node("%Bosses").get_child_count(), Nights.places(night))
		eq(_text("%Rules"), "\n".join(Play.rule_lines(night)))
		eq(_screen.get_node("%Rules").visible, not Play.rule_lines(night).is_empty())
		# Con una squadra sola la schermata che mostra i boss si salta: gli occhi si vedono almeno qui.
		for eyes: TextureRect in _screen.get_node("%Bosses").find_children("*", "TextureRect", true, false):
			ok(eyes.is_visible_in_tree() and eyes.texture != null and eyes.size.x >= eyes.texture.get_size().x
					and eyes.size.y >= eyes.texture.get_size().y, "notte %d: occhi del boss" % night)
		_viewport.free()


## I boss si vedono dagli occhi: il nome non c'è, nemmeno per chi ascolta.
func test_bosses_have_no_name() -> void:
	await _page(Nights.count())
	for night in range(1, Nights.count() + 1):
		_screen._choose(night)
		for node in _screen.find_children("*", "Control", true, false):
			var words: String = (node.accessibility_name + " " + node.tooltip_text + " "
					+ (node.text if node is Label or node is Button else "")).to_lower()
			for kind in Db.ids(&"boss"):
				ok(Db.text("boss.%s.nome" % kind).to_lower() not in words, "notte %d: %s" % [night, kind])
	_viewport.free()


func test_lamps_and_marks() -> void:
	await _page(4, [2])
	for night in range(1, Nights.total() + 1):
		var step: StairStep = _screen.get_node("%Stair").steps[night]
		eq(step._lamp, StairStep.LIT if night <= 4 else StairStep.WAITING if night == 5 else StairStep.CLOSED, "lume %d" % night)
		eq(step.get_node("%Note").text, "con la scorta" if night == 2 else "", "segno %d" % night)
	for state: Array in [[1, "vinta"], [2, "vinta con la scorta"], [5, "da giocare"], [6, "???"]]:
		var spoken: String = _screen.get_node("%Stair").steps[state[0]].accessibility_name
		ok(spoken.begins_with("Notte %d, " % state[0]) and spoken.ends_with(", " + state[1]), "a voce, notte %d" % state[0])
	_viewport.free()


## Vinte tutte quelle che ci sono, ma la campagna non è intera.
func test_after_the_last_night() -> void:
	_set_nights(6)
	await _page(Nights.count())
	eq(_screen.night, Nights.count())
	eq([_screen.get_node("%News").is_visible_in_tree(), _text("%News")], [true, "Le altre notti arrivano con la prossima versione."])
	_check_closed_from(Nights.count() + 1)
	_check_lamps(StairStep.LIT, Nights.count())
	_check_usual_look(Nights.count())
	eq(_text("%Start"), "Gioca di nuovo")
	_viewport.free()
	Db.reset()


## Finita vuol dire tutte: con l'ultima ancora da vincere la pagina è quella di sempre.
func test_one_night_to_go() -> void:
	_set_nights(Nights.total())
	await _page(Nights.total() - 1)
	eq([_screen.night, _text("%Start"), _screen.get_node("%News").visible], [Nights.total(), "Comincia", false])
	_check_lamps(StairStep.LIT, Nights.total() - 1)
	eq(_screen.get_node("%Stair").is_over, false)
	_check_usual_look(Nights.total() - 1)
	_viewport.free()
	Db.reset()


## Vinte tutte, la pagina cambia e resta così anche con una notte in corso o persa di nuovo. Si rigioca tutto.
func test_whole_campaign() -> void:
	_set_nights(Nights.total())
	for run: Dictionary in [{}, {night = 12, round = 3}]:
		await _page(Nights.total(), [2], run, {7: _aid_after()})
		var label := str(run)
		eq(_screen.night, run.get("night", Nights.total()), label)
		eq(_screen.get_node("%News").visible, false, label)
		eq(_screen.get_node("%Stair").is_over, true, label)
		_check_lamps(StairStep.OUT, Nights.total())
		_check_final_look(label)
		_check_in_sight(label)
		eq(_screen.get_node("%Stair").steps[2].get_node("%Note").text, "con la scorta")
		for night in range(1, Nights.total() + 1):
			var step: StairStep = _screen.get_node("%Stair").steps[night]
			eq(step.disabled, false, "notte %d" % night)
			ok(step.accessibility_name.begins_with("Notte %d, " % night), "a voce, notte %d" % night)
		_viewport.free()
	await _page(Nights.total())
	for night: int in [1, 17, Nights.total()]:
		if night != _screen.night:
			await _choose(night)
		eq([_screen.night, _text("%Start")], [night, "Gioca di nuovo"])
		await _press("%Start")
		eq(_sent[-1], [night, false])
	_viewport.free()
	Db.reset()


func test_whole_campaign_layout() -> void:
	_set_nights(Nights.total())
	for canvas in CANVASES:
		await _page(Nights.total(), [Nights.total()], {}, {Nights.total(): _aid_after()}, canvas)
		var scroll: ScrollContainer = _screen.get_node("%Scroll")
		for at: int in [scroll.scroll_vertical, 0, 900, 100000]:
			scroll.scroll_vertical = at
			await _settle()
			_check_controls(_screen, _screen.get_global_rect(), "%s a %d" % [canvas, at])
		_viewport.free()
	Db.reset()


func test_choosing_another_night() -> void:
	await _page(3)
	await _choose(2)
	eq([_screen.night, _text("%Start"), _sent], [2, "Gioca di nuovo", ["changed"]])
	for night in range(1, 5):
		eq(_screen.get_node("%Stair").steps[night].theme_type_variation, &"StepChosen" if night == 2 else &"Step")
	await _choose(5)
	eq(_screen.night, 2, "una notte chiusa non si sceglie")
	await _press("%Start")
	eq(_sent, ["changed", [2, false]])
	_viewport.free()


## C'è solo dopo tante sconfitte, spento, e si rispegne cambiando notte.
func test_aid() -> void:
	var aid: Dictionary = Db.rules().campagna.scorta
	for defeats: int in [0, _aid_after() - 1, _aid_after()]:
		await _page(2, [], {}, {3: defeats, 1: _aid_after()})
		eq(_screen.get_node("%AidRow").visible, defeats == _aid_after(), "%d sconfitte" % defeats)
		if defeats == _aid_after():
			eq([_screen.get_node("%Aid").button_pressed, _text("%Aid")], [false, "No"])
			ok(str(aid.salute) in _text("%AidNote") and str(aid.olio) in _text("%AidNote"), _text("%AidNote"))
			await _press("%Aid")
			eq(_text("%Aid"), "Sì")
			await _choose(1)
			eq([_screen.get_node("%AidRow").visible, _screen.get_node("%Aid").button_pressed], [true, false], "un'altra notte")
			await _choose(2)
			eq(_screen.get_node("%AidRow").visible, false)
			await _press("%Start")
			await _choose(3)
			await _press("%Aid")
			await _press("%Start")
			eq(_sent.filter(func(sent: Variant) -> bool: return sent is Array), [[2, false], [3, true]])
		_viewport.free()


func test_run_in_progress() -> void:
	await _page(4, [], {night = 3, round = 7})
	eq(_screen.night, 3, "si apre su quella in corso")
	eq([_text("%Continue"), _screen.get_node("%Start").visible], ["Continua · Round 7 di %d" % Nights.rounds(3), false])
	eq(_screen.get_node("%Stair").steps[3].get_node("%Note").text, "in corso, round 7")
	await _press("%Continue")
	eq(_sent, ["continue"])
	await _press("%Restart")
	eq(_text("%ConfirmTitle"), "Cominciare da capo?")
	eq(_text("%ConfirmNote"), "La notte 3 è al round 7: dovrai ricominciarla.")
	eq(_screen.get_node("%Details").visible, false)
	await _press("%No")
	eq([_screen.get_node("%Confirm").visible, _screen.get_node("%Details").visible], [false, true])
	await _press("%Restart")
	await _press("%Yes")
	eq(_sent, ["continue", "changed", "changed", "changed", [3, false]])
	_viewport.free()


func test_another_night_asks_before_replacing() -> void:
	await _page(4, [], {night = 3, round = 7})
	await _choose(1)
	await _press("%Start")
	eq([_text("%ConfirmTitle"), _text("%Yes")], ["Lasciare la notte in corso?", "Comincia la notte 1"])
	eq(_sent, ["changed", "changed"], "prima chiede")
	# Toccare un altro gradino è cambiare idea.
	await _choose(2)
	eq([_screen.get_node("%Confirm").visible, _screen.night], [false, 2])
	await _press("%Start")
	await _press("%Yes")
	eq(_sent[-1], [2, false])
	_viewport.free()


## Con la scorta e una notte in corso, l'interruttore dice che vale solo ricominciando.
func test_aid_with_a_run_in_progress() -> void:
	await _page(2, [], {night = 3, round = 2}, {3: _aid_after()})
	ok(_text("%AidNote").ends_with("La notte conta lo stesso. Per averla, comincia da capo."))
	await _press("%Aid")
	await _press("%Restart")
	await _press("%Yes")
	eq(_sent[-1], [3, true])
	_viewport.free()


## Chi sta già giocando con la scorta la tiene anche da capo, se non la spegne.
func test_run_with_the_aid_keeps_it() -> void:
	await _page(2, [], {night = 3, round = 2, aid = true}, {3: _aid_after(), 1: _aid_after()})
	eq([_screen.get_node("%Aid").button_pressed, _text("%Aid")], [true, "Sì"])
	ok(_text("%AidNote").ends_with("La notte conta lo stesso."), "ce l'ha già")
	await _choose(1)
	eq(_screen.get_node("%Aid").button_pressed, false, "vale solo per quella notte")
	await _choose(3)
	await _press("%Restart")
	await _press("%Yes")
	eq(_sent[-1], [3, true])
	_viewport.free()


## Ritoccare il gradino già scelto non cambia niente: chiude solo la domanda.
func test_touching_the_chosen_step_again() -> void:
	await _page(2, [], {night = 1, round = 2}, {3: _aid_after()})
	await _choose(3)
	await _press("%Aid")
	await _choose(3)
	eq([_screen.night, _screen.get_node("%Aid").button_pressed], [3, true])
	await _press("%Start")
	eq(_screen.get_node("%Confirm").visible, true)
	await _choose(3)
	eq([_screen.get_node("%Confirm").visible, _screen.get_node("%Aid").button_pressed], [false, true])
	_viewport.free()


## Si può aprire su una notte precisa, che viene prima di quella in corso. Una ancora chiusa non conta.
func test_opening_on_a_given_night() -> void:
	for case: Array in [[0, {}, 5], [2, {}, 2], [2, {night = 3, round = 2}, 2], [0, {night = 3, round = 2}, 3], [6, {}, 5]]:
		_screen = _new_page(4, [], case[1])
		_screen.first_night = case[0]
		await _open_alone(_screen)
		eq(_screen.night, case[2], str(case))
		_check_in_sight(str(case))
		_viewport.free()


func test_problems_with_the_saved_night() -> void:
	for problem: String in ["unreadable", "outdated"]:
		_screen = _new_page(2)
		_screen.set(problem, true)
		await _open_alone(_screen)
		eq(_screen.get_node("%Notice").is_visible_in_tree(), true)
		eq(_text("%Notice"), Db.text("campagna.illeggibile" if problem == "unreadable" else "campagna.versione"))
		_viewport.free()


## La notte da giocare si vede tutta appena si apre, a ogni misura; tutta la scala si raggiunge scorrendo.
func test_opens_on_the_night_to_play() -> void:
	for canvas in CANVASES:
		for won in Nights.count() + 1:
			await _page(won, [], {}, {}, canvas)
			_check_in_sight("%s, %d vinte" % [canvas, won])
			_viewport.free()
		# Il riquadro della 5 è il più alto: anche toccandola in fondo alla scala che si vede, resta in vista.
		await _page(Nights.count(), [], {night = 5, round = 1}, {5: _aid_after()}, canvas)
		await _choose(3)
		var scroll: ScrollContainer = _screen.get_node("%Scroll")
		var step: Control = _screen.get_node("%Stair").steps[5]
		scroll.scroll_vertical = ceili(step.position.y + step.size.y - scroll.size.y)
		var height := scroll.size.y
		await _choose(5)
		ok(scroll.size.y < height, "%s: il riquadro cresce" % canvas)
		_check_in_sight("%s, scelta in fondo" % canvas)
		_viewport.free()


func test_dragging_scrolls_without_choosing() -> void:
	await _page(4)
	var scroll: ScrollContainer = _screen.get_node("%Scroll")
	var before := scroll.scroll_vertical
	var at: Vector2 = _screen.get_node("%Stair").steps[4].get_global_rect().get_center()
	_touch(at, true)
	for i in 12:
		_move(at + Vector2(0, 10 * i))
		await _settle()
	_touch(at + Vector2(0, 110), false)
	await _settle()
	ok(scroll.scroll_vertical < before - 60, "scorre: da %d a %d" % [before, scroll.scroll_vertical])
	eq([_screen.night, _sent], [5, []], "senza scegliere")
	_viewport.free()


## Il riquadro più alto possibile, a ogni misura e in ogni punto della scala.
func test_layout() -> void:
	_four_heroes()
	for canvas in CANVASES:
		for case: Array in [[0, {}, {}], [Nights.count(), {}, {}], [2, {}, {3: _aid_after()}],
				[4, {night = 5, round = 10}, {5: _aid_after()}], [Nights.count(), {night = 5, round = 10}, {5: _aid_after()}],
				[Nights.count(), {night = FOUR, round = 15}, {FOUR: _aid_after()}]]:
			_screen = _new_page(case[0], [1, 2, 3, 4, 5] as Array[int], case[1], case[2])
			_screen.outdated = case[1].is_empty()
			_open_viewport(canvas)
			var box := MarginContainer.new()
			box.size = canvas
			Play.set_margins(box, PHONE_MARGINS)
			_viewport.add_child(box)
			box.add_child(_screen)
			await _settle()
			var label := "%s %s" % [canvas, case]
			_check_in_sight(label)
			ok(_screen.get_node("%Scroll").size.y >= 3.0 * Stair.FLOOR_PX, "%s: della scala si vede poco, %s" % [
					label, _screen.get_node("%Scroll").size])
			for at: int in [_screen.get_node("%Scroll").scroll_vertical, 0, 900, 100000]:
				_screen.get_node("%Scroll").scroll_vertical = at
				await _settle()
				_check_controls(_screen, _screen.get_global_rect(), "%s a %d" % [label, at])
			if not case[1].is_empty():
				_screen.get_node("%Restart").pressed.emit()
				await _settle()
				_check_controls(_screen, _screen.get_global_rect(), label + " conferma")
			_viewport.free()
	Db.reset()


func _check_lamps(expected: Dictionary, last: int) -> void:
	for night in range(1, last + 1):
		eq(_screen.get_node("%Stair").steps[night]._lamp, expected, "lume %d" % night)


## I colori della pagina prima della fine: calde le notti vinte, fredde le altre, e la lanterna in cima è spenta.
func _check_usual_look(won: int) -> void:
	var stair: Stair = _screen.get_node("%Stair")
	eq(_tower("over_px"), 0.0, "luce dall'alto")
	eq(stair.glass(), Stair.GLASS, "vetri")
	for night in range(1, Nights.total() + 1):
		eq(_tower("lit")[night - 1], int(night <= won), "alone %d" % night)
		eq(stair.stone(night, stair.floor_y(night)), Stair.WARM if night <= won else Stair.COLD, "pietra %d" % night)


## A campagna finita non c'è più niente di caldo, e i vetri in cima sono più scuri del cielo che hanno dietro.
func _check_final_look(label: String) -> void:
	var stair: Stair = _screen.get_node("%Stair")
	ok(_tower("over_px") > 0.0, "%s: luce dall'alto" % label)
	for night in range(1, Nights.total() + 1):
		eq(_tower("lit")[night - 1], 0, "%s: alone %d" % [label, night])
		var stone := stair.stone(night, stair.floor_y(night))
		ok(stone.top.b > stone.top.r and stone.side.b > stone.side.r, "%s: pietra %d" % [label, night])
	eq(_tower("over_sky"), Stair.OVER_SKY, label)
	# Il cielo a metà dei vetri, come nello shader ma senza il colore della notte: quello vero è un po' più chiaro.
	var middle := stair.floor_y(Nights.total()) - Stair.FLOOR_PX - Stair.GLASS_PX.y / 2.0
	var sky := Stair.OVER_SKY * (1.0 - smoothstep(0.0, _tower("over_px"), middle))
	ok(stair.glass().get_luminance() < sky.get_luminance(), "%s: vetri %s, cielo %s" % [label, stair.glass(), sky])


func _tower(parameter: String) -> Variant:
	return (_screen.get_node("%Stair/%Tower").material as ShaderMaterial).get_shader_parameter(parameter)


func _new_page(won: int, aided: Array[int] = [], run := {}, defeats := {}) -> CampaignScreen:
	var page: CampaignScreen = load("res://ui/campaign.tscn").instantiate()
	page.profile = _progress(SaveStore.new(temp_dir()).profile(), won, aided)
	for night: int in defeats:
		_lose(page.profile, night, defeats[night])
	page.run = run
	_sent = []
	page.night_requested.connect(func(night: int, aid: bool) -> void: _sent.append([night, aid]))
	page.continue_requested.connect(func() -> void: _sent.append("continue"))
	page.page_changed.connect(func() -> void: _sent.append("changed"))
	return page


func _page(won: int, aided: Array[int] = [], run := {}, defeats := {}, canvas := PHONE) -> void:
	_screen = _new_page(won, aided, run, defeats)
	await _open_alone(_screen, canvas)


func _text(node: String) -> String:
	return _screen.get_node(node).text


func _step_title(night: int) -> String:
	return _screen.get_node("%Stair").steps[night].get_node("%Title").text


func _press(node: String) -> void:
	var button: Button = _screen.get_node(node)
	ok(button.is_visible_in_tree(), "%s si vede" % node)
	_tap(button.get_global_rect().get_center())
	await _settle()


func _choose(night: int) -> void:
	var step: Control = _screen.get_node("%Stair").steps[night]
	_screen.get_node("%Scroll").ensure_control_visible(step)
	await _settle()
	_tap(step.get_global_rect().get_center())
	await _settle()


func _check_in_sight(label: String) -> void:
	var scroll: Control = _screen.get_node("%Scroll")
	var step: Control = _screen.get_node("%Stair").steps[_screen.night]
	ok(scroll.get_global_rect().encloses(step.get_global_rect()), "%s: la notte scelta non si vede" % label)


## Da questa notte in su non si tocca nulla, e il titolo non c'è da nessuna parte.
func _check_closed_from(first: int) -> void:
	var steps: Dictionary = _screen.get_node("%Stair").steps
	for night in range(1, Nights.total() + 1):
		eq([steps[night].disabled, _step_title(night) == "???"], [night >= first, night >= first], "notte %d" % night)
	for night in range(first, Nights.count() + 1):
		for node in _screen.find_children("*", "Control", true, false):
			ok(Story.title(night) not in node.accessibility_name + node.tooltip_text
					+ (node.text if node is Label or node is Button else ""), "il titolo della notte %d si legge già" % night)
