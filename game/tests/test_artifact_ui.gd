extends PlayCase
## L'artefatto nelle schermate: la scelta in riva, il pulsante, la scheda e la fine. Le regole stanno in
## test_artifact_offer e test_artifacts.


func test_the_offer_replaces_the_controls() -> void:
	for canvas in CANVASES:
		for owned: StringName in [&"", &"conchiglia"]:
			for pair: Array in [[&"lanterna_rossa", &"razzo"], [&"campana", &"cassa_di_sale"]]:
				var play := await _offering(owned, pair, canvas)
				play.apply_safe_margins(PHONE_MARGINS)
				await _settle()
				var label := "%s %s %s" % [canvas, owned, pair]
				_check_controls(play, Rect2(Vector2.ZERO, canvas), label)
				eq(_offer(play).is_visible_in_tree(), true, label)
				eq(_is_preparing(play), false, label)
				# Gli occhi della prima ondata restano visibili sopra il riquadro.
				ok(play.arena.preview_views.size() >= 4, label)
				var top := _offer(play).get_global_rect().position.y
				for view in play.arena.preview_views:
					ok(view.global_position.y < top, "%s: occhi coperti a %s, riquadro da %s" % [label, view.global_position.y, top])
				var texts := " ".join(_texts(_offer(play)))
				for id: StringName in pair:
					ok(Db.text("artefatti.%s.effetto" % id) in texts, label)
				ok((Db.text("offerta.lascia") if owned == &"" else Db.text("artefatti.conchiglia.nome")) in texts, label)
				_free()


func test_choosing() -> void:
	for choice: StringName in [&"campana", &"razzo", &""]:
		for owned: StringName in [&"", &"catrame"]:
			var play := await _offering(owned, [&"campana", &"razzo"])
			var confirm: Button = _offer(play).get_node("%Confirm")
			eq(confirm.disabled, true, "prima si tocca una riga")
			_run(play, Play.GUARD_S)
			var tap: Button = _offer(play).entries[choice].get_node("%Tap")
			_tap(tap.get_global_rect().get_center())
			eq(confirm.disabled, false)
			await _settle()
			_check_controls(play, Rect2(Vector2.ZERO, CANVASES[1]), "scelto '%s'" % choice)
			_tap(confirm.get_global_rect().get_center())
			_tap(confirm.get_global_rect().get_center())
			eq(play.controller.state.artifact, choice if choice != &"" else owned)
			eq(_offer(play).visible, false)
			eq(_is_preparing(play), true)
			eq(play.controller.state.phase, &"prep", "il secondo tocco non arriva ad Accendi")
			_free()


## Che cosa si riceve lasciandoli tutti si legge prima, sul riquadro e sul pulsante: della salute quanta ne entra davvero.
func test_leaving_says_what_you_get() -> void:
	var amounts: Dictionary = Db.rules().artefatti.lascia
	for canvas in CANVASES:
		for case: Array in [[0.0, "olio", amounts.olio[1]], [0.4, "olio", amounts.olio[1]], [12.0, "salute", 12], [50.0, "salute", amounts.salute[1]]]:
			var c := Play.debug_controller(8)
			var s := c.state
			s.artifact = &""
			s.offered_artifacts.assign([&"campana", &"razzo"])
			s.hp = s.max_hp() - case[0]
			var play := await _play_with(c, canvas)
			_run(play, Play.GUARD_S)
			var gift: String = Db.text("gioco.guadagno.%s" % case[1]) % case[2]
			ok(gift in _texts(_offer(play)), "%s in %s" % [gift, _texts(_offer(play))])
			var confirm: Button = _offer(play).get_node("%Confirm")
			_tap(_offer(play).entries[&""].get_node("%Tap").get_global_rect().get_center())
			eq(confirm.text, Db.text("offerta.conferma.lascia") % gift)
			await _settle()
			_check_controls(play, Rect2(Vector2.ZERO, canvas), gift)
			var before := [Hud.shown(s.hp), s.oil]
			_tap(confirm.get_global_rect().get_center())
			eq([Hud.shown(s.hp) - before[0], s.oil - before[1]], [case[2], 0] if case[1] == "salute" else [0, case[2]], gift)
			_free()


func test_back_from_the_offer_goes_to_the_menu() -> void:
	var play := await _offering(&"", [&"campana", &"razzo"])
	var asked := [0]
	play.menu_requested.connect(func() -> void: asked[0] += 1)
	play.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	eq(asked[0], 1)
	eq(play.controller.state.offered_artifacts.size(), 2)
	_free()


## L'avviso di un obiettivo sta in cima al campo: non copre né la scelta, né il pulsante, né ciò che si legge.
func test_achievement_notice_covers_nothing() -> void:
	for canvas in CANVASES:
		for case: String in ["offerta", "preparazione", "lotta"]:
			var play: Play
			if case == "offerta":
				play = await _offering(&"conchiglia", [&"lanterna_rossa", &"razzo"], canvas)
			else:
				play = await _with(&"catrame", 9, canvas)
			play.apply_safe_margins(PHONE_MARGINS)
			if case == "preparazione":
				_button(play).pressed.emit()
			elif case == "lotta":
				_ignite(play)
				_run(play, Play.START_S + 0.2)
				play.controller.state.hp = 20.0
			play.notice.waiting.append(&"cambio_della_guardia")
			_run(play, 0.5)
			await _settle()
			var label := "%s %s" % [canvas, case]
			eq(play.notice.is_visible_in_tree(), true, label)
			eq(play.get_node("%Banner").text != "", case == "lotta", label)
			_check_controls(play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), label)
			var area := play.notice.get_global_rect()
			for other: Control in [_offer(play), _button(play), play.get_node("%BannerBox"), play.get_node("%CardInfo")]:
				ok(not other.is_visible_in_tree() or not other.get_global_rect().intersects(area), "%s: %s" % [label, other.name])
			_free()


## Lo stesso posto e la stessa misura prima e durante il round, nelle due pagine e con ogni eroe.
func test_the_button_stays_in_its_place() -> void:
	for canvas in CANVASES:
		var places := {}
		for number: int in [4, 9, 14]:
			var play := await _with(&"campana", number, canvas)
			for page: String in ["%TowerTab", "%HeroTab"]:
				_panel(play).get_node(page).button_pressed = true
				await _settle()
				places[_button(play).get_global_rect()] = true
				_check_controls(play, Rect2(Vector2.ZERO, canvas), "round %d %s" % [number, page])
			_ignite(play)
			_run(play, Play.START_S + 0.2)
			for page: String in ["%TowerTab", "%HeroTab"]:
				_panel(play).get_node(page).button_pressed = true
				await _settle()
				places[_button(play).get_global_rect()] = true
				_check_controls(play, Rect2(Vector2.ZERO, canvas), "in lotta, round %d %s" % [number, page])
			_free()
		eq(places.size(), 1, "%s: %s" % [canvas, places.keys()])
		ok(places.keys()[0].size >= Vector2(48, 48))


func test_no_button_without_an_artifact() -> void:
	var play := await _play(4)
	eq(_button(play).is_visible_in_tree(), false)
	_ignite(play)
	_run(play, Play.START_S + 0.2)
	eq(_button(play).is_visible_in_tree(), false)
	_free()


## In preparazione dice cosa fa, e basta.
func test_tap_in_preparation() -> void:
	var play := await _with(&"campana", 4)
	_run(play, Play.GUARD_S)
	var info: Control = play.get_node("%CardInfo")
	_tap(_button(play).get_global_rect().get_center())
	eq(info.visible, true)
	eq(play.get_node("%CardName").text, Db.text("artefatti.campana.nome"))
	await _settle()
	_check_controls(play, Rect2(Vector2.ZERO, CANVASES[1]), "effetto aperto")
	_tap(_button(play).get_global_rect().get_center())
	eq(info.visible, false)
	_button(play).pressed.emit()
	_ignite(play)
	eq(info.visible, false, "Accendi lo chiude")
	_free()


func test_info_and_cards_do_not_overlap() -> void:
	var play := await _with(&"campana", 9)
	await _open_tower(play)
	var card: Button = _panel(play).get_node("%Cards").shown_buttons()[0]
	card.button_pressed = true
	_button(play).pressed.emit()
	eq(play.get_node("%CardName").text, Db.text("artefatti.campana.nome"))
	eq(card.button_pressed, false)
	card.button_pressed = true
	eq(play.get_node("%CardName").text, Db.text("carte.%s.nome" % play.controller.state.char_card))
	_button(play).pressed.emit()
	eq(play.get_node("%CardName").text, Db.text("artefatti.campana.nome"))
	_free()


func test_use_in_combat() -> void:
	var play := await _with(&"catrame", 4)
	var s := play.controller.state
	_ignite(play)
	_button(play).pressed.emit()
	eq(play.controller.combat.artifact_used, false, "prima che parta il tempo no")
	_run(play, Play.START_S + 0.2)
	eq(_button(play).theme_type_variation, &"ActiveCell", "pronto")
	eq(s.hp, s.max_hp())
	_button(play).pressed.emit()
	eq(play.controller.combat.artifact_used, false)
	ok(Db.text("artefatti.catrame.inutile") in _texts(play), "dice perché")
	eq(_button(play).disabled, false, "resta pronto")
	_run(play, CommandRow.NOTICE_S + 0.1)
	eq(Db.text("artefatti.catrame.inutile") in _texts(play), false)
	s.hp = 60.0
	play.pause()
	_button(play).pressed.emit()
	eq(play.controller.combat.artifact_used, false, "in pausa no")
	play.get_node("%Resume").pressed.emit()
	play.get_node("%Crew").opened.emit(s.active())
	_button(play).pressed.emit()
	eq(play.controller.combat.artifact_used, false, "con la scheda aperta no")
	play.get_node("%Sheet").close()
	_run(play, Play.GUARD_S + 0.1)
	_tap(_button(play).get_global_rect().get_center())
	eq(s.hp, 70.0)
	eq(_button(play).disabled, true)
	eq(_button(play).theme_type_variation, &"", "usato è spento")
	_win(play)
	eq(_button(play).disabled, true, "a fine round non si tocca")
	_run(play, Play.END_S + 0.2)
	if play.controller.state.phase == &"prep":
		eq(_button(play).disabled, false, "pronto al round dopo")
	_free()


func test_automatic_use_is_told() -> void:
	var play := await _with(&"catrame", 4)
	_ignite(play)
	_run(play, Play.START_S + 0.2)
	play.controller.state.hp = 20.0
	_run(play, 0.2)
	eq(play.controller.combat.artifact_used, true)
	eq(play.get_node("%Banner").text, Db.text("artefatti.catrame.nome"))
	eq(play.get_node("%Detail").text, Db.text("gioco.artefatto.solo"))
	eq(_button(play).disabled, true)
	await _settle()
	_check_controls(play, Rect2(Vector2.ZERO, CANVASES[1]), "scattato da solo")
	_free()


## A round finito ciò che durava sfuma subito, che si vinca o si perda, e non resta acceso sul faro spento.
func test_lasting_effects_fade_at_the_end() -> void:
	for won: bool in [true, false]:
		var play := await _with(&"lanterna_rossa", 4)
		play.controller.state.char_card = &""
		play.arena.gentle = true
		_ignite(play)
		_run(play, Play.START_S + 0.2)
		# Già visto da ogni passiva: la Risacca lo spingerebbe subito al buio.
		var e := play.controller.combat.spawn(&"naufrago", 1.0, play.controller.combat.light - 0.5)
		e.bands_entered.assign(Bands.ALL)
		_button(play).pressed.emit()
		_run(play, 1.0)
		eq(play.arena.effects.shown_lasting(), &"lanterna_rossa")
		play.controller.combat.finished = true
		play.controller.combat.won = won
		_run(play, Effects.LASTING_FADE_S.y * 0.5)
		eq(play.arena.effects.shown_lasting(), &"lanterna_rossa", "sfuma, non sparisce")
		_run(play, Effects.LASTING_FADE_S.y * 0.5 + 0.1)
		eq(play.arena.effects.shown_lasting(), &"")
		_free()


## Con un ordine in corso c'è anche "Auto": ci stanno tutti e due, con ogni eroe e ogni avviso della Fossa.
func test_button_next_to_auto() -> void:
	for canvas in CANVASES:
		for number: int in [4, 9, 14]:
			var play := await _with(&"campana", number, canvas)
			_ignite(play)
			_run(play, Play.START_S + 0.2)
			var c := play.controller.combat
			var e := c.spawn(&"naufrago", 1.0, 2.0)
			_run(play, 0.1)
			var order: Dictionary = {&"fossa": {kind = &"fossa", x = 0.0, y = 0.0}, &"target": {kind = &"target", uid = e.uid},
				&"direction": {kind = &"direction", angle = 1.0}}[Orders.kind_for(c.state.active())]
			eq(play.controller.give_order(order), true)
			for why: StringName in [&"", &"recharge", &"nobody"]:
				_panel(play).refuse_fossa(why)
				_run(play, 0.1)
				await _settle()
				var auto: Button = _panel(play).get_node("%Commands").get_node("%Auto")
				eq(auto.is_visible_in_tree() and _button(play).is_visible_in_tree(), true)
				_check_controls(play, Rect2(Vector2.ZERO, canvas), "Auto, round %d, %s" % [number, why])
			_free()


## Gli avvisi stanno nella riga degli ordini, con ogni eroe.
func test_notices_fit() -> void:
	for canvas in CANVASES:
		for number: int in [4, 9, 14]:
			var play := await _with(&"campana", number, canvas)
			_ignite(play)
			_run(play, Play.START_S + 0.2)
			for id in Db.ids(&"artefatti"):
				_panel(play).notify(Db.text("artefatti.%s.nome" % id), Db.text("artefatti.%s.inutile" % id))
				_panel(play).show_orders(play.controller.combat, true)
				await _settle()
				_check_controls(play, Rect2(Vector2.ZERO, canvas), "%s round %d" % [id, number])
			_free()


## Si capisce che parla dell'artefatto e non della Fossa o di chi combatte, con ogni eroe.
func test_notice_names_the_artifact() -> void:
	var teams := [[4, &"becchino"], [9, &"veggente"], [14, &"guardiano"], [4, &"cerusico"]]
	for case: Array in teams:
		var controller := Play.debug_controller(case[0])
		if case[1] == &"cerusico":
			controller = Play.debug_controller(case[0], [&"cerusico", &"veggente", &"guardiano"] as Array[StringName])
		controller.state.artifact = &"catrame"
		var play := await _play_with(controller)
		_ignite(play)
		_run(play, Play.START_S + 0.2)
		_button(play).pressed.emit()
		var texts := _texts(_panel(play).get_node("%Commands"))
		if case[1] == &"becchino":
			eq(texts.slice(0, 2), ["Catrame", "Il faro è già intero"])
		else:
			ok("Catrame: il faro è già intero" in texts, "%s: %s" % [case[1], texts])
		_run(play, CommandRow.NOTICE_S + 0.1)
		eq("Catrame" in " ".join(_texts(_panel(play).get_node("%Commands"))), false, case[1])
		_free()


## La Lanterna rossa fa valere ogni fascia: finché agisce la barra non è ferma, e finché la si ha in mano non
## si dice che non salirà.
func test_lantern_and_the_stopped_bar() -> void:
	for id: StringName in [&"", &"catrame", &"lanterna_rossa"]:
		var with_it := id == &"lanterna_rossa"
		var play := await _with(id, 9)
		var s := play.controller.state
		s.char_card = &""
		s.cards.clear()
		_panel(play).light_buttons[&"media"].pressed.emit()
		eq(_texts(_panel(play).band_rows[1])[1], "Veggente: solo con la Lanterna" if with_it else "Veggente: barra ferma, no bonus")
		var sheet: CharacterSheet = play.get_node("%Sheet")
		var read := func(combat: Combat) -> Array:
			sheet.open(s, &"veggente", combat)
			return [sheet.get_node("%Growth").get_node("%Status").text, sheet.get_node("%Band").text]
		var before := ["Barra ferma senza la Lanterna", "Fascia: Centro spento. Bonus solo con la Lanterna."] if with_it \
				else ["Attiva ora, barra ferma", "Fascia: Centro spento. Niente bonus."]
		eq(read.call(null), before, id)
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		var c := play.controller.combat
		eq(read.call(c), before, id)
		if with_it:
			var e := c.spawn(&"naufrago", 0.0, 3.0)
			e.hp = 1e6
			e.stun_t = 100.0
			c.step()
			eq(c.use_artifact(), true)
			eq(read.call(c), ["Attiva ora", "Lanterna rossa: ora vale ogni fascia accesa. +45% danno."])
			var bar: float = s.growth[&"veggente"]
			while c.is_artifact_on(&"lanterna_rossa"):
				c.step()
			ok(s.growth[&"veggente"] > bar, "la barra è salita davvero")
			eq(read.call(c), ["Attiva ora, barra ferma", "Fascia: Centro spento. Niente bonus."], "finita")
		_free()


func test_sheet_tells_about_it() -> void:
	for id in Db.ids(&"artefatti"):
		for canvas in CANVASES:
			var play := await _with(id, 9, canvas)
			play.apply_safe_margins(PHONE_MARGINS)
			play.get_node("%Crew").opened.emit(play.controller.state.active())
			await _settle()
			var sheet: Control = play.get_node("%Sheet")
			var text: String = sheet.get_node("%Artifact").text
			ok(Db.text("artefatti.%s.nome" % id) in text and Db.text("artefatti.%s.effetto" % id) in text, text)
			_check_controls(sheet, Rect2(Vector2.ZERO, canvas), "scheda con %s" % id)
			_free()
	var play := await _play(4)
	play.get_node("%Crew").opened.emit(play.controller.state.active())
	eq(play.get_node("%Sheet").get_node("%Artifact").visible, false)
	_free()


func test_result_tells_about_it() -> void:
	for id: StringName in [&"", &"lanterna_rossa"]:
		var s := RunState.new_run(1)
		s.char_order = [&"guardiano", &"becchino", &"veggente"] as Array[StringName]
		s.phase = &"lost"
		s.round = 9
		s.artifact = id
		s.stats.cards_taken = [&"epitaffio"]
		var screen: ResultScreen = load("res://ui/result.tscn").instantiate()
		screen.state = s
		_open_viewport(CANVASES[1])
		_viewport.add_child(screen)
		await _settle()
		eq(Db.text("fine.artefatto") in _texts(screen), id != &"")
		eq(screen.get_node("%Cards").get_child_count(), 1 if id == &"" else 2)
		_check_controls(screen, Rect2(Vector2.ZERO, CANVASES[1]), "fine '%s'" % id)
		_free()


func _offering(owned: StringName, pair: Array, canvas := CANVASES[1]) -> Play:
	var c := Play.debug_controller(8)
	c.state.artifact = owned
	c.state.offered_artifacts.assign(pair)
	return await _play_with(c, canvas)


func _with(id: StringName, number: int, canvas := CANVASES[1]) -> Play:
	var c := Play.debug_controller(number)
	c.state.artifact = id
	return await _play_with(c, canvas)


func _offer(play: Play) -> ArtifactOffer:
	return play.get_node("%Offer")


func _panel(play: Play) -> ControlPanel:
	return play.get_node("%Panel")


func _button(play: Play) -> Button:
	return _panel(play).get_node("%Artifact")
