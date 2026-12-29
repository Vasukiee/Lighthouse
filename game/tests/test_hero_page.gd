extends PlayCase
## La pagina Eroe del pannello: linguette, acquisti con tocchi veri, testi e disposizione.

## Una riga di ogni potenziamento a livello 0, 1 e 3.
const EFFECTS := {
	&"pala_affilata": ["danno +0%, poi +25%", "danno +25%, poi +50%", "danno +75%"],
	&"fossa_profonda": ["Fossa +0 s (boss esclusi), nemici +0; poi +0,5 s, +1",
			"Fossa +0,5 s (boss esclusi), nemici +1; poi +1 s, +2", "Fossa +1,5 s (boss esclusi), nemici +3"],
	&"anime_inquiete": ["ogni morte utile: +0% in più, poi +1% (× luce)",
			"ogni morte utile: +1% in più, poi +2% (× luce)",
			"ogni morte utile: +3% in più (× luce)"],
	&"sguardo_ardente": ["danno +0%, poi +20%", "danno +20%, poi +40%", "danno +60%"],
	&"pupilla_fissa": ["Fissare, ogni colpo: +0% in più, poi +3%", "Fissare, ogni colpo: +3% in più, poi +6%",
			"Fissare, ogni colpo: +9% in più"],
	&"memoria": ["cambiando bersaglio resta il 0%, poi il 15%", "cambiando bersaglio resta il 15%, poi il 30%",
			"cambiando bersaglio resta il 45%"],
	&"lampada_rovente": ["danno +0%, poi +15%", "danno +15%, poi +30%", "danno +45%"],
	&"raggio_lungo": ["nemici +0, largo +0 m per lato; poi +1, +0,1 m",
			"nemici +1, largo +0,1 m per lato; poi +2, +0,2 m", "nemici +3, largo +0,3 m per lato"],
	&"fuoco_vivo": ["Lama di luce, per nemico: +0% in più, poi +5%",
			"Lama di luce, per nemico: +5% in più, poi +10%", "Lama di luce, per nemico: +15% in più"],
}


## Le due linguette stanno in fondo, si toccano bene, e i comandi del momento restano in tutte e due le pagine.
func test_tabs() -> void:
	for canvas in CANVASES:
		var play := await _play(7, canvas)
		play.apply_safe_margins(PHONE_MARGINS)
		for fighting: bool in [false, true]:
			if fighting:
				_ignite(play)
			_run(play, Play.START_S + 0.1)
			await _settle()
			var places := []
			for page: String in ["%HeroTab", "%TowerTab"]:
				var tab: Button = _panel(play).get_node(page)
				var rect := tab.get_global_rect()
				ok(rect.size.y >= MIN_TOUCH_PX and rect.size.x >= MIN_TOUCH_PX, "%s %s" % [page, rect.size])
				ok(rect.end.y >= canvas.y - PHONE_MARGINS.w - 80.0, "vicino al pollice")
				_tap_on(tab)
				await _settle()
				eq([_tower_shown(play), _hero_shown(play)], [page == "%TowerTab", page == "%HeroTab"], page)
				eq(tab.button_pressed, true)
				var commands: Array = ["%Speed1", "%Speed2", "%Speed4", "%PauseButton"].map(play.get_node) if fighting \
						else [_panel(play).get_node("%Ignite")]
				places.append(commands.map(func(b: Button) -> Rect2: return b.get_global_rect()))
				for command: Button in commands:
					ok(command.is_visible_in_tree(), "%s in %s" % [command.name, page])
				places[-1].append(play.arena.position)
			eq(places[0], places[1], "cambiando pagina non si sposta nulla")
		_free()


## La pagina scelta resta quella, da una fase all'altra e nei due versi.
func test_page_stays() -> void:
	for page: String in ["%HeroTab", "%TowerTab"]:
		var play := await _play(7)
		_run(play, 1.0)
		_tap_on(_panel(play).get_node("%HeroTab"))
		_tap_on(_panel(play).get_node(page))
		for i in 2:
			eq(_hero_shown(play), page == "%HeroTab")
			_ignite(play)
			_run(play, Play.START_S + 0.1)
			eq(_hero_shown(play), page == "%HeroTab", "in combattimento")
			_win(play)
			eq(_hero_shown(play), page == "%HeroTab", "a fine round")
			_run(play, Play.END_S + 0.1)
			_decline_artifacts(play)
		_free()


## Tocchi veri, in preparazione e in combattimento. Un doppio tocco vale una volta.
func test_taps_buy() -> void:
	for fighting: bool in [false, true]:
		var play := await _hero_play(7, fighting)
		var s := play.controller.state
		s.eyes = 19
		s.oil = 0
		play.controller.changed.emit()
		var button := _button(play, &"sguardo_ardente")
		eq(button.disabled, true)
		_tap_on(button)
		eq(s.hero_upgrades[&"sguardo_ardente"], 0)
		s.eyes = 200
		play.controller.changed.emit()
		_tap_on(button)
		_tap_on(button)
		eq([s.hero_upgrades[&"sguardo_ardente"], s.eyes, s.oil], [1, 180, 0])
		eq(play.get_node("%Hud/%Eyes").text, "180")
		eq(button.get_node("%Level").text, "Livello 1/3")
		var tick := play.controller.combat.tick if fighting else 0
		_run(play, 0.5)
		if fighting:
			ok(play.controller.combat.tick > tick, "il tempo non si ferma")
		_tap_on(button)
		eq(s.hero_upgrades[&"sguardo_ardente"], 2)
		_tap_on(_button(play, &"memoria"))
		eq(s.hero_upgrades[&"memoria"], 1, "un altro pulsante risponde subito")
		_free()


func test_buttons_tell_everything() -> void:
	for number: int in [1, 7, 12]:
		var play := await _hero_play(number, false)
		var s := play.controller.state
		s.char_card = &""
		s.eyes = 50
		for id in Db.hero_upgrades_of(s.active()):
			for i in 3:
				s.hero_upgrades[id] = [0, 1, 3][i]
				play.controller.changed.emit()
				var button := _button(play, id)
				eq(_texts(button), [Db.text("potenziamenti_eroe.%s.nome" % id), "Livello %d/3" % s.hero_upgrades[id],
						["20 occhi", "50 occhi", "massimo"][i], EFFECTS[id][i]], id)
				eq(button.disabled, i == 2)
				eq(button.get_node("%Icon").texture.resource_path, "res://art/icona_%s.png" % id)
		_free()


## Con Terzo occhio si legge quanto resta davvero, massimo compreso.
func test_memoria_with_terzo_occhio() -> void:
	var play := await _hero_play(7, false)
	var s := play.controller.state
	s.char_card = &"terzo_occhio"
	s.hero_upgrades[&"memoria"] = 1
	play.controller.changed.emit()
	ok("cambiando bersaglio resta il 65%, poi il 75%" in _texts(_button(play, &"memoria")))
	_free()


## Il segno sta sulla linguetta dell'altra pagina finché lì si può comprare, e non lampeggia.
func test_mark_on_the_other_tab() -> void:
	for fighting: bool in [false, true]:
		var play := await _play(7)
		if fighting:
			_ignite(play)
		_run(play, Play.START_S + 0.1)
		await _settle()
		var s := play.controller.state
		# Olio, Occhi, pagina Eroe aperta → segno sul Faro, segno sull'Eroe.
		for case: Array in [[0, 0, false, false, false], [0, 20, false, false, true], [999, 20, false, false, true],
				[999, 0, false, false, false], [999, 20, true, true, false], [0, 20, true, false, false]]:
			s.oil = case[0]
			s.eyes = case[1]
			play.controller.changed.emit()
			_tap_on(_panel(play).get_node("%HeroTab" if case[2] else "%TowerTab"))
			for i in 60:
				eq(_marks(play), case.slice(3), "%s, passo %d" % [case, i])
				s.eyes = case[1]
				s.oil = case[0]
				play.advance(FRAME_S / 4.0)
		if fighting:
			s.eyes = 20
			_run(play, FRAME_S)
			_win(play)
			_tap_on(_panel(play).get_node("%TowerTab"))
			eq(_marks(play), [false, false], "a fine round non si compra")
		_free()


## Dice che gli Occhi spesi tornano, e nell'ultimo round del blocco lo mette in evidenza. L'ultimo eroe resta fino
## in fondo: dopo di lui gli Occhi non servono.
func test_reminder() -> void:
	for number in range(1, 16):
		var play := await _hero_play(number, false)
		var note: Label = _panel(play).get_node("%Note")
		var last := number % 5 == 0
		if number > 10:
			eq(note.text, "Valgono fino all'alba: non serve conservare Occhi.")
		elif last:
			eq(note.text, "Ultimo round: poi gli Occhi spesi tornano tutti.")
		else:
			eq(note.text, "Valgono fino al round %d, poi gli Occhi spesi tornano." % (ceili(number / 5.0) * 5))
		eq(note.theme_type_variation, &"Warm" if last and number < 15 else &"Small")
		ok(note.is_visible_in_tree())
		_free()


func test_no_purchases_while_the_round_ends() -> void:
	for number: int in [7, 10]:
		var play := await _hero_play(number, true)
		var s := play.controller.state
		s.eyes = 500
		_run(play, FRAME_S)
		_win(play)
		var before := s.to_dict()
		for i in 5:
			for button: UpgradeButton in _panel(play).hero_buttons:
				eq(button.disabled, true)
				eq(Db.hero_upgrade(button.id).eroe, &"veggente", "si vede ancora chi ha combattuto")
				_tap_on(button)
				button.pressed.emit()
			_run(play, 0.3)
		eq(s.to_dict(), before)
		_free()


## Entra un altro personaggio: la stessa schermata mostra i suoi potenziamenti, a zero, e gli Occhi tornati.
func test_next_hero_has_his_own() -> void:
	var play := await _hero_play(10, true)
	play.left.connect(func(_phase: StringName) -> void:
		play.controller.choose_card(play.controller.state.offered[0])
		play.show_phase())
	play.controller.state.eyes = 50
	_run(play, FRAME_S)
	_tap_on(_button(play, &"sguardo_ardente"))
	_win(play)
	_run(play, Play.END_S + 0.1)
	eq(_panel(play).hero_buttons.map(func(b: UpgradeButton) -> StringName: return b.id), Db.hero_upgrades_of(&"guardiano"))
	for button in _panel(play).hero_buttons:
		eq(button.get_node("%Level").text, "Livello 0/3")
	eq(play.get_node("%Hud/%Eyes").text, "50")
	_free()


## La carta aperta sta nella pagina Faro: cambiando pagina si chiude, altrimenti non si potrebbe più.
func test_changing_page_closes_the_card() -> void:
	var play := await _play(7)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	await _settle()
	_tap_on(_panel(play).get_node("%Cards").shown_buttons()[0])
	eq(play.get_node("%CardInfo").visible, true)
	_tap_on(_panel(play).get_node("%HeroTab"))
	eq(play.get_node("%CardInfo").visible, false)
	_free()


func test_hud_shows_both() -> void:
	var play := await _play(1)
	play.controller.state.eyes = 1200
	play.controller.state.oil = 46
	play.controller.changed.emit()
	eq(play.get_node("%Hud/%Oil").text, "46")
	eq(play.get_node("%Hud/%Eyes").text, "999")
	var icons := [play.get_node("%Hud/%OilIcon"), play.get_node("%Hud/%EyesIcon")]
	eq(icons.map(func(i: TextureRect) -> String: return i.texture.resource_path),
			["res://art/icona_olio.png", "res://art/icona_occhi.png"])
	_free()


## Finché non cambia nulla i testi non si riscrivono.
func test_idle_frames_rewrite_nothing() -> void:
	var play := await _hero_play(7, true)
	play.controller.state.eyes = 0
	_run(play, FRAME_S)
	var effect: Label = _button(play, &"memoria").get_node("%Effect")
	effect.text = "com'era"
	_run(play, 0.2)
	eq(effect.text, "com'era")
	_free()


## Con tutti gli eroi, i livelli e i numeri più lunghi niente è tagliato e il campo resta libero.
func test_layout() -> void:
	for canvas in CANVASES:
		for number: int in [5, 9, 15]:
			var play := await _play(number, canvas)
			play.apply_safe_margins(PHONE_MARGINS)
			var s := play.controller.state
			var centers := []
			_run(play, Play.GUARD_S + 0.1)
			for fighting: bool in [false, true]:
				if fighting:
					_ignite(play)
					_run(play, Play.START_S + 0.1)
				for page: String in ["%HeroTab", "%TowerTab"]:
					await _settle()
					_tap_on(_panel(play).get_node(page))
					for level: int in [0, 1, 2, 3]:
						for id in Db.hero_upgrades_of(s.active()):
							s.hero_upgrades[id] = level
						s.eyes = 999
						s.oil = 999
						play.controller.changed.emit()
						await _settle()
						var safe := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
						_check_controls(play.get_node("%Safe"), safe, "%s round %d %s %d" % [canvas, number, page, level])
						# Un testo troppo lungo allarga il contenuto oltre il pulsante, anche restando nello schermo.
						for button: UpgradeButton in play.find_children("*", "UpgradeButton", true, false):
							if button.is_visible_in_tree():
								var content: Control = button.get_node("%Content")
								ok(content.size.x <= button.size.x + 0.5, "%s %s %d: %s largo %.0f in %.0f"
										% [canvas, page, level, button.id, content.size.x, button.size.x])
						if page == "%HeroTab":
							_check_note(play, "%s round %d %d" % [canvas, number, level])
						centers.append(play.arena.position)
			eq(centers.count(centers[0]), centers.size(), "il faro resta fermo")
			_free()


## La nota in fondo si legge intera: sta tra l'ultimo potenziamento e la barra. Dove la tela si rimpicciolisce,
## come a 360x640, senza filtro alle lettere mancherebbero delle righe.
func _check_note(play: Play, label: String) -> void:
	var note: Label = _panel(play).get_node("%Note")
	var rect := note.get_global_rect()
	ok(note.is_visible_in_tree(), label)
	ok(rect.size.y >= note.get_combined_minimum_size().y, "%s: nota alta %.0f" % [label, rect.size.y])
	ok(rect.position.y >= _panel(play).hero_buttons[-1].get_global_rect().end.y, label + ": nota sotto i pulsanti")
	ok(rect.end.y <= _panel(play).get_node("%HeroTab").get_global_rect().position.y, label + ": nota sotto la barra")
	eq(note.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR, label)


func _hero_play(number: int, fighting: bool) -> Play:
	var play := await _play(number)
	if fighting:
		_ignite(play)
	_run(play, Play.START_S + 0.1)
	await _settle()
	_tap_on(_panel(play).get_node("%HeroTab"))
	await _settle()
	eq(_hero_shown(play), true)
	return play


func _panel(play: Play) -> ControlPanel:
	return play.get_node("%Panel")


func _button(play: Play, id: StringName) -> UpgradeButton:
	return _panel(play).hero_buttons.filter(func(b: UpgradeButton) -> bool: return b.id == id)[0]


func _tower_shown(play: Play) -> bool:
	return _panel(play).buttons[&"mura"].is_visible_in_tree()


func _hero_shown(play: Play) -> bool:
	return _panel(play).hero_buttons[0].is_visible_in_tree()


func _marks(play: Play) -> Array:
	return ["%TowerMark", "%HeroMark"].map(func(name: String) -> bool:
		return _panel(play).get_node(name).is_visible_in_tree())


func _tap_on(control: Control) -> void:
	_tap(control.get_global_rect().get_center())
