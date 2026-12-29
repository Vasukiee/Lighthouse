extends FlowCase
## Ogni schermata per conto suo: scelte e testi.


## Il tocco riempie il primo posto libero; il secondo lo svuota, e gli altri restano dove sono.
func test_order_is_the_order_of_taps() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%New"))
	var screen: OrderScreen = _main.screen
	eq(screen.slots.map(func(slot: HeroTile) -> String: return slot.get_node("%Caption").text),
			["1 · Round 1-5", "2 · Round 6-10", "3 · Round 11-15"])
	eq(screen.tiles.keys(), Db.ids(&"personaggi"))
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
	for id in Db.ids(&"personaggi"):
		screen.tiles[id].pressed.emit()
		eq(screen.entries.values().filter(func(e: Entry) -> bool: return e.visible), [screen.entries[id]], id)
	eq(screen.places, [&"becchino", &"veggente", &"guardiano"] as Array[StringName])
	ok("al completo" in guide.text, guide.text)
	screen.tiles[&"becchino"].pressed.emit()
	eq(guide.text, usual)
	screen.tiles[&"cerusico"].pressed.emit()
	eq(screen.places[0], &"cerusico")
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
			eq(cell.get_node("Eyes").texture.atlas.resource_path, "res://art/%s_occhi.png" % order[i])
			eq(cell.get_node("Round").text, "Round %d" % (5 * (i + 1)))
		_viewport.free()


## Con il dito si sceglie toccando; trascinando i testi scorrono e non si sceglie nulla.
func test_dragging_scrolls_without_choosing() -> void:
	var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
	screen.state = RunState.new_run(1)
	await _open_alone(screen, Vector2i(360, 560))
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
	await _tap_on(_main.screen.get_node("%New"))
	await _choose_order()
	var screen: CardsScreen = _main.screen
	var offered := _main.controller.state.offered.duplicate()
	eq(screen.get_node("%Confirm").disabled, true)
	await _tap_on(screen.entries[offered[0]].get_node("%Tap"))
	await _tap_on(screen.entries[offered[2]].get_node("%Tap"))
	eq(_main.controller.state.phase, &"card", "toccare una carta non la prende")
	eq(screen.entries[offered[0]].theme_type_variation, &"Cell")
	eq(screen.entries[offered[2]].theme_type_variation, &"Active")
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


## Quanto dura una sincronia lo dice la carta: tre valgono solo quando combatte uno dei suoi due.
func test_synergy_says_when_it_works() -> void:
	const BOTH := "Vale fino all'alba, se combatte uno dei due o se aiutano tutti e due."
	const FIGHTER := "Vale fino all'alba, ma solo quando combatte uno dei due."
	for id in Db.ids(&"carte"):
		if Db.card(id).tipo != &"sincronia":
			continue
		var screen := _cards_screen([id])
		await _open_alone(screen)
		var only_fighters := id in [&"faro_puntato", &"occhio_nel_buio", &"marea_calma"]
		eq([BOTH in _texts(screen), FIGHTER in _texts(screen)], [not only_fighters, only_fighters], id)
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


## Il numero del posto accanto a ogni eroe.
func _marks(screen: OrderScreen) -> Array:
	return screen.tiles.values().map(func(tile: HeroTile) -> String: return tile.get_node("%Place").text)
