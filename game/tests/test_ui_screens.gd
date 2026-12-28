extends FlowCase
## Ogni schermata per conto suo: scelte e testi.


func test_order_is_the_order_of_taps() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%New"))
	var screen: OrderScreen = _main.screen
	eq(screen.get_node("%Confirm").disabled, true)
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		screen.entries[id].tapped.emit()
	eq(screen.get_node("%Confirm").disabled, false)
	eq(_badges(screen), ["Round 1-5", "Round 6-10", "Round 11-15"])
	screen.entries[&"becchino"].tapped.emit()
	eq(screen.get_node("%Confirm").disabled, true)
	eq(_badges(screen), ["", "Round 1-5", "Round 6-10"], "gli altri avanzano")
	screen.entries[&"becchino"].tapped.emit()
	await _tap_on(screen.get_node("%Confirm"))
	eq(_main.controller.state.char_order, [&"veggente", &"guardiano", &"becchino"] as Array[StringName])
	_close()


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


## Con il dito si sceglie toccando; trascinando la lista scorre e non si sceglie nulla.
func test_dragging_scrolls_without_choosing() -> void:
	var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
	screen.state = RunState.new_run(1)
	await _open_alone(screen)
	var scroll := _scroll_of(screen.get_node("%List"))
	var at := scroll.get_global_rect().get_center()
	_touch(at, true)
	for i in 10:
		at.y -= 6.0
		_move(at)
	_touch(at, false)
	await _settle()
	ok(scroll.scroll_vertical > 30, "scorre: %d" % scroll.scroll_vertical)
	eq(screen.order.size(), 0)
	_touch(at, true)
	_touch(at, false)
	eq(screen.order.size(), 1, "un tocco fermo sceglie")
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
	_close()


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


func test_pact_price_stands_out() -> void:
	for id in Db.ids(&"carte"):
		var screen := _cards_screen([id])
		await _open_alone(screen)
		var prices := screen.find_children("*", "Label", true, false).filter(
				func(l: Label) -> bool: return l.theme_type_variation == &"Price")
		eq(prices.size(), int(Db.card(id).tipo == &"patto"), id)
		if id == &"debito":
			eq(prices[0].text, "Prezzo: per 5 round danno olio solo i boss.")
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


func test_diary() -> void:
	var screen: DiaryScreen = load("res://ui/diary.tscn").instantiate()
	screen.known = [&"naufrago", &"banco"]
	await _open_alone(screen)
	var texts := _texts(screen)
	eq(texts.count("???"), 8)
	for text: String in ["Naufrago", "Marinaio annegato, coperto di alghe.\nCammina dritto, in branco.", "Il Banco"]:
		ok(text in texts, text)
	var pictures := screen.find_children("Icon", "TextureRect", true, false).filter(
			func(t: TextureRect) -> bool: return t.is_visible_in_tree())
	eq(pictures.size(), 2, "di chi non si conosce non si vedono nemmeno gli occhi")
	_viewport.free()


func _badges(screen: OrderScreen) -> Array:
	return Db.ids(&"personaggi").map(func(id: StringName) -> String: return screen.entries[id].get_node("%Badge").text)
