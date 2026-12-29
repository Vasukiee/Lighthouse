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
			await _check_screen(menu, canvas, "menu " + problem, false)
			if problem.is_empty():
				menu.get_node("%New").pressed.emit()
				await _settle()
				_check_controls(menu, Rect2(Vector2.ZERO, canvas), "%s conferma" % canvas)
			_viewport.free()
		var order: OrderScreen = load("res://ui/order.tscn").instantiate()
		order.state = RunState.new_run(1)
		await _check_screen(order, canvas, "ordine", true)
		# Chi è in fondo si riconosce e si tocca anche senza scorrere.
		var list: Rect2 = order.get_node("%List").get_parent().get_global_rect()
		for id in ORDER:
			var top := order.entries[id].get_global_rect().position.y
			ok(top + MIN_TOUCH_PX <= list.end.y, "%s: %s non si vede" % [canvas, id])
		for id in ORDER:
			order.entries[id].tapped.emit()
		await _settle()
		_check_controls(order, Rect2(Vector2.ZERO, canvas), "%s ordine scelto" % canvas)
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
		await _check_screen(result, canvas, "fine", false)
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
