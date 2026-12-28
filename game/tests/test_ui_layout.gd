extends FlowCase
## La disposizione delle schermate, con i testi più lunghi, e le istruzioni del primo round.


## Chi gioca per la prima volta trova scritto cosa fare, lontano dagli occhi che lampeggiano.
func test_first_round_explains_itself() -> void:
	for seed_number in 8:
		var controller := RunController.new()
		controller.start(seed_number)
		controller.choose_order(ORDER)
		controller.choose_card(controller.state.offered[0])
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = controller
		await _open_alone(play)
		play.set_process(false)
		var hint: Label = play.get_node("%Hint")
		eq(hint.text, "Quegli occhi stanno arrivando. Scegli quanto allargare la luce, spendi l'olio e poi accendi.")
		eq(hint.is_visible_in_tree(), true)
		for view: EnemyView in play.arena.preview_views:
			var size := Vector2(view.body.texture.get_width() / 2.0, view.body.texture.get_height())
			ok(not hint.get_global_rect().intersects(Rect2(view.global_position - size / 2.0, size)),
					"seme %d: scritta sopra gli occhi" % seed_number)
		play.get_node("%Panel").get_node("%Ignite").pressed.emit()
		eq(hint.text, "Il Guardiano combatte da solo, ma colpisce soltanto chi entra nella luce.")
		for i in 60 * 12:
			play.advance(FRAME_S)
		eq(hint.visible, false, "poi lascia libero il campo")
		_viewport.free()
	for closed: bool in [true, false]:
		var controller := Play.debug_controller(1 if closed else 2)
		if closed:
			controller.state.cards.append(&"occhi_chiusi")
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = controller
		await _open_alone(play)
		play.set_process(false)
		eq(play.get_node("%Hint").visible, closed, "solo al primo round")
		if closed:
			ok(not "occhi" in play.get_node("%Hint").text, "con Occhi chiusi non ci sono occhi")
		_viewport.free()


## Con Occhi chiusi la scritta non sa niente prima di accendere; poi sta lontana da chi arriva.
func test_first_round_hint_with_closed_eyes() -> void:
	var places := {}
	var fight_places := {}
	for seed_number in 8:
		var controller := RunController.new()
		controller.start(seed_number)
		controller.choose_order(ORDER)
		controller.choose_card(controller.state.offered[0])
		controller.state.cards.append(&"occhi_chiusi")
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = controller
		await _open_alone(play)
		play.set_process(false)
		var hint: Label = play.get_node("%Hint")
		places[hint.get_global_rect()] = true
		play.get_node("%Panel").get_node("%Ignite").pressed.emit()
		await _settle()
		fight_places[hint.anchor_top] = true
		var checked := 0
		while play.controller.combat.t < Play.HINT_S:
			play.advance(FRAME_S)
			if not hint.visible:
				continue
			for view: EnemyView in play.arena.views.values():
				checked += 1
				var size := Vector2(view.body.texture.get_width() / 2.0, view.body.texture.get_height())
				if hint.get_global_rect().intersects(Rect2(view.global_position - size / 2.0, size)):
					ok(false, "seme %d: scritta sopra gli occhi" % seed_number)
					break
		ok(checked > 0, "seme %d: nessuno da guardare" % seed_number)
		_viewport.free()
	eq(places.size(), 1, "in preparazione il posto non dipende da chi arriva")
	eq(fight_places.size(), 2, "tra i semi ci sono arrivi dall'alto e dal basso")


## A ogni misura, con i testi più lunghi, ogni schermata sta dentro e si può toccare.
func test_layout() -> void:
	var longest := Db.ids(&"carte").duplicate()
	longest.sort_custom(func(a: StringName, b: StringName) -> bool:
		return Db.card_effect(a).length() > Db.card_effect(b).length())
	for canvas in CANVASES:
		for unreadable: bool in [false, true]:
			var menu: MenuScreen = load("res://ui/menu.tscn").instantiate()
			menu.unreadable = unreadable
			menu.run = {} if unreadable else {round = 15}
			await _check_screen(menu, canvas, "menu", false)
			if not unreadable:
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
		await _check_screen(_cards_screen(longest.slice(0, 3)), canvas, "carte", false)
		_viewport.free()
		var result := _result_screen({&"levriero": 100.0})
		result.state.stats.cards_taken = longest.slice(0, 3)
		await _check_screen(result, canvas, "fine", false)
		_viewport.free()
		var diary: DiaryScreen = load("res://ui/diary.tscn").instantiate()
		diary.known = Db.ids(&"nemici") + Db.ids(&"boss")
		await _check_screen(diary, canvas, "diario", true)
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
