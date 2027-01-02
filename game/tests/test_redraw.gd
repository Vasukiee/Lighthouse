extends TestCase
## Cambiare le carte proposte, una volta per partita. Spec dei ritocchi 0.6.1, regola 3.

const TRIO: Array[StringName] = [&"cerusico", &"becchino", &"guardiano"]
## Ricavate prima che le carte si potessero cambiare: [seme, notte, le proposte di tutta la partita]. A ogni scelta si
## prende la carta numero seme % 3.
const FIRST_OFFERS: Array = [
	[1, 0, [&"ricucire", &"terra_di_sutura", &"debito", &"fossa_comune", &"fossa_luminosa", &"notte_corta",
			&"turno_di_notte", &"luce_pulita", &"voci_nella_nebbia"]],
	[1, 1, [&"fame_di_terra", &"doppia_pala", &"occhi_chiusi"]],
	[1, 3, [&"sguardo_lungo", &"epitaffio", &"debito", &"fossa_comune", &"nome_sulla_lapide", &"olio_nero"]],
	[2, 0, [&"mano_ferma", &"terra_di_sutura", &"voci_nella_nebbia", &"fossa_comune", &"fossa_luminosa", &"debito",
			&"cristallo", &"luce_pulita", &"notte_corta"]],
	[2, 1, [&"fossa_comune", &"doppia_pala", &"occhi_chiusi"]],
	[2, 3, [&"presagio", &"epitaffio", &"voci_nella_nebbia", &"fossa_comune", &"nome_sulla_lapide", &"occhi_chiusi"]],
	[3, 0, [&"mano_ferma", &"terra_di_sutura", &"notte_corta", &"fame_di_terra", &"ossa_e_filo", &"occhi_chiusi",
			&"cristallo", &"luce_pulita", &"olio_nero"]],
	[3, 1, [&"fossa_comune", &"doppia_pala", &"vetro_incrinato"]],
	[3, 3, [&"presagio", &"epitaffio", &"notte_corta", &"fame_di_terra", &"nome_sulla_lapide", &"olio_nero"]],
]


## Le prime tre restano quelle di sempre, a parità di seme.
func test_first_offers_are_the_same() -> void:
	for case: Array in FIRST_OFFERS:
		var s := _run(case[0], case[1], TRIO if case[1] == 0 else Nights.teams(case[1])[-1])
		var offers: Array = []
		for block in Nights.places(case[1]):
			s.round = 1 + 5 * block
			offers.append_array(Deck.offer(s))
			Deck.take(s, s.offered[case[0] % 3])
		eq(offers, case[2], "seme %d, notte %d" % [case[0], case[1]])


## Tutte le squadre della partita libera e delle notti 1-6 (alle altre pensa test_night_offers), a ogni scelta: con il cambio usato in una sola, e per
## controllo in tutte. Prendendo la prima carta, la seconda o la terza. In quattro parti: sono tante squadre.
func test_every_team_at_every_choice() -> void:
	_check_every_team(0)


func test_every_team_at_every_choice_2() -> void:
	_check_every_team(1)


func test_every_team_at_every_choice_3() -> void:
	_check_every_team(2)


func test_every_team_at_every_choice_4() -> void:
	_check_every_team(3)


func _check_every_team(part: int) -> void:
	for night in 7:
		for team: Array[StringName] in Nights.teams(night):
			for number in range(part, 12, 4):
				for at in range(-1, Nights.places(night)):
					for pick in 3:
						_go_through(_run(number, night, team), at, pick)


## `at`: la scelta in cui si cambia, -1 per tutte.
func _go_through(s: RunState, at: int, pick: int) -> void:
	for block in Nights.places(s.night):
		s.round = 1 + 5 * block
		var label := "seme %d, notte %d, %s, scelta %d, cambio %d, presa %d" % [s.seed, s.night, s.char_order, block, at, pick]
		var before := Deck.offer(s).duplicate()
		_check_offer(s, label)
		if at == -1:
			s.redrawn = false
		if at in [-1, block]:
			var seen := s.seen_cards.duplicate()
			ok(Deck.can_redraw(s), label)
			ok(Deck.redraw(s), label)
			_check_offer(s, label + ", cambiate")
			eq(s.seen_cards, seen, label + ": quelle tolte possono tornare")
			for i in 3:
				var others := _others(s, before, before[i])
				# Resta solo se tutte le altre del suo tipo sono finite, o già in un altro posto.
				ok(s.offered[i] not in before or s.offered[i] == before[i] and others.all(
						func(id: StringName) -> bool: return id in s.offered), "%s: %s, prima %s" % [label, s.offered, before])
		ok(not Deck.can_redraw(s) or not s.redrawn, label)
		Deck.take(s, s.offered[pick])
		eq(s.seen_cards.size(), 3 * (block + 1), label)


## Le carte che potevano uscire al posto di `id`.
func _others(s: RunState, before: Array[StringName], id: StringName) -> Array:
	return Db.ids(&"carte").filter(func(other: StringName) -> bool:
		var card := Db.card(other)
		return card.tipo == Db.card(id).tipo and other not in before and other not in s.seen_cards \
				and (card.di.is_empty() or s.active() in card.di) \
				and card.di.all(func(hero: StringName) -> bool: return hero in s.char_order) \
				and not (other == &"occhi_chiusi" and s.night == 6) \
				and not (other == &"voci_nella_nebbia" and s.char_order.size() == 1) \
				and not (other == &"prima_del_raggio" and &"guardiano" not in s.heroes_left()))


func _check_offer(s: RunState, label: String) -> void:
	var second := &"personaggio" if s.char_order.size() == 1 else &"sincronia"
	eq(s.offered.map(func(id: StringName) -> StringName: return Db.card(id).tipo), [&"personaggio", second, &"patto"], label)
	for id in s.offered:
		var card := Db.card(id)
		ok(s.offered.count(id) == 1 and id not in s.seen_cards, "%s: %s ripetuta" % [label, id])
		ok(card.di.is_empty() or s.active() in card.di, "%s: %s non è di chi entra" % [label, id])
		ok(card.di.all(func(hero: StringName) -> bool: return hero in s.char_order), "%s: %s" % [label, id])
		ok(not (id == &"occhi_chiusi" and s.night == 6), label)
		ok(not (id == &"voci_nella_nebbia" and s.char_order.size() == 1), label)
		ok(not (id == &"prima_del_raggio" and &"guardiano" not in s.heroes_left()), label)


## Da solo un eroe ha tre carte, e due si sono già viste: arriva la terza, e la seconda resta.
func test_alone_one_card_stays() -> void:
	for night: int in [1, 4]:
		for number in 30:
			var s := _run(number, night, Nights.teams(night)[0])
			var before := Deck.offer(s).duplicate()
			ok(Deck.redraw(s))
			ok(s.offered[0] not in before and s.offered[2] not in before)
			eq(s.offered[1], before[1])


## Le nuove escono a caso, ma con lo stesso seme e allo stesso round sono sempre le stesse.
func test_new_cards_are_random_but_repeatable() -> void:
	var found := {}
	for number in 200:
		var both: Array = []
		for i in 2:
			var s := _run(number, 0, TRIO)
			Deck.offer(s)
			Deck.redraw(s)
			both.append(s.offered)
			for id in s.offered:
				found[id] = true
		eq(both[0], both[1])
	# Le 3 del primo eroe, le 4 delle sue due coppie e i 6 patti.
	eq(found.size(), 13)


## Se nessuna può cambiare non succede nulla e il cambio resta; basta che ne cambi una.
func test_nothing_to_change() -> void:
	var s := _run(3, 0, TRIO)
	Deck.offer(s)
	for id in Db.ids(&"carte"):
		if id not in s.offered:
			s.seen_cards.append(id)
	var before := s.to_dict()
	eq([Deck.can_redraw(s), Deck.redraw(s)], [false, false])
	eq(s.to_dict(), before)
	s.seen_cards.erase(&"debito" if s.offered[2] != &"debito" else &"olio_nero")
	var kept := s.offered.slice(0, 2)
	eq([Deck.can_redraw(s), Deck.redraw(s)], [true, true])
	eq(s.offered.slice(0, 2), kept)
	ok(s.offered[2] != before[&"offered"][2])


# --- Le azioni e i salvataggi ---

func test_only_while_choosing_and_only_once() -> void:
	var c := RunController.new()
	eq(c.redraw_cards(), false, "senza partita")
	c.start(4)
	eq(c.redraw_cards(), false, "la squadra")
	c.choose_order(TRIO)
	var before := c.state.offered.duplicate()
	var changes := [0]
	var note := func() -> void: changes[0] += 1
	c.changed.connect(note)
	eq(c.redraw_cards(), true)
	c.changed.disconnect(note)
	eq([c.state.phase, c.state.redrawn, changes[0]], [&"card", true, 1])
	var after := c.state.offered.duplicate()
	eq(after.any(func(id: StringName) -> bool: return id in before), false, str([before, after]))
	eq(c.redraw_cards(), false, "un secondo tocco")
	eq(c.state.offered, after)
	eq(c.choose_card(before[0]), false, "quelle tolte non si possono più prendere")
	eq(c.choose_card(after[0]), true)
	eq(c.redraw_cards(), false, "in preparazione")
	_win_block(c)
	eq([c.state.phase, c.redraw_cards()], [&"card", false], "nemmeno con l'eroe dopo")
	c.start(4)
	c.choose_order(TRIO)
	eq([c.state.offered, c.redraw_cards()], [before, true], "un'altra partita lo ridà")


## Non usato all'inizio, resta per l'eroe dopo.
func test_it_waits_for_a_later_choice() -> void:
	var c := RunController.new(SaveStore.new(temp_dir()))
	c.start(4)
	c.choose_order(TRIO)
	c.choose_card(c.state.offered[0])
	_win_block(c)
	var before := c.state.offered.duplicate()
	eq(c.redraw_cards(), true)
	ok(c.state.offered != before)


## L'app chiusa subito dopo: le carte sono quelle nuove, e non si cambiano ancora. Chiusa prima, uscirebbero uguali.
func test_closing_the_app() -> void:
	for night: int in [0, 1, 2]:
		var store := SaveStore.new(temp_dir())
		var c := RunController.new(store)
		c.start(9, night)
		if c.state.phase == &"order":
			c.choose_order(Nights.teams(night).filter(func(team: Array) -> bool: return not team.any(Db.is_late))[-1])
		var early := RunController.new(SaveStore.new(temp_dir()))
		eq(early.resume(night != 0), true)
		eq(c.redraw_cards(), true)
		var again := RunController.new(SaveStore.new(temp_dir()))
		eq(again.resume(night != 0), true, store.last_error)
		eq(again.state.to_dict(), c.state.to_dict())
		eq(again.redraw_cards(), false)
		eq(early.redraw_cards(), true)
		eq(early.state.offered, c.state.offered, "le stesse di chi non ha chiuso")


## Le partite della 0.5.1 e della 0.6 non hanno il segno: possono ancora cambiare.
func test_older_runs_still_have_it() -> void:
	for night: int in [0, 3]:
		var store := SaveStore.new(temp_dir())
		var c := RunController.new(store)
		c.start(9, night)
		c.choose_order(Nights.teams(night)[0])
		var old := c.state.to_dict()
		old.erase(&"redrawn")
		store.save_run(old)
		c = RunController.new(SaveStore.new(temp_dir()))
		eq(c.resume(night != 0), true)
		eq([c.state.redrawn, c.redraw_cards()], [false, true])
	for name: String in ["carta", "0.5.1_preparazione", "0.5.1_combattimento"]:
		FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE) \
				.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/versione_2_%s.dat" % name))
		var c := RunController.new(SaveStore.new(temp_dir()))
		eq(c.resume(), true, name)
		eq([c.state.redrawn, c.redraw_cards()], [false, name == "carta"], name)


func test_impossible_values() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4)
	var ordering := c.state.to_dict()
	c.choose_order(TRIO)
	var choosing := c.state.to_dict()
	for case: Array in [[ordering, false, true], [ordering, true, false], [choosing, true, true], [choosing, 1, false],
			[choosing, null, false]]:
		var data: Dictionary = case[0].duplicate(true)
		data[&"redrawn"] = case[1]
		store.save_run(data)
		eq(not store.load_run().is_empty(), case[2], "%s: %s" % [data.phase, case[1]])


# --- Attrezzi ---

@warning_ignore("shadowed_global_identifier")
func _run(seed: int, night: int, team: Array[StringName]) -> RunState:
	var s := RunState.new_run(seed, night)
	s.char_order = team.duplicate()
	return s


## Vince d'ufficio i round di chi combatte, fino all'eroe dopo.
func _win_block(c: RunController) -> void:
	while c.state.phase == &"prep":
		if not c.state.offered_artifacts.is_empty():
			c.choose_artifact(&"")
		c.ignite()
		c.combat.finished = true
		c.combat.won = true
		c.finish_combat()
