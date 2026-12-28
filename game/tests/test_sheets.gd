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
	var tabs: Array = _sheet(play).get_node("%Tabs").get_children()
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


## I numeri sono quelli di adesso, con barra, luce, potenziamenti e carte.
func test_values_of_now() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	s.char_card = &""
	eq(_values(play, &"becchino"), ["Ogni 12 s ne blocca 3 per 2 s, i boss per 0,5 s.",
			"+2% per ogni morte entro 5 m dal faro. Adesso dà +0% danno e una Fossa ogni 12 s.",
			"Entro 3 m dal faro: -20% velocità. La sua barra la rafforza: forza ×1."])
	s.growth = {&"becchino": 0.4, &"veggente": 0.5, &"guardiano": 0.5}
	s.char_card = &"fossa_comune"
	eq(_values(play, &"becchino"), ["Ogni 9,6 s ne blocca 6 per 3 s, i boss per 0,5 s.",
			"+2% per ogni morte entro 5 m dal faro. Adesso dà +16% danno e una Fossa ogni 9,6 s.",
			"Entro 3 m dal faro: -24% velocità. La sua barra la rafforza: forza ×1,2."])
	eq(_sheet(play).get_node("%Growth").get_node("%Amount").text, "Anime 40%")
	s.char_card = &"fame_di_terra"
	ok("entro 7 m" in _values(play, &"becchino")[1])
	s.round = 6
	s.char_card = &""
	eq(_values(play, &"veggente"), ["+10% danno a ogni colpo di seguito, fino a +100%. Cambiando nemico riparte da zero.",
			"+1,5% a ogni colpo di seguito dal 2°. Adesso dà +5% velocità d'attacco.",
			"I nemici segnati subiscono +25% danni. La sua barra la rafforza: forza ×1,25."])
	s.char_card = &"sguardo_lungo"
	ok("+20% danno a ogni colpo" in _values(play, &"veggente")[0])
	s.char_card = &"terzo_occhio"
	ok("Cambiando nemico ne resta il 50%." in _values(play, &"veggente")[0])
	s.round = 11
	s.char_card = &""
	s.light = 6.5
	eq(_values(play, &"guardiano"), ["Con la luce a 6,5 m: +30% danno.",
			"+25% a ogni round finito con la luce a 5 m o meno. Adesso dà +15% danno e colpisce fino a 3 nemici in fila.",
			"-37,5% velocità per 1,5 s. La sua barra la rafforza: forza ×1,25."])
	s.char_card = &"cristallo"
	ok("fino a 5 nemici" in _values(play, &"guardiano")[1])
	s.char_card = &"turno_di_notte"
	ok("+50% a ogni round" in _values(play, &"guardiano")[1])
	s.char_card = &"stoppino_corto"
	s.light = 3.0
	eq(_values(play, &"guardiano")[0], "Con la luce a 3 m: +80% danno.")
	s.cards.append(&"voci_nella_nebbia")
	ok("-60% velocità" in _values(play, &"guardiano")[2], "entro il limite")
	_free()


## I potenziamenti dell'eroe sono compresi, e quello del danno si legge accanto a chi combatte.
func test_values_with_hero_upgrades() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	s.char_card = &""
	var role: Label = _sheet(play).get_node("%Role")
	_values(play, &"becchino")
	eq(role.text, "Il Becchino combatte: usa abilità e crescita.")
	s.hero_upgrades.merge({&"pala_affilata": 2, &"fossa_profonda": 1, &"anime_inquiete": 3}, true)
	eq(_values(play, &"becchino").slice(0, 2), ["Ogni 12 s ne blocca 4 per 2,5 s, i boss per 0,5 s.",
			"+5% per ogni morte entro 5 m dal faro. Adesso dà +0% danno e una Fossa ogni 12 s."])
	eq(role.text, "Il Becchino combatte: usa abilità e crescita. Pala affilata: +20% danno.")
	_values(play, &"veggente")
	ok("danno" not in role.text, "chi aiuta non ne ha")
	s.round = 6
	s.hero_upgrades.merge({&"sguardo_ardente": 1, &"pupilla_fissa": 2, &"memoria": 3}, true)
	eq(_values(play, &"veggente")[0], "+16% danno a ogni colpo di seguito, fino a +100%. Cambiando nemico ne resta il 45%.")
	ok(role.text.ends_with("Sguardo ardente: +10% danno."), role.text)
	s.round = 11
	s.light = 4.0
	s.hero_upgrades.merge({&"lampada_rovente": 3, &"raggio_lungo": 2, &"fuoco_vivo": 1}, true)
	var values := _values(play, &"guardiano")
	eq(values[0], "Con la luce a 4 m: +70% danno.")
	ok("fino a 4 nemici" in values[1], values[1])
	ok(role.text.ends_with("Lampada rovente: +30% danno."), role.text)
	_free()


## Ogni carta che cambia una parte si legge lì, finché funziona.
func test_cards_in_play() -> void:
	var play := await _ready_play(1, false)
	var s := play.controller.state
	s.char_card = &"doppia_pala"
	s.cards = [&"nome_sulla_lapide", &"faro_puntato", &"voci_nella_nebbia"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[&"doppia_pala"], [&"nome_sulla_lapide"], [&"voci_nella_nebbia"]])
	eq(_cards(play, &"veggente"), [[], [&"nome_sulla_lapide"], [&"voci_nella_nebbia"]], "la sua barra sale anche in supporto")
	eq(_cards(play, &"guardiano"), [[], [], [&"voci_nella_nebbia"]])
	s.cards = [&"epitaffio", &"fossa_luminosa", &"ultimo_metro"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[&"doppia_pala", &"fossa_luminosa"], [], []])
	eq(_cards(play, &"veggente"), [[], [], [&"epitaffio"]])
	eq(_cards(play, &"guardiano"), [[], [], [&"fossa_luminosa", &"ultimo_metro"]])
	s.round = 6
	s.char_card = &""
	eq(_cards(play, &"veggente"), [[&"epitaffio"], [], []])
	s.cards = [&"vetro_incrinato"] as Array[StringName]
	eq(_cards(play, &"veggente"), [[], [&"vetro_incrinato"], []], "anche lui la fa attaccare più in fretta")
	s.cards = [&"epitaffio"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[], [], []], "dormono: combatte chi non c'entra")
	s.cards = [&"occhio_nel_buio"] as Array[StringName]
	eq(_cards(play, &"veggente"), [[&"occhio_nel_buio"], [], []])
	s.round = 11
	eq(_cards(play, &"guardiano"), [[&"occhio_nel_buio"], [], []])
	s.cards = [&"fossa_luminosa", &"ultimo_metro"] as Array[StringName]
	eq(_cards(play, &"becchino"), [[], [], [&"fossa_luminosa", &"ultimo_metro"]])
	s.cards = [&"nome_sulla_lapide", &"faro_puntato", &"voci_nella_nebbia"] as Array[StringName]
	s.char_card = &"cristallo"
	eq(_cards(play, &"becchino"), [[], [], [&"voci_nella_nebbia"]], "la sincronia dorme")
	eq(_cards(play, &"guardiano"), [[&"faro_puntato"], [&"cristallo"], [&"voci_nella_nebbia"]])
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


## La luce che si vede sul cursore è quella dei valori, anche se il dito non si è ancora alzato.
func test_uses_the_shown_light() -> void:
	var play := await _ready_play(11, false)
	play.controller.state.char_card = &""
	play.get_node("%Panel").slider.value = 40
	await _open(play, &"guardiano")
	ok("Con la luce a 4 m: +60% danno." in _texts(_sheet(play)))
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
	await _check_every_hand(1)


func test_layout_veggente() -> void:
	await _check_every_hand(6)


func test_layout_guardiano() -> void:
	await _check_every_hand(11)


## Si prende una carta a personaggio: al massimo tre, e una sola di chi combatte.
func _check_every_hand(number: int) -> void:
	# Le due larghezze: a parità di larghezza la tela più alta lascia solo più spazio.
	for canvas: Vector2i in [CANVASES[0], CANVASES[2]]:
		var play := await _ready_play(number, true, canvas)
		play.apply_safe_margins(PHONE_MARGINS)
		play.controller.combat.attacks.focus_stacks = 100
		var s := play.controller.state
		for id in TEAM:
			s.growth[id] = 0.985
		for id in Db.hero_upgrades_of(s.active()):
			s.hero_upgrades[id] = 3
		var own := Db.ids(&"carte").filter(func(c: StringName) -> bool: return Db.card(c).di == [s.active()])
		var shared := Db.ids(&"carte").filter(func(c: StringName) -> bool:
			return Db.card(c).tipo == &"sincronia" or c in [&"voci_nella_nebbia", &"vetro_incrinato"])
		var safe := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
		for i in shared.size():
			for j in range(i + 1, shared.size()):
				s.cards.assign([shared[i], shared[j]])
				for third: StringName in own + shared.slice(j + 1):
					s.char_card = third
					for id: StringName in TEAM if third == own[0] else [s.active()]:
						_sheet(play).open(s, id, play.controller.combat)
						await _settle()
						var label := "%s %s %s %s" % [canvas, id, third, s.cards]
						_check_controls(_sheet(play).get_node("%Safe"), safe, label)
						var panel: Rect2 = _sheet(play).get_node("%Panel").get_global_rect()
						ok(panel.position.y - safe.position.y >= MIN_TOUCH_PX, "%s: fuori restano %.0f" % [
								label, panel.position.y - safe.position.y])
		_free()


func _sheet(play: Play) -> CharacterSheet:
	return play.get_node("%Sheet")


func _parts(play: Play) -> Array:
	return ["%Ability", "%Growth", "%Passive"].map(func(name: String) -> SheetPart: return _sheet(play).get_node(name))


## Cosa vale adesso in ciascuna delle tre parti.
func _values(play: Play, id: StringName) -> Array:
	_sheet(play).open(play.controller.state, id)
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
	if fighting:
		_ignite(play)
	_run(play, Play.START_S + 0.1)
	await _settle()
	return play
