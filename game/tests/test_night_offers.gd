extends NightsCase
## Le carte e gli artefatti nelle notti 7-30: sempre tre proposte, e mai una che la regola della notte rende inutile.

const SEEDS := 3
## Dove le squadre sono poche servono più semi, perché esca tutto.
const RUNS := 40


## Ogni notte, ogni squadra, a ogni scelta: con il cambio mai usato, usato in una sola o, per controllo, in tutte.
func test_always_three_useful_cards() -> void:
	for night in range(FIRST, LAST + 1):
		var shown := {}
		var teams := Nights.teams(night)
		for team: Array[StringName] in teams:
			@warning_ignore("integer_division")
			for number in maxi(SEEDS, RUNS / teams.size()):
				for at in range(-1, Nights.places(night) + 1):
					_go_through(night, team, number, at, shown)
		# Tutto il resto esce ancora: non si è tolto più di quanto serve.
		for id in Db.ids(&"carte"):
			var in_night := teams.any(func(team: Array[StringName]) -> bool:
				return Db.card(id).di.all(func(hero: StringName) -> bool: return hero in team))
			eq(id in shown, in_night and not _is_never_offered(night, id), "notte %d: %s" % [night, id])


## `at`: la scelta in cui si cambia, -1 per tutte.
func _go_through(night: int, team: Array[StringName], number: int, at: int, shown: Dictionary) -> void:
	var s := RunState.new_run(number, night)
	s.char_order = team.duplicate()
	for block in Nights.places(night):
		s.round = 1 + 5 * block
		var label := "seme %d, notte %d, %s, scelta %d, cambio %d" % [number, night, team, block, at]
		Deck.offer(s)
		_check_offer(s, block, label, shown)
		if at == -1:
			s.redrawn = false
		if at in [-1, block]:
			var before := s.offered.duplicate()
			var types := _types(s)
			# La sola volta che non c'è niente da cambiare: a luce stretta, senza patti, le tre proposte sono tutte quelle rimaste.
			var nothing_left := night == 20 and block == 1
			eq([Deck.can_redraw(s), Deck.redraw(s)], [not nothing_left, not nothing_left], label)
			eq(s.offered == before, nothing_left, label)
			eq(_types(s), types, label + ": il cambio segue la stessa forma")
			_check_offer(s, block, label + ", cambiate", shown)
		Deck.take(s, s.offered[(number + block) % 3])


func _check_offer(s: RunState, block: int, label: String, shown: Dictionary) -> void:
	eq(s.offered.size(), 3, label)
	var types := _types(s)
	eq(types[0], &"personaggio", label)
	eq(types[1], &"personaggio" if s.char_order.size() == 1 else &"sincronia", label)
	eq(types[2], &"personaggio" if Nights.rule(s.night, &"senza_patti") else &"patto", label)
	for id in s.offered:
		shown[id] = true
		var card := Db.card(id)
		ok(s.offered.count(id) == 1 and id not in s.seen_cards, "%s: %s ripetuta" % [label, id])
		ok(card.di.is_empty() or s.active() in card.di, "%s: %s non è di chi entra" % [label, id])
		ok(card.di.all(func(hero: StringName) -> bool: return hero in s.char_order), "%s: %s" % [label, id])
		ok(not _is_useless(s, block, id), "%s: %s è inutile" % [label, id])


## La tabella di ciò che non si propone, scritta notte per notte.
func _is_never_offered(night: int, id: StringName) -> bool:
	if Db.card(id).tipo == &"patto" and Nights.rule(night, &"senza_patti"):
		return true
	# I premi delle mappe nella campagna non escono mai.
	if id in Maps.prizes():
		return true
	return id in {
		10: [&"voci_nella_nebbia"], 13: [&"occhi_chiusi"], 18: [&"voci_nella_nebbia"], 20: [&"fame_di_terra", &"ricucire"],
		24: [&"occhi_chiusi"], 27: [&"ricucire"], 29: [&"occhi_chiusi"],
	}.get(night, [])


## Lo stesso, più ciò che dipende da chi combatte e quando.
func _is_useless(s: RunState, block: int, id: StringName) -> bool:
	if _is_never_offered(s.night, id):
		return true
	var veggente_is_gone := s.night in [20, 27] and &"veggente" in s.char_order.slice(0, block)
	return veggente_is_gone and id in [&"epitaffio", &"nome_sulla_lapide", &"diagnosi"]


# --- Inutili davvero ---

## Con la sola Media nella notte 12. Le carte tolte non cambierebbero niente, provate in un round intero: stessi eventi con e senza. Le altre sì.
func test_the_missing_cards_would_do_nothing() -> void:
	Db.override("notti.12.regole.luce_fissa", ["media"])
	# [notte, squadra, round, carta, se cambia qualcosa]
	for case: Array in [
		[20, [&"becchino", &"cerusico"], 4, &"fame_di_terra", false], [20, [&"becchino", &"cerusico"], 9, &"ricucire", false],
		[27, [&"cerusico", &"becchino", &"guardiano"], 4, &"ricucire", false],
		[12, [&"veggente", &"becchino"], 9, &"epitaffio", false], [12, [&"veggente", &"becchino"], 9, &"nome_sulla_lapide", false],
		[27, [&"veggente", &"cerusico", &"becchino"], 9, &"diagnosi", false],
		[12, [&"becchino", &"veggente"], 9, &"epitaffio", true], [12, [&"becchino", &"veggente"], 9, &"nome_sulla_lapide", true],
		[27, [&"cerusico", &"veggente", &"becchino"], 9, &"diagnosi", true],
		[12, [&"becchino", &"veggente"], 4, &"fame_di_terra", true], [12, [&"guardiano", &"becchino"], 4, &"turno_di_notte", true],
		[20, [&"becchino", &"cerusico"], 9, &"terra_di_sutura", true], [20, [&"becchino", &"cerusico"], 9, &"ossa_e_filo", true],
	]:
		var both: Array = [_fight(case[0], case[1], case[2], &""), _fight(case[0], case[1], case[2], case[3])]
		eq(both[0] != both[1], case[4], str(case))
	Db.reset()


## Voci nella nebbia, dopo la Veggente e con la sola Media, toglie danno e non dà niente: nessuna passiva è accesa.
## Prima invece esce, anche se adesso non aiuta nessuno: basta che qualcuno aiuti dopo.
func test_voices_would_only_cost() -> void:
	Db.override("notti.12.regole.luce_fissa", ["media"])
	# [squadra, round, se adesso qualcuno aiuta, se la carta può uscire]
	for case: Array in [
		[[&"veggente", &"becchino"], 6, false, false], [[&"becchino", &"veggente"], 6, true, true],
		[[&"veggente", &"becchino"], 1, true, true], [[&"becchino", &"veggente"], 1, false, true],
	]:
		var s := _in_prep(12, case[1], case[0]).state
		var helped: bool = s.supports().any(func(id: StringName) -> bool: return Abilities.is_passive_on(s, id))
		eq(helped, case[2], str(case))
		var found := false
		for number in 40:
			found = found or &"voci_nella_nebbia" in Deck.offer(_in_prep(12, case[1], case[0], null, number).state)
		eq(found, case[3], str(case))
	Db.reset()


func _fight(night: int, team: Array, number: int, card: StringName) -> String:
	var c := _in_prep(night, number, team)
	var s := c.state
	if card != &"":
		if Db.card(card).tipo == &"personaggio":
			s.char_card = card
		else:
			s.cards.append(card)
	s.hp = 100.0
	s.upgrades[&"mura"] = 5
	c.ignite()
	while not c.combat.finished:
		c.combat.step()
	var lines := PackedStringArray()
	for event in c.combat.events:
		event.erase("enemy")
		lines.append(str(event))
	lines.append(str([s.hp, s.growth, s.oil]))
	return "\n".join(lines)


# --- Gli artefatti ---

## Sempre due, tranne nelle notti che non ne hanno. Con la sola Stretta la Lanterna non ha altre fasce da accendere.
func test_artifacts() -> void:
	for night in range(FIRST, LAST + 1):
		var shown := {}
		for team: Array[StringName] in Nights.teams(night):
			for number in 8:
				var s := RunState.new_run(number, night)
				s.char_order = team.duplicate()
				for i in s.total_rounds():
					s.round = i + 1
					Artifacts.offer(s)
					eq(s.offered_artifacts.size(), 2 if s.round in [3, 8, 13] else 0, "notte %d, round %d" % [night, s.round])
					for id in s.offered_artifacts:
						shown[id] = true
						ok(id not in Maps.prizes(), "notte %d: %s" % [night, id])
					if number % 2 == 0:
						Artifacts.take(s, s.offered_artifacts[0] if not s.offered_artifacts.is_empty() else &"")
					else:
						Artifacts.take(s, &"")
		# I premi delle mappe nella campagna non escono mai.
		eq(Db.ids(&"artefatti").filter(func(id: StringName) -> bool: return id not in shown and id not in Maps.prizes()),
				{10: [&"conchiglia"], 18: [&"conchiglia"], 20: [&"lanterna_rossa"]}.get(night, []), "notte %d" % night)


## La Lanterna non serve nemmeno quando le fasce di chi combatte sono già tutte quelle accese, e dopo di lui non c'è
## nessuno. La Conchiglia vuole una passiva che si ripete, in una fascia che si può accendere.
func test_artifacts_for_who_is_left() -> void:
	Db.override("notti.12.regole.luce_fissa", ["media"])
	# [notte, squadra, round, la carta di chi combatte, l'artefatto, se può uscire]
	for case: Array in [
		[12, [&"veggente", &"becchino"], 8, &"fame_di_terra", &"lanterna_rossa", false],
		[12, [&"veggente", &"becchino"], 8, &"doppia_pala", &"lanterna_rossa", true],
		[12, [&"becchino", &"veggente"], 3, &"fame_di_terra", &"lanterna_rossa", true],
		[12, [&"becchino", &"guardiano"], 8, &"stoppino_corto", &"lanterna_rossa", false],
		[8, [&"veggente", &"guardiano", &"becchino"], 13, &"fame_di_terra", &"lanterna_rossa", true],
		[27, [&"veggente", &"guardiano", &"becchino"], 13, &"fame_di_terra", &"lanterna_rossa", false],
		[20, [&"cerusico", &"becchino"], 3, &"", &"conchiglia", true],
		[20, [&"becchino", &"cerusico"], 3, &"", &"conchiglia", false],
	]:
		var found := false
		for number in 40:
			var s := _in_prep(case[0], case[2], case[1], null, number).state
			s.char_card = case[3]
			Artifacts.offer(s)
			eq(s.offered_artifacts.size(), 2, str(case))
			found = found or case[4] in s.offered_artifacts
		eq(found, case[5], str(case))
	Db.reset()


## Il Guardiano aiuta solo sul Bordo: se la notte non lo accendesse la sua Risacca non si ripeterebbe mai.
func test_conchiglia_needs_the_light() -> void:
	Db.override("notti.12.regole.luce_fissa", ["stretta"])
	for case: Array in [[[&"becchino", &"guardiano"], false], [[&"guardiano", &"becchino"], true]]:
		var found := false
		for number in 40:
			var s := _in_prep(12, 3, case[0], null, number).state
			Artifacts.offer(s)
			found = found or &"conchiglia" in s.offered_artifacts
		eq(found, case[1], str(case))
