extends FlowCase
## La disposizione delle schermate, con i testi più lunghi.


## A ogni misura, con i testi più lunghi, ogni schermata sta dentro e si può toccare.
func test_layout() -> void:
	var longest := Db.ids(&"carte").duplicate()
	longest.sort_custom(func(a: StringName, b: StringName) -> bool:
		return Db.card_effect(a).length() > Db.card_effect(b).length())
	for canvas in CANVASES:
		for problem: String in ["", "unreadable", "outdated"]:
			var menu: MenuScreen = load("res://ui/menu.tscn").instantiate()
			menu.unreadable = problem == "unreadable"
			menu.outdated = problem == "outdated"
			menu.run = {round = 15} if problem.is_empty() else {}
			# Le scritte più lunghe della campagna: tutte vinte, oppure una in corso.
			menu.night = Nights.count() + 1
			menu.night_run = {night = Nights.count(), round = 10} if problem == "outdated" else {}
			menu.maps_open = problem != "unreadable"
			menu.map_run = {night = Maps.FIRST, round = 10} if problem == "outdated" else {}
			menu.update = "100.100.100"
			await _check_screen(menu, canvas, "menu " + problem, false)
			# Sul telefono i bordi tolgono spazio.
			Play.set_margins(menu.get_node("Page"), PHONE_MARGINS + Vector4(10, 10, 10, 10))
			await _settle()
			_check_controls(menu, Rect2(Vector2.ZERO, canvas), "%s menu %s con i bordi" % [canvas, problem])
			if problem.is_empty():
				menu.get_node("%Free").pressed.emit()
				await _settle()
				_check_controls(menu, Rect2(Vector2.ZERO, canvas), "%s conferma" % canvas)
			_viewport.free()
		var order: OrderScreen = load("res://ui/order.tscn").instantiate()
		order.state = RunState.new_run(1)
		order.late = [&"pescatore", &"cieco"]
		await _check_screen(order, canvas, "ordine", true)
		# Ogni eroe si tocca senza scorrere, e di lui si legge almeno a cosa serve.
		for id in Db.ids(&"personaggi"):
			order.tiles[id].pressed.emit()
			await _settle()
			_check_controls(order, Rect2(Vector2.ZERO, canvas), "%s ordine, %s" % [canvas, id])
			var list: Rect2 = order.get_node("%List").get_parent().get_global_rect()
			ok(order.entries[id].get_node("%Tag").get_global_rect().end.y <= list.end.y, "%s: %s non si legge" % [canvas, id])
		_viewport.free()
		var cards := _cards_screen(longest.slice(0, 3))
		cards.state.round = 6
		cards.state.eyes = 999
		cards.state.eyes_back = 480
		await _check_screen(cards, canvas, "carte", false)
		_viewport.free()
		var result := _result_screen({&"levriero": 100.0})
		result.state.stats.cards_taken = longest.slice(0, 3)
		result.discoveries = Bestiary.ids()
		# Con le carte più lunghe scorre: sopra c'è l'isola, e una sfumatura dice che sotto c'è altro.
		await _check_screen(result, canvas, "fine", true)
		_viewport.free()
		await _check_screen(load("res://ui/settings.tscn").instantiate(), canvas, "impostazioni", false)
		_viewport.free()
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = Play.debug_controller(1)
		await _open_alone(play, canvas)
		play.set_process(false)
		play.apply_safe_margins(PHONE_MARGINS)
		await _settle()
		_check_controls(play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), "%s prima preparazione" % canvas)
		play.get_node("%Panel").get_node("%TowerTab").button_pressed = true
		await _settle()
		_check_controls(play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), "%s prima preparazione, Faro" % canvas)
		_viewport.free()


## Da uno a quattro eroi, in una notte o nella partita libera, ogni schermata sta dentro e si può toccare.
func test_any_number_of_heroes_fits() -> void:
	_four_heroes()
	for canvas in CANVASES:
		for night: int in [1, 4, 2, 5, 6, 0, FOUR]:
			var last := Nights.rounds(night)
			var label := "notte %d" % night
			if Nights.teams(night).size() > 1:
				var order: OrderScreen = load("res://ui/order.tscn").instantiate()
				order.state = RunState.new_run(1, night)
				await _check_screen(order, canvas, label + " ordine", true)
				for id: StringName in Nights.teams(night)[0]:
					order.tiles[id].pressed.emit()
				await _settle()
				_check_controls(order, Rect2(Vector2.ZERO, canvas), "%s %s ordine pieno" % [canvas, label])
				_viewport.free()
			for won: bool in [true, false]:
				var result := _result_screen({&"levriero": 100.0})
				result.state = _night_controller(night, last).state
				result.state.phase = &"won" if won else &"lost"
				result.aid_available = not won and night != 0
				await _check_screen(result, canvas, label + " fine", false)
				_viewport.free()
			for round_number: int in [1, last]:
				await _check_play(night, round_number, canvas, "%s %s round %d" % [canvas, label, round_number])
	Db.reset()


## Da soli le proposte sono due carte sue e un patto: le più lunghe stanno sullo schermo.
func test_cards_alone_fit() -> void:
	for night: int in [1, 4]:
		var hero := Nights.heroes(night)[0]
		var own := _longest(func(card: Dictionary) -> bool: return card.tipo == &"personaggio" and hero in card.di)
		var pacts := _longest(func(card: Dictionary) -> bool: return card.tipo == &"patto")
		for canvas in CANVASES:
			var cards := _cards_screen([own[0], own[1], pacts[0]])
			cards.state = RunState.new_run(1, night)
			cards.state.char_order.assign([hero])
			cards.state.offered.assign([own[0], own[1], pacts[0]])
			await _check_screen(cards, canvas, "carte di %s" % hero, false)
			_viewport.free()


func _longest(accept: Callable) -> Array[StringName]:
	var ids: Array[StringName] = Db.ids(&"carte").filter(func(id: StringName) -> bool: return accept.call(Db.card(id)))
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		return Db.card_effect(a).length() > Db.card_effect(b).length())
	return ids


## Le tre pagine dei comandi, il combattimento, la scheda di ognuno e la pausa.
func _check_play(night: int, round_number: int, canvas: Vector2i, label: String) -> void:
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = _night_controller(night, round_number)
	var s := play.controller.state
	for id in s.growth:
		s.growth[id] = 1.0
	s.oil = 999
	s.eyes = 999
	await _open_alone(play, canvas)
	play.set_process(false)
	play.apply_safe_margins(PHONE_MARGINS)
	await _settle()
	var safe: Control = play.get_node("%Safe")
	var whole := Rect2(Vector2.ZERO, canvas)
	_check_controls(safe, whole, label + " Luce")
	_check_width(play, label)
	for tab: String in ["%TowerTab", "%HeroTab"]:
		play.get_node("%Panel").get_node(tab).button_pressed = true
		await _settle()
		_check_controls(safe, whole, label + " " + tab)
	eq(play.get_node("%Panel").get_node("%Cards").shown_buttons().size(), s.cards.size() + 1, label + ": tutte le carte")
	for id in s.char_order:
		play.get_node("%Crew").opened.emit(id)
		await _settle()
		_check_controls(play.get_node("%Sheet").get_node("%Safe"), whole, "%s scheda di %s" % [label, id])
	play.get_node("%Sheet").close()
	play.get_node("%Panel").get_node("%Ignite").pressed.emit()
	await _settle()
	_check_controls(safe, whole, label + " combattimento")
	play.pause()
	await _settle()
	_check_controls(play.get_node("%Pause"), whole, label + " pausa")
	_viewport.free()


## Ogni sincronia sta sullo schermo, con accanto le proposte più lunghe che può avere.
func test_every_synergy_fits() -> void:
	for id in Db.ids(&"carte"):
		if Db.card(id).tipo != &"sincronia":
			continue
		for hero: StringName in Db.card(id).di:
			var offered: Array[StringName] = [id]
			for type: StringName in [&"personaggio", &"patto"]:
				var others := Db.ids(&"carte").filter(func(other: StringName) -> bool:
					return Db.card(other).tipo == type and (type == &"patto" or hero in Db.card(other).di))
				others.sort_custom(func(a: StringName, b: StringName) -> bool:
					return Db.card_effect(a).length() > Db.card_effect(b).length())
				offered.append(others[0])
			for canvas in [CANVASES[0], CANVASES[2]]:
				var cards := _cards_screen(offered)
				cards.state.round = 6
				cards.state.eyes = 999
				cards.state.eyes_back = 480
				await _check_screen(cards, canvas, "carte %s" % [offered], false)
				_viewport.free()


## `scrolls`: vero se la lista può essere più alta dello schermo.
func _check_screen(screen: Control, canvas: Vector2i, name: String, scrolls: bool) -> void:
	_open_viewport(canvas)
	var box := MarginContainer.new()
	box.size = canvas
	Play.set_margins(box, PHONE_MARGINS)
	_viewport.add_child(box)
	box.add_child(screen)
	await _settle()
	var label := "%s %s" % [canvas, name]
	var area := Rect2(Vector2.ZERO, canvas).grow_individual(
			-PHONE_MARGINS.x, -PHONE_MARGINS.y, -PHONE_MARGINS.z, -PHONE_MARGINS.w)
	_check_controls(screen, area, label)
	for scroll: ScrollContainer in screen.find_children("*", "ScrollContainer", true, false):
		ok(scroll.get_child(0).size.x <= scroll.size.x + 0.5, label + ": troppo larga")
		if not scrolls:
			ok(scroll.get_child(0).size.y <= scroll.size.y + 0.5, "%s: alta %.0f, posto per %.0f" % [
					label, scroll.get_child(0).size.y, scroll.size.y])
