extends PlayCase
## Il Pescatore sullo schermo: schede, potenziamenti, pulsante dell'amo.

const TEAM: Array[StringName] = [&"pescatore", &"becchino", &"veggente"]


func test_sheet_cards() -> void:
	var play := await _with_him(1)
	var s := play.controller.state
	s.light_mode = &"larga"
	for id in Db.ids(&"carte"):
		var card := Db.card(id)
		if &"pescatore" not in card.di:
			continue
		s.char_order.assign([&"pescatore"] + card.di.filter(func(hero: StringName) -> bool: return hero != &"pescatore"))
		for hero: StringName in [&"becchino", &"guardiano"]:
			if s.char_order.size() < 3 and hero not in s.char_order:
				s.char_order.append(hero)
		s.char_card = id if card.di.size() == 1 else &""
		s.cards.assign([id] if card.di.size() == 2 else [])
		for hero: StringName in card.di:
			_sheet(play).open(s, hero)
			ok(Db.text("carte.%s.nome" % id) + ": " in _all_text(play), "%s: %s" % [hero, id])
	_free()


func test_sheet_values() -> void:
	var play := await _with_him(1)
	var s := play.controller.state
	s.light_mode = &"larga"
	eq(_values(play), ["Li tira a 4 m dal faro. Chi scatta resta fermo 2 s, i boss 1,5 s. Torna pronto in 8 s.",
			"+5% per ogni pescato, +15% per ogni scatto, +0,5% per ogni colpo sul Bordo. Adesso dà +0% danno.",
			"Lo tiene per 0,7 s, i boss per 0,25 s. Toglie il 2% della salute, ai boss 1%. Rafforzata da barra, carte e luce: ×1."])
	s.hero_upgrades[&"mani_callose"] = 2
	s.hero_upgrades[&"lenza_corta"] = 1
	s.growth[&"pescatore"] = 1.0
	s.light_mode = &"media"
	eq(_values(play).slice(0, 2), ["Li tira a 4 m dal faro. Chi scatta resta fermo 2 s, i boss 1,5 s. Torna pronto in 4 s.",
			"+7,5% per ogni pescato, +37,5% per ogni scatto, +0,75% per ogni colpo sul Bordo. Adesso dà +50% danno."])
	_free()


func test_sheet_layout() -> void:
	for canvas: Vector2i in [CANVASES[0], CANVASES[2]]:
		for team: Array in [TEAM, [&"pescatore", &"guardiano", &"cerusico"], [&"guardiano", &"pescatore", &"veggente"]]:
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
			for own in Db.ids(&"carte").filter(func(id: StringName) -> bool: return Db.card(id).di == [s.active()]):
				s.char_card = own
				for i in shared.size() - 1:
					s.cards.assign(shared.slice(i, i + 2))
					for hero in order:
						_sheet(play).open(s, hero, play.controller.combat)
						await _settle()
						var label := "%s %s %s %s %s" % [canvas, order, hero, own, s.cards]
						_check_controls(_sheet(play).get_node("%Safe"), safe, label)
						ok(_sheet(play).get_node("%Panel").get_global_rect().position.y - safe.position.y >= MIN_TOUCH_PX, label)
			_free()


func test_upgrades_page() -> void:
	var play := await _with_him(1)
	play.controller.state.eyes = 500
	play.controller.changed.emit()
	_panel(play).get_node("%HeroTab").button_pressed = true
	await _settle()
	var text := "\n".join(_texts(_panel(play).get_node("%HeroPage")))
	for part: String in ["Punta dentata", "Lenza corta", "Mani callose", "danno +0%, poi +25%", "amo pronto 0 s prima, poi 1 s",
			"Pescata, ogni scatto: +0% in più, poi +5% (× luce)"]:
		ok(part in text, "%s manca: %s" % [part, text])
	_check_controls(_panel(play), _panel(play).get_global_rect(), "potenziamenti")
	for i in 3:
		for button: UpgradeButton in _panel(play).hero_buttons:
			_run(play, Play.GUARD_S + 0.1)
			button.pressed.emit()
	await _settle()
	text = "\n".join(_texts(_panel(play).get_node("%HeroPage")))
	ok("amo pronto 3 s prima" in text, text)
	ok("Pescata, ogni scatto: +15% in più (× luce)" in text, text)
	_check_controls(_panel(play), _panel(play).get_global_rect(), "potenziamenti al massimo")
	_free()


## Il pulsante passa da automatico a manuale e torna indietro. Un tocco sul campo, riuscito o no, non cambia modo.
func test_hook_button() -> void:
	var play := await _with_him(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	c._queue.clear()
	c.enemies.clear()
	c.attacks._hook_t.fill(0.0)
	var e := c.spawn(&"naufrago", 0.0, 5.0)
	e.hp = 1e6
	e.stun_t = 1000.0
	e.bands_entered.assign(Bands.ALL)
	_run(play, 0.3)
	var button := _button(play, "Fossa")
	eq(button.is_visible_in_tree(), true)
	for by_hand: bool in [false, true]:
		var title := "Amo manuale" if by_hand else "Amo automatico"
		_run(play, 10.0)
		eq(_title(play), title)
		eq(button.theme_type_variation, &"ActiveCell" if by_hand else &"", "il riquadro acceso è quello manuale")
		eq(_note(play), "Tocca chi vuoi, anche nel buio" if by_hand else "Fa da solo. Premi per lanciarlo tu")
		eq(_button(play, "Auto").visible, false)
		_wait_double_tap(play)
		play._tap_field(Vector2.from_angle(PI) * 5.0 * Arena.PX_PER_M)
		_run(play, 0.2)
		eq(_note(play), "Lì non c'è nessuno")
		eq(c.attacks.is_hook_by_hand(), by_hand)
		_wait_double_tap(play)
		e.hook_t = 0.0
		play._tap_field(Vector2(5.0 * Arena.PX_PER_M, 0.0))
		_run(play, 0.2)
		ok(e.hook_t > 0.0, "lanciato")
		_wait_double_tap(play)
		play._tap_field(Vector2(5.0 * Arena.PX_PER_M, 0.0))
		_run(play, 0.2)
		eq(_note(play), "Non è ancora pronto")
		_run(play, CommandRow.REFUSAL_S)
		eq(_title(play), title, "anche mentre si ricarica")
		eq(_note(play), "Si ricarica. Premi per l'automatico" if by_hand else "Fa da solo. Premi per lanciarlo tu")
		eq(button.theme_type_variation, &"ActiveCell" if by_hand else &"")
		button.pressed.emit()
		_run(play, 0.1)
		eq(c.attacks.is_hook_by_hand(), not by_hand)
	_free()


## Un dito vicino agli occhi nel buio basta a pescarli, anche un boss. Toccarli ancora mentre arrivano non cambia niente. Il
## Relitto è troppo grosso, e si legge.
func test_touch_eyes_in_the_dark() -> void:
	var play := await _with_him(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	c._queue.clear()
	c.enemies.clear()
	c.attacks._hook_t.fill(0.0)
	var held := c.spawn(&"naufrago", PI, 3.0)
	held.stun_t = 100.0
	held.hp = 1e6
	var e := c.spawn(&"naufrago", 0.0, 13.0)
	e.stun_t = 100.0
	e.hp = 1e6
	_run(play, 0.3)
	eq(c.attacks.hook_ready(), true, "alla luce c'è già qualcuno")
	play._tap_field(Vector2(13.0 * Arena.PX_PER_M, Play.FINGER_PX - 4.0))
	_run(play, 0.3)
	ok(e.haul_t > 0.0, "lo tira")
	eq(play.arena.effects.lines.size(), 1)
	eq(play.arena.effects.wakes.size(), 1)
	_wait_double_tap(play)
	e.haul_t = maxf(e.haul_t, 0.2)
	play._tap_field(play.arena.views[e.uid].position)
	eq(c.attacks.has_order(), false)
	_run(play, 1.0)
	ok(e.r < c.light, "è alla luce")
	eq(play.arena.effects.wakes.size(), 0)
	var boss := c.spawn(&"palombaro", 0.5, 13.0)
	boss.stun_t = 100.0
	c.attacks._hook_t.fill(0.0)
	_run(play, 0.2)
	play._tap_field(play.arena.views[boss.uid].position)
	_run(play, 0.3)
	ok(boss.haul_t > 0.0, "tira anche il boss")
	ok(play.arena.effects.lines.any(func(line: Array) -> bool: return line[2] >= 0.0), "la lenza trema")
	ok(play.arena.views[boss.uid].is_startled())
	_run(play, 1.0)
	c.enemies.erase(boss)
	var ship := c.spawn(&"naufrago", 0.5, 13.0)
	ship.stun_t = 100.0
	_run(play, 0.2)
	ship.kind = Wreck.SHIP
	play._tap_field(play.arena.views[ship.uid].position)
	eq(ship.haul_t, 0.0)
	ship.kind = &"naufrago"
	_run(play, 0.1)
	eq(_note(play), "È troppo grosso per l'amo")
	_free()


## Un round intero con lui in campo, e uno in cui aiuta: niente errori nella scena.
func test_whole_rounds_on_screen() -> void:
	for team: Array in [TEAM, [&"guardiano", &"pescatore", &"cerusico"]]:
		var order: Array[StringName] = []
		order.assign(team)
		var play := await _play_with(Play.debug_controller(5, order), CANVASES[1])
		_ignite(play)
		_run(play, 40.0)
		ok(play.controller.combat == null or play.controller.combat.tick > 300, str(team))
		_free()


func _with_him(number: int) -> Play:
	return await _play_with(Play.debug_controller(number, TEAM), CANVASES[1])


func _wait_double_tap(play: Play) -> void:
	_run(play, Play.DOUBLE_TAP_S + 0.1)


func _button(play: Play, id: String) -> Button:
	return _panel(play).find_child(id, true, false)


func _title(play: Play) -> String:
	return (_panel(play).find_child("FossaTitle", true, false) as Label).text


func _note(play: Play) -> String:
	return (_panel(play).find_child("FossaNote", true, false) as Label).text


func _panel(play: Play) -> ControlPanel:
	return play.get_node("%Panel")


func _sheet(play: Play) -> CharacterSheet:
	return play.get_node("%Sheet")


func _all_text(play: Play) -> String:
	return "\n".join(_texts(_sheet(play)))


func _values(play: Play) -> Array:
	_sheet(play).open(play.controller.state, &"pescatore")
	return ["%Ability", "%Growth", "%Passive"].map(func(part: String) -> String:
		return _sheet(play).get_node(part).get_node("%Now").text.replace("\u00a0", " "))
