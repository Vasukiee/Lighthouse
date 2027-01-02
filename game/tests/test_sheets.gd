extends PlayCase
## Le schede dei personaggi: cosa si legge, cosa è acceso, e il gioco fermo finché sono aperte.

const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


## Si tocca tutta la casella, angoli compresi, in preparazione e in combattimento.
func test_opens_from_the_whole_cell() -> void:
	for fighting: bool in [false, true]:
		var play := await _ready_play(7, fighting)
		for id in TEAM:
			var cell: Button = play.get_node("%Crew").cells[id]
			var rect := cell.get_global_rect()
			ok(rect.size.y >= MIN_TOUCH_PX and rect.size.x >= MIN_TOUCH_PX, "%s: %s" % [id, rect.size])
			ok(Db.text("scheda.apri") in _texts(cell), "si capisce che si apre")
			for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE, Vector2(0.5, 0.5)]:
				_tap(rect.grow(-2.0).position + rect.grow(-2.0).size * corner)
				eq(_sheet(play).visible, true, "%s %s" % [id, corner])
				eq(_sheet(play).shown_id, id)
				_sheet(play).close()
				_run(play, Play.GUARD_S + FRAME_S)
		_free()


## Tocco fuori, pulsante e gesto indietro: il gioco riprende da dov'era, alla stessa velocità.
func test_game_waits_and_goes_on() -> void:
	for way: String in ["fuori", "pulsante", "indietro"]:
		var play := await _ready_play(7, true)
		_tap(play.get_node("%Speed2").get_global_rect().get_center())
		await _open(play, &"guardiano")
		var c := play.controller.combat
		var before := [c.tick, c.state.hp]
		_run(play, 3.0)
		eq([c.tick, c.state.hp], before, "fermo")
		_close_by(play, way)
		eq(_sheet(play).visible, false, way)
		eq(play.get_node("%Pause").visible, false, way + ": non apre la pausa")
		eq([play.ticker.paused, play.ticker.speed], [false, 2], way)
		_run(play, 2.0)
		near((c.tick - before[0]) * Combat.TICK, 4.0, 0.15, way + ": riprende a x2")
		_free()


## Anche il momento d'inizio aspetta, e in preparazione la scheda si chiude allo stesso modo.
func test_waits_in_preparation_and_at_the_start() -> void:
	var play := await _ready_play(1, false)
	await _open(play, &"becchino")
	_close_by(play, "indietro")
	eq([_sheet(play).visible, play.ticker.paused], [false, false])
	_run(play, 1.0)
	_ignite(play)
	_run(play, Play.GUARD_S + FRAME_S)
	await _settle()
	await _open(play, &"becchino")
	_run(play, 5.0)
	eq(play.controller.combat.tick, 0)
	_close_by(play, "pulsante")
	_run(play, Play.START_S + 0.5)
	ok(play.controller.combat.tick > 0)
	_free()


## Una telefonata a scheda aperta salva il passo e mette in pausa. Chiudere la scheda non toglie la pausa.
func test_phone_call_with_an_open_sheet() -> void:
	var store := SaveStore.new(temp_dir())
	var controller := RunController.new(store)
	controller.start(4)
	controller.choose_order(TEAM)
	controller.choose_card(controller.state.offered[0])
	var play := await _play_with(controller)
	_ignite(play)
	_run(play, 3.0)
	await _settle()
	await _open(play, &"veggente")
	var tick := controller.combat.tick
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(store.load_run().fight.tick, tick, "il passo è salvato")
	eq([play.ticker.paused, play.get_node("%Pause").visible], [true, true])
	play.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	eq([play.ticker.paused, _sheet(play).visible], [true, true], "davanti c'è la pausa")
	_sheet(play).close()
	_run(play, 1.0)
	eq([play.ticker.paused, controller.combat.tick], [true, tick], "era in pausa e ci resta")
	play.get_node("%Resume").pressed.emit()
	_run(play, 1.0)
	ok(controller.combat.tick > tick)
	await _settle()
	await _open(play, &"veggente")
	tick = controller.combat.tick
	play.pause()
	play.get_node("%Resume").pressed.emit()
	_run(play, 1.0)
	eq([_sheet(play).visible, controller.combat.tick], [true, tick], "tolta la pausa si rilegge la scheda")
	_free()


## Il secondo tocco di un doppio tocco non chiude, non cambia scheda e, chiudendo, non compra nulla.
func test_double_taps() -> void:
	for canvas in CANVASES:
		for fighting: bool in [false, true]:
			var play := await _ready_play(7, fighting, canvas)
			play.controller.state.oil = 500
			play.controller.changed.emit()
			for id in TEAM:
				var spot: Vector2 = play.get_node("%Crew").cells[id].get_global_rect().get_center()
				_tap(spot)
				await _settle()
				_tap(spot)
				eq([_sheet(play).visible, _sheet(play).shown_id], [true, id], "%s" % canvas)
				var close: Rect2 = _sheet(play).get_node("%Close").get_global_rect()
				# Sotto ci sono, a sinistra, un potenziamento e, a destra, "Accendi" o la velocità.
				for side: float in [0.25, 0.75]:
					_sheet(play).open(play.controller.state, id, play.controller.combat)
					await _settle()
					var before := [play.controller.state.to_dict(), play.ticker.speed]
					_tap(close.position + close.size * Vector2(side, 0.5))
					_tap(close.position + close.size * Vector2(side, 0.5))
					eq(_sheet(play).visible, false)
					eq([play.controller.state.to_dict(), play.ticker.speed], before)
					_run(play, Play.GUARD_S + FRAME_S)
			_free()


func test_changes_character_from_the_sheet() -> void:
	var play := await _ready_play(7, false)
	await _open(play, &"becchino")
	var tabs := _shown_children(_sheet(play).get_node("%Tabs"))
	eq(tabs.map(func(b: Button) -> String: return b.text), ["Il Becchino", "La Veggente", "Il Guardiano"])
	for i: int in [2, 1, 0]:
		_tap(tabs[i].get_global_rect().get_center())
		eq(_sheet(play).shown_id, TEAM[i])
		eq(tabs.map(func(b: Button) -> bool: return b.button_pressed), range(3).map(func(n: int) -> bool: return n == i))
	_tap(tabs[0].get_global_rect().get_center())
	eq(tabs[0].button_pressed, true, "quella aperta resta accesa")
	eq("Fossa" in "".join(_texts(_sheet(play))), true)
	_free()


## Chi combatte usa abilità e crescita, chi aiuta la passiva. Il resto è attenuato e dice quando vale.
func test_what_works_now() -> void:
	const ON := "Attiva ora"
	var expected := {
		3: {&"becchino": [ON, ON, "Spenta: vale dal round 6"],
			&"veggente": ["Spenta: vale nei round 6-10", "Spenta: vale nei round 6-10", ON],
			&"guardiano": ["Spenta: vale nei round 11-15", "Spenta: vale nei round 11-15", ON]},
		6: {&"becchino": ["Spenta: valeva nei round 1-5", "Spenta: valeva nei round 1-5", ON],
			&"veggente": [ON, ON, "Spenta: vale dal round 11"]},
		15: {&"veggente": ["Spenta: valeva nei round 6-10", "Spenta: valeva nei round 6-10", ON],
			&"guardiano": [ON, ON, "Spenta: valeva fino al round 10"]},
	}
	for number: int in expected:
		var play := await _ready_play(number, false)
		# Con tutte le fasce accese contano solo i round.
		play.controller.set_light(&"larga")
		for id: StringName in expected[number]:
			_sheet(play).open(play.controller.state, id)
			var parts := _parts(play)
			eq(parts.map(func(p: SheetPart) -> String: return p.get_node("%Status").text), expected[number][id],
					"%s al round %d" % [id, number])
			for part: SheetPart in parts:
				var on: bool = part.get_node("%Status").text == ON
				eq(part.get_node("%Body").modulate.a == 1.0, on, "attenuata")
				eq(part.theme_type_variation == &"Active", on, "in evidenza")
			var role: String = _sheet(play).get_node("%Role").text
			eq("combatte" in role, id == play.controller.state.active(), role)
			_sheet(play).close()
		_free()


## Con una luce che non arriva alla fascia di chi aiuta, la sua passiva è spenta e si legge perché.
func test_passive_of_an_unlit_band() -> void:
	var play := await _ready_play(1, false)
	# luce → le passive accese; il Becchino combatte, quindi la sua è spenta per un altro motivo.
	var expected := {&"stretta": [], &"media": [&"guardiano"], &"larga": [&"veggente", &"guardiano"]}
	for mode: StringName in expected:
		play.controller.set_light(mode)
		for id: StringName in TEAM:
			_sheet(play).open(play.controller.state, id)
			var part: SheetPart = _parts(play)[2]
			var on: bool = id in expected[mode]
			var status := "Attiva ora" if on else "Spenta: vale dal round 6" if id == &"becchino" \
					else "Spenta: il %s è spento" % {&"veggente": "Centro", &"guardiano": "Bordo"}[id]
			eq(part.get_node("%Status").text, status, "%s, %s" % [mode, id])
			eq(part.get_node("%Body").modulate.a == 1.0, on, "%s, %s: attenuata" % [mode, id])
	_free()


## I numeri sono quelli di adesso, con barra, luce, potenziamenti e carte.
func test_values_of_now() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	s.char_card = &""
	eq(_values(play, &"becchino"), ["Ogni 12 s ne blocca 3 per 3 s, i boss per 2 s.",
			"+3% per ogni morte nel Cuore. Adesso dà +0% danno e una Fossa ogni 12 s.",
			"Lo tengono per 1,5 s, i boss per 0,75 s. Rafforzata da barra, carte e luce: ×1,5."])
	s.growth = {&"becchino": 0.4, &"veggente": 0.5, &"guardiano": 0.5}
	s.char_card = &"fossa_comune"
	s.light_mode = &"larga"
	eq(_values(play, &"becchino"), ["Ogni 9,6 s ne blocca 6 per 4 s, i boss per 2 s.",
			"+2% per ogni morte nel Cuore. Adesso dà +20% danno e una Fossa ogni 9,6 s.",
			"Lo tengono per 1,2 s, i boss per 0,6 s. Rafforzata da barra, carte e luce: ×1,2."])
	eq(_sheet(play).get_node("%Growth").get_node("%Amount").text, "Anime 40%")
	s.char_card = &"fame_di_terra"
	ok("per ogni morte nel Cuore o sul Bordo." in _values(play, &"becchino")[1])
	s.round = 6
	s.char_card = &""
	eq(_values(play, &"veggente"), ["+10% danno a ogni colpo di seguito, fino a +100%. Cambiando nemico riparte da zero.",
			"+1,5% per colpo di seguito dal 2°, +3% se muore chi è colpito, nel Centro. Adesso dà +25% danno.",
			"I nemici segnati subiscono +25% danni. Rafforzata da barra, carte e luce: ×1,25."])
	s.char_card = &"sguardo_lungo"
	ok("+20% danno a ogni colpo" in _values(play, &"veggente")[0])
	s.char_card = &"terzo_occhio"
	ok("Cambiando nemico ne resta il 50%." in _values(play, &"veggente")[0])
	s.char_card = &"presagio"
	ok("chi è colpito, nel Centro o sul Bordo." in _values(play, &"veggente")[1])
	s.light_mode = &"media"
	ok("+4,5% se muore chi è colpito" in _values(play, &"veggente")[1], "la forza della luce vale anche per le morti")
	s.light_mode = &"larga"
	s.round = 11
	s.char_card = &""
	eq(_values(play, &"guardiano"), ["+15% danno per ogni nemico in fila oltre al primo.",
			"+3% per ogni morte sul Bordo. Adesso dà +25% danno e colpisce fino a 4 nemici in fila.",
			"Li spinge indietro di 1,88 m, i boss di 0,94 m, mai oltre 12 m dal faro. Rafforzata da barra, carte e luce: ×1,25."])
	s.char_card = &"cristallo"
	ok("fino a 7 nemici" in _values(play, &"guardiano")[1])
	s.char_card = &"turno_di_notte"
	ok("+6% per ogni morte" in _values(play, &"guardiano")[1])
	s.char_card = &"stoppino_corto"
	s.light_mode = &"stretta"
	ok("+6% per ogni morte sul Bordo o nel Cuore." in _values(play, &"guardiano")[1])
	s.cards.append(&"voci_nella_nebbia")
	eq(_values(play, &"guardiano")[2], "Li spinge indietro di 3 m (il massimo), i boss di 3 m (il massimo), mai oltre 12 m dal faro.")
	_free()


## Dove si arriva a un limite si legge, e la forza che non c'è non si vanta.
func test_passives_at_the_limit() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	var limits: Dictionary = Db.rules().limiti
	s.light_mode = &"stretta"
	s.char_card = &""
	s.cards = [&"voci_nella_nebbia"] as Array[StringName]
	s.growth = {&"becchino": 1.0, &"veggente": 1.0, &"guardiano": 1.0}
	var hold := "%s s (il massimo)" % Db.number(limits.mani_s)
	eq(_values(play, &"becchino")[2], "Lo tengono per %s, i boss per %s." % [hold, hold])
	eq(_values(play, &"veggente")[2], "I nemici segnati subiscono +%s%% danni (il massimo)."
			% Db.number(limits.danno_subito * 100.0))
	# Solo uno dei due valori è al limite: l'altro resta il suo.
	s.growth[&"becchino"] = 0.0
	eq(Abilities.hands_s(s, true) < limits.mani_s, true)
	eq(_values(play, &"becchino")[2], "Lo tengono per %s, i boss per %s s." % [
			hold, Db.number(Abilities.hands_s(s, true))])
	_free()


## Ogni scheda dice la fascia, se è accesa, e a chi combatte quanto danno in più dà.
func test_band_line() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	s.char_card = &""
	# Round, carta, luce, personaggio → riga. %s: il bonus al danno di adesso.
	for case: Array in [
		[1, &"", &"stretta", &"becchino", "Fascia: Cuore acceso. +%s%% danno lì."],
		[1, &"", &"larga", &"becchino", "Fascia: Cuore acceso. +%s%% danno lì."],
		[1, &"fame_di_terra", &"media", &"becchino", "Fascia: Cuore e Bordo accesi. +%s%% danno lì."],
		[1, &"", &"media", &"guardiano", "Fascia: Bordo acceso. Forza ×1,5."],
		[1, &"", &"media", &"veggente", "Fascia: Centro spento."],
		[6, &"", &"media", &"veggente", "Fascia: Centro spento. Niente bonus."],
		[6, &"presagio", &"stretta", &"veggente", "Fascia: Centro e Bordo spenti. Niente bonus."],
		[6, &"presagio", &"media", &"veggente", "Fascia: Centro spento, Bordo acceso. +%s%% danno lì."],
	]:
		s.round = case[0]
		s.char_card = case[1]
		s.light_mode = case[2]
		_sheet(play).open(s, case[3])
		var text: String = case[4]
		if "%s" in text:
			text = text % Db.number(Db.rules().fasce.bonus_danno * Bands.strength(case[2]) * 100.0)
		eq(_sheet(play).get_node("%Band").text, text, str(case.slice(0, 4)))
	_free()


## In combattimento Falene e Soffio accorciano la luce: la scheda dice com'è adesso. La forza e i valori
## restano quelli della luce scelta, e chi è già segnato lo resta.
func test_bands_covered_during_the_fight() -> void:
	const ON := "Attiva ora"
	const STOPPED := "Attiva ora, barra ferma"
	# Round, carta, luce, metri in meno, personaggio → riga, stato di crescita e passiva, passiva leggibile.
	for case: Array in [
		[1, &"", &"larga", 2, &"veggente", "Fascia: Centro coperto ora. Forza ×%s.", "", "Vale per chi è già segnato", true],
		[1, &"", &"larga", 2, &"guardiano", "Fascia: Bordo acceso. Forza ×%s.", "", ON, true],
		[1, &"", &"larga", 4, &"guardiano", "Fascia: Bordo coperto ora. Forza ×%s.", "", "Ferma: il Bordo è coperto ora", false],
		[1, &"", &"media", 1, &"guardiano", "Fascia: Bordo acceso. Forza ×%s.", "", ON, true],
		[1, &"", &"media", 2, &"guardiano", "Fascia: Bordo coperto ora. Forza ×%s.", "", "Ferma: il Bordo è coperto ora", false],
		[1, &"", &"media", 2, &"veggente", "Fascia: Centro spento.", "", "Spenta: il Centro è spento", false],
		[1, &"", &"stretta", 1, &"becchino", "Fascia: Cuore acceso. +%s%% danno lì.", ON, "", false],
		[1, &"fame_di_terra", &"media", 2, &"becchino", "Fascia: Bordo coperto ora, Cuore acceso. +%s%% danno lì.", ON, "", false],
		[6, &"", &"larga", 2, &"veggente", "Fascia: Centro coperto ora. Niente bonus.", STOPPED, "", false],
		[6, &"presagio", &"larga", 2, &"veggente", "Fascia: Centro coperto ora, Bordo acceso. +%s%% danno lì.", ON, "", false],
		[6, &"presagio", &"larga", 4, &"veggente", "Fascia: Centro e Bordo coperti ora. Niente bonus.", STOPPED, "", false],
		[6, &"presagio", &"media", 2, &"veggente", "Fascia: Centro spento, Bordo coperto ora. Niente bonus.", STOPPED, "", false],
	]:
		var play := await _ready_play(case[0], true)
		var c := play.controller.combat
		var s := c.state
		s.char_card = case[1]
		s.light_mode = case[2]
		c.refresh_light()
		_sheet(play).open(s, case[4], c)
		var before := _now_texts(play)
		_sheet(play).close()
		_shorten(play, case[3])
		_sheet(play).open(s, case[4], c)
		var label := str(case.slice(0, 5))
		var text: String = case[5]
		if "%s" in text:
			text = text % Db.number(Bands.strength(case[2]) if "Forza" in text \
					else Db.rules().fasce.bonus_danno * Bands.strength(case[2]) * 100.0)
		eq(_sheet(play).get_node("%Band").text, text, label)
		for i: int in [1, 2]:
			if case[5 + i] != "":
				eq(_parts(play)[i].get_node("%Status").text, case[5 + i], label)
		eq(_parts(play)[2].get_node("%Body").modulate.a == 1.0, case[8], label + ": attenuata")
		eq(_parts(play)[2].theme_type_variation == &"Active", case[7] == ON, label + ": in evidenza")
		eq(_now_texts(play), before, label + ": i valori sono della luce scelta")
		_free()


## Tornata la luce, la scheda riaperta lo dice, e così passando da un personaggio all'altro.
func test_sheet_follows_the_light() -> void:
	var play := await _ready_play(1, true)
	var c := play.controller.combat
	c.state.light_mode = &"larga"
	_shorten(play, 2.0)
	c.state.cards = [&"epitaffio"] as Array[StringName]
	_sheet(play).open(c.state, &"veggente", c)
	ok("coperto ora" in _sheet(play).get_node("%Band").text)
	ok("Epitaffio" in _parts(play)[2].get_node("%Cards").text, "esplode ancora chi è già segnato")
	c.enemies.clear()
	c.refresh_light()
	for id: StringName in [&"becchino", &"veggente"]:
		_sheet(play).get_node("%Tabs").get_child(TEAM.find(id)).pressed.emit()
		eq("coperto" in _sheet(play).get_node("%Band").text, false)
	eq(_parts(play)[2].get_node("%Status").text, "Attiva ora")
	_free()


## Con la fascia spenta la barra non sale da lì, ma ciò che contiene vale ancora. Nome sulla lapide la fa
## salire lo stesso: allora ferma non è.
func test_stopped_bar() -> void:
	var play := await _ready_play(6, false)
	var s := play.controller.state
	s.char_card = &""
	for case: Array in [[&"larga", &"", "Attiva ora"], [&"media", &"", "Attiva ora, barra ferma"],
			[&"media", &"nome_sulla_lapide", "Attiva ora"]]:
		s.light_mode = case[0]
		s.cards.assign([] if case[1] == &"" else [case[1]])
		_sheet(play).open(s, &"veggente")
		eq(_parts(play)[1].get_node("%Status").text, case[2], str(case))
	_free()


## Un numero e la sua unità stanno sempre sulla stessa riga.
func test_units_stay_with_their_numbers() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	var split := RegEx.create_from_string("[0-9] [sm]\\b")
	var joined := RegEx.create_from_string("[0-9]\u00a0[sm]\\b")
	for case: Array in [[1, &"fossa_comune", []], [6, &"epitaffio", [&"occhio_nel_buio"]], [11, &"", [&"occhio_nel_buio"]]]:
		s.round = case[0]
		s.char_card = case[1]
		s.cards.assign(case[2])
		for id in TEAM:
			_sheet(play).open(s, id)
			var text := "\n".join(_texts(_sheet(play)))
			ok(split.search(text) == null, text)
			ok(joined.search(text) != null or id == &"veggente", text)
	_free()


## I potenziamenti dell'eroe sono compresi, e quello del danno si legge accanto a chi combatte.
func test_values_with_hero_upgrades() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	s.char_card = &""
	s.light_mode = &"larga"
	var role: Label = _sheet(play).get_node("%Role")
	_values(play, &"becchino")
	eq(role.text, "Il Becchino combatte: usa abilità e crescita.")
	s.hero_upgrades.merge({&"pala_affilata": 2, &"fossa_profonda": 1, &"anime_inquiete": 3}, true)
	eq(_values(play, &"becchino").slice(0, 2), ["Ogni 12 s ne blocca 4 per 3,5 s, i boss per 2 s.",
			"+5% per ogni morte nel Cuore. Adesso dà +0% danno e una Fossa ogni 12 s."])
	eq(role.text, "Il Becchino combatte: usa abilità e crescita. Pala affilata: +50% danno.")
	_values(play, &"veggente")
	ok("danno" not in role.text, "chi aiuta non ne ha")
	s.round = 6
	s.hero_upgrades.merge({&"sguardo_ardente": 1, &"pupilla_fissa": 2, &"memoria": 3}, true)
	eq(_values(play, &"veggente")[0], "+16% danno a ogni colpo di seguito, fino a +100%. Cambiando nemico ne resta il 45%.")
	ok(role.text.ends_with("Sguardo ardente: +20% danno."), role.text)
	s.round = 11
	s.hero_upgrades.merge({&"lampada_rovente": 3, &"raggio_lungo": 2, &"fuoco_vivo": 1}, true)
	var values := _values(play, &"guardiano")
	eq(values[0], "+20% danno per ogni nemico in fila oltre al primo.")
	ok("fino a 5 nemici" in values[1], values[1])
	ok(role.text.ends_with("Lampada rovente: +45% danno."), role.text)
	_free()


## Ogni carta che cambia una parte si legge lì, finché funziona.
func test_cards_in_play() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	s.light_mode = &"larga"
	s.char_card = &"doppia_pala"
	s.cards = [&"nome_sulla_lapide", &"faro_puntato", &"voci_nella_nebbia"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[&"doppia_pala"], [&"nome_sulla_lapide"], [&"voci_nella_nebbia"]])
	eq(_cards(play, &"veggente"), [[], [&"nome_sulla_lapide"], [&"voci_nella_nebbia"]], "la sua barra sale anche in supporto")
	eq(_cards(play, &"guardiano"), [[], [], [&"voci_nella_nebbia"]])
	s.cards = [&"epitaffio", &"fossa_luminosa", &"ultimo_metro"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[&"doppia_pala", &"fossa_luminosa", &"ultimo_metro"], [], []])
	eq(_cards(play, &"veggente"), [[], [], [&"epitaffio"]])
	eq(_cards(play, &"guardiano"), [[], [], []])
	s.round = 6
	s.char_card = &""
	eq(_cards(play, &"veggente"), [[&"epitaffio"], [], []])
	s.cards = [&"vetro_incrinato"] as Array[StringName]
	eq(_cards(play, &"veggente"), [[], [], []], "Visioni non tocca più la velocità")
	s.cards = [&"epitaffio"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[], [], []], "con le Mani l'Epitaffio non c'entra")
	s.cards = [&"occhio_nel_buio"] as Array[StringName]
	eq(_cards(play, &"veggente"), [[&"occhio_nel_buio"], [], []])
	s.round = 11
	eq(_cards(play, &"guardiano"), [[&"occhio_nel_buio"], [], []])
	s.cards = [&"fossa_luminosa", &"ultimo_metro"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[], [], [&"fossa_luminosa", &"ultimo_metro"]])
	s.cards = [&"nome_sulla_lapide", &"faro_puntato", &"voci_nella_nebbia"] as Array[StringName]
	s.char_card = &"cristallo"
	eq(_cards(play, &"becchino"), [[], [&"nome_sulla_lapide"], [&"voci_nella_nebbia"]], "vale anche con il terzo")
	eq(_cards(play, &"veggente"), [[], [&"nome_sulla_lapide"], [&"voci_nella_nebbia"]])
	eq(_cards(play, &"guardiano"), [[&"cristallo", &"faro_puntato"], [], [&"voci_nella_nebbia"]])
	s.light_mode = &"media"
	eq(_cards(play, &"becchino"), [[], [], [&"voci_nella_nebbia"]], "senza il Marchio dorme")
	s.round = 1
	s.char_card = &""
	s.light_mode = &"larga"
	s.cards = [&"faro_puntato", &"occhio_nel_buio"] as Array[StringName]
	eq(_cards(play, &"veggente"), [[], [], []], "queste dormono con ogni luce")
	eq(_cards(play, &"guardiano"), [[], [], []])
	_free()


## In combattimento si leggono i colpi di Fissare già dati, gli stessi che usa il prossimo colpo.
func test_focus_hits_of_now() -> void:
	var play := await _ready_play(7, false)
	play.controller.state.char_card = &""
	await _open(play, &"veggente")
	var hits: Label = _sheet(play).get_node("%Ability").get_node("%Live")
	eq(hits.visible, false, "in preparazione non ce ne sono")
	_sheet(play).close()
	_ignite(play)
	var attacks := play.controller.combat.attacks
	var target := play.controller.combat.spawn(&"naufrago", 0.0, 3.0)
	target.hp = 1e6
	target.stun_t = 100.0
	for i in 600:
		if attacks.focus_stacks == 4:
			break
		_run(play, FRAME_S)
	await _settle()
	await _open(play, &"veggente")
	eq(hits.text, "Colpi di seguito adesso: 4. Bonus: +40%.")
	near(attacks.focus_bonus(), 0.4)
	# Con Terzo occhio il bonus rimasto non viene dai colpi: "0 colpi, quindi +20%" sembrerebbe un errore.
	_sheet(play).close()
	play.controller.state.char_card = &"terzo_occhio"
	play.controller.combat.enemies.erase(target)
	target.hp = 0.0
	_run(play, Play.GUARD_S + 0.1)
	await _open(play, &"veggente")
	eq(hits.text, "Colpi di seguito adesso: 0. Bonus: +20%.")
	_sheet(play).open(play.controller.state, &"becchino", play.controller.combat)
	eq(hits.visible, false)
	_free()


## I valori seguono la luce scelta un attimo prima di aprire la scheda.
func test_uses_the_chosen_light() -> void:
	var play := await _ready_play(11, false)
	for mode: StringName in [&"larga", &"stretta"]:
		_tap(play.get_node("%Panel").light_buttons[mode].get_global_rect().get_center())
		await _open(play, &"becchino")
		var hold: float = Db.character(&"becchino").passiva.durata_s * play.controller.state.passive_power(&"becchino") \
				* Bands.strength(mode)
		var now := _plain(_parts(play)[2].get_node("%Now").text)
		ok(now.begins_with("Lo tengono per %s s," % Db.number(hold)), "%s: %s" % [mode, now])
		_sheet(play).close()
		_run(play, Play.GUARD_S + FRAME_S)
	_free()


## Mentre si legge l'esito la partita è già al round dopo: la scheda mostrerebbe un altro personaggio.
func test_closed_while_the_round_ends() -> void:
	var play := await _ready_play(5, true)
	_win(play)
	_tap(play.get_node("%Crew").cells[&"becchino"].get_global_rect().get_center())
	eq(_sheet(play).visible, false)
	_free()


## Con ogni terna di carte che si può avere, niente è tagliato e fuori resta dove toccare.
func test_layout_becchino() -> void:
	await _check_every_hand(1, &"larga")


func test_layout_veggente() -> void:
	await _check_every_hand(6, &"larga")


func test_layout_guardiano() -> void:
	await _check_every_hand(11, &"larga")


## Con la luce più forte le passive arrivano al limite, e ci sono più fasce spente da nominare.
func test_layout_becchino_stretta() -> void:
	await _check_every_hand(1, &"stretta")


func test_layout_veggente_stretta() -> void:
	await _check_every_hand(6, &"stretta")


func test_layout_guardiano_stretta() -> void:
	await _check_every_hand(11, &"stretta")


## Chi aiuta ha più carte da leggere da quando valgono anche le sincronie con l'altro che aiuta: ogni terna di quelle
## che si leggono sulla sua scheda, in ogni squadra e con chiunque combatta.
func test_layout_of_the_supports() -> void:
	for canvas: Vector2i in [CANVASES[0], CANVASES[2]]:
		await _check_every_team(canvas, &"")


func test_layout_of_the_supports_with_the_fisherman() -> void:
	await _check_every_team(CANVASES[0], &"pescatore")


func test_layout_of_the_supports_with_the_fisherman_on_a_big_screen() -> void:
	await _check_every_team(CANVASES[2], &"pescatore")


func test_layout_of_the_supports_with_the_blind_man() -> void:
	await _check_every_team(CANVASES[0], &"cieco", 0)


func test_layout_of_the_supports_with_the_blind_man_again() -> void:
	await _check_every_team(CANVASES[0], &"cieco", 1)


func test_layout_of_the_supports_with_the_blind_man_on_a_big_screen() -> void:
	await _check_every_team(CANVASES[2], &"cieco", 0)


func test_layout_of_the_supports_with_the_blind_man_on_a_big_screen_again() -> void:
	await _check_every_team(CANVASES[2], &"cieco", 1)


## Le terne in cui `last` è l'ultimo arrivato, &"" per quelle con i soli primi. Con `half` una sì e una no, da 0 o da 1.
func _check_every_team(canvas: Vector2i, last: StringName, half := -1) -> void:
	var count := 0
	for team: Array[StringName] in Nights.teams(0):
		# Una volta per terna, nell'ordine dei dati: a chi tocca lo decide il round.
		var ids := Db.ids(&"personaggi")
		if (team[2] if Db.is_late(team[2]) else &"") == last and ids.find(team[0]) < ids.find(team[1]) and ids.find(team[1]) < ids.find(team[2]):
			count += 1
			if half >= 0 and count % 2 != half:
				continue
			for number: int in [1, 6, 11]:
				await _check_supports(team, number, canvas)


func _check_supports(team: Array[StringName], number: int, canvas: Vector2i) -> void:
	var play := await _play_with(Play.debug_controller(number, team), canvas)
	play.apply_safe_margins(PHONE_MARGINS)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var s := play.controller.state
	s.light_mode = &"larga"
	play.controller.combat.refresh_light()
	s.char_card = &""
	for id in team:
		s.growth[id] = 0.985
	var shared := Db.ids(&"carte").filter(func(id: StringName) -> bool:
		return Db.card(id).tipo != &"personaggio" and Db.card(id).di.all(func(hero: StringName) -> bool: return hero in team))
	var safe := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
	for id in s.supports():
		s.cards.assign(shared)
		var read: Array = _cards(play, id).reduce(func(all: Array, part: Array) -> Array: return all + part, [])
		var hands := [read] if read.size() < 3 else []
		for i in read.size():
			for j in range(i + 1, read.size()):
				for k in range(j + 1, read.size()):
					hands.append([read[i], read[j], read[k]])
		for hand: Array in hands:
			s.cards.assign(hand)
			_sheet(play).open(s, id, play.controller.combat)
			await _check_sheet(play, safe, "%s %s, combatte %s, %s" % [canvas, id, s.active(), hand])
	_free()


## Le mani più lunghe con una carta che dà una seconda fascia, anche quando la luce si accorcia e con un
## bonus che ha i decimali. Poche: tutte costerebbero minuti.
func test_layout_two_bands() -> void:
	var hands := {
		1: [&"fame_di_terra", &"nome_sulla_lapide", &"fossa_luminosa"],
		6: [&"presagio", &"epitaffio", &"nome_sulla_lapide"],
		11: [&"stoppino_corto", &"faro_puntato", &"occhio_nel_buio"],
	}
	for number: int in hands:
		for case: Array in [[&"media", 0], [&"media", 2], [&"larga", 2], [&"larga", 4]]:
			var play := await _ready_play(number, true, CANVASES[0])
			play.apply_safe_margins(PHONE_MARGINS)
			var c := play.controller.combat
			var s := c.state
			c.attacks.focus_stacks = 100
			s.char_card = hands[number][0]
			s.cards.assign(hands[number].slice(1))
			for id in TEAM:
				s.growth[id] = 0.985
			for id in Db.hero_upgrades_of(s.active()):
				s.hero_upgrades[id] = 3
			s.light_mode = case[0]
			_shorten(play, case[1])
			var safe := Rect2(Vector2.ZERO, CANVASES[0]).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
			# 37,5% con Media e con Larga.
			for bonus: float in [Db.rules().fasce.bonus_danno, 0.375 / s.light_strength()]:
				Db.override("regole.fasce.bonus_danno", bonus)
				for id in TEAM:
					_sheet(play).open(s, id, c)
					await _check_sheet(play, safe, "%d %s %s %s" % [number, case, id, bonus])
			Db.reset()
			_free()


## Si prende una carta a personaggio: al massimo tre, e una sola di chi combatte.
func _check_every_hand(number: int, mode: StringName) -> void:
	# Le due larghezze: a parità di larghezza la tela più alta lascia solo più spazio. Con Stretta basta la
	# più piccola: ogni tela in più sono decine di secondi.
	for canvas: Vector2i in [CANVASES[0], CANVASES[2]] if mode == &"larga" else [CANVASES[0]]:
		var play := await _ready_play(number, true, canvas)
		play.apply_safe_margins(PHONE_MARGINS)
		play.controller.combat.attacks.focus_stacks = 100
		var s := play.controller.state
		# Con Larga, tutte le passive accese, ci sono più carte da leggere.
		s.light_mode = mode
		play.controller.combat.refresh_light()
		for id in TEAM:
			s.growth[id] = 0.985
		for id in Db.hero_upgrades_of(s.active()):
			s.hero_upgrades[id] = 3
		var own := Db.ids(&"carte").filter(func(c: StringName) -> bool: return Db.card(c).di == [s.active()])
		var shared := Db.ids(&"carte").filter(func(c: StringName) -> bool:
			return Db.card(c).tipo == &"sincronia" and Db.card(c).di.all(func(hero: StringName) -> bool: return hero in TEAM) or c in [&"voci_nella_nebbia", &"vetro_incrinato"])
		var safe := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
		for i in shared.size():
			for j in range(i + 1, shared.size()):
				s.cards.assign([shared[i], shared[j]])
				for third: StringName in own + shared.slice(j + 1):
					s.char_card = third
					for id: StringName in TEAM if third == own[0] else [s.active()]:
						_sheet(play).open(s, id, play.controller.combat)
						await _check_sheet(play, safe, "%s %s %s %s %s" % [canvas, mode, id, third, s.cards])
		_free()


## La scheda aperta sta nello schermo, e sopra resta dove toccare per chiuderla.
func _check_sheet(play: Play, safe: Rect2, label: String) -> void:
	await _settle()
	_check_controls(_sheet(play).get_node("%Safe"), safe, label)
	var free_px: float = _sheet(play).get_node("%Panel").get_global_rect().position.y - safe.position.y
	ok(free_px >= MIN_TOUCH_PX, "%s: fuori restano %.0f" % [label, free_px])


## Falene, e se non bastano il Soffio, tolgono alla luce questi metri.
func _shorten(play: Play, metres: float) -> void:
	var c := play.controller.combat
	# Con la Lente la luce Larga arriva più in là, e servirebbero più metri.
	c.state.upgrades[&"lente"] = 0
	var moth := Db.enemy(&"falena")
	var by_moths := minf(metres, moth.accorcia_max_m)
	for i in roundi(by_moths / moth.accorcia_m):
		c.spawn(&"falena", 0.0, 2.0).entered = true
	if metres > by_moths:
		c.spawn(&"soffio", 0.0, 12.0).is_blowing = true
	c.refresh_light()
	near(c.light, c.state.light - metres)


## Senza gli spazi che non vanno a capo: nei testi attesi si leggono male.
func _plain(text: String) -> String:
	return text.replace("\u00a0", " ")


func _sheet(play: Play) -> CharacterSheet:
	return play.get_node("%Sheet")


func _parts(play: Play) -> Array:
	return ["%Ability", "%Growth", "%Passive"].map(func(name: String) -> SheetPart: return _sheet(play).get_node(name))


## Cosa vale adesso in ciascuna delle tre parti.
func _values(play: Play, id: StringName) -> Array:
	_sheet(play).open(play.controller.state, id)
	return _parts(play).map(func(p: SheetPart) -> String: return _plain(p.get_node("%Now").text))


## Gli stessi testi della scheda già aperta.
func _now_texts(play: Play) -> Array:
	return _parts(play).map(func(p: SheetPart) -> String: return p.get_node("%Now").text)


## Gli id delle carte scritte in ciascuna delle tre parti.
func _cards(play: Play, id: StringName) -> Array:
	_sheet(play).open(play.controller.state, id)
	return _parts(play).map(func(p: SheetPart) -> Array:
		var label: Label = p.get_node("%Cards")
		return Db.ids(&"carte").filter(func(card: StringName) -> bool:
			return label.visible and Db.text("carte.%s.nome" % card) + ": " in label.text))


func _open(play: Play, id: StringName) -> void:
	_tap(play.get_node("%Crew").cells[id].get_global_rect().get_center())
	eq(_sheet(play).visible, true)
	await _settle()


func _close_by(play: Play, way: String) -> void:
	match way:
		"fuori":
			_tap(Vector2(_viewport.size.x / 2.0, 30.0))
		"pulsante":
			_tap(_sheet(play).get_node("%Close").get_global_rect().get_center())
		"indietro":
			play.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


## La schermata pronta da toccare, passato il riparo dai doppi tocchi.
func _ready_play(number: int, fighting: bool, canvas := CANVASES[1]) -> Play:
	var play := await _play(number, canvas)
	await _open_tower(play)
	if fighting:
		_ignite(play)
	_run(play, Play.START_S + 0.1)
	await _settle()
	return play
