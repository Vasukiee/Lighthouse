extends PlayCase
## Il Cerusico sullo schermo: righe della luce, scheda, potenziamenti, ordini, segni sul campo.

const TEAM: Array[StringName] = [&"cerusico", &"becchino", &"guardiano"]
const PATCH := "Cerusico: Rattoppo se è vuoto"


## La riga del Cuore dice cosa fa, sia che combatta sia che aiuti.
func test_heart_row() -> void:
	# Round, carta, luce → chi si legge accanto a Cuore, Centro e Bordo.
	for case: Array in [
		[1, &"", &"larga", ["Cerusico: +30%, barra se vuoto", "Becchino: Mani dalla terra"], [], ["Guardiano: Risacca"]],
		[1, &"", &"stretta", ["Cerusico: +60%, barra se vuoto", "Becchino: Mani dalla terra"], [], ["Guardiano: niente Risacca"]],
		[1, &"ricucire", &"larga", ["Cerusico: +30%, barra se vuoto", "Becchino: Mani dalla terra"], ["Cerusico: danno +30%"], ["Guardiano: Risacca"]],
		[1, &"ricucire", &"media", ["Cerusico: +45%, barra se vuoto", "Becchino: Mani dalla terra"], ["Cerusico: niente bonus"], ["Guardiano: Risacca"]],
		[6, &"", &"media", [PATCH, "Becchino: danno +45% e barra"], [], ["Guardiano: Risacca"]],
		[11, &"stoppino_corto", &"stretta", [PATCH, "Becchino: Mani dalla terra", "Guardiano: danno +60% e barra"], [], ["Guardiano: barra ferma, no bonus"]],
	]:
		var play := await _with_him(case[0])
		play.controller.state.char_card = case[1]
		_panel(play).light_buttons[case[2]].pressed.emit()
		var rows: Array = _panel(play).band_rows.map(func(row: BandRow) -> Array: return _texts(row).slice(1))
		if case[0] == 11:
			# Il Guardiano nel Cuore con la carta: sul Bordo spento non ha nulla, ma la barra sale lo stesso.
			eq(rows[0], case[3], str(case))
		else:
			eq(rows, case.slice(3), str(case))
		_free()


## Anche in tre nella stessa riga niente è tagliato, e le righe non si muovono.
func test_rows_layout() -> void:
	for canvas in CANVASES + [Vector2i(360, 640)] as Array[Vector2i]:
		for number: int in [1, 6, 11]:
			var play := await _with_him(number, canvas)
			var places := []
			for card: StringName in [&"", &"ricucire", &"fame_di_terra", &"stoppino_corto"]:
				if card != &"" and Db.card(card).di != [play.controller.state.active()]:
					continue
				play.controller.state.char_card = card
				for mode in Db.LIGHT_MODES:
					_panel(play).light_buttons[mode].pressed.emit()
					await _settle()
					for row: BandRow in _panel(play).band_rows:
						_check_controls(row, Rect2(Vector2.ZERO, canvas), "%s %d %s %s" % [canvas, number, card, mode])
					_check_width(play, "%s %d %s %s" % [canvas, number, card, mode])
					places.append(_panel(play).band_rows.map(func(row: BandRow) -> Rect2: return row.get_global_rect()))
			eq(places.count(places[0]), places.size(), "%s: le righe restano ferme: %s" % [canvas, places])
			_free()


func test_sheet_values() -> void:
	var play := await _with_him(1)
	var s := play.controller.state
	s.char_card = &""
	s.light_mode = &"larga"
	eq(_values(play), ["Ogni nemico che uccide ripara 2 salute, al massimo 30 a round.",
			"+1% al secondo. Adesso dà +0% danno e +0% salute dalla Sutura.",
			"Ripara 0,5 salute al secondo, al massimo 30 a round. Rafforzata da barra, carte e luce: ×1."])
	s.growth[&"cerusico"] = 0.5
	s.light_mode = &"stretta"
	s.char_card = &"emostasi"
	s.hero_upgrades.merge({&"bisturi_affilato": 1, &"filo_doppio": 2, &"sangue_freddo": 1}, true)
	eq(_values(play), ["Ogni nemico che uccide ripara 6 salute, al massimo 80 a round.",
			"+2,6% al secondo. Adesso dà +25% danno e +50% salute dalla Sutura.",
			"Ripara 1,25 salute al secondo, al massimo 30 a round. Rafforzata da barra, carte e luce: ×2,5."])
	ok("Bisturi affilato: +25% danno." in _sheet(play).get_node("%Role").text)
	_free()


## In combattimento si legge quanto ha riparato in questo round, e se qualcuno nel Cuore lo ferma.
func test_sheet_during_the_fight() -> void:
	for number: int in [1, 6]:
		var play := await _with_him(number)
		play.controller.state.light_mode = &"larga"
		play.controller.state.hp = 30.0
		_ignite(play)
		var c := play.controller.combat
		var part: SheetPart = _sheet(play).get_node("%Growth" if number == 1 else "%Passive")
		var live: Label = _sheet(play).get_node("%Ability" if number == 1 else "%Passive").get_node("%Live")
		c._queue.clear()
		var e := c.spawn(&"naufrago", 0.0, 3.0)
		e.hp = 1e6
		e.stun_t = 100.0
		c.step()
		c.repair(2.0, &"sutura" if number == 1 else &"rattoppo")
		c.repair(3.0, &"diagnosi")
		_sheet(play).open(c.state, &"cerusico", c)
		eq(live.text, "In questo round: 2 di %d. Con le altre riparazioni: 5 di 60." % 30)
		eq(part.get_node("%Status").text, "Attiva, ma il Cuore è occupato" if number == 1 else "Ferma: il Cuore è occupato")
		e.r = 7.0
		c.step()
		_sheet(play).open(c.state, &"cerusico", c)
		eq(part.get_node("%Status").text, "Attiva ora")
		_free()


func test_sheet_cards() -> void:
	var play := await _with_him(1)
	var s := play.controller.state
	s.light_mode = &"larga"
	for id in Db.ids(&"carte"):
		var card := Db.card(id)
		if &"cerusico" not in card.di:
			continue
		s.char_order.assign([&"cerusico"] + card.di.filter(func(hero: StringName) -> bool: return hero != &"cerusico"))
		s.char_order.append(&"guardiano" if &"guardiano" not in s.char_order else &"becchino")
		if s.char_order.size() < 3:
			s.char_order.append(&"veggente")
		s.char_card = id if card.di.size() == 1 else &""
		s.cards.assign([id] if card.di.size() == 2 else [])
		for hero: StringName in card.di:
			_sheet(play).open(s, hero)
			ok(Db.text("carte.%s.nome" % id) + ": " in _all_text(play), "%s: %s" % [hero, id])
	_free()


## Con le carte più lunghe e la barra quasi piena la scheda sta nello schermo.
func test_sheet_layout() -> void:
	for canvas: Vector2i in [CANVASES[0], CANVASES[2]]:
		for team: Array in [[&"cerusico", &"becchino", &"veggente"], [&"cerusico", &"guardiano", &"veggente"]]:
			for number: int in [1, 6, 11]:
				var order: Array[StringName] = []
				order.assign(team.slice(1, 1 + number / 5) + [&"cerusico"] + team.slice(1 + number / 5))
				if order.size() != 3:
					order.assign(team.slice(1) + [&"cerusico"])
				var play := await _play_with(Play.debug_controller(number, order), canvas)
				play.apply_safe_margins(PHONE_MARGINS)
				var s := play.controller.state
				for id in order:
					s.growth[id] = 0.985
				for id in Db.hero_upgrades_of(s.active()):
					s.hero_upgrades[id] = 3
				_ignite(play)
				var shared := Db.ids(&"carte").filter(func(id: StringName) -> bool:
					return Db.card(id).di.size() == 2 and s.active() in Db.card(id).di \
							and Db.card(id).di.all(func(hero: StringName) -> bool: return hero in order))
				var safe := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
				for own in Db.ids(&"carte").filter(func(id: StringName) -> bool: return Db.card(id).di == [s.active()]):
					s.char_card = own
					for i in shared.size() - 1:
						s.cards.assign(shared.slice(i, i + 2))
						_sheet(play).open(s, &"cerusico", play.controller.combat)
						await _settle()
						var label := "%s %s %s %s" % [canvas, order, own, s.cards]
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
	for part: String in ["Bisturi affilato", "Filo doppio", "Sangue freddo", "Sutura +0, tetto +0; poi +1, tetto +5",
			"Quiete, al secondo: +0% in più, poi +0,3% (× luce)"]:
		ok(part in text, "%s manca: %s" % [part, text])
	_check_controls(_panel(play), _panel(play).get_global_rect(), "potenziamenti")
	for i in 3:
		for button: UpgradeButton in _panel(play).hero_buttons:
			_run(play, Play.GUARD_S + 0.1)
			button.pressed.emit()
	await _settle()
	text = "\n".join(_texts(_panel(play).get_node("%HeroPage")))
	ok("Sutura +3, tetto +15" in text, text)
	ok("Quiete, al secondo: +0,9% in più (× luce)" in text, text)
	_check_controls(_panel(play), _panel(play).get_global_rect(), "potenziamenti al massimo")
	_free()


## Un tocco su un nemico alla luce glielo fa colpire, e la riga dice cosa succede.
func test_order_by_touch() -> void:
	var play := await _with_him(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	c._queue.clear()
	c.enemies.clear()
	var hint: Label = play.get_node("%Panel").find_child("Hint", true, false)
	var weak := c.spawn(&"naufrago", 0.0, 5.0)
	weak.hp = 500.0
	var strong := c.spawn(&"naufrago", PI, 5.0)
	strong.hp = 1000.0
	for e: Enemy in [weak, strong]:
		e.stun_t = 100.0
		e.bands_entered.assign(Bands.ALL)
	_run(play, 0.2)
	eq(hint.text, "Tocca un nemico alla luce: colpirà lui.")
	play._tap_field(Vector2.from_angle(PI) * 5.0 * Arena.PX_PER_M)
	_run(play, 0.2)
	eq(c.attacks.ordered_target(), strong)
	eq(hint.text, "Colpisce chi hai scelto, finché muore o esce dalla luce.")
	_free()


## Le toppe si vedono finché il Rattoppo ripara, e sfumano quando qualcuno entra nel Cuore o il round finisce.
func test_patches_on_the_tower() -> void:
	for gentle: bool in [false, true]:
		var play := await _with_him(6)
		var effects := play.arena.effects
		play.arena.gentle = gentle
		play.controller.state.hp = 20.0
		play.controller.state.light_mode = &"larga"
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		var c := play.controller.combat
		c._queue.clear()
		c.enemies.clear()
		var e := c.spawn(&"naufrago", 0.0, 7.0)
		e.hp = 1e6
		e.stun_t = 100.0
		_run(play, 1.0)
		play.arena.advance(1.0)
		eq(effects.shown_patches(), 1.0)
		var before := effects.patch_rises()
		play.arena.advance(0.3)
		eq(effects.patch_rises() == before, gentle, "salgono, ma ferme con meno lampi")
		e.r = 3.0
		e.prev_r = 3.0
		_run(play, 0.1)
		play.arena.advance(0.1)
		var shown := effects.shown_patches()
		ok(shown > 0.0 and shown < 1.0, "sfuma: %s" % shown)
		ok(gentle == (shown > 0.7), "con meno lampi più piano: %s" % shown)
		play.arena.advance(1.0)
		eq(effects.shown_patches(), 0.0)
		e.r = 7.0
		_run(play, 0.3)
		eq(effects.patching, true)
		_win(play)
		eq(effects.patching, false, "a round finito")
		_free()


## Ogni riparazione per una morte tende un filo dal nemico al faro; quelle insieme ne bastano alcune.
func test_thread_of_the_suture() -> void:
	var play := await _with_him(1)
	play.controller.state.hp = 20.0
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	c._queue.clear()
	c.enemies.clear()
	c.events.clear()
	var other := c.spawn(&"naufrago", 0.0, 7.0)
	other.hp = 1e6
	other.stun_t = 100.0
	var e := c.spawn(&"naufrago", 1.0, 5.0)
	_run(play, FRAME_S)
	c.damage(e, 1e6, &"cerusico")
	_run(play, FRAME_S)
	eq(play.arena.effects.kinds().count(&"thread"), 1)
	play.controller.state.hp = c.state.max_hp()
	play.arena.effects.clear()
	e = c.spawn(&"naufrago", 1.0, 5.0)
	_run(play, FRAME_S)
	c.damage(e, 1e6, &"cerusico")
	_run(play, FRAME_S)
	eq(play.arena.effects.kinds().count(&"thread"), 0, "a faro intero non ricuce nulla")
	_free()


func _with_him(number: int, canvas := CANVASES[1]) -> Play:
	return await _play_with(Play.debug_controller(number, TEAM), canvas)


func _panel(play: Play) -> ControlPanel:
	return play.get_node("%Panel")


func _sheet(play: Play) -> CharacterSheet:
	return play.get_node("%Sheet")


func _all_text(play: Play) -> String:
	return "\n".join(_texts(_sheet(play)))


## I tre testi con i numeri di adesso, senza gli spazi che non vanno a capo.
func _values(play: Play) -> Array:
	_sheet(play).open(play.controller.state, &"cerusico")
	return ["%Ability", "%Growth", "%Passive"].map(func(part: String) -> String:
		return _sheet(play).get_node(part).get_node("%Now").text.replace("\u00a0", " "))
