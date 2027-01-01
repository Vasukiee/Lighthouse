extends FlowCase
## Ciò che resta di una Nemesi fuori dalla partita: la riga del bestiario, l'aspetto nuovo dell'eroe, le copie di prova.
## Le storie non si scrivono mai nei messaggi.

const LONG_AGO := {seen = 5, kills = 5, read = 3}
const SMALL := Vector2i(360, 640)


func _profile(met: Array, beaten: Array, finished := false) -> Dictionary:
	var profile := SaveStore.new(temp_dir()).profile()
	profile.nemesi.met.assign(met)
	profile.nemesi.beaten.assign(beaten)
	if finished:
		profile.campagna.vinte[Campaign.NORMAL][Nights.total()] = false
	return profile


func _bestiary(profile: Dictionary, canvas := PHONE) -> BestiaryScreen:
	var page: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
	for id: StringName in Bestiary.ids():
		page.bestiary[id] = LONG_AGO
	for id: StringName in profile.nemesi.met:
		page.nemeses[id] = {level = Nemeses.level(profile, id), is_new = Nemeses.is_new(profile, id)}
	_hide_texts = true
	await _open_alone(page, canvas)
	return page


func _all_texts(root: Node) -> String:
	return "\n".join(root.find_children("*", "Control", true, false) \
			.filter(func(c: Control) -> bool: return c is Label or c is Button) \
			.map(func(c: Control) -> String: return c.text))


## Prima del primo incontro niente dice che esistono: né nel bestiario, né nella scheda, nemmeno nei nodi nascosti.
func test_before_the_first_meeting() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Bestiary"))
	eq(_main.screen.get_node("%Nemeses").visible, false)
	eq(_main.screen.get_node("%Nemeses").get_child_count(), 0)
	ok("nemesi" not in _all_texts(_main).to_lower(), "bestiario")
	await _back()
	await _to_first_preparation()
	await _tap_on(_main.screen.get_node("%Crew").cells[ORDER[0]])
	var sheet: CharacterSheet = _main.screen.get_node("%Sheet")
	eq([sheet.visible, sheet.get_node("%Look").visible], [true, false])
	var texts := _all_texts(_main).to_lower()
	for id in Db.nemesis_ids():
		ok(Db.text("nemesi.%s.nome" % id).to_lower() not in texts, id)
	ok("nemesi" not in texts, "partita")
	await _close()


## La storia dopo averla battuta, l'ultima frase dopo l'ultima notte. Il conto e gli obiettivi non cambiano.
func test_what_each_level_tells() -> void:
	for id in Db.nemesis_ids():
		for level: int in [Nemeses.MET, Nemeses.BEATEN, Nemeses.WHOLE]:
			var profile := _profile([id], [id] if level > Nemeses.MET else [], level == Nemeses.WHOLE)
			for canvas: Vector2i in [PHONE, SMALL]:
				var page := await _bestiary(profile, canvas)
				var area := Rect2(Vector2.ZERO, canvas)
				eq(page.get_node("%Nemeses").get_child_count(), 1)
				eq(page.get_node("%Count").text, "13 di 13")
				_check_controls(page, area, "griglia %s" % canvas)
				page.tiles[id].tapped.emit()
				await _settle()
				_check_controls(page, area, "%s %d %s" % [id, level, canvas])
				var texts := _all_texts(page)
				ok((Db.text("nemesi.%s.storia" % id) in texts) == (level >= Nemeses.BEATEN), "%s %d: storia" % [id, level])
				ok((Db.text("nemesi.%s.storia.fine" % id) in texts) == (level == Nemeses.WHOLE), "%s %d: resto" % [id, level])
				eq(page.get_node("%Missing").visible, level == Nemeses.MET)
				page.close_sheet()
				_viewport.free()
	var all := await _bestiary(_profile(Db.nemesis_ids(), []), SMALL)
	_check_controls(all, Rect2(Vector2.ZERO, SMALL), "tutte e quattro")
	_viewport.free()


## Un numero di uccisioni non c'entra: torna "nuova" quando se ne sa di più.
func test_new_again() -> void:
	var profile := _profile([&"lungo"], [])
	eq(Nemeses.is_new(profile, &"lungo"), true)
	eq(Nemeses.mark_read(profile), true)
	eq([Nemeses.is_new(profile, &"lungo"), Nemeses.mark_read(profile)], [false, false])
	profile.nemesi.beaten.append(&"lungo")
	eq(Nemeses.is_new(profile, &"lungo"), true)
	Nemeses.mark_read(profile)
	profile.campagna.vinte[Campaign.NORMAL][Nights.total()] = false
	eq(Nemeses.is_new(profile, &"lungo"), true)
	eq(Achievements.ids().any(func(id: StringName) -> bool: return id in Db.nemesis_ids()), false)


## Il pulsante c'è solo per chi ha battuto la sua, e l'aspetto resta anche riaprendo l'app.
func test_the_new_look() -> void:
	await _open()
	var store := _main.store
	var profile := store.profile()
	profile.nemesi.met.append(&"lungo")
	profile.nemesi.beaten.append(&"lungo")
	store.save_profile(profile)
	await _to_first_preparation()
	var plain: Texture2D = load("res://art/guardiano.png")
	var fresh: Texture2D = load("res://art/guardiano_nuovo.png")
	var portrait := func() -> Texture2D:
		return _main.screen.get_node("%Crew").cells[&"guardiano"].get_node("Content/Rows/Top/Portrait").texture
	eq(portrait.call(), plain)
	var before := _main.controller.state.to_dict()
	await _tap_on(_main.screen.get_node("%Crew").cells[&"guardiano"])
	var look: Button = _main.screen.get_node("%Sheet").get_node("%Look")
	eq(look.text, "Aspetto nuovo")
	_check_controls(_main.screen.get_node("%Sheet"), Rect2(Vector2.ZERO, PHONE), "scheda")
	await _tap_on(look)
	eq([portrait.call(), look.text], [fresh, "Aspetto di prima"])
	eq(_main.controller.state.to_dict(), before, "la partita non cambia")
	_main.screen.get_node("%Sheet")._show(&"becchino")
	eq(look.visible, false)
	await _reopen_and_continue()
	eq(portrait.call(), fresh)
	await _tap_on(_main.screen.get_node("%Crew").cells[&"guardiano"])
	await _tap_on(_main.screen.get_node("%Sheet").get_node("%Look"))
	eq(portrait.call(), plain)
	await _close()


## Anche scegliendo la squadra: il pulsante è per l'eroe che si sta leggendo, e cambiare aspetto non tocca la scelta.
func test_the_new_look_while_choosing_the_team() -> void:
	await _open()
	var store := _main.store
	var profile := store.profile()
	profile.nemesi.met.append(&"lungo")
	profile.nemesi.beaten.append(&"lungo")
	store.save_profile(profile)
	await _tap_on(_main.screen.get_node("%Free"))
	var order: OrderScreen = _main.screen
	var look: Button = order.get_node("%Look")
	eq(look.visible, false, "nessuno scelto")
	await _tap_on(order.tiles[&"becchino"])
	eq(look.visible, false, "la sua Nemesi non è stata battuta")
	await _tap_on(order.tiles[&"guardiano"])
	eq([look.visible, look.text], [true, "Aspetto nuovo"])
	_check_controls(order, Rect2(Vector2.ZERO, PHONE), "ordine")
	var places := order.places.duplicate()
	var fresh: Texture2D = load("res://art/guardiano_nuovo.png")
	await _tap_on(look)
	eq([look.text, order.places], ["Aspetto di prima", places])
	for tile: HeroTile in [order.tiles[&"guardiano"], order.slots[1]]:
		eq(tile.get_node("%Portrait").texture, fresh)
	eq(store.profile().nemesi.looks, [&"guardiano"])
	await _tap_on(look)
	eq([look.text, store.profile().nemesi.looks], ["Aspetto nuovo", []])
	await _close()


## Con il pulsante in più, su uno schermo piccolo resta posto per leggere, con tre eroi e con quattro.
func test_the_look_button_fits_a_small_screen() -> void:
	for night in [0, 30]:
		var order: OrderScreen = load("res://ui/order.tscn").instantiate()
		order.state = RunState.new_run(1, night)
		Looks.owned = Db.ids(&"personaggi")
		await _open_alone(order, SMALL)
		for id in order.tiles:
			order.tiles[id].pressed.emit()
			await _settle()
			_check_controls(order, Rect2(Vector2.ZERO, SMALL), "notte %d, %s" % [night, id])
			ok(order.get_node("%Look").visible)
			var room: float = order.get_node("%List").get_parent().size.y
			ok(room >= 90.0, "notte %d: per leggere restano %d" % [night, room])
		_viewport.free()
	Looks.owned = []


## La Nemesi chiesta è quella che arriva, e il suo eroe è già scelto. Senza chiederla non cambia niente.
func test_the_test_copy() -> void:
	eq(Play.forced_nemesis(["--round=3"]), &"")
	eq(Play.forced_nemesis(["--nemesi=nessuna"]), &"")
	eq(Play.forced_nemesis(["--nemesi=scucito"]), &"scucito")
	await _open()
	eq([_main._forced, _main._at_once], [&"", false])
	_main._forced = &"scucito"
	await _tap_on(_main.screen.get_node("%Free"))
	eq(_main.screen.places[0], &"cerusico")
	await _tap_on(_main.screen.tiles[&"becchino"])
	await _tap_on(_main.screen.tiles[&"veggente"])
	await _tap_on(_main.screen.get_node("%Confirm"))
	eq(_main.controller.state.nemeses.rolls, [0.0, 1.0, 1.0])
	_main._at_once = true
	await _choose_card()
	ok(_main.controller.combat is Duel, "il duello comincia subito")
	eq(_main.controller.state.duel, &"scucito")
	eq(_main.music.mode, Music.Mode.SILENCE)
	# Chiusa e riaperta nel silenzio, il silenzio resta.
	await _reopen_and_continue()
	eq([_main.controller.state.duel, _main.music.mode], [&"scucito", Music.Mode.SILENCE])
	await _close()


## Il boss chiesto è quello che si affronta, dalla preparazione del suo round e con ciò che si sarebbe guadagnato.
func test_the_boss_copy() -> void:
	eq([Play.forced_boss(["--boss=nessuno"]), Play.forced_boss(["--nemesi=scucito"]), Play.forced_boss(["--boss=banco"])],
			[&"", &"", &"banco"])
	await _open()
	eq(_main._forced_boss, &"")
	_main._forced_boss = &"banco"
	await _tap_on(_main.screen.get_node("%Free"))
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		await _tap_on(_main.screen.tiles[id])
	await _tap_on(_main.screen.get_node("%Confirm"))
	await _choose_card()
	var s: RunState = _main.controller.state
	eq([s.phase, s.round, s.boss_order[0], s.active()], [&"prep", 5, &"banco", &"becchino"])
	eq([s.oil, s.eyes, s.nemeses.rolls, s.artifact != &""], [171, 50, [1.0, 1.0, 1.0], true])
	eq(RoundGen.preview(s).bosses, [&"banco"])
	# Chiusa e riaperta è ancora lì, e non si salta un'altra volta.
	await _reopen_and_continue()
	eq([_main.controller.state.round, _main.controller.state.oil], [5, 171])
	eq(_main.controller.skip_to_boss(&"soffio"), false)
	await _close()
