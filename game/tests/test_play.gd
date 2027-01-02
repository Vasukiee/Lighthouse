extends PlayCase
## La schermata di gioco: pausa, comandi, momenti del round e disposizione. Le immagini le fa tools/shot.gd.

func test_losing_focus_or_going_back_pauses() -> void:
	for round_number: int in [1, 7]:
		for what: int in [Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_FOCUS_OUT,
				Node.NOTIFICATION_WM_GO_BACK_REQUEST]:
			var play := await _play(round_number)
			_ignite(play)
			_run(play, 3.0)
			var c := play.controller.combat
			ok(c.t > 1.0, "il combattimento va avanti")
			play.notification(what)
			eq(play.ticker.paused, true, "notifica %d" % what)
			eq(play.get_node("%Pause").visible, true)
			# Android ne manda più di una di seguito.
			play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			play.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			eq(play.ticker.paused, true)
			var before := [c.t, c.state.hp]
			_run(play, 3.0)
			eq([c.t, c.state.hp], before, "in pausa non succede nulla")
			play.get_node("%Resume").pressed.emit()
			eq(play.get_node("%Pause").visible, false)
			_run(play, 1.0)
			ok(c.t > before[0], "Riprendi")
			_free()


func test_pause_in_preparation_and_between_rounds() -> void:
	var play := await _play(1)
	play.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(play.ticker.paused, true, "in preparazione")
	play.get_node("%Resume").pressed.emit()
	_ignite(play)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_run(play, 5.0)
	eq(play.controller.combat.t, 0.0, "anche il momento d'inizio aspetta")
	play.get_node("%Resume").pressed.emit()
	_run(play, Play.START_S + 0.5)
	_win(play)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_run(play, 5.0)
	eq(_is_preparing(play), false, "anche quello di fine round")
	play.get_node("%Resume").pressed.emit()
	_run(play, Play.END_S + 0.1)
	eq(_is_preparing(play), true)
	_free()


func test_pause_menu_keeps_the_run() -> void:
	var store := SaveStore.new(temp_dir())
	var controller := RunController.new(store)
	controller.start(4)
	controller.choose_order([&"becchino", &"veggente", &"guardiano"] as Array[StringName])
	controller.choose_card(controller.state.offered[0])
	var play := await _play_with(controller)
	var asked: Array[String] = []
	play.menu_requested.connect(asked.append.bind("menu"))
	play.settings_requested.connect(asked.append.bind("impostazioni"))
	_ignite(play)
	_run(play, 3.0)
	play.get_node("%PauseButton").pressed.emit()
	eq(play.ticker.paused, true)
	play.get_node("%Settings").pressed.emit()
	play.get_node("%Menu").pressed.emit()
	eq(asked, ["impostazioni", "menu"])
	eq(play.ticker.paused, true)
	eq(store.load_run().phase, &"combat", "la partita resta salvata")
	_free()


func test_speed_buttons() -> void:
	var play := await _play(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	for speed: int in [2, 4, 1]:
		play.get_node("%%Speed%d" % speed).pressed.emit()
		eq(play.ticker.speed, speed)
		var before := c.t
		_run(play, 2.0)
		near(c.t - before, 2.0 * speed, 0.1, "x%d" % speed)
	_free()


## I testi stanno tutti in testi.json: nelle scene non ce n'è nessuno.
func test_scenes_have_no_text() -> void:
	for file in DirAccess.get_files_at("res://ui"):
		if file.ends_with(".tscn"):
			ok(not "\ntext = " in FileAccess.get_file_as_string("res://ui".path_join(file)), file)
	var play := await _play(1)
	for speed: int in [1, 2, 4]:
		eq(play.get_node("%%Speed%d" % speed).text, Db.text("gioco.velocita") % speed)
		eq(play.get_node("%%Speed%d" % speed).text, "×%d" % speed)
	_free()


## Una partita ripresa può essere già in combattimento.
func test_starts_from_a_running_combat() -> void:
	var controller := Play.debug_controller(7)
	controller.ignite()
	var play := await _play_with(controller)
	eq(_is_preparing(play), false)
	_run(play, Play.START_S + 1.0)
	ok(controller.combat.t > 0.5)
	eq(play.arena.views.size(), controller.combat.enemies.size())
	eq(controller.combat.events.size(), 0, "gli eventi si svuotano")
	_free()


## Un tocco sceglie la luce: il cerchio la segue subito, resta acceso solo quel pulsante e si salva.
func test_light_buttons() -> void:
	var play := await _play(1)
	var changes := [0]
	play.controller.changed.connect(func() -> void: changes[0] += 1)
	var panel: ControlPanel = play.get_node("%Panel")
	eq(panel.light_buttons.keys(), Db.LIGHT_MODES)
	_run(play, Play.GUARD_S)
	for mode: StringName in [&"larga", &"stretta", &"media"]:
		changes[0] = 0
		_tap(panel.light_buttons[mode].get_global_rect().get_center())
		eq([play.controller.state.light_mode, panel.light_mode()], [mode, mode])
		eq(changes[0], 1, "%s: un solo salvataggio" % mode)
		near(_circle(play), Db.rules().luce.modi[mode].raggio_m * Arena.PX_PER_M, 0.001, mode)
		var lit := panel.light_buttons.keys().filter(func(id: StringName) -> bool:
			return panel.light_buttons[id].button_pressed)
		eq(lit, [mode], "acceso solo quello")
	_tap(panel.light_buttons[&"media"].get_global_rect().get_center())
	eq(panel.light_mode(), &"media", "ritoccata resta scelta")
	_ignite(play)
	near(play.controller.combat.light, Db.rules().luce.modi.media.raggio_m)
	_free()


## Su ogni pulsante c'è il raggio che la luce ha adesso, e quanto è forte.
func test_light_buttons_tell_the_radius() -> void:
	var play := await _play(1)
	var buttons: Dictionary = play.get_node("%Panel").light_buttons
	for level: int in [0, 3]:
		play.controller.state.upgrades[&"lente"] = level
		play.controller.changed.emit()
		var wide: float = Db.rules().luce.modi.larga.raggio_m + Db.upgrade(&"lente").raggio_m * level
		eq(buttons.values().map(func(b: Button) -> String: return b.text), [
			"Stretta
4 m ×2", "Media
6 m ×1,5", "Larga
%s m ×1" % Db.number(wide)], "Lente %d" % level)
	_free()


func test_upgrade_buttons_tell_everything() -> void:
	var play := await _play(1)
	var s := play.controller.state
	s.oil = 40
	s.upgrades = {&"mura": 1, &"riparazione": 0, &"lente": 1, &"sale": 2, &"riserva": 5}
	play.controller.changed.emit()
	var expected := {
		&"mura": ["Mura", "Livello 1/5", "+35, poi +70 salute", "35 olio", false],
		&"riparazione": ["Riparazione", "Livello 0/5", "+0, poi +7 salute a round", "20 olio", false],
		&"lente": ["Lente", "Livello 1/5", "Larga 8,4 m, poi 8,8 m", "35 olio", false],
		&"sale": ["Sale", "Livello 2/5", "frena 20%, poi 30%", "50 olio", true],
		&"riserva": ["Riserva", "Livello 5/5", "a fine round +30 olio", "max", true],
	}
	for id: StringName in expected:
		var button: Button = play.get_node("%Panel").buttons[id]
		var texts := button.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		for text: String in expected[id].slice(0, 4):
			ok(text in texts, "%s: %s in %s" % [id, text, texts])
		eq(button.disabled, expected[id][4], "%s: spento" % id)
	_free()


## Il pulsante mostra subito il livello nuovo: il secondo tocco non deve comprarlo.
func test_double_tap_buys_once() -> void:
	var play := await _play(1)
	var s := play.controller.state
	s.oil = 500
	_buy(play, &"mura")
	_buy(play, &"mura")
	eq(s.upgrades[&"mura"], 1)
	_buy(play, &"lente")
	eq(s.upgrades[&"lente"], 1, "un altro pulsante risponde subito")
	_run(play, 0.5)
	_buy(play, &"mura")
	eq(s.upgrades[&"mura"], 2)
	eq(s.oil, 500 - 20 - 20 - 35)
	eq(play.get_node("%Hud/%Oil").text, "425")
	_free()


## Cambiando pannello un secondo tocco cade su un pulsante che prima non c'era.
func test_second_tap_does_not_reach_the_next_panel() -> void:
	var play := await _play(1)
	_run(play, 1.0)
	var spot: Vector2 = play.get_node("%Panel").get_node("%Ignite").get_global_rect().get_center()
	_tap(spot)
	eq(play.controller.state.phase, &"combat")
	await play.get_tree().process_frame
	for button: Button in play.get_node("%Controls").find_children("*", "Button"):
		_tap(button.get_global_rect().get_center())
	eq([play.ticker.paused, play.ticker.speed], [false, 1])
	_run(play, 1.0)
	_tap(play.get_node("%Speed2").get_global_rect().get_center())
	eq(play.ticker.speed, 2, "poco dopo i pulsanti rispondono")
	_win(play)
	while not _is_preparing(play):
		_run(play, FRAME_S)
	await play.get_tree().process_frame
	_tap(spot)
	eq(play.controller.state.phase, &"prep", "chi toccava la velocità non accende per sbaglio")
	_free()


func test_round_start_and_end() -> void:
	var play := await _play(7)
	var banner: Label = play.get_node("%Banner")
	eq(banner.text, "")
	_ignite(play)
	eq(banner.text, "Round 7")
	_run(play, Play.START_S * 0.5)
	eq(play.controller.combat.t, 0.0, "prima si legge, poi si combatte")
	_run(play, Play.START_S)
	eq(banner.text, "")
	near(_circle(play), play.controller.combat.light * Arena.PX_PER_M)
	play.controller.state.hp = 50.0
	play.controller.state.oil = 10
	_win(play)
	eq(play.controller.state.phase, &"prep", "la fine del round è già salvata")
	eq(banner.text, "Round 7 superato")
	eq(play.get_node("%Detail").text, "+21 olio, +9 salute")
	eq(_is_preparing(play), false)
	_run(play, Play.END_S + 0.1)
	eq(banner.text, "")
	_decline_artifacts(play)
	eq(_is_preparing(play), true)
	eq(play.arena.preview_views.size() > 0, true)
	near(_circle(play), play.controller.state.light * Arena.PX_PER_M)
	_free()


## Quando esce un eroe il numero degli Occhi in alto sale subito: il riquadro dice perché. Solo se ne tornano.
func test_end_banner_tells_the_eyes_back() -> void:
	for canvas in CANVASES:
		for number: int in [5, 10]:
			for level: int in [0, 1, 3]:
				var play := await _play(number, canvas)
				var s := play.controller.state
				for id in Db.hero_upgrades_of(s.active()):
					s.hero_upgrades[id] = level
				var back := s.hero_upgrades_value()
				_ignite(play)
				_run(play, Play.START_S + 0.1)
				s.hp = 50.0
				_win(play)
				var detail: Label = play.get_node("%Detail")
				var lines := detail.text.split("\n")
				eq(lines.size(), 1 if level == 0 else 2, detail.text)
				ok(lines[0].contains("olio") and lines[0].contains("salute"), detail.text)
				if level > 0:
					eq(lines[1], "%d Occhi tornati da chi è uscito" % back)
				await _settle()
				_check_controls(play.get_node("%BannerBox"), Rect2(Vector2.ZERO, canvas), "%s round %d" % [canvas, number])
				_free()
	# Il conto dell'ultima uscita resta nella partita, ma nei round dopo non se ne parla più.
	var play := await _play(7)
	play.controller.state.eyes_back = 110
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	_win(play)
	ok(not play.get_node("%Detail").text.contains("Occhi"))
	_free()


## Finché si legge com'è andato un round, il resto dello schermo parla ancora di quello.
func test_end_banner_keeps_the_old_round() -> void:
	for round_number: int in [5, 9]:
		var play := await _play(round_number)
		play.left.connect(func(_phase: StringName) -> void:
			play.controller.choose_card(play.controller.state.offered[0])
			play.show_phase())
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		var active := play.controller.state.active()
		var card := "res://art/icona_%s.png" % play.controller.state.char_card
		play.controller.state.oil = 0
		_win(play)
		eq(play.get_node("%Hud/%Round").text, "Round %d/15" % round_number)
		eq(play.get_node("%Hud/%Oil").text, str(play.controller.state.oil), "i guadagni si vedono subito")
		eq(play.get_node("%Crew").cells[active].theme_type_variation, &"ActiveCell")
		eq(play.get_node("%Panel").get_node("%Cards").shown_buttons()[0].get_node("Icon").texture.resource_path, card,
				"la carta di chi esce")
		_run(play, Play.END_S + 0.1)
		eq(play.get_node("%Hud/%Round").text, "Round %d/15" % (round_number + 1))
		eq(play.get_node("%Crew").cells[play.controller.state.active()].theme_type_variation, &"ActiveCell")
		_free()


func test_leaves_for_other_screens() -> void:
	for expected: StringName in [&"card", &"won", &"lost"]:
		var play := await _play(15 if expected == &"won" else 5)
		var left: Array[StringName] = []
		play.left.connect(left.append)
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		if expected == &"lost":
			play.controller.state.hp = 0.0
			_run(play, 0.1)
		else:
			_win(play)
		eq(play.controller.state.phase, expected)
		eq(left.size(), 0, "prima si guarda com'è andata")
		_run(play, (Play.END_S if expected == &"card" else Play.ending_s(play.arena.ending.kind)) + 0.1)
		eq(left, [expected])
		_run(play, 1.0)
		eq(left.size(), 1, "una volta sola")
		_free()


## Persa la partita la luce si spegne: ciò che sta per terra non resta acceso nel buio.
func test_ground_goes_dark_with_the_light() -> void:
	var play := await _play(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	for angle: float in [0.0, PI / 2.0, PI, -PI / 2.0]:
		var e := c.spawn(&"naufrago", angle, 3.0)
		e.stun_t = 100.0
		e.hp = 1e6
	_run(play, 0.1)
	eq(play.arena.effects.pits.size(), 4)
	c.state.hp = 0.0
	_run(play, 0.1)
	eq(play.controller.state.phase, &"lost")
	ok(not play.arena.effects.pits.is_empty(), "finché c'è luce si vedono")
	# Segni appena nati a ogni distanza.
	var kinds: Array[StringName] = [&"clods", &"dust", &"burst"]
	for kind in kinds:
		for px: float in [10.0, 25.0, 40.0]:
			play.arena.effects.add(kind, Vector2(px, 0.0))
	var last := {}
	while _circle(play) > 0.0:
		_run(play, FRAME_S)
		for mark in play.arena.effects._marks:
			if mark.kind not in kinds:
				continue
			last[mark.kind] = _circle(play)
			# L'esplosione è un cerchio, le zolle saltano di qua e di là e verso l'alto.
			var far: float = mark.at.length() + 24.0
			if mark.kind != &"burst":
				far = 0.0
				for way in Effects.CLODS:
					for part: Vector2 in [Vector2.ZERO, Vector2(way.x * 0.5, way.y), Vector2(way.x, 0.0)]:
						far = maxf(far, (mark.at + part).length() + 1.4)
			ok(far <= _circle(play), "%s a %.0f px, luce a %.0f" % [mark.kind, mark.at.length(), _circle(play)])
		for at in play.arena.effects.pits:
			ok(at.length() + 9.0 <= _circle(play), "fossa a %.0f px, luce a %.0f" % [at.length(), _circle(play)])
	eq(play.arena.effects.pits.size(), 0)
	eq(last.size(), 3, "finché stanno nella luce restano")
	_free()


func test_tide_is_announced() -> void:
	var play := await _play(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	play.controller.combat.t = Db.rules().marea.inizio_s
	_run(play, 0.1)
	eq(play.get_node("%Banner").text, "La marea sale")
	_free()


func test_health_and_oil_round_up() -> void:
	var play := await _play(1)
	var s := play.controller.state
	for shown: Array in [[62.3, "Salute 63/70"], [62.0 + 1e-9, "Salute 62/70"], [0.2, "Salute 1/70"]]:
		s.hp = shown[0]
		play.controller.changed.emit()
		eq(play.get_node("%Hud/%Health").text, shown[1])
	_free()


func test_crew() -> void:
	var play := await _play(11)
	var s := play.controller.state
	s.growth[&"guardiano"] = 0.5
	_ignite(play)
	var texts := _texts(play)
	for text: String in ["Il Becchino", "La Veggente", "Il Guardiano", "Veglia 50%"]:
		ok(text in texts, text)
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		eq(play.get_node("%Crew").cells[id].theme_type_variation == &"ActiveCell", id == &"guardiano", id)
	_free()


## In ogni fase, con i testi più lunghi, tutto è dentro lo schermo, intero e senza sovrapposizioni.
func test_layout() -> void:
	var longest := Db.ids(&"carte").duplicate()
	longest.sort_custom(func(a: StringName, b: StringName) -> bool:
		return Db.text("carte.%s.effetto" % a).length() > Db.text("carte.%s.effetto" % b).length())
	for canvas in CANVASES:
		var play := await _play(15, canvas)
		play.apply_safe_margins(PHONE_MARGINS)
		await _open_tower(play)
		var s := play.controller.state
		s.char_card = longest[0]
		s.cards = longest.slice(1, 3)
		for id: StringName in s.growth:
			s.growth[id] = 1.0
		var centers: Array[Vector2] = []
		for level: int in [4, 5]:
			for id: StringName in s.upgrades:
				s.upgrades[id] = level
			s.hp = s.max_hp()
			s.oil = 999
			s.eyes = 999
			play.controller.changed.emit()
			await _settle()
			_check_layout(play, "%s preparazione %d" % [canvas, level])
			centers.append(play.arena.position)
		eq([play.get_node("%Hud/%Round").text, play.get_node("%Hud/%Health").text], ["Round 15/15", "Salute 245/245"])
		_ignite(play)
		await _settle()
		_check_layout(play, "%s combattimento" % canvas)
		centers.append(play.arena.position)
		eq(centers.count(centers[0]), centers.size(), "%s: il faro resta fermo %s" % [canvas, centers])
		play.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _settle()
		_check_controls(play.get_node("%Pause"), Rect2(Vector2.ZERO, canvas), "%s pausa" % canvas)
		_free()


func test_safe_margins() -> void:
	var none := Play.safe_margins(Rect2i(0, 0, 1080, 2424), Vector2i(1080, 2424), Vector2(360, 808))
	eq(none, Vector4.ZERO)
	var phone := Play.safe_margins(Rect2i(0, 141, 1080, 2220), Vector2i(1080, 2424), Vector2(360, 808))
	near(phone.x, 0.0)
	near(phone.y, 47.0)
	near(phone.z, 0.0)
	near(phone.w, 21.0)
	eq(Play.safe_margins(Rect2i(), Vector2i(1080, 2424), Vector2(360, 808)), Vector4.ZERO, "area sconosciuta")


func _check_layout(play: Play, label: String) -> void:
	var canvas := Rect2(Vector2.ZERO, _viewport.size)
	canvas = canvas.grow_individual(-PHONE_MARGINS.x, -PHONE_MARGINS.y, -PHONE_MARGINS.z, -PHONE_MARGINS.w)
	_check_controls(play.get_node("%Safe"), canvas, label)
	# Gli occhi in anteprima arrivano a 13,2 m: né la barra né il pannello li devono coprire.
	var space: Rect2 = play.get_node("%Space").get_global_rect()
	var reach := 13.2 * Arena.PX_PER_M + 8.0
	ok(space.size.y >= 2.0 * reach, "%s: campo alto %.0f, ne servono %.0f" % [label, space.size.y, 2.0 * reach])


## Un boss prima lo si guarda morire, poi si legge com'è andato il round. Chi non è un boss non fa aspettare.
func test_end_banner_waits_for_the_boss() -> void:
	for boss: StringName in Db.ids(&"boss") + ([&"naufrago"] as Array[StringName]):
		var play := await _play(5)
		var left: Array[StringName] = []
		play.left.connect(left.append)
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		var c := play.controller.combat
		# Il boss di questo round è già in campo: se ne va prima.
		c.enemies.clear()
		_run(play, 2.0)
		c.enemies.clear()
		c.spawn(boss, 0.0, 5.0)
		_run(play, FRAME_S)
		c.enemies.clear()
		_win(play)
		eq(play.controller.state.phase, &"card", "la fine del round è già salvata")
		var banner: Label = play.get_node("%Banner")
		var dies_s: float = VeilView.FALLEN_S if boss == Veil.SINGER else BossDeath.DURATIONS.get(boss, 0.0)
		if dies_s > 0.0:
			_run(play, dies_s - 0.1)
			eq(banner.text, "", boss)
			_run(play, 0.1 + FRAME_S)
		eq(banner.text, "Round 5 superato", boss)
		eq(play.arena.deaths_left_s(), 0.0, boss)
		_run(play, Play.END_S - 0.2)
		eq(left.size(), 0, "%s: c'è tutto il tempo di leggere" % boss)
		_run(play, 0.3)
		eq(left, [&"card"], boss)
		_free()
