extends FlowCase
## Ogni schermata per conto suo: scelte e testi.


## Il tocco riempie il primo posto libero; il secondo lo svuota, e gli altri restano dove sono.
func test_order_is_the_order_of_taps() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	var screen: OrderScreen = _main.screen
	eq(screen.slots.map(func(slot: HeroTile) -> String: return slot.get_node("%Caption").text),
			["1 · Round 1-5", "2 · Round 6-10", "3 · Round 11-15"])
	eq(screen.tiles.keys(), Db.first_heroes())
	for id: StringName in [&"becchino", &"cerusico", &"guardiano"]:
		eq(screen.get_node("%Confirm").disabled, true)
		await _tap_on(screen.tiles[id])
	eq(screen.get_node("%Confirm").disabled, false)
	eq(_marks(screen), ["1", "", "3", "2"])
	await _tap_on(screen.tiles[&"becchino"])
	eq(screen.places, [&"", &"cerusico", &"guardiano"] as Array[StringName])
	eq([screen.get_node("%Confirm").disabled, screen.slots[0].disabled, screen.slots[1].disabled], [true, true, false])
	await _tap_on(screen.tiles[&"veggente"])
	eq(screen.places, [&"veggente", &"cerusico", &"guardiano"] as Array[StringName], "nel posto rimasto vuoto")
	# Anche toccando il posto si libera.
	await _tap_on(screen.slots[1])
	eq(_marks(screen), ["", "1", "3", ""])
	await _tap_on(screen.tiles[&"cerusico"])
	await _tap_on(screen.get_node("%Confirm"))
	eq(_main.controller.state.char_order, [&"veggente", &"cerusico", &"guardiano"] as Array[StringName])
	await _close()


## Con i posti pieni il quarto si legge soltanto, e si dice perché non entra.
func test_fourth_hero_is_only_read() -> void:
	var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
	screen.state = RunState.new_run(1)
	await _open_alone(screen)
	var guide: Label = screen.get_node("%Guide")
	var usual := guide.text
	eq(usual, "Scegline 3 su 4, nell'ordine in cui combatteranno. Chi aspetta intanto aiuta.")
	eq(screen.entries.values().any(func(e: Entry) -> bool: return e.visible), false, "prima di toccare c'è solo come si fa")
	for id in Db.first_heroes():
		screen.tiles[id].pressed.emit()
		eq(screen.entries.values().filter(func(e: Entry) -> bool: return e.visible), [screen.entries[id]], id)
	eq(screen.places, [&"becchino", &"veggente", &"guardiano"] as Array[StringName])
	ok("al completo" in guide.text, guide.text)
	screen.tiles[&"becchino"].pressed.emit()
	eq(guide.text, usual)
	screen.tiles[&"cerusico"].pressed.emit()
	eq(screen.places[0], &"cerusico")
	_viewport.free()


## Chi arriva a campagna finita si vede solo allora: il conto di chi c'è non ne parla prima.
func test_last_hero_appears_at_the_end() -> void:
	for late: Array in [[], [&"pescatore"], [&"pescatore", &"cieco"]]:
		var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
		screen.state = RunState.new_run(1)
		screen.late.assign(late)
		await _open_alone(screen)
		eq(&"pescatore" in screen.tiles, not late.is_empty())
		ok("Scegline 3 su %d," % (4 + late.size()) in screen.get_node("%Guide").text, screen.get_node("%Guide").text)
		_viewport.free()


## I boss si vedono in ordine d'arrivo, solo come occhi.
func test_order_shows_boss_eyes() -> void:
	var state := RunState.new_run(1)
	for order: Array in [[&"banco", &"soffio", &"palombaro"], [&"palombaro", &"banco", &"soffio"]]:
		state.boss_order.assign(order)
		var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
		screen.state = state
		await _open_alone(screen)
		for i in 3:
			var cell := screen.get_node("%Bosses").get_child(i)
			eq(cell.get_node("Eyes").get_child(0).texture.atlas.resource_path, "res://art/%s_occhi.png" % order[i])
			eq(cell.get_node("Round").text, "Round %d" % (5 * (i + 1)))
		_viewport.free()


## Con il dito si sceglie toccando; trascinando i testi scorrono e non si sceglie nulla.
func test_dragging_scrolls_without_choosing() -> void:
	var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
	screen.state = RunState.new_run(1)
	await _open_alone(screen, Vector2i(360, 540))
	screen.tiles[&"becchino"].pressed.emit()
	await _settle()
	var scroll := _scroll_of(screen.get_node("%List"))
	var at := scroll.get_global_rect().get_center()
	_touch(at, true)
	for i in 10:
		at.y -= 6.0
		_move(at)
	_touch(at, false)
	await _settle()
	ok(scroll.scroll_vertical > 30, "scorre: %d, alto %s su %s" % [scroll.scroll_vertical, scroll.get_child(0).size, scroll.size])
	eq(screen.places, [&"becchino", &"", &""] as Array[StringName])
	at = screen.tiles[&"cerusico"].get_global_rect().get_center()
	_touch(at, true)
	_touch(at, false)
	eq(screen.places, [&"becchino", &"cerusico", &""] as Array[StringName], "un tocco fermo sceglie")
	eq(scroll.scroll_vertical, 0, "chi si legge adesso si legge dall'inizio")
	_viewport.free()


func test_card_needs_two_taps() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	await _choose_order()
	var screen: CardsScreen = _main.screen
	var offered := _main.controller.state.offered.duplicate()
	eq(screen.get_node("%Confirm").disabled, true)
	await _tap_on(screen.entries[offered[0]].get_node("%Tap"))
	await _tap_on(screen.entries[offered[2]].get_node("%Tap"))
	eq(_main.controller.state.phase, &"card", "toccare una carta non la prende")
	eq([screen.entries[offered[0]].selected, screen.entries[offered[2]].selected], [false, true])
	await _tap_on(screen.get_node("%Confirm"))
	eq(_main.controller.state.stats.cards_taken, [offered[2]])
	await _close()


## Quando entra un nuovo eroe si leggono gli Occhi rimasti; al primo round non ce ne sono ancora.
func test_card_screen_shows_the_eyes_left() -> void:
	for number: int in [1, 6, 11]:
		var screen := _cards_screen([&"presagio", &"epitaffio", &"debito"])
		screen.state.round = number
		screen.state.eyes = 42
		await _open_alone(screen)
		eq("Occhi rimasti: 42" in _texts(screen), number > 1, "round %d" % number)
		eq(screen.get_node("%EyesIcon").is_visible_in_tree(), number > 1)
		_viewport.free()


## Se l'eroe uscito aveva speso, si legge anche quanti ne sono tornati.
func test_card_screen_shows_the_eyes_back() -> void:
	for number: int in [6, 11]:
		var screen := _cards_screen([&"presagio", &"epitaffio", &"debito"])
		screen.state.round = number
		screen.state.eyes = 150
		screen.state.eyes_back = 110
		await _open_alone(screen)
		ok("Occhi: 150 (110 tornati da chi è uscito)" in _texts(screen), str(_texts(screen)))
		_viewport.free()


func test_pact_price_stands_out() -> void:
	for id in Db.ids(&"carte"):
		var screen := _cards_screen([id])
		await _open_alone(screen)
		var prices := screen.find_children("*", "Label", true, false).filter(
				func(l: Label) -> bool: return l.theme_type_variation == &"Price")
		eq(prices.size(), int(Db.card(id).tipo == &"patto"), id)
		if id == &"debito":
			eq(prices[0].text, "Prezzo: per 2 round danno olio solo i boss.")
		_viewport.free()


## Quanto dura una sincronia lo dice la carta: tre valgono solo quando combatte uno dei suoi due, una solo
## quando combatte il Guardiano. Con due eroi in
## squadra combatte sempre uno dei due, e non c'è altro da dire.
func test_synergy_says_when_it_works() -> void:
	const BOTH := "Vale fino all'alba, se combatte uno dei due o se aiutano tutti e due."
	const FIGHTER := "Vale fino all'alba, ma solo quando combatte uno dei due."
	const PAIR := "Vale fino all'alba."
	const ONE := "Vale fino all'alba, ma solo quando combatte il Guardiano."
	for id in Db.ids(&"carte"):
		if Db.card(id).tipo != &"sincronia":
			continue
		var usual := FIGHTER if id in [&"faro_puntato", &"occhio_nel_buio", &"marea_calma"] else BOTH
		for count: int in [2, 3]:
			var screen := _cards_screen([id])
			screen.state.char_order.resize(count)
			await _open_alone(screen)
			eq(_texts(screen).filter(func(text: String) -> bool: return text in [BOTH, FIGHTER, PAIR, ONE]),
					[ONE if id == &"prima_del_raggio" else PAIR if count == 2 else usual], "%s in %d" % [id, count])
			_viewport.free()


func test_result_percentages() -> void:
	eq(ResultScreen.percentages([1.0, 1.0, 1.0] as Array[float]), [34, 33, 33] as Array[int])
	eq(ResultScreen.percentages([0.0, 0.0] as Array[float]), [0, 0] as Array[int])
	eq(ResultScreen.percentages([1.0, 199.0] as Array[float]), [1, 99] as Array[int])
	eq(ResultScreen.percentages([] as Array[float]), [] as Array[int])
	await _open_alone(_result_screen({&"naufrago": 30.0, &"banco": 70.0}))
	var texts := _texts(_viewport)
	for text: String in ["Il Banco", "70% della salute tolta dalle creature", "50%", "30%", "20%", "Sei arrivato al round 9 di 15."]:
		ok(text in texts, "%s in %s" % [text, texts])
	_viewport.free()
	await _open_alone(_result_screen({}))
	ok("Nessuna creatura ha toccato il faro." in _texts(_viewport))
	_viewport.free()


## Quanti eroi ha una notte si vede ovunque: tante caselle, schede e righe, e nessuna vuota.
func test_as_many_places_as_heroes() -> void:
	_four_heroes()
	var cases := {1: "Round 1 di 5", 2: "Round 1 di 10", 0: "Round 1/15", FOUR: "Round 1 di 20"}
	for night: int in cases:
		var count := Nights.places(night)
		var controller := _night_controller(night, 1)
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = controller
		await _open_alone(play)
		play.set_process(false)
		eq(play.get_node("%Hud").get_node("%Round").text, cases[night])
		eq(_shown_children(play.get_node("%Crew")).size(), count, "caselle, notte %d" % night)
		play.get_node("%Crew").opened.emit(controller.state.active())
		var sheet: CharacterSheet = play.get_node("%Sheet")
		eq(_shown_children(sheet.get_node("%Tabs")).size(), count, "schede, notte %d" % night)
		# Da soli non si aiuta mai nessuno, e non c'è un'altra scheda da aprire.
		eq([sheet.get_node("%Passive").visible, sheet.get_node("%Tabs").visible], [count > 1, count > 1])
		_viewport.free()
		controller.state.phase = &"lost"
		var screen := _result_of(controller.state)
		await _open_alone(screen)
		eq(_shown_children(screen.get_node("%Damage")).size(), count, "righe, notte %d" % night)
		ok("Sei arrivato al round 1 di %d." % Nights.rounds(night) in _texts(_viewport))
		_viewport.free()
	Db.reset()


## La squadra di una notte: i suoi posti, i suoi eroi e i suoi boss.
func test_order_of_a_night() -> void:
	_four_heroes()
	var guides := {2: "Tocca gli eroi nell'ordine in cui combatteranno. Chi aspetta intanto aiuta.",
			0: "Scegline 3 su 4, nell'ordine in cui combatteranno. Chi aspetta intanto aiuta."}
	guides[FOUR] = guides[2]
	for night: int in guides:
		var screen := _order_screen(night)
		var chosen: Array[Array] = []
		screen.chosen.connect(func(ids: Array[StringName]) -> void: chosen.append(ids.duplicate()))
		await _open_alone(screen)
		var bosses := _shown_children(screen.get_node("%Bosses"))
		eq(bosses.map(func(cell: Node) -> String: return cell.get_node("Round").text),
				range(1, Nights.places(night) + 1).map(func(i: int) -> String: return "Round %d" % (i * 5)))
		eq(screen.slots.size(), Nights.places(night))
		eq(screen.tiles.keys(), Nights.heroes(night).filter(func(id: StringName) -> bool: return not Db.is_late(id)))
		eq(screen.get_node("%Guide").text, guides[night])
		eq(screen.get_node("%BossTitle").text,
				("I tre boss" if night == 0 else "I boss") + ", nell'ordine in cui arriveranno")
		var team: Array = Nights.teams(night).filter(func(ids: Array) -> bool: return not ids.any(Db.is_late))[-1]
		for id: StringName in team:
			eq(screen.get_node("%Confirm").disabled, true)
			screen.tiles[id].pressed.emit()
		screen.get_node("%Confirm").pressed.emit()
		eq(chosen, [team], "notte %d" % night)
		_viewport.free()
	Db.reset()


## In pausa si rilegge che notte è e cosa cambia. La partita libera non ha niente da dire.
func test_pause_tells_the_rules() -> void:
	var expected := {
		1: ["Notte 1"], 3: ["Notte 3"],
		5: ["Notte 5", "Branco: oltre ai boss e a chi portano con sé, arrivano solo naufraghi e levrieri di sale."],
		6: ["Notte 6", "Nebbia fitta: in preparazione non vedi gli occhi."], 0: [],
	}
	for night: int in expected:
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = _night_controller(night, 1)
		await _open_alone(play)
		play.pause()
		await _settle()
		eq(_texts(play.get_node("%Pause")), ["In pausa"] + expected[night] + ["La partita resta salvata."], "notte %d" % night)
		_viewport.free()


## Tutte tranne "niente artefatti": a chi comincia parlerebbe di una cosa mai vista.
func test_every_rule_can_be_read() -> void:
	for night in range(1, Nights.count() + 1):
		var lines := Play.rule_lines(night)
		eq(lines.size(), Nights.rule_ids(night).filter(func(id: StringName) -> bool: return id != &"niente_artefatti").size()
				+ int(not Nights.together(night).is_empty()))
		for line in lines:
			ok("%s" not in line and "campagna." not in line, line)
	eq(Play.rule_lines(0).size(), 0)


## Chi ha vinto una notte va avanti, chi l'ha persa riprova; vinta la partita libera se ne fa un'altra. Dopo
## l'ultima che c'è resta solo la campagna.
func test_result_buttons() -> void:
	const SIGNALS := {"Menu": "menu_requested", "Riprova": "retry_requested", "Nuova partita": "retry_requested",
			"Campagna": "campaign_requested", "Notte successiva": "next_requested"}
	var cases := [
		[0, &"won", ["Menu", "Nuova partita"]], [0, &"lost", ["Menu", "Riprova"]],
		[1, &"won", ["Campagna", "Notte successiva"]], [1, &"lost", ["Campagna", "Riprova"]],
		[Nights.count(), &"won", ["Campagna"]], [Nights.count(), &"lost", ["Campagna", "Riprova"]],
	]
	for case: Array in cases:
		var where := "notte %d, %s" % [case[0], case[1]]
		var state := _night_controller(case[0], Nights.rounds(case[0])).state
		state.phase = case[1]
		var screen := _result_of(state)
		await _open_alone(screen)
		var said: Array[String] = []
		for id: String in ["menu_requested", "retry_requested", "campaign_requested", "next_requested"]:
			screen.connect(id, func() -> void: said.append(id))
		var buttons := screen.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
			return button.is_visible_in_tree() and not button.text.is_empty())
		eq(buttons.map(func(button: Button) -> String: return button.text), case[2], where)
		eq(buttons.map(func(button: Button) -> bool: return button.theme_type_variation == &"Primary").count(true), 1, where)
		for button: Button in buttons:
			_tap(button.get_global_rect().get_center())
		eq(said, case[2].map(func(text: String) -> String: return SIGNALS[text]), where)
		if case[1] == &"won":
			var line := "%d round, fino all'alba." if case[0] == Nights.total() else "Hai tenuto acceso il faro per tutti i %d\u00a0round."
			ok(line % Nights.rounds(case[0]) in _texts(_viewport), where)
		_viewport.free()


## L'ultimo eroe di una notte non ha nessuno a cui rendere gli Occhi, e non ha più passive da dare.
func test_last_hero_of_a_night() -> void:
	const LAST := "Valgono fino all'alba."
	var notes := {[1, 1]: LAST, [1, 5]: LAST, [2, 1]: "Valgono fino al round 5, poi gli Occhi spesi tornano.",
			[2, 5]: "Ultimo round: poi gli Occhi spesi tornano tutti.", [2, 6]: LAST,
			[0, 6]: "Valgono fino al round 10, poi gli Occhi spesi tornano."}
	for case: Array in notes:
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = _night_controller(case[0], case[1])
		await _open_alone(play)
		eq(play.get_node("%Panel").get_node("%Note").text, notes[case], str(case))
		if case[0] == 2:
			play.get_node("%Crew").opened.emit(play.controller.state.active())
			eq(play.get_node("%Sheet").get_node("%Passive").get_node("%Status").text,
					"Spenta: vale dal round 6" if case[1] < 6 else "Spenta: valeva fino al round 5", str(case))
		_viewport.free()


func _order_screen(night: int) -> OrderScreen:
	var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
	screen.state = RunState.new_run(1, night)
	return screen


func _result_of(state: RunState) -> ResultScreen:
	var screen: ResultScreen = load("res://ui/result.tscn").instantiate()
	screen.state = state
	return screen


## Il numero del posto accanto a ogni eroe.
func _marks(screen: OrderScreen) -> Array:
	return screen.tiles.values().map(func(tile: HeroTile) -> String: return tile.get_node("%Place").text)
