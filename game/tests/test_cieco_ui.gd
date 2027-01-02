extends PlayCase
## Il Cieco sullo schermo: la scelta della squadra, la scheda, le fasce, i potenziamenti e il pulsante della lampada.

const ME := &"cieco"
const TEAM: Array[StringName] = [ME, &"becchino", &"veggente"]
const ORDER: PackedScene = preload("res://ui/order.tscn")


## Chi non ha ancora vinto abbastanza mappe vede un'ombra senza nome, e toccandola legge solo come si apre.
func test_shadow_tells_only_how_to_open_it() -> void:
	for canvas: Vector2i in CANVASES:
		for won: int in [0, 2]:
			var screen: OrderScreen = ORDER.instantiate()
			screen.state = RunState.new_run(1)
			screen.late = [&"pescatore"]
			screen.waiting = [ME]
			screen.maps_won = won
			_open_viewport(canvas)
			_viewport.add_child(screen)
			await _settle()
			eq(ME in screen.tiles, false)
			ok("Tre mappe" in "\n".join(_texts(screen)))
			screen.shadows[ME].pressed.emit()
			await _settle()
			var text := "\n".join(_texts(screen))
			ok("Vincine tre, quelle che vuoi: %d su 3." % won in text, text)
			eq("Cieco" in text, false)
			eq(_has_origin(screen), false, "l'origine non si legge prima che arrivi")
			eq(screen.places, [&"", &"", &""] as Array[StringName], "non si può scegliere")
			_check_controls(screen, Rect2(Vector2.ZERO, canvas), str(canvas))
			_viewport.free()


func test_six_tiles_fit() -> void:
	for canvas: Vector2i in CANVASES:
		var screen: OrderScreen = ORDER.instantiate()
		screen.state = RunState.new_run(1)
		screen.late = [&"pescatore", ME]
		_open_viewport(canvas)
		_viewport.add_child(screen)
		await _settle()
		eq(screen.tiles.size(), 6)
		screen.tiles[ME].pressed.emit()
		await _settle()
		ok("Il Cieco" in "\n".join(_texts(screen)))
		ok(_has_origin(screen), "l'origine si legge toccandolo")
		_check_controls(screen, Rect2(Vector2.ZERO, canvas), str(canvas))
		_viewport.free()


## Dell'origine si dice solo se c'è: nelle prove il testo non si stampa.
func _has_origin(screen: OrderScreen) -> bool:
	return Db.text("personaggi.cieco.origine") in "\n".join(_texts(screen))


func test_sheet_cards() -> void:
	var play := await _with_him(1)
	var s := play.controller.state
	s.light_mode = &"larga"
	for id in Db.ids(&"carte"):
		var card := Db.card(id)
		if ME not in card.di:
			continue
		s.char_order.assign([ME] + card.di.filter(func(hero: StringName) -> bool: return hero != ME))
		for hero: StringName in [&"becchino", &"guardiano"]:
			if s.char_order.size() < 3 and hero not in s.char_order:
				s.char_order.append(hero)
		if "solo_con" in card:
			s.char_order.erase(card.solo_con)
			s.char_order.push_front(card.solo_con)
		s.char_card = id if card.di.size() == 1 else &""
		s.cards.assign([id] if card.di.size() == 2 else [])
		for hero: StringName in card.di:
			_sheet(play).open(s, hero)
			ok(Db.text("carte.%s.nome" % id) + ": " in "\n".join(_texts(_sheet(play))), "%s: %s" % [hero, id])
	_free()


func test_sheet_values() -> void:
	var play := await _with_him(1)
	var s := play.controller.state
	s.light_mode = &"stretta"
	eq(_values(play), ["Resta spenta 3 s. Di nuovo pronto in 21 s.", "+0,4% per ogni morte nel buio. Adesso dà +0% danno.",
			"Chi combatte colpisce fino a 0,8 m (il massimo) oltre la luce."])
	eq(_sheet(play).get_node("%Band").text, "Fascia: Buio. +60% danno lì.")
	s.hero_upgrades[&"stoppino_bagnato"] = 1
	s.hero_upgrades[&"abitudine"] = 1
	s.growth[ME] = 1.0
	s.light_mode = &"larga"
	eq(_values(play).slice(0, 2), ["Resta spenta 3 s. Di nuovo pronto in 13 s.", "+1,8% per ogni morte nel buio. Adesso dà +50% danno."])
	_free()


func test_sheet_layout() -> void:
	for canvas: Vector2i in [CANVASES[0], CANVASES[2]]:
		for team: Array in [TEAM, [ME, &"guardiano", &"cerusico"], [&"guardiano", ME, &"pescatore"]]:
			var order: Array[StringName] = []
			order.assign(team)
			var play := await _play_with(Play.debug_controller(1, order), canvas)
			play.apply_safe_margins(PHONE_MARGINS)
			var s := play.controller.state
			for id in order:
				s.growth[id] = 0.985
			for id in Db.hero_upgrades_of(s.active()):
				s.hero_upgrades[id] = 3
			_ignite(play)
			var shared := Db.ids(&"carte").filter(func(id: StringName) -> bool:
				return Db.card(id).di.size() == 2 and Db.card(id).di.all(func(hero: StringName) -> bool: return hero in order))
			var safe := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
			for i in shared.size() - 1:
				s.cards.assign(shared.slice(i, i + 2))
				for hero in order:
					_sheet(play).open(s, hero, play.controller.combat)
					await _settle()
					_check_controls(_sheet(play).get_node("%Safe"), safe, "%s %s %s %s" % [canvas, order, hero, s.cards])
			_free()


## Il buio si legge tra le fasce solo se in squadra c'è lui.
func test_dark_row() -> void:
	for team: Array in [TEAM, [&"guardiano", &"becchino", &"veggente"]]:
		var order: Array[StringName] = []
		order.assign(team)
		for canvas: Vector2i in CANVASES:
			var play := await _play_with(Play.debug_controller(1, order), canvas)
			var row: BandRow = _panel(play).dark_row
			eq(row.visible, ME in order)
			if row.visible:
				ok("Cieco: danno +45%, barra ×1" in "\n".join(_texts(row)), str(_texts(row)))
			_check_controls(_panel(play), _panel(play).get_global_rect(), str(canvas))
			_free()


func test_upgrades_page() -> void:
	var play := await _with_him(1)
	play.controller.state.eyes = 500
	play.controller.changed.emit()
	_panel(play).get_node("%HeroTab").button_pressed = true
	await _settle()
	_check_controls(_panel(play), _panel(play).get_global_rect(), "potenziamenti da comprare")
	for i in 3:
		for button: UpgradeButton in _panel(play).hero_buttons:
			_run(play, Play.GUARD_S + 0.1)
			button.pressed.emit()
	await _settle()
	var text := "\n".join(_texts(_panel(play).get_node("%HeroPage")))
	for part: String in ["Orecchio teso", "danno +75%", "Spegni pronto 6 s prima", "Silenzio, ogni morte: +1,2% in più (× barra)"]:
		ok(part in text, "%s manca: %s" % [part, text])
	_check_controls(_panel(play), _panel(play).get_global_rect(), "potenziamenti al massimo")
	_free()


## Un tocco sul pulsante spegne, e mentre è calda lo dice. Un tocco sul campo non fa niente.
func test_lamp_button() -> void:
	var play := await _with_him(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	c._queue.clear()
	c.enemies.clear()
	var e := c.spawn(&"naufrago", 0.0, 5.0)
	e.hp = 1e6
	e.stun_t = 100.0
	_run(play, 0.3)
	eq(_title(play), "Spegni la lampada")
	play._tap_field(Vector2(5.0 * Arena.PX_PER_M, 0.0))
	_run(play, 0.2)
	eq(c.attacks.is_lamp_off(), false)
	var button: Button = _panel(play).find_child("Fossa", true, false)
	button.pressed.emit()
	_run(play, 0.3)
	eq(c.attacks.is_lamp_off(), true)
	eq(_title(play), "Lampada spenta")
	button.pressed.emit()
	_run(play, 3.0)
	eq(_title(play), "La lampada è calda")
	button.pressed.emit()
	_run(play, 0.1)
	eq(_note(play), "Non si può ancora spegnere")
	eq((_panel(play).find_child("Auto", true, false) as Button).visible, false)
	_free()


## La luce sfuma quando la lampada si spegne e quando torna. Con meno lampi più piano, e calando tutta insieme: conta quanta
## se ne vede.
func test_lamp_fades() -> void:
	for gentle: bool in [false, true]:
		var play := await _with_him(1)
		play.arena.gentle = gentle
		_ignite(play)
		_run(play, Play.START_S + 0.5)
		var c := play.controller.combat
		c._queue.clear()
		c.enemies.clear()
		c.attacks._attack_t = INF
		c.spawn(&"naufrago", 0.0, 9.5).stun_t = 100.0
		var full := play.arena._shown_m
		c.attacks.obey({kind = &"spegni"})
		c.step()
		var shown: Array[float] = []
		for i in 270:
			play.advance(1.0 / 60.0)
			shown.append(play.arena._shown_m * play.arena.fog.material.get_shader_parameter("burning"))
			ok(absf(shown[i] - (shown[i - 1] if i > 0 else full)) < full / (20.0 if gentle else 10.0), "%s: di colpo a %d" % [gentle, i])
		eq(shown[75], 0.0)
		eq(shown[36] > 0.0, gentle)
		near(shown[-1], full, 0.01)
		_free()


## In combattimento si riscrivono solo le barre che cambiano: quella del Silenzio sale con ogni morte nel buio, e con
## Sepolti al buio sale insieme a quella del Becchino.
func test_silence_bar_moves() -> void:
	var play := await _with_him(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	c._queue.clear()
	c.enemies.clear()
	c.attacks._attack_t = INF
	var bar := func(id: StringName) -> Array:
		var growth: Node = play.get_node("%Crew").cells[id].get_node(Crew.ROWS + "/Growth")
		return [growth.value, growth.get_node("Amount").text]
	eq(bar.call(ME), [0.0, "Silenzio 0%"])
	for card: Array in [[], [&"sepolti_al_buio"]]:
		c.state.cards.append_array(card)
		var before: float = c.state.growth[ME]
		c.spawn(&"naufrago", 0.0, 9.5).stun_t = 100.0
		for i in 2:
			var e := c.spawn(&"naufrago", 0.0, 9.0)
			_run(play, 0.1)
			c.damage(e, 1e9, ME)
		_run(play, 0.1)
		ok(c.state.growth[ME] > before + 0.01)
		for id: StringName in [ME, &"becchino"]:
			near(bar.call(id)[0], c.state.growth[id], 0.001, id)
			eq(bar.call(id)[1], Crew.growth_text(c.state, id))
		eq(c.state.growth[&"becchino"] > 0.0, card != [])
	_free()


func test_whole_rounds_on_screen() -> void:
	for team: Array in [TEAM, [&"guardiano", ME, &"cerusico"]]:
		var order: Array[StringName] = []
		order.assign(team)
		var play := await _play_with(Play.debug_controller(5, order), CANVASES[1])
		_ignite(play)
		_run(play, 40.0)
		ok(play.controller.combat == null or play.controller.combat.tick > 300, str(team))
		_free()


func _with_him(number: int) -> Play:
	return await _play_with(Play.debug_controller(number, TEAM), CANVASES[1])


func _title(play: Play) -> String:
	return (_panel(play).find_child("FossaTitle", true, false) as Label).text


func _note(play: Play) -> String:
	return (_panel(play).find_child("FossaNote", true, false) as Label).text


func _panel(play: Play) -> ControlPanel:
	return play.get_node("%Panel")


func _sheet(play: Play) -> CharacterSheet:
	return play.get_node("%Sheet")


func _values(play: Play) -> Array:
	_sheet(play).open(play.controller.state, ME)
	return ["%Ability", "%Growth", "%Passive"].map(func(part: String) -> String:
		return _sheet(play).get_node(part).get_node("%Now").text.replace("\u00a0", " "))
