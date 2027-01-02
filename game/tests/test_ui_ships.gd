extends FlowCase
## Le navi al largo: la schermata dove se ne sceglie una, ciò che resta scritto al faro, e le navi piccole sul mare.

const NIGHT := 103
const TEAM: Array[StringName] = [&"becchino", &"guardiano"]
## Dopo quanto si è visto tutto.
const AFTER_S := 4.0
## Gli occhi di chi arriva, tutti in fila: il più largo in centinaia di partite è 77.
const WIDEST_WAVE_PX := 80.0

var _play: Play
var _ships: ShipsScreen
var _finished := [0]


## Un tocco segna, e si può cambiare idea: apre solo il pulsante. Poi non si tocca più niente.
func test_choosing_and_opening() -> void:
	await _open_ships(_controller(2))
	var s := _ships.controller.state
	var ships := Ships.offered(s)
	for index in 2:
		var moons: Moons = _ships.pictures[index].get_node("Moons")
		eq([moons.count, moons.most, moons.accessibility_name], [ships[index].moons, 3, "Lune: %d su 3" % ships[index].moons])
	eq([_ships.get_node("%Open").disabled, _looks()], [true, [ShipPicture.State.SHUT, ShipPicture.State.SHUT]])
	await _mark(1)
	eq([_ships.marked, _looks()], [1, [ShipPicture.State.SHUT, ShipPicture.State.CHOSEN]])
	await _mark(0)
	eq([s.map.opened, _looks()], [{}, [ShipPicture.State.CHOSEN, ShipPicture.State.SHUT]], "si può cambiare idea")
	await _press("%Open")
	eq([s.map.opened, _looks()[1], _ships.get_node("%None").visible], [{2: 0}, ShipPicture.State.SUNK, false])
	await _mark(1)
	await _press("%Open")
	eq([s.map.opened, _finished[0]], [{2: 0}, 0], "un dito in ritardo non apre l'altra e non porta via")
	_ships.advance(AFTER_S)
	eq(_ships.get_node("%Open").text, "Al faro")
	await _press("%Open")
	eq(_finished[0], 1)
	_free()


func test_none() -> void:
	await _open_ships(_controller(2))
	await _mark(0)
	await _press("%None")
	eq([_finished[0], _ships.controller.state.map.opened], [1, {}])
	_free()


## Che cosa c'era si legge dopo averlo visto: fino ad allora in alto non cambia niente, così nemmeno la barra lo anticipa.
func test_what_was_inside() -> void:
	for is_ambush: bool in [false, true]:
		var found := _find(3, is_ambush)
		await _open_ships(found[0])
		var s := _ships.controller.state
		var ship := Ships.offered(s)[found[1]]
		var before := [_ships.get_node("%Hud").get_node("%Oil").text, _ships.get_node("%Crew").text]
		await _mark(found[1])
		await _press("%Open")
		_ships.advance(ShipsScreen.TOLD_AT_S - 0.1)
		eq([_ships.get_node("%Hud").get_node("%Oil").text, _ships.get_node("%Crew").text], before)
		eq(_told(found[1]).modulate.a, 0.0)
		_ships.advance(AFTER_S)
		eq([_ships.get_node("%Hud").get_node("%Oil").text, _ships.get_node("%Crew").text],
				[str(Hud.shown(s.oil)), Db.text("mappe.navi.attesa") % ship.crew])
		eq(_told(found[1]).modulate.a, 1.0)
		eq([_told(found[1]).get_node("What").text, _told(found[1]).get_node("Note").text],
				["Erano svegli", "Ti seguono a riva"] if is_ambush else ["+%d olio" % ship.amount, "%d Rematori lo sapranno" % ship.crew])
		eq(_looks()[found[1]], ShipPicture.State.AMBUSH if is_ambush else ShipPicture.State.LOOT)
		_free()
	eq([ShipRow.content({loot = &"olio", amount = 7, ambush = 0.0}), ShipRow.content({loot = &"occhi", amount = 7, ambush = 0.0}),
			ShipRow.content({loot = &"salute", amount = 7, ambush = 0.0})], ["+7 olio", "+7 Occhi", "+7 salute"])


## Chi disegna la nave ne conosce solo le lune: così da chiusa non può tradire che cosa c'è dentro.
func test_the_picture_knows_only_the_moons() -> void:
	for moons: int in [1, 2, 3]:
		for state: ShipPicture.State in ShipPicture.State.values():
			_open_viewport(PHONE)
			var picture := ShipPicture.new()
			picture.ship = {moons = moons}
			picture.size = Vector2(344, 280)
			_viewport.add_child(picture)
			picture.become(state)
			var drawn := [0]
			picture.draw.connect(func() -> void: drawn[0] += 1)
			for seconds: float in [0.2, 1.0, 3.0]:
				picture.advance(seconds)
				await _settle()
			ok(drawn[0] > 0, "lune %d, aspetto %d" % [moons, state])
			_free()


## Accanto ai Rematori c'è chi combatterà nell'ultimo round, chiunque combatta adesso, con l'aspetto che porta.
func test_who_fights_last() -> void:
	for round_number: int in [2, 9]:
		for team: Array[StringName] in [[&"becchino", &"guardiano"] as Array[StringName], [&"guardiano", &"becchino"] as Array[StringName]]:
			for is_new: bool in [false, true]:
				Looks.worn.assign([team[1]] if is_new else [])
				var controller := Play.debug_controller(round_number, team, NIGHT)
				await _open_ships(controller)
				eq(team[1], controller.state.hero_in(10))
				eq(_ships.get_node("%LastName").text, "Ultimo round: %s" % Db.text("personaggi.%s.breve" % team[1]))
				eq(_ships.get_node("%Last").texture, Looks.portrait(team[1]))
				ok(_ships.get_node("%Last").texture.resource_path.ends_with("_nuovo.png") == is_new)
				_free()
	Looks.worn.clear()


## A faro pieno la nave con la salute dà altro: la schermata, la riga del patto e il mare dicono ciò che si è avuto davvero.
func test_full_health_is_told() -> void:
	for seed_number in range(1, 200):
		var controller := _controller(3)
		controller.state.seed = seed_number
		controller.state.hp = controller.state.max_hp()
		if Ships.offered(controller.state)[0].loot != &"salute":
			continue
		await _open_ships(controller)
		await _mark(0)
		await _press("%Open")
		_ships.advance(AFTER_S)
		var ship := Ships.opened(controller.state)
		ok(ship.loot in [&"olio", &"occhi"])
		eq(_ships.pictures[0].get_node("Told/What").text, "+%d %s" % [ship.amount, "olio" if ship.loot == &"olio" else "Occhi"])
		_free()
		return
	ok(false, "nessuna nave con la salute")


## Il suono dice se era un bottino o un agguato, e parte quando la nave si apre.
func test_sounds() -> void:
	for is_ambush: bool in [false, true]:
		var found := _find(3, is_ambush)
		var sfx := Sfx.new()
		_open_viewport(PHONE)
		_viewport.add_child(sfx)
		var heard := func(id: StringName) -> bool:
			return sfx.find_children("*", "AudioStreamPlayer", true, false).any(func(player: AudioStreamPlayer) -> bool:
				return player.stream != null and player.stream.resource_path.ends_with("/%s.wav" % id))
		_ships = load("res://ui/ships.tscn").instantiate()
		_ships.controller = found[0]
		_ships.sfx = sfx
		_viewport.add_child(_ships)
		_ships.set_process(false)
		await _settle()
		await _mark(found[1])
		ok(not heard.call(&"nave_bottino") and not heard.call(&"nave_agguato"), "il tocco non suona")
		await _press("%Open")
		eq([heard.call(&"nave_bottino"), heard.call(&"nave_agguato")], [not is_ambush, is_ambush])
		_free()


## Con meno lampi la nave che si apre non trema.
func test_gentle() -> void:
	var controller := _controller(2)
	_open_viewport(PHONE)
	_ships = load("res://ui/ships.tscn").instantiate()
	_ships.controller = controller
	_ships.gentle = true
	_viewport.add_child(_ships)
	await _settle()
	eq(_ships.pictures.map(func(picture: ShipPicture) -> bool: return picture.gentle), [true, true])
	_free()


## Tutto dentro e niente di sovrapposto, prima e dopo, con il patto, tanti Rematori e i testi più lunghi.
func test_the_screen_fits() -> void:
	for canvas: Vector2i in CANVASES + [Vector2i(360, 640)]:
		for is_ambush: bool in [false, true]:
			var found := _find(9, is_ambush)
			var controller: RunController = found[0]
			controller.state.cards.append(&"roba_altrui")
			controller.state.map.opened = {1: 0, 2: 0, 3: 1, 4: 1, 5: 0, 6: 1, 7: 0, 8: 1}
			await _open_ships(controller, canvas)
			_ships.get_node("%Gift").text = "Roba d'altri: +188 salute"
			_ships.get_node("%Crew").text = Db.text("mappe.navi.attesa") % 63
			# Il nome più lungo, e gli occhi di un round affollato.
			_ships.get_node("%LastName").text = Db.text("mappe.navi.ultimo") % "Guardiano"
			_ships.get_node("%Wave").custom_minimum_size.x = WIDEST_WAVE_PX
			await _settle()
			eq(_ships.get_node("%Hud").get_node("%Lost").get_global_rect().end.x, _ships.get_node("%First").get_global_rect().end.x, "la barra arriva dove arrivano le navi")
			ok(_ships.get_combined_minimum_size().x <= canvas.x, "%s: servono %s" % [canvas, _ships.get_combined_minimum_size().x])
			var label := "%s %s" % [canvas, is_ambush]
			_check_controls(_ships, Rect2(Vector2.ZERO, canvas), label)
			var places := _ships.pictures.map(func(picture: ShipPicture) -> Rect2: return picture.get_global_rect())
			await _mark(found[1])
			await _press("%Open")
			_ships.advance(AFTER_S)
			if not is_ambush:
				_told(found[1]).get_node("What").text = "+188 salute"
			await _settle()
			_check_controls(_ships, Rect2(Vector2.ZERO, canvas), label + " aperta")
			eq(_ships.pictures.map(func(picture: ShipPicture) -> Rect2: return picture.get_global_rect()), places, label + ": le navi non si muovono")
			for picture in _ships.pictures:
				ok(picture.size.y > 190.0, "%s: nave alta %s" % [label, picture.size.y])
			_free()


## Al faro resta una riga: l'agguato che arriverà in questo round e i Rematori che aspettano.
func test_the_row_at_the_lighthouse() -> void:
	for is_ambush: bool in [false, true]:
		var found := _find(4, is_ambush)
		var controller: RunController = found[0]
		controller.open_ship(found[1])
		await _open_play(controller)
		eq([_row().visible, _row().get_node("%Gift").visible, _row().get_node("%Ambush").visible], [true, false, is_ambush])
		eq(_row().get_node("%Ambush").text, "Erano svegli, ti seguono a riva")
		eq(_row().get_node("%Crew").text, Db.text("mappe.navi.attesa") % Ships.crew(controller.state))
		_free()


## All'ultimo round resta il conto di chi arriverà. In combattimento non c'è niente, nemmeno al largo.
func test_last_round_and_combat() -> void:
	var controller := _controller(10)
	controller.state.map.opened = {1: 0, 2: 1, 3: 0}
	await _open_play(controller)
	eq([_row().is_visible_in_tree(), _row().get_node("%Ambush").visible, _row().get_node("%Crew").text],
			[true, false, Db.text("mappe.navi.attesa") % Ships.crew(controller.state)])
	_play.get_node("%Panel").get_node("%Ignite").pressed.emit()
	await _settle()
	eq([_row().visible, _play._sea_ships.visible], [false, false])
	eq(_play.get_node("%Bottom").custom_minimum_size.y, 346.0)
	_free()


## Accanto ai Rematori c'è quanto durerà il buio, qui e al faro, e non c'è finché non si è svuotata una nave.
func test_dark_is_told_before() -> void:
	var found := _find(4, false)
	var controller: RunController = found[0]
	await _open_ships(controller)
	eq(_ships.get_node("%Dark").visible, false)
	await _mark(found[1])
	await _press("%Open")
	eq(_ships.get_node("%Dark").visible, false, "non prima di aver visto che cosa c'era")
	_ships.advance(AFTER_S)
	eq([_ships.get_node("%Dark").visible, _ships.get_node("%Dark").text], [true, "Poi buio per 0,5 s"])
	_free()
	controller.state.round = 10
	await _open_play(controller)
	eq([_row().get_node("%Dark").visible, _row().get_node("%Dark").text], [true, "Poi buio per 0,5 s"])
	_free()


## Quando la lampada si spegne lo dicono una scritta e un suono, e la luce sfuma: con meno lampi più piano.
func test_dark_is_seen() -> void:
	for gentle: bool in [false, true]:
		var controller := _controller(10)
		for number in range(1, 10):
			controller.state.map.opened[number] = 0
		ok(Ships.dark_s(controller.state) > 2.0)
		await _open_play(controller)
		_play.sfx = Sfx.new()
		_play.add_child(_play.sfx)
		_play.arena.gentle = gentle
		controller.state.hp = 1e6
		_play._ignite()
		_play.advance(Play.START_S)
		_play.advance(0.1)
		var c := controller.combat
		c.wreck.ship.r = 7.5
		c.damage(c.wreck.ship, 1e9, &"becchino")
		while not c.wreck.is_dark():
			c.step()
		var full := _play.arena._shown_m
		var shown: Array[float] = []
		for i in 90:
			_play.advance(1.0 / 60.0)
			# Con meno lampi la luce si stringe poco, e cala tutta insieme: conta il chiarore.
			shown.append(_play.arena._shown_m * _play.arena._light_left())
			if i == 2:
				eq(_play.get_node("%Banner").text, "Il mare si riprende la luce")
				ok(_play.get_node("%Banner").get_combined_minimum_size().x <= PHONE.x, "non esce dallo schermo")
				ok(_play.get_node("%BannerBox").size.x <= PHONE.x, "né la sua riga")
				ok(_play.sfx._voices.any(func(voice: Sfx.Voice) -> bool: return voice.id == &"soffio"))
		for i in range(1, shown.size()):
			ok(shown[i] <= shown[i - 1] and shown[i - 1] - shown[i] < full / (20.0 if gentle else 10.0), "scende piano")
		ok(shown[0] > full * 0.9 and shown[-1] == 0.0 and (shown[35] > 0.0) == gentle, "%s: %s" % [gentle, shown[35]])
		_free()


## Quando si accende, chi era sulla nave parte subito: lo dicono una scritta sotto il round e il suo suono. Vale anche per la
## nave del patto, ma non nel round del Relitto: lì li manda lui, più tardi.
func test_ambush_is_announced() -> void:
	var text := Db.text("mappe.navi.agguato.arrivo")
	for is_ambush: bool in [false, true]:
		var found := _find(4, is_ambush)
		found[0].open_ship(found[1])
		await _check_announced(found[0], is_ambush, text)
	var seen := {}
	for seed_number in range(1, 200):
		for boss: StringName in [&"banco", &"relitto"]:
			var controller := _night_controller(0, 10)
			controller.state.seed = seed_number
			controller.state.boss_order.assign([&"palombaro", boss, &"soffio"])
			controller.state.cards.append(&"roba_altrui")
			if Ships.ambush(controller.state) <= 0.0 or seen.has(boss):
				continue
			seen[boss] = true
			await _check_announced(controller, boss == &"banco", text)
	eq(seen.size(), 2)


func _check_announced(controller: RunController, is_ambush: bool, text: String) -> void:
	await _open_play(controller)
	_play.sfx = Sfx.new()
	_play.add_child(_play.sfx)
	var heard := func() -> bool: return _play.sfx._voices.any(func(voice: Sfx.Voice) -> bool: return voice.id == &"nave_agguato")
	_play._ignite()
	eq(_play.get_node("%Banner").text, "Round %d" % controller.state.round)
	eq(_play.get_node("%Detail").text, text if is_ambush else "")
	ok(not heard.call(), "prima la campana")
	_play.advance(Play.START_S)
	eq(heard.call(), is_ambush, "il suono, quando partono")
	eq(_play.get_node("%Detail").text, text if is_ambush else "", "si legge ancora mentre arrivano")
	_play.advance(Play.AMBUSH_S + 0.01)
	eq(_play.get_node("%Detail").text, "")
	_free()


## Con il patto, nella partita libera, c'è solo la sua riga. Senza non c'è niente, e nemmeno dove non ci sono navi.
func test_gift_line() -> void:
	for night: int in [0, 6, 101]:
		await _open_play(_night_controller(night, 1))
		eq([_row().visible, _play.get_node("%Bottom").custom_minimum_size.y > 346.0], [false, night == 101])
		_free()
	var seen := {}
	for seed_number in range(1, 200):
		var controller := _night_controller(0, 7)
		controller.state.seed = seed_number
		controller.state.cards.append(&"roba_altrui")
		var gift := Ships.gift(controller.state)
		if seen.has(gift.ambush > 0.0):
			continue
		seen[gift.ambush > 0.0] = true
		await _open_play(controller)
		eq([_row().visible, _row().get_node("%Ambush").visible, _row().get_node("%Wait").visible], [true, false, false])
		eq(_row().get_node("%Gift").text, "Roba d'altri: erano svegli" if gift.ambush > 0.0 else "Roba d'altri: %s" % ShipRow.content(gift))
		_free()
	eq(seen.size(), 2, "un bottino e un agguato")


## Le navi piccole stanno al largo, sotto la barra in alto e dentro lo schermo, su ogni altezza.
func test_ships_at_sea() -> void:
	for canvas: Vector2i in CANVASES + [Vector2i(360, 640)]:
		await _open_play(_controller(3), canvas)
		_play.apply_safe_margins(PHONE_MARGINS)
		await _settle()
		_play._place_arena()
		var sea := _play._sea_ships
		var space: Rect2 = _play.get_node("%Space").get_global_rect()
		eq([sea.visible, sea._ships.size(), sea._opened], [true, 2, -1])
		for side: float in [-1.0, 1.0]:
			var place := Rect2(sea.global_position + Vector2(side * SeaShips.ASIDE_PX, 0.0) - SeaShips.CELL / 2.0, SeaShips.CELL)
			ok(place.position.y >= space.position.y - 1.0, "%s: %s sotto la barra, %s" % [canvas, place, space])
			ok(place.position.x >= 0.0 - 4.0 and place.end.x <= canvas.x + 4.0, "%s: %s dentro lo schermo" % [canvas, place])
		_free()


## La riga cambia altezza di round in round, con il patto, un agguato o niente: la parte in basso torna sempre com'era.
func test_heights_add_up() -> void:
	var found := _find(9, true)
	var controller: RunController = found[0]
	controller.state.cards.append(&"roba_altrui")
	controller.open_ship(found[1])
	await _open_play(controller)
	var high: float = _play.get_node("%Bottom").custom_minimum_size.y
	controller.state.round = 10
	_play.show_phase()
	await _settle()
	var low: float = _play.get_node("%Bottom").custom_minimum_size.y
	ok(346.0 < low and low < high, "%s < %s" % [low, high])
	controller.state.round = 9
	_play.show_phase()
	await _settle()
	eq(_play.get_node("%Bottom").custom_minimum_size.y, high)
	_play.advance(Play.SLIDE_S)
	eq(_play.arena.global_position, _play.get_node("%Space").get_global_rect().get_center().floor())
	_free()


## Tutto dentro e niente di sovrapposto al faro, con il patto, un agguato e tanti Rematori.
func test_fits() -> void:
	for canvas in CANVASES:
		for is_ambush: bool in [false, true]:
			var found := _find(9, is_ambush)
			var controller: RunController = found[0]
			controller.state.cards.append(&"roba_altrui")
			controller.state.map.opened = {1: 0, 2: 0, 3: 1, 4: 1, 5: 0, 6: 1, 7: 0, 8: 1, 9: found[1]}
			await _open_play(controller, canvas)
			_play.apply_safe_margins(PHONE_MARGINS)
			_row().get_node("%Gift").text = "Roba d'altri: +188 salute"
			_row().get_node("%Crew").text = Db.text("mappe.navi.attesa") % 63
			await _settle()
			var label := "%s %s" % [canvas, is_ambush]
			_check_controls(_play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), label)
			_check_width(_play, label)
			_play.pause()
			await _settle()
			_check_controls(_play.get_node("%Pause"), Rect2(Vector2.ZERO, canvas), label + " pausa")
			_free()


func test_pause_tells_the_challenges() -> void:
	await _open_play(_controller(3))
	var s := _play.controller.state
	_play.pause()
	var text: String = _play.get_node("%PauseChallenges").text
	eq(text.split("\n"), PackedStringArray(["Vinci", Db.text("mappe.sfida.nessuna_nave"), "Navi con più lune: non più possibile"]))
	_play.get_node("%Resume").pressed.emit()
	for number: int in [1, 2]:
		s.map.opened[number] = Ships.brightest(Ships.offered(s, number))
	_play.pause()
	text = _play.get_node("%PauseChallenges").text
	eq(text.split("\n")[2], "Navi con più lune: 2 di 9")
	_free()


# --- Attrezzi ---

func _controller(round_number: int) -> RunController:
	return Play.debug_controller(round_number, TEAM, NIGHT)


## Una partita in cui una delle due navi è un agguato, o ha dell'olio, e quale.
func _find(round_number: int, is_ambush: bool) -> Array:
	for seed_number in range(1, 400):
		var controller := _controller(round_number)
		controller.state.seed = seed_number
		var ships := Ships.offered(controller.state)
		for index in 2:
			if ships[index].loot == (&"" if is_ambush else &"olio"):
				return [controller, index]
	ok(false, "nessuna nave così")
	return [_controller(round_number), 0]


func _open_ships(controller: RunController, canvas := PHONE) -> void:
	_finished = [0]
	_ships = load("res://ui/ships.tscn").instantiate()
	_ships.controller = controller
	var counter := _finished
	_ships.finished.connect(func() -> void: counter[0] += 1)
	await _open_alone(_ships, canvas)
	_ships.set_process(false)


func _open_play(controller: RunController, canvas := PHONE) -> void:
	_play = load("res://ui/play.tscn").instantiate()
	_play.controller = controller
	await _open_alone(_play, canvas)
	_play.set_process(false)
	_play.advance(Play.GUARD_S)


func _free() -> void:
	_viewport.free()


func _row() -> ShipRow:
	return _play.get_node("%Ships")


func _told(index: int) -> Control:
	return _ships.pictures[index].get_node("Told")


func _looks() -> Array:
	return _ships.pictures.map(func(picture: ShipPicture) -> ShipPicture.State: return picture.state)


func _mark(index: int) -> void:
	_tap(_ships.pictures[index].get_global_rect().get_center())
	await _settle()


func _press(path: String) -> void:
	_tap(_ships.get_node(path).get_global_rect().get_center())
	await _settle()
