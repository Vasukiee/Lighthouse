extends UiCase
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
			_free(play)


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
	eq(play.get_node("%PrepPanel").visible, false, "anche quello di fine round")
	play.get_node("%Resume").pressed.emit()
	_run(play, Play.END_S + 0.1)
	eq(play.get_node("%PrepPanel").visible, true)
	_free(play)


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
	_free(play)


func test_speed_buttons() -> void:
	var play := await _play(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var c := play.controller.combat
	for speed: int in [2, 1]:
		play.get_node("%%Speed%d" % speed).pressed.emit()
		eq(play.ticker.speed, speed)
		var before := c.t
		_run(play, 2.0)
		near(c.t - before, 2.0 * speed, 0.1, "x%d" % speed)
	_free(play)


## Una partita ripresa può essere già in combattimento.
func test_starts_from_a_running_combat() -> void:
	var controller := Play.debug_controller(7)
	controller.ignite()
	var play := await _play_with(controller)
	eq(play.get_node("%PrepPanel").visible, false)
	_run(play, Play.START_S + 1.0)
	ok(controller.combat.t > 0.5)
	eq(play.arena.views.size(), controller.combat.enemies.size())
	eq(controller.combat.events.size(), 0, "gli eventi si svuotano")
	_free(play)


## Trascinando si muove solo il cerchio; si salva quando il dito si alza.
func test_light_slider() -> void:
	var play := await _play(1)
	var changes := [0]
	play.controller.changed.connect(func() -> void: changes[0] += 1)
	var slider: Slider = play.get_node("%PrepPanel").slider
	_run(play, 1.0)
	var rect := slider.get_global_rect()
	_touch(rect.position + Vector2(rect.size.x - 4.0, rect.size.y / 2.0), true)
	for i in range(4, int(rect.size.x), 4):
		_move(rect.position + Vector2(rect.size.x - i, rect.size.y / 2.0))
	eq(changes[0], 0, "durante il trascinamento non si salva")
	eq(play.controller.state.light, 5.0)
	near(_circle(play), 4.0 * Arena.PX_PER_M, 0.001, "il cerchio segue il dito")
	_touch(rect.position + rect.size * Vector2(0.0, 0.5), false)
	eq(changes[0], 1, "un solo salvataggio")
	eq(play.controller.state.light, 4.0)
	_free(play)


## Se arriva una telefonata con il dito sul cursore, resta il valore che si vede.
func test_interrupted_drag_is_kept() -> void:
	var play := await _play(1)
	var slider: Slider = play.get_node("%PrepPanel").slider
	slider.value = 43
	eq(play.controller.state.light, 5.0)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(play.controller.state.light, 4.3)
	play.get_node("%Resume").pressed.emit()
	slider.value = 41
	_buy(play, &"riserva")
	eq(play.controller.state.light, 4.1)
	slider.value = 47
	_ignite(play)
	eq(play.controller.state.light, 4.7)
	_free(play)


## Disciplina e Ultimo metro guardano 5 m esatti: ciò che si legge è ciò che vale.
func test_light_values_are_exact() -> void:
	var play := await _play(1)
	var slider: Slider = play.get_node("%PrepPanel").slider
	slider.value = 50
	slider.drag_ended.emit(true)
	eq(play.get_node("%PrepPanel").get_node("%Light").text, "Luce 5,0 m")
	ok(play.controller.state.light <= Db.character(&"guardiano").crescita.luce_max_m)
	for level in 6:
		play.controller.state.upgrades[&"lente"] = level
		play.controller.changed.emit()
		slider.value = slider.max_value
		slider.drag_ended.emit(true)
		near(play.controller.state.light, 6.0 + 0.6 * level, Combat.EPSILON, "Lente %d" % level)
	_free(play)


func test_upgrade_buttons_tell_everything() -> void:
	var play := await _play(1)
	var s := play.controller.state
	s.oil = 40
	s.upgrades = {&"mura": 1, &"riparazione": 0, &"lente": 1, &"sale": 2, &"riserva": 5}
	play.controller.changed.emit()
	var expected := {
		&"mura": ["Mura", "Livello 1/5", "+20, poi +40 salute", "35 olio", false],
		&"riparazione": ["Riparazione", "Livello 0/5", "cura +0, poi +4", "20 olio", false],
		&"lente": ["Lente", "Livello 1/5", "6,6 m, poi 7,2 m", "35 olio", false],
		&"sale": ["Sale", "Livello 2/5", "frena 16%, poi 24%", "50 olio", true],
		&"riserva": ["Riserva", "Livello 5/5", "olio +30", "massimo", true],
	}
	for id: StringName in expected:
		var button: Button = play.get_node("%PrepPanel").buttons[id]
		var texts := button.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		for text: String in expected[id].slice(0, 4):
			ok(text in texts, "%s: %s in %s" % [id, text, texts])
		eq(button.disabled, expected[id][4], "%s: spento" % id)
	_free(play)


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
	eq(play.get_node("%Hud/%Oil").text, "Olio 425")
	_free(play)


## Cambiando pannello un secondo tocco cade su un pulsante che prima non c'era.
func test_second_tap_does_not_reach_the_next_panel() -> void:
	var play := await _play(1)
	_run(play, 1.0)
	var spot: Vector2 = play.get_node("%PrepPanel").get_node("%Ignite").get_global_rect().get_center()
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
	while not play.get_node("%PrepPanel").visible:
		_run(play, FRAME_S)
	await play.get_tree().process_frame
	_tap(spot)
	eq(play.controller.state.phase, &"prep", "chi toccava la velocità non accende per sbaglio")
	_free(play)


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
	eq(play.get_node("%Detail").text, "+26 olio, +9 salute")
	eq(play.get_node("%PrepPanel").visible, false)
	_run(play, Play.END_S + 0.1)
	eq(banner.text, "")
	eq(play.get_node("%PrepPanel").visible, true)
	eq(play.arena.preview_views.size() > 0, true)
	near(_circle(play), play.controller.state.light * Arena.PX_PER_M)
	_free(play)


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
		var card := Db.text("carte.%s.nome" % play.controller.state.char_card)
		play.controller.state.oil = 0
		_win(play)
		eq(play.get_node("%Hud/%Round").text, "Round %d/15" % round_number)
		eq(play.get_node("%Hud/%Oil").text, "Olio %d" % play.controller.state.oil, "i guadagni si vedono subito")
		eq(play.get_node("%Crew").cells[active].theme_type_variation, &"Active")
		ok(card in _texts(play), "la carta di chi esce")
		_run(play, Play.END_S + 0.1)
		eq(play.get_node("%Hud/%Round").text, "Round %d/15" % (round_number + 1))
		eq(play.get_node("%Crew").cells[play.controller.state.active()].theme_type_variation, &"Active")
		_free(play)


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
			eq(play.get_node("%Banner").text, "Il faro si è spento")
		else:
			_win(play)
		eq(play.controller.state.phase, expected)
		eq(left.size(), 0, "prima si legge com'è andata")
		_run(play, Play.END_S + 0.1)
		eq(left, [expected])
		_run(play, 1.0)
		eq(left.size(), 1, "una volta sola")
		_free(play)


func test_tide_is_announced() -> void:
	var play := await _play(1)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	play.controller.combat.t = Db.rules().marea.inizio_s
	_run(play, 0.1)
	eq(play.get_node("%Banner").text, "La marea sale")
	_free(play)


func test_health_and_oil_round_up() -> void:
	var play := await _play(1)
	var s := play.controller.state
	for shown: Array in [[72.3, "Salute 73/100"], [72.0 + 1e-9, "Salute 72/100"], [0.2, "Salute 1/100"]]:
		s.hp = shown[0]
		play.controller.changed.emit()
		eq(play.get_node("%Hud/%Health").text, shown[1])
	_free(play)


func test_crew_and_cards() -> void:
	var play := await _play(11)
	var s := play.controller.state
	s.char_card = &"cristallo"
	s.cards = [&"epitaffio", &"debito"] as Array[StringName]
	s.growth[&"guardiano"] = 0.5
	_ignite(play)
	var texts := _texts(play)
	for text: String in ["Il Becchino", "La Veggente", "Il Guardiano", "Disciplina 50%", "Cristallo", "Epitaffio", "Debito"]:
		ok(text in texts, text)
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		eq(play.get_node("%Crew").cells[id].theme_type_variation == &"Active", id == &"guardiano", id)
	_free(play)


## In ogni fase, con i testi più lunghi, tutto è dentro lo schermo, intero e senza sovrapposizioni.
func test_layout() -> void:
	var longest := Db.ids(&"carte").duplicate()
	longest.sort_custom(func(a: StringName, b: StringName) -> bool:
		return Db.text("carte.%s.effetto" % a).length() > Db.text("carte.%s.effetto" % b).length())
	for canvas in CANVASES:
		var play := await _play(15, canvas)
		play.apply_safe_margins(PHONE_MARGINS)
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
			play.controller.changed.emit()
			await _settle()
			_check_layout(play, "%s preparazione %d" % [canvas, level])
			centers.append(play.arena.position)
		_ignite(play)
		await _settle()
		_check_layout(play, "%s combattimento" % canvas)
		centers.append(play.arena.position)
		eq(centers.count(centers[0]), centers.size(), "%s: il faro resta fermo %s" % [canvas, centers])
		play.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _settle()
		_check_controls(play.get_node("%Pause"), Rect2(Vector2.ZERO, canvas), "%s pausa" % canvas)
		_free(play)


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


func _circle(play: Play) -> float:
	return play.arena.fog.material.get_shader_parameter("light_px")


func _ignite(play: Play) -> void:
	play.get_node("%PrepPanel").get_node("%Ignite").pressed.emit()


func _buy(play: Play, id: StringName) -> void:
	play.get_node("%PrepPanel").buttons[id].pressed.emit()


## Chiude il combattimento con una vittoria, senza giocarlo.
func _win(play: Play) -> void:
	play.controller.combat.finished = true
	play.controller.combat.won = true
	_run(play, FRAME_S)


func _run(play: Play, seconds: float) -> void:
	for i in ceili(seconds / FRAME_S):
		play.advance(FRAME_S)


func _play(round_number: int, canvas := CANVASES[1]) -> Play:
	return await _play_with(Play.debug_controller(round_number), canvas)


func _play_with(controller: RunController, canvas := CANVASES[1]) -> Play:
	_open_viewport(canvas)
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = controller
	_viewport.add_child(play)
	await _settle()
	play.set_process(false)
	return play


func _free(_play_node: Play) -> void:
	_viewport.free()
