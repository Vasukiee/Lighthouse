extends CampaignCase
## Le mappe nel menu, l'elenco, la pagina di una mappa e i passaggi da lì alla partita e ritorno.

const MAP := &"luce_falsa"
const OTHER := &"prova"
const NIGHT := 101
const TEAM: Array[StringName] = [&"becchino", &"guardiano"]

var _screen: MapsScreen
## I segnali mandati dalla pagina, in ordine.
var _sent: Array = []


## Nei messaggi si può dire tutto: di una mappa niente è storia.
func _init() -> void:
	_hide_texts = false


func test_menu_says_when_they_open() -> void:
	await _open_with(Maps.OPENS_AFTER - 1)
	var button: Button = _main.screen.get_node("%Maps")
	eq([button.text, button.disabled], ["Mappe · dopo la notte 6", true])
	await _close()
	await _open_with(Maps.OPENS_AFTER)
	button = _main.screen.get_node("%Maps")
	eq([button.text, button.disabled], ["Mappe · sfide 0 di 9", false])
	_win_challenges([&"vinci", &"pesanti"])
	_main.show_menu()
	await _ready_to_tap()
	eq(_main.screen.get_node("%Maps").text, "Mappe · sfide 2 di 9")
	_main.controller.start(1, NIGHT)
	_main.show_menu()
	await _ready_to_tap()
	eq(_main.screen.get_node("%Maps").text, "Mappe · La luce falsa, round 1")
	await _close()


func test_menu_has_six_buttons() -> void:
	await _open_with(Maps.OPENS_AFTER)
	eq(_main.screen.get_node("%Buttons").find_children("*", "Button", true, false).size(), 6)
	await _close()


func test_list() -> void:
	_two_maps()
	await _page({MAP: [&"vinci", &"boss_pesanti"]}, {night = Maps.number(OTHER), round = 7})
	eq(_screen.entries.keys(), [MAP, &"lampada_assetata", &"cimitero", OTHER])
	eq([_tag(MAP), _tag(OTHER)], ["Falò sugli scogli · vinto", "Premio: Catrame"])
	eq([_marks(_screen.entries[MAP].find_child("Marks", true, false)), _marks(_screen.entries[OTHER].find_child("Marks", true, false))],
			[[true, false, true], [false, false]])
	eq([_screen.entries[MAP].get_node("%Badge").text, _screen.entries[OTHER].get_node("%Badge").text], ["", "Round 7"])
	eq(MapsScreen.challenge_count(), 11)
	eq(MapsScreen.done_count(_screen.profile), 2)
	_viewport.free()
	Db.reset()


func test_page_of_a_map() -> void:
	await _page({MAP: [&"vinci", &"pesanti"]}, {})
	await _press_entry(MAP)
	eq(_screen.shown, MAP)
	eq([_text("%Title"), _text("%Motto")], ["La luce falsa", "Gli occhi mentono."])
	eq(_text("%Rules"), Db.text("mappe.luce_falsa.regola.1") + "\n" + Db.text("mappe.luce_falsa.regola.2"))
	eq(_screen.get_node("%Bosses").get_children().map(func(cell: Node) -> Array:
		return [cell.get_node("Eyes").get_child(0).texture.atlas.resource_path, cell.get_node("Round").text]),
			[["res://art/banco_occhi.png", "Round 5"], ["res://art/palombaro_occhi.png", "Round 10"]])
	var rows := _screen.get_node("%Challenges").get_children()
	eq(rows.map(func(row: Node) -> bool: return row.get_node("Mark").done), [true, true, false])
	var texts := _texts(_screen)
	for text: String in ["Vinci", "Vinci scegliendo l'ondata pesante almeno 6 volte", "Falò sugli scogli · vinto", Db.card_effect(&"falo"),
			"Può comparire nelle partite libere."]:
		ok(text in texts, "%s in %s" % [text, texts])
	for kind in Db.ids(&"boss"):
		ok(not texts.any(func(text: String) -> bool: return Db.text("boss.%s.nome" % kind).to_lower() in text.to_lower()), kind)
	eq(_buttons(), ["Start", "Back"])
	_screen.get_node("%Start").pressed.emit()
	eq(_sent, [MAP])
	_viewport.free()


## Prima di vincerlo si dice che è in prestito; un artefatto si racconta come una carta.
func test_prize_not_won_yet() -> void:
	_two_maps()
	await _page({}, {}, MAP)
	ok(Db.text("mappe.premio.nota") in _texts(_screen))
	ok("Falò sugli scogli" in _texts(_screen))
	_screen.go_back()
	await _press_entry(OTHER)
	for text: String in ["Catrame", Db.text("artefatti.catrame.effetto"), Db.text("mappe.premio.nota")]:
		ok(text in _texts(_screen), text)
	_viewport.free()
	Db.reset()


func test_run_in_progress() -> void:
	_two_maps()
	await _page({}, {night = NIGHT, round = 4}, MAP)
	eq(_buttons(), ["Continue", "Restart", "Back"])
	eq(_text("%Continue"), "Riprendi · Round 4 di 10")
	_screen.get_node("%Continue").pressed.emit()
	eq(_sent, ["continue"])
	_screen.get_node("%Restart").pressed.emit()
	eq(_sent.size(), 1, "prima chiede")
	eq([_text("%ConfirmTitle"), _text("%ConfirmNote"), _text("%Yes")],
			["Ricominciare?", "La luce falsa è al round 4: la prova in corso va persa.", "Ricomincia"])
	_screen.get_node("%No").pressed.emit()
	eq([_screen.shown, _buttons()], [MAP, ["Continue", "Restart", "Back"]], "resta sulla mappa")
	_screen.get_node("%Restart").pressed.emit()
	_screen.get_node("%Yes").pressed.emit()
	eq(_sent, ["continue", MAP])
	_screen.go_back()
	_screen.go_back()
	await _press_entry(OTHER)
	eq(_buttons(), ["Start", "Back"])
	_screen.get_node("%Start").pressed.emit()
	eq([_text("%ConfirmTitle"), _text("%ConfirmNote"), _text("%Yes")],
			["Cominciare questa mappa?", "La luce falsa è al round 4: la prova in corso va persa.", "Comincia"])
	_screen.get_node("%Yes").pressed.emit()
	eq(_sent[-1], OTHER)
	_viewport.free()
	Db.reset()


## Una riga di testo per ogni regola, e un disegno per ogni premio.
func test_every_map_has_its_texts() -> void:
	for id in Maps.ids():
		for i in Db.map(id).regole.size():
			ok("mappe.%s.regola.%d" % [id, i + 1] in Db._data[&"testi"], "%s, regola %d" % [id, i + 1])
		ok("mappe.%s.regola.%d" % [id, Db.map(id).regole.size() + 1] not in Db._data[&"testi"], "%s: una riga di troppo" % id)
		for challenge in Maps.challenges(id):
			ok("mappe.sfida.%s" % challenge in Db._data[&"testi"], challenge)
		ok(ResourceLoader.exists("res://art/icona_%s.png" % Maps.prize(id)), id)


func test_layout() -> void:
	_two_maps()
	for canvas in CANVASES:
		for done: Dictionary in [{}, {MAP: [&"vinci"], OTHER: [&"vinci"]}]:
			for first: StringName in [&"", MAP, OTHER]:
				for run: Dictionary in [{}, {night = NIGHT, round = 10}]:
					var label := "%s %s %s" % [canvas, first, run]
					await _page(done, run, first, canvas)
					var area: Rect2 = _screen.get_global_rect()
					_check_controls(_screen, area, label)
					for scroll: ScrollContainer in _screen.find_children("*", "ScrollContainer", true, false):
						ok(scroll.get_child(0).size.x <= scroll.size.x + 0.5, label + ": troppo larga")
					if first != &"" and not run.is_empty():
						_screen._ask()
						await _settle()
						_check_controls(_screen, area, label + " domanda")
					_viewport.free()
	Db.reset()


## Tutto ciò che c'è da sapere si legge senza scorrere, sul telefono.
func test_page_fits_the_phone() -> void:
	for canvas in CANVASES:
		await _page({}, {}, MAP, canvas)
		var scroll: ScrollContainer = _screen.get_node("%MapScroll")
		ok(scroll.get_child(0).size.y <= scroll.size.y + 0.5, "%s: alta %.0f su %.0f" % [canvas, scroll.get_child(0).size.y, scroll.size.y])
		_viewport.free()


func test_unreadable_run_is_announced() -> void:
	var file := FileAccess.open(temp_dir().path_join(SaveStore.MAP_FILE), FileAccess.WRITE)
	file.store_string("non è una partita")
	file.close()
	await _open_with(Maps.OPENS_AFTER)
	eq(_main.screen.get_node("%Notice").visible, false, "nel menu si parla della partita libera")
	await _tap_on(_main.screen.get_node("%Maps"))
	ok("La prova salvata non era leggibile. Puoi iniziarne una nuova." in _texts(_main))
	await _open_map()
	await _tap_on(_main.screen.get_node("%Start"))
	ok(_main.screen is OrderScreen, "senza chiedere")
	await _back()
	eq(_main.screen.get_node("%Notice").visible, false)
	await _close()


## Dal menu alla preparazione e ritorno, con il gesto "indietro" da ogni schermata. Le altre partite restano.
func test_back_from_every_screen() -> void:
	await _open_with(Maps.OPENS_AFTER)
	_main.controller.start(5)
	_main.controller.start(6, 7)
	var others := [_main.store.load_run(), _main.store.load_run(RunState.Kind.NIGHT)]
	_main.show_menu()
	await _ready_to_tap()
	await _tap_on(_main.screen.get_node("%Maps"))
	eq(_main.screen.shown, &"")
	await _back()
	ok(_main.screen is MenuScreen, "dall'elenco")
	await _tap_on(_main.screen.get_node("%Maps"))
	await _open_map()
	_main._process(Main.GUARD_S)
	_main._go_back()
	_main._go_back()
	ok(_main.screen is MapsScreen and _main.screen.shown == &"", "due gesti di fila sono uno")
	await _ready_to_tap()
	await _open_map()
	await _tap_on(_main.screen.get_node("%Start"))
	ok(_main.screen is OrderScreen)
	eq(_main.screen.get_node("%BossTitle").text, "I boss, nell'ordine in cui arriveranno")
	eq([_main.screen.slots.size(), _main.screen.tiles.size()], [2, 4])
	await _back()
	eq([_main.screen is MapsScreen, _main.screen.shown], [true, MAP], "dall'ordine alla sua mappa")
	await _tap_on(_main.screen.get_node("%Restart"))
	await _back()
	eq([_main.screen.shown, _main.screen.get_node("%Confirm").visible], [MAP, false], "il gesto chiude la domanda")
	await _tap_on(_main.screen.get_node("%Continue"))
	await _choose_team()
	ok(_main.screen is CardsScreen)
	await _back()
	eq([_main.screen is MapsScreen, _main.screen.shown], [true, MAP], "dalle carte")
	await _tap_on(_main.screen.get_node("%Continue"))
	await _choose_card()
	ok(_main.screen is Play)
	eq(_main.music.mode, Music.Mode.MUSIC)
	await _back()
	ok(_main.screen is Play, "in partita mette in pausa")
	await _tap_on(_main.screen.get_node("%Menu"))
	ok(_main.screen is MenuScreen)
	eq(_main.music.mode, Music.Mode.SEA)
	eq([_main.store.load_run(), _main.store.load_run(RunState.Kind.NIGHT)], others, "le altre partite restano")
	await _close()


func test_resume_and_restart() -> void:
	await _open_with(Maps.OPENS_AFTER)
	await _to_map_preparation()
	var before := _main.store.load_run(RunState.Kind.MAP)
	await _reopen()
	await _tap_on(_main.screen.get_node("%Maps"))
	await _open_map()
	await _tap_on(_main.screen.get_node("%Continue"))
	ok(_main.screen is Play, "riprende")
	eq(_main.controller.state.seed, before.seed)
	_main.show_menu()
	await _ready_to_tap()
	await _tap_on(_main.screen.get_node("%Maps"))
	await _open_map()
	await _tap_on(_main.screen.get_node("%Restart"))
	eq(_main.store.load_run(RunState.Kind.MAP), before, "finché si chiede non cambia niente")
	# Riaprendo, _open() fa ripartire il caso da capo: senza, uscirebbe lo stesso seme.
	seed(8)
	await _tap_on(_main.screen.get_node("%Yes"))
	ok(_main.screen is OrderScreen, "ricomincia")
	ok(_main.store.load_run(RunState.Kind.MAP).seed != before.seed)
	await _close()


## Se il salvataggio sparisce mentre si guarda la pagina, si torna alle mappe.
func test_run_that_is_gone() -> void:
	await _open_with(Maps.OPENS_AFTER)
	_main.controller.start(1, NIGHT)
	_main._show_maps(MAP)
	await _ready_to_tap()
	_main.store.clear_run(RunState.Kind.MAP)
	await _tap_on(_main.screen.get_node("%Continue"))
	ok(_main.screen is MapsScreen)
	await _close()


## Persa: niente pagine della campagna né scorta, e "Riprova" è la stessa mappa con altre ondate.
func test_lost_run_and_retry() -> void:
	_set_enemy_health(999)
	await _open_with(Maps.OPENS_AFTER)
	var campaign: Dictionary = _main.store.profile().campagna
	await _to_map_preparation()
	var seed_before := _main.controller.state.seed
	await _play_until_end()
	eq([_main.controller.state.phase, _main.screen is ResultScreen], [&"lost", true])
	eq(_main.screen.aid_available, false)
	eq(_main.screen.fresh_challenges, [] as Array[StringName])
	eq(_main.store.load_run(RunState.Kind.MAP), {}, "la prova persa non si riprende")
	await _tap_on(_main.screen.get_node("%Retry"))
	ok(_main.screen is OrderScreen)
	eq([_main.controller.state.night, _main.controller.state.round], [NIGHT, 1])
	ok(_main.controller.state.seed != seed_before)
	eq(_main.store.profile().campagna, campaign)
	await _close()


## Vinta: subito il resoconto, senza storia, con le sfide nuove. Poi le mappe.
func test_won_run() -> void:
	_set_enemy_health(1)
	Db.override("regole.faro.salute", 300)
	await _open_with(Maps.OPENS_AFTER)
	var campaign: Dictionary = _main.store.profile().campagna
	await _to_map_preparation()
	await _play_until_end(true)
	eq(_main.controller.state.phase, &"won", "round %d" % _main.controller.state.round)
	ok(_main.screen is ResultScreen)
	ok("Story" not in _seen_screens and "Campaign" not in _seen_screens, str(_seen_screens.keys()))
	eq(_main.screen.fresh_challenges, [&"vinci"] as Array[StringName])
	eq(_main.store.profile().campagna, campaign)
	eq(_main.store.history(), [])
	await _tap_on(_main.screen.get_node("%Maps"))
	eq([_main.screen is MapsScreen, _main.screen.shown], [true, &""])
	eq(_main.screen.entries[MAP].get_node("%Tag").text, "Falò sugli scogli · vinto")
	# Il gesto dal resoconto porta nello stesso posto.
	_main._show_result()
	await _ready_to_tap()
	await _back()
	eq([_main.screen is MapsScreen, _main.screen.shown], [true, &""])
	await _back()
	eq(_main.screen.get_node("%Maps").text, "Mappe · sfide 1 di 9")
	await _close()


## Il cimitero delle navi dall'inizio alla fine: una schermata prima di ogni round, una nave aperta, l'app chiusa prima e dopo
## la scelta, e si vince.
func test_whole_run_with_a_ship() -> void:
	_set_enemy_health(1)
	Db.override("regole.faro.salute", 300)
	await _open_with(Maps.OPENS_AFTER)
	await _to_map_preparation(&"cimitero")
	ok(_main.screen is ShipsScreen, _main.screen.name)
	# Chi chiude l'app senza aver scelto ritrova le navi.
	await _reopen()
	await _resume_map(&"cimitero")
	ok(_main.screen is ShipsScreen, _main.screen.name)
	_touch_ship(0)
	await _settle()
	await _tap_on(_main.screen.get_node("%Open"))
	eq(_main.controller.state.map.opened, {1: 0})
	var state := _main.controller.state.to_dict()
	# Chi la chiude dopo averla aperta va al faro, e dal faro la si vede ancora com'era.
	await _reopen()
	await _resume_map(&"cimitero")
	ok(_main.screen is Play, _main.screen.name)
	eq(_main.controller.state.to_dict(), state)
	_set_enemy_health(1)
	Db.override("regole.faro.salute", 300)
	_opens_ships = true
	await _play_until_end(true)
	_opens_ships = false
	eq([_main.controller.state.phase, _main.controller.state.round], [&"won", 10])
	eq(_main.controller.state.map.opened, {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0, 8: 0, 9: 0})
	eq(_ships_seen, [2, 3, 4, 5, 6, 7, 8, 9] as Array[int], "una scelta prima di ogni round, tranne l'ultimo")
	eq(_main.screen.fresh_challenges, [&"vinci"] as Array[StringName])
	eq(Maps.unlocked(_main.store.profile()), [&"roba_altrui"] as Array[StringName])
	await _close()


## Nei round in cui il mare porta un artefatto, prima si sceglie quello e poi la nave. Chi chiude l'app riprende da lì.
func test_the_artifact_comes_before_the_ships() -> void:
	await _open_with(Maps.OPENS_AFTER)
	await _to_map_preparation(&"cimitero")
	var s := _main.controller.state
	s.round = Db.rules().artefatti.ai_round[0]
	Artifacts.offer(s)
	ok(not s.offered_artifacts.is_empty(), "offerti al round %d" % s.round)
	_main.controller._commit()
	await _reopen()
	await _resume_map(&"cimitero")
	ok(_main.screen is Play and _main.screen.get_node("%Offer").visible, _main.screen.name)
	await _choose_artifact()
	ok(_main.screen is ShipsScreen, _main.screen.name)
	await _reopen()
	await _resume_map(&"cimitero")
	ok(_main.screen is ShipsScreen, _main.screen.name)
	_opens_ships = true
	await _choose_ship()
	_opens_ships = false
	s = _main.controller.state
	eq([_main.screen is Play, s.map.opened, s.artifact != &""], [true, {s.round: 0}, true])
	ok(not _main.screen.get_node("%Offer").visible and _main.screen.get_node("%Ships").visible)
	await _close()


## Dalle navi il gesto indietro porta alla pagina della mappa, e da lì si riprende. Dopo «Nessuna» o «Al faro» non si torna
## a scegliere, nemmeno passando dal menu.
func test_leaving_the_ships() -> void:
	await _open_with(Maps.OPENS_AFTER)
	await _to_map_preparation(&"cimitero")
	await _back()
	eq([_main.screen is MapsScreen, _main.screen.shown], [true, &"cimitero"])
	await _tap_on(_main.screen.get_node("%Continue"))
	ok(_main.screen is ShipsScreen, _main.screen.name)
	await _tap_on(_main.screen.get_node("%None"))
	ok(_main.screen is Play, _main.screen.name)
	eq(_main.controller.state.map.opened, {})
	_main.screen.menu_requested.emit()
	await _ready_to_tap()
	await _resume_map(&"cimitero")
	ok(_main.screen is Play, _main.screen.name)
	await _close()


## Una seconda mappa accanto a quella vera, fino a Db.reset(): il suo premio è un artefatto.
func _two_maps() -> void:
	var data := Db._data.duplicate()
	var maps: Dictionary = data[&"mappe"].duplicate()
	maps[String(OTHER)] = Db.map(MAP).merged({boss = [&"soffio", &"banco"] as Array[StringName], regole = {"due_ondate": 0.25},
			sfide = {"vinci": 0, "pesanti": 6}, premio = &"catrame"}, true)
	data[&"mappe"] = maps
	var texts: Dictionary = data[&"testi"].duplicate()
	texts["mappe.prova.nome"] = "La lampada assetata"
	texts["mappe.prova.motto"] = "La luce beve olio: più arriva lontano e più la notte avanza, più ne beve."
	texts["mappe.prova.regola.1"] = "A ogni round si paga la luce scelta. La Stretta è sempre gratis."
	data[&"testi"] = texts
	Db._data = data


func _win_challenges(done: Array) -> void:
	var profile := _main.store.profile()
	profile.mappe.done[MAP] = done
	_main.store.save_profile(profile)


## La pagina da sola, con i bordi del telefono.
func _page(done: Dictionary, run: Dictionary, first := &"", canvas := PHONE) -> void:
	_sent = []
	_screen = load("res://ui/maps.tscn").instantiate()
	_screen.profile = {mappe = {done = done, last = {seed = Maps.NO_SEED, fresh = []}}}
	_screen.run = run
	_screen.first_map = first
	_screen.map_requested.connect(func(id: StringName) -> void: _sent.append(id))
	_screen.continue_requested.connect(func() -> void: _sent.append("continue"))
	_open_viewport(canvas)
	var box := MarginContainer.new()
	box.size = canvas
	Play.set_margins(box, PHONE_MARGINS)
	_viewport.add_child(box)
	box.add_child(_screen)
	await _settle()


func _text(node: String) -> String:
	return _screen.get_node(node).text


func _tag(id: StringName) -> String:
	return _screen.entries[id].get_node("%Tag").text


func _marks(row: Node) -> Array:
	return row.get_children().map(func(mark: MapsScreen.Mark) -> bool: return mark.done)


func _buttons() -> Array:
	return _screen.get_node("%Buttons").find_children("*", "Button", true, false) \
			.filter(func(button: Button) -> bool: return button.is_visible_in_tree()) \
			.map(func(button: Button) -> String: return String(button.name))


func _press_entry(id: StringName) -> void:
	_screen.entries[id].get_node("%Tap").pressed.emit()
	await _settle()


## Dall'elenco, nell'app intera.
func _open_map(id := MAP) -> void:
	await _tap_on(_main.screen.entries[id].get_node("%Tap"))


func _choose_team() -> void:
	for id in TEAM:
		await _tap_on(_main.screen.tiles[id])
	await _tap_on(_main.screen.get_node("%Confirm"))


## Dal menu alla prova in corso di quella mappa.
func _resume_map(id: StringName) -> void:
	await _tap_on(_main.screen.get_node("%Maps"))
	await _open_map(id)
	await _tap_on(_main.screen.get_node("%Continue"))


func _touch_ship(index: int) -> void:
	_tap(_main.screen.pictures[index].get_global_rect().get_center())


func _to_map_preparation(id := MAP) -> void:
	await _tap_on(_main.screen.get_node("%Maps"))
	await _open_map(id)
	await _tap_on(_main.screen.get_node("%Start"))
	await _choose_team()
	await _choose_card()
