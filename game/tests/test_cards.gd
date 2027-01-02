extends TestCase
## I valori attesi sono quelli della spec, sezione 7.
## Gli effetti di fine round si provano con le fasi della partita.

const TICK := Combat.TICK
const HUGE_HP := 1e6
## Con luce Media, un punto fuori dalla fascia di ciascuno: lì niente bonus di fascia, che ha i suoi test.
## I combattimenti senza la carta, che valgono per tutte: [eroe, squadra, round] → come sono finiti.
var _without := {}

const AWAY := {&"becchino": 5.0, &"veggente": 4.0, &"guardiano": 4.0}


func test_offer() -> void:
	for number in 500:
		var s := RunState.new_run(number)
		s.char_order = RunState.shuffled(Db.ids(&"personaggi"), s.rng("test")).slice(0, 3)
		var seen: Array[StringName] = []
		for block in 3:
			s.round = 1 + 5 * block
			var offered := Deck.offer(s)
			eq(offered, Deck.offer(s), "stesso stato, stesse carte")
			eq(offered.map(func(id: StringName) -> StringName: return Db.card(id).tipo),
					[&"personaggio", &"sincronia", &"patto"], "seme %d" % number)
			if offered.size() != 3:
				return
			eq(Db.card(offered[0]).di, [s.active()], "seme %d" % number)
			ok(s.active() in Db.card(offered[1]).di, "seme %d: sincronia di altri" % number)
			for id in offered:
				ok(id not in seen, "seme %d: %s ripetuta" % [number, id])
				ok(Db.card(id).di.all(func(hero: StringName) -> bool: return hero in s.char_order),
						"seme %d: %s è di chi non c'è" % [number, id])
			seen.append_array(offered)
			Deck.take(s, offered[number % 3])
			eq(s.seen_cards, seen)


func test_offer_reaches_every_card() -> void:
	var seen := {}
	for number in 200:
		var s := RunState.new_run(number)
		s.char_order = RunState.shuffled(Db.ids(&"personaggi"), s.rng("test")).slice(0, 3)
		for id in Deck.offer(s):
			seen[id] = true
	eq(seen.size(), 54)


func test_take() -> void:
	var s := _state(&"becchino", 1)
	s.offered.assign([&"doppia_pala", &"epitaffio", &"olio_nero"])
	eq(Deck.take(s, &"doppia_pala"), true)
	eq(s.char_card, &"doppia_pala")
	eq(s.cards, [])
	eq(s.seen_cards, [&"doppia_pala", &"epitaffio", &"olio_nero"])
	eq(s.offered, [])
	s.round = 6
	s.offered.assign([&"presagio", &"faro_puntato", &"notte_corta"])
	Deck.take(s, &"faro_puntato")
	eq(s.char_card, &"", "la carta di chi esce non vale più")
	eq(s.cards, [&"faro_puntato"])
	eq(s.seen_cards.size(), 6)
	eq(s.stats.cards_taken, [&"doppia_pala", &"faro_puntato"])
	eq(s.oil, 20)
	eq(s.debt_rounds, 0)
	near(s.hp, 70.0)


func test_take_needs_an_offer() -> void:
	var s := _state(&"becchino", 1)
	for offered: Array in [[], [&"doppia_pala", &"epitaffio", &"olio_nero"]]:
		s.offered.assign(offered)
		var before := s.to_dict()
		eq(Deck.take(s, &"debito"), false, str(offered))
		eq(s.to_dict(), before, "nessun effetto")


func test_debito() -> void:
	var s := _state(&"becchino", 1)
	_take(s, &"debito")
	eq(s.oil, 220)
	eq(s.debt_rounds, 2)


func test_vetro_incrinato() -> void:
	for case: Array in [[140.0, 98.0], [50.0, 50.0]]:
		var s := _state(&"becchino", 1)
		s.upgrades[&"mura"] = 2
		s.hp = case[0]
		_take(s, &"vetro_incrinato")
		near(s.max_hp(), 98.0)
		near(s.hp, case[1])
	for case: Array in [[&"becchino", 1.4375], [&"veggente", 2.3], [&"guardiano", 1.15]]:
		var c := _combat(case[0], [&"vetro_incrinato"])
		near(c.attacks.attack_rate(), case[1])
	near(_hits(_with_dummy(&"becchino", [&"vetro_incrinato"]), 60.0).size(), 87, 0.0)


func test_doppia_pala() -> void:
	var c := _combat(&"becchino", [&"doppia_pala"])
	_dummy(c, 5.5)
	var second := _dummy(c, 5.0, PI)
	var first := _dummy(c, 4.5, 1.0)
	var hits := _hits(c, TICK)
	eq(_uids(hits), [first.uid, second.uid])
	var hero := Db.character(&"becchino")
	var share: float = Db.card(&"doppia_pala").quota_danno
	near(hits[0].amount, hero.danno)
	near(hits[1].amount, hero.danno * share)
	c.damage(first, 2.0 * HUGE_HP, &"becchino")
	c.state.growth[&"becchino"] = 1.0
	hits = _hits(c, 0.8)
	var grown: float = hero.danno * (1.0 + hero.crescita.bonus_danno)
	near(hits[0].amount, grown)
	near(hits[1].amount, grown * share, 0.001, "una quota del colpo intero")
	eq(_hits(_with_dummy(&"becchino", [&"doppia_pala"]), TICK).size(), 1, "un solo nemico")


func test_fame_di_terra() -> void:
	var c := _combat(&"becchino", [&"fame_di_terra"])
	var gain: float = Db.character(&"becchino").crescita.per_morte * Bands.strength(&"media")
	# Dove muore, e quante morti utili fin lì.
	for case: Array in [[6.0, 1], [6.1, 1], [2.0, 2], [4.5, 3]]:
		_kill(c, _dummy(c, case[0]))
		near(c.state.growth[&"becchino"], case[1] * gain, 0.0001, "a %s m" % case[0])


func test_fossa_comune() -> void:
	var c := _combat(&"becchino", [&"fossa_comune"])
	var boss := _walker(c, 3.0, &"palombaro")
	var others: Array[Enemy] = []
	for i in 6:
		others.append(_walker(c, 3.5 + 0.1 * i))
	c.step()
	near(boss.stun_t, 2.0, 0.001, "boss")
	for i in 5:
		near(others[i].stun_t, 4.0)
	eq(others[5].stun_t, 0.0, "solo 6 in tutto")


func test_terzo_occhio() -> void:
	# Secondi sul primo bersaglio → colpo sul secondo, colpo sul terzo cambiato subito dopo.
	_stop_veggente_growth()
	var hero := Db.character(&"veggente")
	var step: float = hero.abilita.per_colpo
	var kept: float = Db.card(&"terzo_occhio").quota_mantenuta
	# Tre colpi, poi quanti ne bastano per il massimo.
	var first_kept: Array[float] = [kept * 3.0 * step, kept * hero.abilita.bonus_max]
	for case: Array in [[1.2, first_kept[0], kept * (first_kept[0] + step)],
			[10.0, first_kept[1], kept * (first_kept[1] + step)]]:
		var c := _combat(&"veggente", [&"terzo_occhio"])
		var first := _dummy(c, 5.0)
		_hits(c, case[0])
		_kill(c, first)
		var second := _dummy(c, 4.0)
		var hits := _hits(c, 0.5)
		eq(hits.size(), 1)
		near(hits[0].amount, hero.danno * (1.0 + case[1]), 0.001, "metà del bonus")
		eq(second.hits_in_row, 1, "i colpi di seguito ripartono")
		_kill(c, second)
		_dummy(c, 4.0)
		hits = _hits(c, 1.0)
		near(hits[0].amount, hero.danno * (1.0 + case[2]), 0.001, "metà della metà più un colpo")
		near(hits[1].amount, hero.danno * (1.0 + step + case[2]), 0.001, "poi risale")
	Db.reset()


func test_sguardo_lungo() -> void:
	var amounts := _amounts(_hits(_with_dummy(&"veggente", [&"sguardo_lungo"]), 5.0))
	var hero := Db.character(&"veggente")
	var step: float = hero.danno * Db.card(&"sguardo_lungo").per_colpo
	near(amounts[0], hero.danno)
	near(amounts[1], hero.danno + step)
	near(amounts[2], hero.danno + 2.0 * step)
	for i in [-2, -1]:
		near(amounts[i], hero.danno * (1.0 + hero.abilita.bonus_max), 0.001, "tetto")


func test_presagio() -> void:
	# Con luce Media il Centro non c'è: senza la carta la Veggente non ha una fascia sua.
	var hero := Db.character(&"veggente")
	var force := Bands.strength(&"media")
	for case: Array in [[[], 5.0, false], [[&"presagio"], 5.0, true], [[&"presagio"], 3.0, false]]:
		var c := _combat(&"veggente", case[0])
		_dummy(c, case[1])
		near(c.attacks.attack_rate(), hero.colpi_s, 0.001, "non attacca più in fretta")
		var bonus: float = Db.rules().fasce.bonus_danno * force if case[2] else 0.0
		near(_hits(c, TICK)[0].amount, hero.danno * (1.0 + bonus), 0.001, str(case))
		_hits(c, 0.5)
		near(c.state.growth[&"veggente"], hero.crescita.per_colpo * force if case[2] else 0.0, 0.0001, str(case))


func test_cristallo() -> void:
	for case: Array in [[0.0, 6], [1.0, 8]]:
		var c := _combat(&"guardiano", [&"cristallo"])
		c.state.growth[&"guardiano"] = case[0]
		for i in 9:
			_dummy(c, 2.0 + 0.4 * i)
		eq(_hits(c, TICK).size(), case[1], "crescita %s" % case[0])


func test_stoppino() -> void:
	var hero := Db.character(&"guardiano")
	for mode in Db.LIGHT_MODES:
		for with_card: bool in [false, true]:
			var c := _combat(&"guardiano", [&"stoppino_corto"] if with_card else [], 1, mode)
			var e := _dummy(c, 2.0)
			var force := Bands.strength(mode) if with_card else 0.0
			near(_hits(c, TICK)[0].amount, hero.danno * (1.0 + Db.rules().fasce.bonus_danno * force), 0.001, mode)
			_kill(c, e)
			near(c.state.growth[&"guardiano"], hero.crescita.per_morte * force, 0.0001, mode)


func test_epitaffio() -> void:
	# Il Marchio c'è solo con la luce Larga.
	var damage: int = Db.card(&"epitaffio").danno
	var c := _combat(&"becchino", [&"epitaffio"], 1, &"larga")
	c.state.growth[&"becchino"] = 1.0
	var first := _marked(c, 4.0)
	# Stessa distanza dal faro, ma a più di 2 m da chi esplode.
	var aside := _dummy(c, 4.0, 0.6)
	var inside := _dummy(c, 5.9)
	var outside := _dummy(c, 6.1)
	var crab := _dummy(c, 3.0, 0.0, &"granchio")
	inside.marked = true
	_kill(c, first)
	near(HUGE_HP - inside.hp, damage, 0.001, "nessun bonus")
	near(HUGE_HP - outside.hp, 0.0)
	near(HUGE_HP - aside.hp, 0.0, 0.001, "di lato")
	near(HUGE_HP - crab.hp, damage - Db.enemy(&"granchio").corazza, 0.001, "la corazza vale")
	eq(_events(c, &"explosion").size(), 1)
	_kill(c, _dummy(c, 4.0))
	eq(_events(c, &"explosion").size(), 1, "senza Marchio")


func test_epitaffio_chain() -> void:
	var damage: int = Db.card(&"epitaffio").danno
	var c := _combat(&"becchino", [&"epitaffio"], 1, &"larga")
	var line: Array[Enemy] = []
	for i in 3:
		line.append(_marked(c, 2.0 + 1.5 * i))
		line[i].hp = damage
	var last := _dummy(c, 6.5)
	_kill(c, line[0])
	eq(c.enemies.size(), 1)
	near(HUGE_HP - last.hp, damage)
	eq(_events(c, &"explosion").size(), 3)
	eq(c.state.stats.kill_times[1].size(), 3)


func test_epitaffio_before_split() -> void:
	var c := _combat(&"becchino", [&"epitaffio"], 1, &"larga")
	var parent := c.spawn(&"grappolo", 0.0, 4.0)
	parent.marked = true
	_kill(c, parent)
	eq(c.enemies.size(), 3)
	for larva in c.enemies:
		near(larva.hp, larva.max_hp, 0.001, "le larve nascono dopo")


func test_epitaffio_with_veggente() -> void:
	for cards: Array in [[&"epitaffio"], [&"epitaffio", &"faro_puntato"]]:
		for case: Array in [[1.0, 0], [23.0, 1]]:
			var c := _combat(&"veggente", cards)
			# Il Marchio non vale mentre la Veggente è attiva.
			var e := _marked(c, 4.0)
			e.hp = case[0]
			var other := _dummy(c, 5.0)
			other.hp = 0.5
			_hits(c, 0.55, false)
			ok(e.hp <= 0.0)
			eq(_events(c, &"explosion").size(), case[1], "salute %s" % case[0])


func test_nome_sulla_lapide() -> void:
	var gain: float = Db.card(&"nome_sulla_lapide").barra
	for id: StringName in [&"becchino", &"veggente"]:
		for case: Array in [[4.0, true, gain], [4.1, true, 0.0], [7.0, true, 0.0], [4.0, false, 0.0]]:
			var c := _combat(id, [&"nome_sulla_lapide"], 1, &"larga")
			# Così le Anime non si confondono con la carta.
			Db.override("personaggi.becchino.crescita.per_morte", 0.0)
			var e := _dummy(c, case[0])
			if id == &"veggente":
				e.hits_in_row = 2 if case[1] else 1
			else:
				e.marked = case[1]
			_kill(c, e)
			var expected := {&"becchino": case[2], &"veggente": case[2], &"guardiano": 0.0}
			for who: StringName in expected:
				near(c.state.growth[who], expected[who], 0.0001, "%s attivo, %s, %s" % [id, who, case])
			Db.reset()
	var c := _combat(&"becchino", [&"nome_sulla_lapide"], 1, &"larga")
	c.state.growth[&"veggente"] = 1.0 - gain / 2.0
	_kill(c, _marked(c, 2.0))
	eq(c.state.growth[&"veggente"], 1.0, "barra piena")


func test_fossa_luminosa() -> void:
	var extra: float = Db.card(&"fossa_luminosa").danno_subito
	var c := _combat(&"guardiano", [&"fossa_luminosa"], 1, &"larga")
	near(c.attacks.vulnerability(_dummy(c, 5.0)), extra, 0.001, "bloccato")
	var held := _walker(c, 2.5)
	held.bands_entered.clear()
	var free := _walker(c, 7.5)
	c.step()
	near(c.attacks.vulnerability(held), extra, 0.001, "afferrato dalle Mani")
	near(c.attacks.vulnerability(free), 0.0, 0.001, "libero")
	c.state.upgrades[&"sale"] = 1
	c.step()
	near(c.attacks.vulnerability(free), extra, 0.001, "anche dal Sale")
	held.marked = true
	near(c.attacks.vulnerability(held), extra + Db.character(&"veggente").passiva.danno_subito, 0.001,
			"si somma al Marchio")
	c = _with_dummy(&"becchino", [&"fossa_luminosa"])
	near(_hits(c, TICK)[0].amount, Db.character(&"becchino").danno * (1.0 + extra))
	near(_with_dummy(&"veggente", [&"fossa_luminosa"]).attacks.vulnerability(c.enemies[0]), extra, 0.001, "anche con il terzo")
	near(_combat(&"veggente", [&"fossa_luminosa"], 1, &"stretta").attacks.vulnerability(c.enemies[0]), 0.0, 0.001,
			"con la Stretta il Guardiano non aiuta")


func test_ultimo_metro() -> void:
	# Rallenta solo nel Cuore. Con il terzo che combatte serve il Bordo acceso, dove aiuta il Guardiano.
	for case: Array in [
		[&"guardiano", &"stretta", 3.9, true], [&"guardiano", &"media", 3.9, true], [&"guardiano", &"larga", 3.9, true],
		[&"becchino", &"stretta", 3.9, true], [&"becchino", &"media", 4.1, false], [&"becchino", &"larga", 4.1, false],
		[&"veggente", &"stretta", 3.9, false], [&"veggente", &"media", 3.9, true], [&"veggente", &"larga", 4.1, false],
	]:
		var c := _combat(case[0], [&"ultimo_metro"], 1, case[1])
		var e := _walker(c, case[2])
		var slow: float = Db.card(&"ultimo_metro").rallentamento * Bands.strength(case[1]) if case[3] else 0.0
		near(_speed(c, e), e.data.velocita * (1.0 - slow), 0.001, str(case))


func test_faro_puntato() -> void:
	var c := _with_dummy(&"veggente", [&"faro_puntato"])
	var e := c.enemies[0]
	var hero := Db.character(&"veggente")
	var card := Db.card(&"faro_puntato")
	var step: float = hero.danno * hero.abilita.per_colpo
	var amounts := _amounts(_hits(c, 1.2))
	near(amounts[0], hero.danno)
	near(amounts[1], hero.danno + step * card.colpi_fissare)
	near(amounts[2], hero.danno + step * (card.colpi_fissare + 1))
	eq(e.hits_in_row, 3, "i colpi veri restano tre")
	# Esce e rientra: la serie ricomincia, il primo colpo è già stato dato.
	e.r = 9.0
	c.step()
	e.r = 5.0
	amounts = _amounts(_hits(c, 1.0))
	near(amounts[0], hero.danno)
	near(amounts[1], hero.danno + step, 0.001, "una volta sola per nemico")
	c = _combat(&"guardiano", [&"faro_puntato"], 5)
	_dummy(c, 2.0)
	_dummy(c, 3.0)
	amounts = _amounts(_hits(c, 1.05))
	eq(amounts.size(), 4)
	for i in 4:
		# Con Lama di luce per due in fila.
		hero = Db.character(&"guardiano")
		var bonus: float = c.state.level_bonus() + hero.abilita.per_nemico + (card.bonus_danno if i < 2 else 0.0)
		near(amounts[i], hero.danno * (1.0 + bonus), 0.001, "colpo %d" % i)


func test_occhio_nel_buio() -> void:
	for id: StringName in [&"veggente", &"guardiano", &"becchino"]:
		for case: Array in [[7.4, true], [7.6, false]]:
			var c := _combat(id, [&"occhio_nel_buio"])
			var e := _dummy(c, case[0])
			_hits(c, 1.0)
			eq(e.hp < HUGE_HP, case[1] and id != &"becchino", "%s a %s m" % [id, case[0]])
			eq(e.lit, false, "resta al buio")
	var c := _combat(&"guardiano", [&"occhio_nel_buio"])
	_dummy(c, 5.0, PI, &"falena")
	c.step()
	var e := _dummy(c, 7.2)
	_kill(c, c.spawn(&"larva", 0.0, 1.0))
	_hits(c, 1.0)
	near(e.hp, HUGE_HP, 0.001, "conta la luce effettiva")


## Con ciascuno dei suoi due che combatte, e con il terzo se la luce accende tutti e due: allora ha un effetto vero.
## Altrimenti il combattimento è lo stesso di chi non ha la carta. In otto parti: sono tanti combattimenti.
## Le carte del Cieco valgono su chi è nel buio, e in un combattimento intero con una certa luce può non capitare: basta che
## si vedano con una. Che valgano sempre lo dice test_cieco, una per una.
func test_every_synergy_works() -> void:
	_check_synergies(0)


func test_every_synergy_works_2() -> void:
	_check_synergies(1)


func test_every_synergy_works_3() -> void:
	_check_synergies(2)


func test_every_synergy_works_4() -> void:
	_check_synergies(3)


func test_every_synergy_works_5() -> void:
	_check_synergies(4)


func test_every_synergy_works_6() -> void:
	_check_synergies(5)


func test_every_synergy_works_7() -> void:
	_check_synergies(6)


func test_every_synergy_works_8() -> void:
	_check_synergies(7)


func _check_synergies(part: int) -> void:
	_without.clear()
	# I combattimenti di prova sono scelti con questo danno e questi nemici: con altri in qualcuno la carta non trova l'occasione.
	Db.override("personaggi.veggente.danno", 22)
	Db.override("regole.nemici.crescita_salute.libera", 0.09)
	Db.override("regole.mare.per_punto", 0.0)
	Db.override("regole.composizione.per_round.libera", 1.4)
	Db.override("personaggi.cerusico.danno", 20)
	Db.override("personaggi.pescatore.danno", 24)
	# Con il suo danno pieno uccide tutti nel buio, e le carte che valgono alla luce non trovano nessuno.
	Db.override("personaggi.cieco.danno", 14)
	# Sangue amaro serve solo contro i boss: uno fragile, e la carta vale dal primo colpo invece che da metà salute. E vale
	# di più, perché il boss muoia con un colpo in meno.
	Db.override("regole.boss.moltiplicatori_salute", [0.18, 0.18, 0.18])
	Db.override("carte.sangue_amaro.sotto_salute", 1.0)
	Db.override("carte.sangue_amaro.danno_subito", 0.6)
	var all := Db.ids(&"carte").filter(func(id: StringName) -> bool: return Db.card(id).tipo == &"sincronia")
	for card: StringName in all.filter(func(id: StringName) -> bool: return all.find(id) % 8 == part):
		var members: Array = Db.card(card).di
		var others := Db.ids(&"personaggi").filter(func(id: StringName) -> bool: return id not in members)
		for id: StringName in members:
			if Db.card(card).get("solo_con", id) != id:
				eq(_differences(id, card, members + [others[0]]), [false, false, false], "%s con %s attivo" % [card, id])
			elif {&"sepolti_al_buio": &"becchino", &"pesca_notturna": &"pescatore", &"notte_quieta": &"cerusico"}.get(card) != id:
				# Con i danni di questa prova i primi due nel buio non uccidono quasi nessuno: in partita circa uno su tre. E a
				# Notte quieta il faro serve ferito quando il round comincia, mentre qui è intero.
				ok(_differences(id, card, members + [others[0]]).has(true), "%s con %s attivo" % [card, id])
		for third: StringName in others:
			var s := _state(third, 14, members + [third])
			s.cards.append(card)
			var expected := Db.LIGHT_MODES.map(func(mode: StringName) -> bool:
				s.light_mode = mode
				return s.synergy_on(card))
			var seen := _differences(third, card, members + [third], expected)
			if &"cieco" not in members or "solo_con" in Db.card(card):
				eq(seen, expected, "%s con %s attivo" % [card, third])
				continue
			ok(seen.has(true), "%s con %s attivo" % [card, third])
			for i in seen.size():
				ok(expected[i] or not seen[i], "%s con %s attivo non deve valere" % [card, third])
	Db.reset()


## Per ogni luce, se con la carta uno dei combattimenti va in un altro modo. Gli ultimi round servono solo se in quelli di
## prima la carta non ha trovato l'occasione attesa.
func _differences(id: StringName, card: StringName, team: Array, expected := []) -> Array:
	var result := [false, false, false]
	for number: int in [13, 14, 15, 11, 12, 9, 8, 7, 6, 4, 10, 5, 3]:
		if number < 13 and (expected.is_empty() or result == expected):
			break
		var with_card := _outcomes(id, [card], team, number)
		var key := [id, team, number]
		if key not in _without:
			_without[key] = _outcomes(id, [], team, number)
		var without: Array = _without[key]
		for i in result.size():
			result[i] = result[i] or with_card[i] != without[i]
	return result


## Con il terzo che combatte la carta riempie le barre dei suoi due, non quella di chi combatte.
func test_nome_sulla_lapide_with_the_third() -> void:
	var gain: float = Db.card(&"nome_sulla_lapide").barra
	Db.override("personaggi.guardiano.crescita.per_morte", 0.0)
	var c := _combat(&"guardiano", [&"nome_sulla_lapide"], 11, &"larga")
	_kill(c, _marked(c, 4.0))
	eq(c.state.growth, {&"becchino": gain, &"veggente": gain, &"guardiano": 0.0, &"cerusico": 0.0, &"pescatore": 0.0, &"cieco": 0.0})
	Db.reset()
	for case: Array in [[&"becchino", false], [&"veggente", false], [&"guardiano", true]]:
		c = _combat(case[0], [&"nome_sulla_lapide"], 1, &"larga")
		eq(Abilities.is_bar_still(c.state, []), case[1], case[0])


## I limiti del gioco valgono anche quando le carte si aggiungono alle passive di chi aiuta.
func test_limits_with_the_third() -> void:
	var limits: Dictionary = Db.rules().limiti
	var c := _combat(&"guardiano", [&"fossa_luminosa", &"voci_nella_nebbia"], 11, &"larga")
	c.state.growth[&"veggente"] = 1.0
	near(c.attacks.vulnerability(_marked(c, 5.0)), limits.danno_subito)
	c = _combat(&"veggente", [&"ultimo_metro"], 6)
	c.state.artifact = &"cassa_di_sale"
	var e := _walker(c, 3.9)
	ok(c.use_artifact())
	near(_speed(c, e), e.data.velocita * (1.0 - limits.rallentamento), 0.001, "entro il limite")


func test_olio_nero() -> void:
	var hero := Db.character(&"becchino")
	var bonus: float = Db.card(&"olio_nero").bonus_danno
	near(_hits(_with_dummy(&"becchino", [&"olio_nero"]), TICK)[0].amount, hero.danno * (1.0 + bonus))
	var c := _combat(&"becchino", [&"olio_nero"], 5)
	c.state.growth[&"becchino"] = 1.0
	_dummy(c, 5.0)
	near(_hits(c, TICK)[0].amount, hero.danno * (1.0 + bonus + hero.crescita.bonus_danno + c.state.level_bonus()), 0.001,
			"si somma agli altri")


func test_notte_corta() -> void:
	var c := _combat(&"becchino", [&"notte_corta"])
	near(c.spawn(&"naufrago", 0.0, 9.0).max_hp, 22.1)
	near(c.spawn(&"larva", 0.0, 9.0).hp, 8.5)
	near(c.spawn(&"palombaro", 0.0, 9.0).hp, 813.45)
	c.step()
	for i in 3:
		var e := c.enemies[i]
		near((e.prev_r - e.r) / TICK, [1.25, 1.5, 0.75][i], 0.001, e.kind)


func test_voci_nella_nebbia() -> void:
	var card := Db.card(&"voci_nella_nebbia")
	var limits: Dictionary = Db.rules().limiti
	var c := _combat(&"becchino", [&"voci_nella_nebbia"], 1, &"larga")
	_dummy(c, 5.0)
	near(_hits(c, TICK)[0].amount, Db.character(&"becchino").danno * (1.0 - card.meno_danno))
	var marked := _marked(c, 5.0)
	near(c.attacks.vulnerability(marked), Db.character(&"veggente").passiva.danno_subito * card.moltiplicatore_passive)
	c.state.growth[&"veggente"] = 1.0
	near(c.attacks.vulnerability(marked), limits.danno_subito, 0.001, "limite")
	c = _combat(&"guardiano", [&"voci_nella_nebbia", &"olio_nero"])
	_walker(c, 2.9).bands_entered.clear()
	c.step()
	var hands: float = Db.character(&"becchino").passiva.durata_s * card.moltiplicatore_passive * Bands.strength(&"media")
	near(_events(c, &"hands")[0].duration_s, minf(limits.mani_s, hands), 0.001)
	near(_events(c, &"hit")[0].amount, Db.character(&"guardiano").danno
			* (1.0 + Db.card(&"olio_nero").bonus_danno - card.meno_danno), 0.001, "la penalità si somma")


func test_occhi_chiusi() -> void:
	var c := _combat(&"guardiano", [&"occhi_chiusi"])
	c.state.hp = 50.0
	for i in 7:
		_kill(c, _dummy(c, 5.0))
		near(c.state.hp, 50.0 + floorf((i + 1) / 3.0), 0.001, "%d uccisi" % (i + 1))
	c.state.hp = 79.5
	for i in 2:
		_kill(c, _dummy(c, 5.0))
	near(c.state.hp, 70.0, 0.001, "entro il massimo")


func test_occhi_chiusi_counts_from_when_taken() -> void:
	var s := _state(&"becchino", 5)
	var c := Combat.new(s, {groups = [], bosses = []})
	for i in 2:
		_kill(c, _dummy(c, 5.0))
	s.round = 6
	_take(s, &"occhi_chiusi")
	s.hp = 50.0
	c = Combat.new(s, {groups = [], bosses = []})
	for i in 2:
		_kill(c, _dummy(c, 5.0))
		near(s.hp, 50.0, 0.001, "gli uccisi di prima non contano")
	# Il resto passa al round dopo, anche salvando.
	s = RunState.from_dict(s.to_dict())
	s.round = 7
	c = Combat.new(s, {groups = [], bosses = []})
	_kill(c, _dummy(c, 5.0))
	near(s.hp, 51.0)


func test_full_slow_cap() -> void:
	var c := _combat(&"guardiano", [&"ultimo_metro"], 1, &"stretta")
	var e := _walker(c, 3.9)
	var by_card: float = Db.card(&"ultimo_metro").rallentamento * Bands.strength(&"stretta")
	near(_speed(c, e), e.data.velocita * (1.0 - by_card), 0.001, "solo la carta")
	c.state.upgrades[&"sale"] = Db.COST_COUNT
	var cap: float = Db.rules().limiti.rallentamento
	ok(by_card + Db.COST_COUNT * Db.upgrade(&"sale").rallentamento > cap, "insieme passerebbero il limite")
	near(_speed(c, e), e.data.velocita * (1.0 - cap))
	near(e.slow, cap)


## Un combattimento vuoto con `id` attivo e le carte date. Il faro non può cadere.
func _combat(id: StringName, cards: Array, number := 1, mode := &"media") -> Combat:
	var s := _state(id, number)
	s.light_mode = mode
	_give(s, cards)
	s.hp = HUGE_HP
	return Combat.new(s, {groups = [], bosses = []})


func _with_dummy(id: StringName, cards: Array) -> Combat:
	var c := _combat(id, cards)
	_dummy(c, AWAY[id])
	return c


## `id` occupa il blocco del round, così è lui l'attivo.
func _state(id: StringName, number: int, team: Array = [&"becchino", &"veggente", &"guardiano"]) -> RunState:
	var s := RunState.new_run(5)
	var order: Array[StringName] = []
	order.assign(team)
	order.erase(id)
	@warning_ignore("integer_division")
	order.insert((number - 1) / 5, id)
	s.char_order = order
	# Fissi: un boss nuovo cambierebbe i combattimenti in cui si cerca l'occasione di ogni carta.
	s.boss_order.assign([&"palombaro", &"relitto", &"soffio"])
	s.round = number
	# Le distanze di questi test sono pensate per una luce a 6 m.
	s.light_mode = &"media"
	return s


## Le Visioni cambierebbero il danno mentre lo si misura.
func _stop_veggente_growth() -> void:
	Db.override("personaggi.veggente.crescita.bonus_danno", 0.0)


## Prende una carta come se fosse stata proposta.
func _take(s: RunState, id: StringName) -> void:
	s.offered.assign([id])
	Deck.take(s, id)


func _give(s: RunState, cards: Array) -> void:
	for id: StringName in cards:
		if Db.card(id).tipo == &"personaggio":
			s.char_card = id
		else:
			s.cards.append(id)


## Come finisce un combattimento sempre uguale con ogni luce, senza ciò che dice quali carte ci sono: il
## Marchio c'è solo con la Larga, con la Stretta i nemici arrivano di più dove servono le altre.
func _outcomes(id: StringName, cards: Array, team: Array, number := 14) -> Array:
	return Db.LIGHT_MODES.map(func(mode: StringName) -> Dictionary:
		var s := _state(id, number, team)
		s.light_mode = mode
		_give(s, cards)
		# Gli stessi conti di Combat, in meno tempo: vedi test_simulate e test_pescatore.
		var c := FastController.FastCombat.new(s, RoundGen.generate(s))
		while not c.finished:
			c.step()
		return {t = c.t, hp = s.hp, growth = s.growth, stats = s.stats, oil = s.oil})


## Un nemico che cammina e non muore.
func _walker(c: Combat, r: float, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, 0.0, r)
	e.hp = HUGE_HP
	# Ha già attraversato ogni fascia: qui le passive non lo toccano, hanno i loro test in test_passives.
	e.bands_entered.assign(Bands.ALL)
	return e


## Un nemico fermo che non muore.
func _dummy(c: Combat, r: float, angle := 0.0, kind := &"naufrago") -> Enemy:
	var e := c.spawn(kind, angle, r)
	e.hp = HUGE_HP
	e.stun_t = 1000.0
	e.bands_entered.assign(Bands.ALL)
	return e


func _marked(c: Combat, r: float) -> Enemy:
	var e := _dummy(c, r)
	e.marked = true
	return e


func _kill(c: Combat, e: Enemy) -> void:
	c.damage(e, 2.0 * HUGE_HP, c.state.active())


## Velocità di un nemico nel prossimo passo, in m/s.
func _speed(c: Combat, e: Enemy) -> float:
	c.step()
	return (e.prev_r - e.r) / TICK


## I colpi dati avanzando di un certo tempo.
func _hits(c: Combat, seconds: float, clear := true) -> Array[Dictionary]:
	c.events.clear()
	for i in roundi(seconds / TICK):
		c.step()
	var hits := _events(c, &"hit")
	if clear:
		c.events.clear()
	return hits


func _amounts(hits: Array[Dictionary]) -> Array[float]:
	var amounts: Array[float] = []
	for hit in hits:
		amounts.append(hit.amount)
	return amounts


func _uids(hits: Array[Dictionary]) -> Array[int]:
	var uids: Array[int] = []
	for hit in hits:
		uids.append(hit.uid)
	return uids


func _events(c: Combat, type: StringName) -> Array[Dictionary]:
	return c.events.filter(func(event: Dictionary) -> bool: return event.type == type)
