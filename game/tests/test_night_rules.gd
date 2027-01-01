extends NightsCase
## Le regole speciali delle notti 7-30, una per una. Spec della campagna, sezioni 3 e 4. Le carte e gli artefatti che
## una regola rende inutili stanno in test_night_offers, le partite intere in test_night_runs.

const B := &"becchino"
const V := &"veggente"
const G := &"guardiano"
const C := &"cerusico"
const P := &"palombaro"
const S := &"soffio"
const K := &"banco"
const FREE := 0

## La tabella della spec: notte → eroi, obbligati, boss, chi arriva insieme all'ultimo e regole.
const TABLE := {
	7: [[B, V, G], [G], [K, P], [], []],
	8: [[B, V, G], [], [K, P, S], [], []],
	9: [[B, V, G], [], [S, K], [], [&"un_solo_lato"]],
	10: [[G], [], [K], [], []],
	11: [[B, V, G], [], [P, S, K], [], [&"dispensa"]],
	12: [[B, V], [], [K, S], [], [&"luce_fissa", &"turni_decisi"]],
	13: [[B, V, G], [], [S, K, P], [], [&"nebbia_fitta"]],
	14: [[B, V, G], [], [K, S, P], [S], []],
	15: [[B, V, G, C], [C], [S, P], [], []],
	16: [[B, V, G, C], [], [P, K, S], [], [&"faro_ferito"]],
	17: [[B, V, G, C], [], [K, S, P], [], [&"niente_mura"]],
	18: [[C], [], [P], [], [&"faro_ferito", &"branco"]],
	19: [[B, V, G, C], [], [S, P, K], [], [&"tutti_insieme"]],
	20: [[B, C], [], [K, P], [], [&"luce_fissa", &"senza_patti"]],
	21: [[B, V, G, C], [], [P, S, K], [], [&"senza_patti"]],
	22: [[B, V, G, C], [], [S, P, K], [S], []],
	23: [[B, V, G, C], [], [K, P, S], [], [&"branco"]],
	24: [[B, V, G, C], [], [S, K, P], [], [&"dispensa", &"nebbia_fitta"]],
	25: [[B, V, G, C], [], [P, K, S], [], [&"un_solo_lato", &"tutti_insieme"]],
	26: [[V, G, C], [], [S, P, K], [], [&"turni_decisi"]],
	27: [[B, V, G, C], [], [K, S, P], [], [&"luce_fissa"]],
	28: [[B, V, G, C], [], [P, S, K, P], [], []],
	29: [[B, V, G, C], [], [K, P, S, K], [], [&"faro_ferito", &"nebbia_fitta"]],
	30: [[B, V, G, C], [], [S, K, P, S], [K, P], []],
}


func test_the_table() -> void:
	eq(Db.validate(), PackedStringArray())
	eq(Nights.count(), LAST)
	for night: int in TABLE:
		eq([Nights.heroes(night), Nights.required(night), Nights.bosses(night), Nights.together(night), Nights.rule_ids(night)],
				TABLE[night], "notte %d" % night)
		eq(Nights.places(night), TABLE[night][2].size(), "notte %d" % night)
	eq([Nights.rule(12, &"luce_fissa"), Nights.rule(20, &"luce_fissa"), Nights.rule(27, &"luce_fissa")],
			[[&"media", &"larga"], [&"stretta"], [&"stretta", &"media"]])
	eq([Nights.rule(11, &"dispensa"), Nights.rule(16, &"faro_ferito"), Nights.rule(19, &"tutti_insieme")], [100, 0.5, 9.0])
	eq(Nights.rule(23, &"branco"), [&"polena", &"granchio", &"naufrago"])


func test_teams() -> void:
	eq(Nights.teams(7), [[B, G], [V, G], [G, B], [G, V]])
	eq(Nights.teams(15), [[B, C], [V, C], [G, C], [C, B], [C, V], [C, G]])
	eq(Nights.teams(26), [[V, G, C]])
	eq([Nights.teams(9).size(), Nights.teams(16).size(), Nights.teams(28).size()], [6, 24, 24])
	for case: Array in [[7, [B, V], false], [7, [G, B], true], [7, [G], false], [7, [G, C], false], [15, [B, G], false],
			[26, [V, C, G], false], [26, [V, G, C], true], [26, [V, G], false], [28, [B, V, G], false], [0, [B, V, G], true]]:
		eq(Nights.is_team(_names(case[1]), case[0]), case[2], str(case))


## Con i turni decisi non c'è niente da scegliere; con un eroe obbligato chi lo lascia fuori non parte.
func test_choosing_the_team() -> void:
	var c := RunController.new()
	c.start(3, 26)
	eq([c.state.phase, c.state.char_order], [&"card", [V, G, C]])
	c.start(3, 15)
	eq([c.choose_order(_names([B, G])), c.state.phase], [false, &"order"])
	eq(c.choose_order(_names([B, C])), true)


# --- Più boss insieme ---

func test_together_only_in_the_last_round() -> void:
	for case: Array in [[14, [P, S]], [22, [K, S]], [30, [S, K, P]]]:
		for number in range(1, Nights.rounds(case[0]) + 1):
			var c := _in_prep(case[0], number)
			var expected: Array = [] if number % 5 != 0 else [c.state.boss_order[number / 5 - 1]]
			if number == Nights.rounds(case[0]):
				expected = case[1]
			eq(RoundGen.generate(c.state).bosses, expected, "notte %d, round %d" % [case[0], number])
		eq(_in_prep(case[0], 1).state.boss_order, Nights.bosses(case[0]), "nel salvataggio resta uno per blocco")


## Arrivano nello stesso istante, a parti uguali di giro dal primo gruppo: gli occhi in anteprima dicono la verità.
func test_they_come_from_different_sides() -> void:
	for case: Array in [[14, 2], [22, 2], [30, 3]]:
		var c := _in_prep(case[0], Nights.rounds(case[0]))
		var preview := RoundGen.preview(c.state)
		c.state.hp = HUGE_HP
		c.ignite()
		c.combat.step()
		var bosses := _bosses(c)
		eq(bosses.map(func(e: Enemy) -> StringName: return e.kind), preview.bosses)
		eq(bosses.map(func(e: Enemy) -> float: return e.angle), preview.boss_sides)
		eq(bosses.size(), case[1])
		for i in bosses.size():
			near(bosses[i].angle - preview.side, TAU * i / case[1])


func test_each_has_a_part_of_the_health() -> void:
	var shares: Dictionary = Db.rules().campagna.boss_insieme
	# [notte, la quota]: il terzo e il quarto blocco moltiplicano per 1,7.
	for case: Array in [[14, shares["2"]], [22, shares["2"]], [30, shares["3"]], [28, 1.0], [8, 1.0]]:
		var c := _last_fight(case[0])
		c.combat.step()
		for e in _bosses(c):
			near(e.max_hp, Db.boss(e.kind).salute * 1.8 * case[1], 0.001, "notte %d, %s" % [case[0], e.kind])


## Il round non finisce finché ne resta uno. L'olio e gli Occhi di un boss solo, quando muore l'ultimo.
func test_the_last_one_pays_and_ends_the_round() -> void:
	for night: int in [14, 22, 30]:
		var c := _last_fight(night)
		c.combat.attackers_enabled = false
		for i in 600:
			c.combat.step()
		var bosses := _bosses(c)
		_kill_common(c)
		c.state.debt_rounds = 1
		for i in bosses.size():
			# La prima volta il Palombaro non muore: torna.
			bosses[i].act = 1
			var before := [c.state.oil, c.state.eyes]
			eq(c.combat.finished, false, "notte %d, ne restano %d" % [night, bosses.size() - i])
			c.combat.damage(bosses[i], 1e5, B)
			_kill_common(c)
			var paid := i == bosses.size() - 1
			eq([c.state.oil, c.state.eyes], [before[0] + (30 if paid else 0), before[1] + (10 if paid else 0)],
					"notte %d, boss %d" % [night, i])
			c.combat.step()
		eq([c.combat.finished, c.combat.won], [true, true])
		for e in bosses:
			eq(c.combat.tally[e.kind].kills, 1, e.kind)


## Il primo, morendo, fa esplodere il secondo: muoiono nello stesso istante, e la ricompensa resta una.
func test_one_kills_the_other() -> void:
	for order: Array in [[0, 1], [1, 0]]:
		var store := SaveStore.new(temp_dir())
		store.save_profile(store.profile().merged({bestiary = {K: {seen = 1, kills = 1, read = 0}}}, true))
		var c := _last_fight(14, [B, G, V], store)
		c.state.cards.append(&"epitaffio")
		c.combat.step()
		var bosses := _bosses(c)
		_kill_common(c)
		for e in bosses:
			e.act = 1
			e.r = 6.0
			e.angle = 0.0
			e.hits_in_row = 2
			e.hp = 5.0
		var before := [c.state.oil, c.state.eyes]
		c.combat.damage(bosses[order[0]], 10.0, V)
		eq(_bosses(c).size(), 0)
		eq([c.state.oil - before[0], c.state.eyes - before[1]], [30, 10], str(order))
		eq(bosses.map(func(e: Enemy) -> int: return c.combat.tally[e.kind].kills), [1, 1])
		c.combat._queue.clear()
		c.combat.step()
		eq([c.combat.finished, c.finish_combat()], [true, true])
		var profile := store.profile()
		eq([profile.bestiary[P].kills, profile.bestiary[S].kills], [1, 1], "nel bestiario ognuno")
		ok(Achievements.is_done(profile, &"tre_nomi"), "e per gli obiettivi")
		eq(Campaign.is_won(profile, 14), true)


# --- Olio, salute e mercato ---

func test_dispensa() -> void:
	eq([RunState.new_run(1, 11).oil, RunState.new_run(1, 11, true).oil, RunState.new_run(1, 8).oil], [120, 140, 20])
	var c := _in_prep(11, 1)
	eq([c.buy(&"riserva", 0), c.buy(&"mura", 0)], [false, true])
	var oil := c.state.oil
	# Con un artefatto in mano il mare non dà altro a chi lascia i suoi.
	c.state.artifact = &"campana"
	_win(c)
	eq(c.state.oil, oil, "a fine round niente")
	# Il Debito dura quanto deve, e intanto toglie l'olio dei nemici.
	c.state.debt_rounds = 2
	for left: int in [1, 0]:
		_win(c)
		eq([c.state.debt_rounds, c.state.oil], [left, oil])
	c.ignite()
	c.combat.damage(c.combat.spawn(&"naufrago", 0.0, 9.0), 1000.0, B)
	eq(c.state.oil, oil + 1, "quello dei nemici uccisi resta")


func test_wounded_tower() -> void:
	for case: Array in [[16, false, 35.0, 70.0], [16, true, 50.0, 100.0], [18, false, 35.0, 70.0], [29, true, 50.0, 100.0],
			[8, false, 70.0, 70.0]]:
		var s := RunState.new_run(1, case[0], case[1])
		eq([s.hp, s.max_hp()], [case[2], case[3]], str(case))


func test_what_is_for_sale() -> void:
	var missing := {11: [&"riserva"], 17: [&"mura"], 20: [&"lente"], 24: [&"riserva"], 27: [&"lente"]}
	for night in LAST + 1:
		var sold := Nights.upgrades(night)
		eq(Db.ids(&"potenziamenti").filter(func(id: StringName) -> bool: return id not in sold), missing.get(night, []),
				"notte %d" % night)
		if night == FREE:
			continue
		var c := _in_prep(night, 1)
		c.state.oil = 900
		for fighting: bool in [false, true]:
			if fighting:
				c.ignite()
			for id in Db.ids(&"potenziamenti"):
				var level: int = c.state.upgrades[id]
				eq([c.state.can_buy(id), c.buy(id, level)], [id in sold, id in sold], "notte %d, %s" % [night, id])
				eq(c.state.upgrades[id], level + int(id in sold))


## Ciò che non si vende non ferma il giocatore automatico: compra il resto.
func test_bots_go_on_without_it() -> void:
	for night: int in [11, 12, 17, 20]:
		var c := _in_prep(night, 1)
		c.state.oil = 900
		BotReasoned.new().shop(c)
		var bought: Array = c.state.stats.upgrades_bought.filter(func(id: StringName) -> bool: return id in c.state.upgrades)
		ok(bought.size() >= 10, "notte %d: %s" % [night, bought])
		ok(&"riparazione" in bought and &"sale" in bought)


# --- La luce ---

func test_fixed_light() -> void:
	eq([Nights.light_modes(FREE), Nights.light_modes(8)], [Db.LIGHT_MODES, Db.LIGHT_MODES])
	# Si comincia dalla più larga che si può.
	for case: Array in [[12, &"larga"], [20, &"stretta"], [27, &"media"], [8, &"larga"], [FREE, &"larga"]]:
		var c := RunController.new()
		c.start(4, case[0])
		eq(c.state.light_mode, case[1], "notte %d" % case[0])
		if c.state.phase == &"order":
			c.choose_order(Nights.teams(case[0])[0])
		c.choose_card(c.state.offered[0])
		for mode in Db.LIGHT_MODES:
			var allowed := mode in Nights.light_modes(case[0])
			var before := c.state.light_mode
			eq(c.set_light(mode), allowed, "notte %d, %s" % [case[0], mode])
			eq(c.state.light_mode, mode if allowed else before)
		c.set_light(case[1])
		eq(c.ignite(), true)
		eq(c.combat.light, Db.rules().luce.modi[case[1]].raggio_m)


# --- Da dove e quando arrivano ---

func test_one_side() -> void:
	for night: int in [9, 25]:
		var sides := {}
		for number in range(1, Nights.rounds(night) + 1):
			var s := _in_prep(night, number).state
			var drawn := RoundGen.generate(s)
			for group: Dictionary in drawn.groups:
				eq(group.side, drawn.groups[0].side)
			eq(RoundGen.preview(s).boss_sides, [drawn.groups[0].side] if number % 5 == 0 else [])
			sides[drawn.groups[0].side] = true
			# Cambia solo il lato: gli stessi nemici, negli stessi gruppi.
			var enemies: Array = drawn.groups.map(func(group: Dictionary) -> Array: return group.enemies)
			Db.override("notti.%d.regole" % night, {})
			var usual := RoundGen.generate(s)
			_init()
			eq(usual.groups.map(func(group: Dictionary) -> Array: return group.enemies), enemies)
			eq(usual.groups[0].side, drawn.groups[0].side)
		eq(sides.size(), Nights.rounds(night), "ogni round il suo")


## Un lato solo vince sui lati dei boss insieme.
func test_one_side_for_the_bosses_too() -> void:
	Db.override("notti.30.regole", {un_solo_lato = true})
	eq(Db.validate(), PackedStringArray())
	var c := _last_fight(30)
	c.combat.step()
	var side: float = RoundGen.generate(c.state).groups[0].side
	eq(_bosses(c).map(func(e: Enemy) -> float: return e.angle), [side, side, side])


## Cambia solo la pausa tra i gruppi: l'ultimo comincia dopo 18 secondi e non dopo 24. La marea resta al suo tempo.
func test_all_together() -> void:
	for case: Array in [[19, Nights.rule(19, &"tutti_insieme")], [25, Nights.rule(25, &"tutti_insieme")], [8, 12.0]]:
		var c := _in_prep(case[0], 4)
		var groups: Array = RoundGen.generate(c.state).groups
		c.state.hp = HUGE_HP
		c.ignite()
		c.combat.attackers_enabled = false
		var spawns := {}
		var tide := -1
		while tide < 0:
			c.combat.step()
			for event in c.combat.events:
				if event.type == &"spawn":
					spawns[c.combat.tick] = spawns.get(c.combat.tick, 0) + 1
				elif event.type == &"tide":
					tide = c.combat.tick
			c.combat.events.clear()
		near((spawns.keys().max() - 1) * Combat.TICK, 2 * case[1] + 2.0, 0.051, "notte %d" % case[0])
		eq(spawns.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0),
				groups.reduce(func(sum: int, group: Dictionary) -> int: return sum + group.enemies.size(), 0))
		near((tide - 1) * Combat.TICK, 90.0, 0.051)


# --- Venti round ---

## Quattro scelte di carte, artefatti ai round 3, 8 e 13, e gli eroi che continuano a crescere.
func test_twenty_rounds() -> void:
	for night: int in [28, 29, 30]:
		var c := RunController.new()
		c.start(6, night)
		c.choose_order(_names([C, G, V, B]))
		var cards: Array[int] = []
		var artifacts: Array[int] = []
		for number in range(1, 21):
			eq([c.state.round, c.state.active()], [number, [C, G, V, B][(number - 1) / 5]])
			if c.state.phase == &"card":
				cards.append(number)
				c.choose_card(c.state.offered[2])
			if not c.state.offered_artifacts.is_empty():
				artifacts.append(number)
			near(c.state.level_bonus(), 0.02 * (number - 1))
			_win(c)
		eq([c.state.phase, cards, artifacts], [&"won", [1, 6, 11, 16], [3, 8, 13]], "notte %d" % night)


## Nessun numero oltre 999, nemmeno al round 20 con le Mura al massimo e la scorta. Olio e Occhi li ferma lì Hud. Quello
## che resta a un boss non si legge da nessuna parte: di lui conta la salute scritta nel bestiario.
func test_no_number_is_too_big() -> void:
	for night in range(FIRST, LAST + 1):
		for number in [Nights.rounds(night) - 1, Nights.rounds(night)]:
			var c := _in_prep(night, number)
			c.state.aid = true
			c.state.upgrades[&"mura"] = Db.COST_COUNT
			ok(c.state.max_hp() <= 999.0)
			c.ignite()
			for kind in Db.ids(&"nemici"):
				var health := c.combat.spawn(kind, 0.0, 9.0).max_hp
				ok(health <= 999.0, "notte %d, round %d, %s: %s" % [night, number, kind, health])
	for id in Db.ids(&"boss"):
		# Il Relitto ne ha di più apposta, e la scheda è il solo posto dove la sua si legge.
		ok(Db.boss(id).salute <= (9999 if id == &"relitto" else 999), id)
	eq([Hud.shown(1500), Hud.shown(998.2)], [999, 999])


# --- I dati sbagliati ---

func test_impossible_nights_are_refused() -> void:
	var mistakes := [
		[8, {obbligati = [C]}, "notti.8.obbligati: eroi impossibili"],
		[8, {obbligati = [B, B]}, "notti.8.obbligati: eroi impossibili"],
		[8, {obbligati = []}, "notti.8.obbligati: eroi impossibili"],
		[8, {obbligati = B}, "notti.8.obbligati: eroi impossibili"],
		[9, {obbligati = [B, V, G]}, "notti.9.obbligati: eroi impossibili"],
		[14, {insieme = [P]}, "notti.14.insieme: boss impossibili"],
		[14, {insieme = [S, S]}, "notti.14.insieme: boss impossibili"],
		[14, {insieme = [&"larva"]}, "notti.14.insieme: boss impossibili"],
		[14, {insieme = []}, "notti.14.insieme: boss impossibili"],
		[14, {insieme = null}, "notti.14.insieme: boss impossibili"],
		[26, {obbligati = [V], regole = {turni_decisi = [G, C]}}, "notti.26.regole.turni_decisi: non sono una squadra"],
		[8, {obbligati = [V], eroi = [B, V, G, C], regole = {turni_decisi = [B, G, C]}},
				"notti.8.regole.turni_decisi: non sono una squadra"],
	]
	var rules := [
		[{turni_decisi = [V, G]}, "turni_decisi: non sono una squadra"],
		[{turni_decisi = [V, G, C]}, "turni_decisi: non sono una squadra"],
		[{turni_decisi = [V, V, G]}, "turni_decisi: valore impossibile"],
		[{turni_decisi = true}, "turni_decisi: valore impossibile"],
		[{luce_fissa = [&"enorme"]}, "luce_fissa: valore impossibile"],
		[{luce_fissa = []}, "luce_fissa: valore impossibile"],
		[{luce_fissa = "media"}, "luce_fissa: valore impossibile"],
		[{luce_fissa = [&"media", &"media"]}, "luce_fissa: valore impossibile"],
		[{dispensa = 0}, "dispensa: valore impossibile"], [{dispensa = 10.5}, "dispensa: valore impossibile"],
		[{dispensa = true}, "dispensa: valore impossibile"],
		[{faro_ferito = 0}, "faro_ferito: valore impossibile"], [{faro_ferito = 1}, "faro_ferito: valore impossibile"],
		[{faro_ferito = true}, "faro_ferito: valore impossibile"],
		# Più corta della durata di un gruppo, chi arriva dopo resterebbe in coda dietro agli ultimi di quello prima.
		[{tutti_insieme = 1.5}, "tutti_insieme: valore impossibile"], [{tutti_insieme = true}, "tutti_insieme: valore impossibile"],
		[{niente_mura = true}, "niente_mura: valore impossibile"], [{niente_mura = 0}, "niente_mura: valore impossibile"], [{senza_patti = false}, "senza_patti: può essere solo true"],
		[{un_solo_lato = "sì"}, "un_solo_lato: può essere solo true"],
	]
	for rule: Array in rules:
		mistakes.append([8, {regole = rule[0]}, "notti.8.regole." + rule[1]])
	for mistake: Array in mistakes:
		_init()
		Db.override("notti.%d" % mistake[0], Db.night(mistake[0]).merged(mistake[1], true))
		var problems := Db.validate()
		ok(mistake[2] in problems, "%s: trovato %s" % [mistake, problems])
	for shares: Dictionary in [{"2": 0.6}, {"2": 0.6, "3": 0}, {"2": 0.6, "3": 1.5}]:
		_init()
		Db.override("regole.campagna.boss_insieme", shares)
		eq(Db.validate().is_empty(), false, str(shares))


# --- Attrezzi ---

## Uccide chi non è un boss, larve comprese.
func _kill_common(c: RunController) -> void:
	while c.combat.enemies.any(func(e: Enemy) -> bool: return not e.is_boss):
		for e: Enemy in c.combat.enemies.duplicate():
			if not e.is_boss:
				c.combat.damage(e, 1e5, B)


## I nemici comuni crescono di un tanto a ogni round, anche quando i tipi restano quelli del round prima.
func test_enemies_grow_at_every_round() -> void:
	Db.override("notti.3.da", 2)
	Db.override("notti.3.a", 6.5)
	var seen: Array[int] = []
	var levels: Array[float] = []
	for number in [1, 2, 3, 4, 10]:
		var s := RunState.new_run(5, 3)
		s.round = number
		seen.append(s.enemy_round())
		levels.append(s.enemy_level())
	eq(levels, [2.0, 2.5, 3.0, 3.5, 6.5] as Array[float])
	eq(seen, [2, 2, 3, 3, 6] as Array[int])
	Db.reset()
	for night in range(1, LAST + 1):
		for number in range(2, Nights.rounds(night) + 1):
			ok(Nights.enemy_level(night, number) > Nights.enemy_level(night, number - 1) + 0.3, "notte %d, round %d" % [night, number])


## Senza Mura il faro è più robusto dall'inizio, e si ripara fino a lì.
func test_sturdier_without_walls() -> void:
	var extra := float(Nights.rule(17, &"niente_mura"))
	ok(extra > 0)
	var s := RunState.new_run(5, 17)
	eq([s.max_hp(), s.hp], [Db.rules().faro.salute + extra, Db.rules().faro.salute + extra])
	eq(RunState.new_run(5, 16).max_hp(), float(Db.rules().faro.salute), "solo in quella notte")
