extends BandsCase
## Il Pescatore: fiocina, amo, Pescata, rete, potenziamenti e carte. Come si sblocca sta in test_pescatore_unlock.

const TRIO: Array[StringName] = [&"pescatore", &"becchino", &"veggente"]
const SNAP_S := 2.0


func test_keeps_its_prey() -> void:
	var c := _alone()
	var far := _dummy(c, 6.0)
	_hits(c)
	var near_one := _dummy(c, 3.0)
	eq(c.attacks.targets(), [far] as Array[Enemy], "resta sul primo")
	var biting := _dummy(c, 0.5)
	c.step()
	eq(c.attacks.targets(), [biting] as Array[Enemy], "prima chi colpisce il faro")
	_kill(c, biting)
	eq(c.attacks.targets(), [far] as Array[Enemy])
	far.r = 9.0
	c.step()
	eq(c.attacks.targets(), [near_one] as Array[Enemy], "uscito dalla luce, il più vicino")
	near(c.attacks.attack_rate(), 0.75)


func test_harpoon_fills_the_bar_on_the_edge() -> void:
	for mode: StringName in [&"media", &"larga"]:
		for r: float in [3.0, _edge(mode)]:
			var c := _alone(mode)
			_dummy(c, r)
			var on_edge := r != 3.0
			near(_hits(c)[0].amount, 60.0 * (1.0 + (0.3 * Bands.strength(mode) if on_edge else 0.0)), 0.001, "%s a %s" % [mode, r])
			near(c.state.growth[&"pescatore"], 0.005 * Bands.strength(mode) if on_edge else 0.0, 0.00001)


## Chi entra di corsa si ferma due secondi, e riempie la barra. Chi non scatta mai passa.
func test_hooks_who_runs_in() -> void:
	for kind: StringName in [&"levriero", &"falena", &"naufrago", &"granchio", &"grappolo", &"larva"]:
		var c := _alone()
		var e := _walker(c, 8.01, kind)
		_advance(c, 0.1)
		while not e.entered:
			c.step()
		var snaps := kind in [&"levriero", &"falena"]
		eq(c.is_stuck(e), snaps, kind)
		eq(_events(c, &"hook").size(), 1 if snaps else 0, kind)
		if not snaps:
			continue
		eq(_events(c, &"hook")[0].caught, true)
		var from := e.r
		_advance(c, SNAP_S - 0.15)
		near(e.r, from, 0.0001, "%s fermo" % kind)
		_advance(c, 0.3)
		ok(e.r < from, "%s riparte" % kind)
		eq(_events(c, &"freed").size(), 1)


func test_hook_recharges() -> void:
	var c := _alone()
	_snap(c)
	var late := _snap(c)
	eq(c.is_stuck(late), false, "l'amo è ancora in acqua: lo scatto è perso")
	eq(c.attacks.hook_ready(), false)
	_dummy(c, 7.9)
	_advance(c, 7.8)
	eq(c.attacks.hook_ready(), false)
	_advance(c, 0.3)
	eq(c.attacks.hook_ready(), true)
	# Livelli di Lenza corta, barra → attesa. Mai meno di tre secondi.
	for case: Array in [[0, 0.0, 8.0], [0, 1.0, 5.0], [2, 0.5, 4.5], [3, 1.0, 3.0]]:
		c.state.hero_upgrades[&"lenza_corta"] = case[0]
		c.state.growth[&"pescatore"] = case[1]
		near(Abilities.hook_wait_s(c.state), case[2], 0.0001, str(case))


func test_calloused_hands() -> void:
	for level: int in [0, 3]:
		var c := _alone(&"media")
		c.state.hero_upgrades[&"mani_callose"] = level
		_snap(c, 6.0)
		near(c.state.growth[&"pescatore"], 1.5 * (0.15 + 0.05 * level), 0.0001)


## La Polena si ferma per mirare: presa lì ricomincia da capo.
func test_hooks_who_takes_aim() -> void:
	var c := _alone()
	var e := _walker(c, 7.3, &"polena")
	while _events(c, &"hook").is_empty():
		c.step()
	near(e.r, c._stop_distance(e))
	_advance(c, 2.5)
	eq(_events(c, &"tower_hit").size(), 0)
	_advance(c, 1.0)
	eq(_events(c, &"tower_hit").size(), 1)


func test_hooked_moth_does_not_shorten_the_light() -> void:
	var c := _alone()
	var moth := _snap(c, 8.0, &"falena")
	c.step()
	near(c.light, 8.0)
	_advance(c, SNAP_S + 0.1)
	ok(moth.entered)
	near(c.light, 7.5)


## Il Palombaro resta appeso, prende fino al 10% in più, e sparisce lo stesso.
func test_hung_diver() -> void:
	var c := _boss(&"palombaro")
	var e := c.enemies[0]
	var share: float = e.data.torna.sotto_salute[0]
	c.damage(e, e.max_hp, &"pescatore")
	eq(e.is_hung, true)
	near(e.hp, share * e.max_hp)
	eq(_events(c, &"dive").size(), 0)
	c.damage(e, e.max_hp, &"pescatore")
	near(e.hp, (share - 0.1) * e.max_hp, 0.01)
	_advance(c, 1.4)
	eq(_events(c, &"dive").size(), 0)
	_advance(c, 0.2)
	eq(_events(c, &"dive").size(), 1)
	eq(e.is_hung, false)
	eq(c.is_stuck(e), false)
	eq(e.act, 1)
	ok(e.r > c.light)


## Senza l'amo pronto sparisce subito, come con tutti.
func test_diver_without_a_hook() -> void:
	var c := _boss(&"palombaro")
	c.attacks._hook_t.fill(5.0)
	c.damage(c.enemies[0], c.enemies[0].max_hp, &"pescatore")
	eq(_events(c, &"dive").size(), 1)


func test_longer_breath() -> void:
	var c := _boss(&"soffio")
	var e := c.enemies[0]
	while not e.is_inhaling:
		c.step()
	var hook := _events(c, &"hook")
	eq(hook.size(), 1)
	eq(hook[0].caught, true)
	eq(c.is_stuck(e), false, "chi trattiene il fiato non è bloccato")
	# Nessuno lo colpisce: soffia, ma due secondi più tardi.
	c.attacks._attack_t = INF
	_advance(c, e.data.fiato.dura_s + 1.9)
	eq(e.is_inhaling, true)
	eq(_events(c, &"blow").size(), 0)
	_advance(c, 0.2)
	eq(_events(c, &"blow").size(), 1)


func test_half_of_the_shoal_stays() -> void:
	var c := _boss(&"banco")
	var e := c.enemies[0]
	c.damage(e, e.max_hp / 2.0, &"pescatore")
	eq(_events(c, &"divide").size(), 1)
	var pieces := c.enemies.filter(func(piece: Enemy) -> bool: return piece.is_boss)
	eq(pieces.size(), 2)
	eq(pieces.filter(c.is_stuck), [e])


## Manuale, l'amo non parte mai da solo: né per chi scatta né per chi è nel buio. Lanciato durante lo scatto vale intero, a caso
## tiene poco e non riempie la barra. Dopo un lancio resta manuale, e torna automatico solo se lo si chiede.
func test_by_hand() -> void:
	var c := _alone()
	c.attacks.obey({kind = &"amo", uid = 0})
	eq(c.attacks.is_hook_by_hand(), true)
	var runner := _snap(c)
	eq(c.is_stuck(runner), false, "aspetta chi gioca")
	c.attacks.obey({kind = &"amo", uid = runner.uid})
	near(runner.hook_t, 2.0)
	near(c.state.growth[&"pescatore"], 0.15)
	eq(c.attacks.is_hook_by_hand(), true, "resta manuale")
	c.enemies.clear()
	var far := _dummy(c, 12.0)
	_advance(c, 20.0)
	eq(far.r, 12.0, "nemmeno quando torna pronto")
	c.attacks.obey({kind = &"amo", uid = far.uid})
	_advance(c, 1.05)
	near(far.r, 4.0, 0.001)
	eq(c.attacks.is_hook_by_hand(), true)
	c.enemies.clear()
	far = _dummy(c, 12.0)
	_advance(c, 10.0)
	eq(c.attacks.can_obey({kind = &"auto"}), true)
	c.attacks.obey({kind = &"auto"})
	eq(c.attacks.has_order(), false)
	_advance(c, 1.05)
	near(far.r, 4.0, 0.001, "di nuovo da solo")


## Manuale, da solo prende solo il Palombaro che sta per sparire, e resta manuale. Se si ricarica gli scappa. Chi corre, il
## Soffio, il Banco e il Relitto aspettano chi gioca.
func test_by_hand_still_hangs_the_diver() -> void:
	for ready: bool in [true, false]:
		var c := _boss(&"palombaro")
		c.state.hook_by_hand = true
		if not ready:
			c.attacks._hook_t.fill(5.0)
		c.damage(c.enemies[0], c.enemies[0].max_hp, &"pescatore")
		eq(c.enemies[0].is_hung, ready)
		eq(_events(c, &"dive").size(), 0 if ready else 1)
		eq(c.attacks.is_hook_by_hand(), true)
		_advance(c, 1.6)
		eq(_events(c, &"dive").size(), 1, "sparisce lo stesso")
	for kind: StringName in [&"soffio", &"banco"]:
		var c := _boss(kind)
		c.state.hook_by_hand = true
		_snap(c)
		c.damage(c.enemies[0], c.enemies[0].max_hp / 2.0, &"pescatore")
		_advance(c, 9.0)
		eq(_events(c, &"hook").size(), 0, kind)


## Automatico, con il Palombaro alla luce l'ultimo amo pronto è per lui: chi corre passa. Un tocco lo lancia lo stesso. Con Due
## ami uno resta libero. Dopo che è sparito, o se è ancora nel buio, non si tiene più niente.
func test_keeps_a_hook_for_the_diver() -> void:
	var c := _boss(&"palombaro")
	var runner := _snap(c)
	eq(c.is_stuck(runner), false, "passa")
	eq(c.attacks.hook_ready(), true)
	c.damage(c.enemies[0], c.enemies[0].max_hp, &"pescatore")
	eq(c.enemies[0].is_hung, true)
	c = _boss(&"palombaro")
	runner = _snap(c)
	c.attacks.obey({kind = &"amo", uid = runner.uid})
	eq([c.is_stuck(runner), c.attacks.hook_ready()], [true, false], "un tocco")
	c = _boss(&"palombaro", [&"due_ami"])
	eq([c.is_stuck(_snap(c)), c.is_stuck(_snap(c))], [true, false], "il secondo è per lui")
	c.damage(c.enemies[0], c.enemies[0].max_hp, &"pescatore")
	eq(c.enemies[0].is_hung, true)
	for gone: bool in [false, true]:
		c = _boss(&"palombaro")
		if gone:
			c.enemies[0].act = 1
		else:
			c.enemies[0].r = 12.0
		c.step()
		eq(c.is_stuck(_snap(c)), true, "già tornato" if gone else "nel buio")
	c = _boss(&"soffio")
	eq(c.is_stuck(_snap(c)), true, "per gli altri boss no")


## Automatico, un tocco lancia subito a lui, e l'amo resta automatico.
func test_a_throw_keeps_it_automatic() -> void:
	for boss: bool in [false, true]:
		var c := _boss(&"palombaro") if boss else _alone()
		var e := c.enemies[0] if boss else _dummy(c, 5.0)
		c.step()
		var bar: float = c.state.growth[&"pescatore"]
		c.attacks.obey({kind = &"amo", uid = e.uid})
		near(e.hook_t, 0.5 if boss else 1.0)
		eq(_events(c, &"hook")[0].caught, false)
		near(c.state.growth[&"pescatore"], bar)
		eq(c.attacks.has_order(), false)


## Un lancio che non si può fare non cambia niente, in nessuno dei due modi.
func test_refused_throws() -> void:
	for by_hand: bool in [false, true]:
		var c := _alone()
		c.state.hook_by_hand = by_hand
		var dark := _dummy(c, 9.0)
		dark.kind = Wreck.SHIP
		c.step()
		c.attacks.obey({kind = &"amo", uid = dark.uid})
		var e := _dummy(c, 5.0)
		c.step()
		c.attacks.obey({kind = &"amo", uid = e.uid})
		c.attacks.obey({kind = &"amo", uid = e.uid})
		eq(_events(c, &"hook_refused").map(func(event: Dictionary) -> StringName: return event.why), [&"nobody", &"recharge"])
		eq(c.attacks.is_hook_by_hand(), by_hand)
	eq(Orders.is_possible({kind = &"amo", uid = 3}, &"pescatore"), true)
	eq(Orders.is_possible({kind = &"amo", uid = 3}, &"becchino"), false)
	eq(Orders.is_possible({kind = &"amo"}, &"pescatore"), false)
	# Nelle partite salvate prima c'è ancora.
	eq(Orders.is_standing_possible({kind = &"amo"}, &"pescatore"), true)
	eq(Orders.is_standing_possible({kind = &"amo"}, &"cerusico"), false)


# --- Dal buio ---

## Da solo, quando alla luce non c'è nessuno, tira il più vicino: in un secondo è a 4 metri dal faro, o appena dentro la luce se
## è più corta, poi resta fermo un altro secondo, e chi combatte colpisce lui.
func test_fishes_from_the_dark() -> void:
	for case: Array in [[&"stretta", 3.5], [&"media", 4.0], [&"larga", 4.0]]:
		var c := _alone(case[0])
		var far := _dummy(c, 13.5)
		var near_one := _dummy(c, 12.0, PI)
		c.step()
		eq(_events(c, &"fished").map(func(event: Dictionary) -> int: return event.uid), [near_one.uid], case[0])
		eq(c.is_stuck(near_one), false, "finché lo tira non è bloccato")
		_advance(c, 0.5)
		near(near_one.r, (12.0 + case[1]) / 2.0, 0.01, "a metà strada")
		_advance(c, 0.5)
		near(near_one.r, case[1], 0.001)
		near(near_one.hook_t, 1.0, 0.051)
		eq(_events(c, &"landed").size(), 1)
		near(c.state.growth[&"pescatore"], 0.05 * Bands.strength(case[0]), 0.0201, case[0])
		eq(far.r, 13.5)
		c.attacks._attack_t = 0.0
		c.events.clear()
		c.step()
		eq(_events(c, &"hit")[0].uid, near_one.uid)
		_advance(c, 10.0)
		eq(_events(c, &"fished").size(), 0, "alla luce c'è già qualcuno")


## Un Levriero tirato alla luce non scatta: è già preso. E una Falena intanto non la accorcia.
func test_dragged_ones_do_not_snap() -> void:
	for kind: StringName in [&"levriero", &"falena"]:
		var c := _alone()
		var e := _walker(c, 12.0, kind)
		_advance(c, 1.05)
		near(c.light, 8.0)
		near(e.r, 4.0, 0.001, kind)
		eq(_events(c, &"hook").size(), 0)
		near(c.state.growth[&"pescatore"], 0.05, 0.0101)


## Un tocco sugli occhi pesca lui, anche se alla luce c'è altro da colpire: arrivato, la fiocina cambia bersaglio.
func test_fishes_who_you_touch() -> void:
	var c := _alone()
	var lit := _dummy(c, 5.0)
	_dummy(c, 10.0, 1.0)
	var chosen := _dummy(c, 13.0, 2.0)
	_hits(c)
	eq(c.attacks.targets(), [lit] as Array[Enemy])
	c.attacks.obey({kind = &"amo", uid = chosen.uid})
	eq(c.attacks.has_order(), false)
	eq(c.attacks.hook_ready(), false)
	_advance(c, 1.05)
	eq(c.attacks.targets(), [chosen] as Array[Enemy])


## Un boss lo tira solo se lo chiede chi gioca. Arriva come gli altri e resta fermo mezzo secondo. Il Relitto non si muove.
func test_pulls_bosses_when_asked() -> void:
	for kind: StringName in [&"palombaro", &"soffio", &"banco", &"nenia"]:
		var c := _alone()
		c.attacks._attack_t = INF
		var e := _walker(c, 12.0, kind)
		_advance(c, 1.0)
		eq(_events(c, &"fished").size(), 0, "%s: da solo no" % kind)
		c.attacks.obey({kind = &"amo", uid = e.uid})
		eq(c.attacks.has_order(), false, kind)
		_advance(c, 1.0)
		near(e.r, 4.0, 0.001, kind)
		near(e.stun_t, 0.5, 0.051, kind)
		near(c.state.growth[&"pescatore"], 0.05, 0.0001)
		_advance(c, 9.0)
		eq(_events(c, &"fished").size(), 1, "%s: una volta sola" % kind)
	var with_ship := _alone()
	var ship := _dummy(with_ship, 12.0)
	ship.kind = Wreck.SHIP
	eq(with_ship.attacks.can_fish(ship), false)


## Il Palombaro che arriva alla soglia mentre è tirato si tuffa lo stesso: la lenza lo perde, e torna dal buio camminando.
func test_diver_slips_the_line() -> void:
	var c := _alone()
	c.attacks._attack_t = INF
	var e := c.spawn(&"palombaro", 0.0, 12.0)
	c.attacks.obey({kind = &"amo", uid = e.uid})
	_advance(c, 0.9)
	ok(e.haul_t > 0.0 and e.r < c.light)
	c.damage(e, e.max_hp, &"pescatore")
	eq(_events(c, &"dive").size(), 1)
	eq([e.haul_t, e.is_hung, e.act], [0.0, false, 1])
	near(e.r, e.data.torna.da_m)
	_advance(c, 1.0)
	eq(_events(c, &"fished").size(), 1, "non lo riprende da solo")


## Tirare la Nenia mentre canta la interrompe: il mondo riparte, e il canto ricomincia da dov'era quando si libera.
func test_pulling_the_singer_breaks_the_hush() -> void:
	var c := _alone()
	c.attacks._attack_t = INF
	c.attacks._hook_t.fill(20.0)
	var singer := c.spawn(&"nenia", 0.0, 12.0)
	c.veil.fallen.append(&"naufrago")
	c.veil.sing_in(0.1)
	while not singer.is_singing:
		c.step()
	eq(c.veil.is_hushed(), true)
	c.attacks._hook_t.fill(0.0)
	c.attacks.obey({kind = &"amo", uid = singer.uid})
	eq(c.veil.is_hushed(), false)
	_advance(c, 1.2)
	near(singer.r, 4.0, 0.001)
	eq(c.veil.is_hushed(), false, "ancora ferma")
	_advance(c, 0.5)
	eq(c.veil.is_hushed(), true, "ricomincia")
	_advance(c, 3.0)
	eq(singer.songs, 1)


## Chi si rialza non è ancora in piedi.
func test_who_he_cannot_fish() -> void:
	var c := _alone()
	var e := _dummy(c, 10.0)
	c.state.hook_by_hand = true
	_advance(c, 1.0)
	eq(c.attacks.can_fish(e), true)
	e.rise_t = 1.0
	eq(c.attacks.can_fish(e), false)
	e.rise_t = 0.0
	e.r = 7.9
	eq(c.attacks.can_fish(e), false, "alla luce lo si aggancia")
	e.r = 10.0
	c.light = 0.0
	eq(c.attacks.can_fish(e), false, "a lampada spenta")


## La lenza è più forte della Risacca: chi è tirato non torna indietro. Se la luce se ne va, lo perde.
func test_line_wins_over_the_push() -> void:
	var c := _with_team([&"pescatore", &"guardiano", &"veggente"])
	var e := _dummy(c, 12.0, 0.0, false)
	_advance(c, 1.05)
	near(e.r, 4.0, 0.001)
	near(e.push_left_m, 0.0)
	c = _alone()
	e = _dummy(c, 12.0)
	_advance(c, 0.5)
	ok(e.haul_t > 0.0)
	c.light = 0.0
	eq(c.attacks.pull(e), false)
	eq(e.haul_t, 0.0)


# --- La rete ---

func test_net() -> void:
	for mode: StringName in [&"media", &"larga", &"stretta"]:
		var c := _helped(&"becchino", mode)
		var e := _walker(c, c.light - 0.01)
		e.data = e.data.merged({velocita = 0.0}, true)
		c.step()
		var on := mode != &"stretta"
		eq(_events(c, &"net").size(), 1 if on else 0, mode)
		if not on:
			continue
		near(HUGE_HP - e.hp, 0.02 * Bands.strength(mode) * HUGE_HP, 100.0, mode)
		near(_events(c, &"net")[0].duration_s, minf(1.0, 0.7 * Bands.strength(mode)), 0.0001)
		_advance(c, 3.0)
		eq(_events(c, &"net").size(), 1, "una volta sola")


func test_net_limits() -> void:
	var s := _helped(&"becchino", &"media", [&"voci_nella_nebbia"]).state
	s.growth[&"pescatore"] = 1.0
	near(Abilities.net_s(s, false), 1.0)
	near(Abilities.net_s(s, true), 0.5)
	near(Abilities.net_share(s, false), 0.08)
	near(Abilities.net_share(s, true), 0.02)
	eq(Abilities.is_passive_capped(s, &"pescatore", false), true)


## Può uccidere, e chi si divide morendo non confonde il giro. L'uccisione non è di chi combatte.
func test_net_kills() -> void:
	var c := _with_team([&"cerusico", &"pescatore", &"becchino"])
	c.state.hp = 10.0
	for i in 3:
		var e := c.spawn(&"grappolo", 0.1 * i, 7.5)
		e.hp = 0.5
	c.step()
	eq(_events(c, &"die").size(), 3)
	eq(_events(c, &"split").size(), 3)
	eq(_events(c, &"suture").size(), 0, "non l'ha ucciso il Cerusico")


## Prima la spinta, poi la rete: il suo tempo comincia quando la Risacca ha finito.
func test_net_after_the_push() -> void:
	var c := _with_team([&"becchino", &"guardiano", &"pescatore"])
	var e := _walker(c, 7.99)
	c.step()
	var push: float = _events(c, &"wave")[0].push_m
	near(_events(c, &"net")[0].duration_s, 0.7 + push / Db.rules().fasce.spinta_m_s, 0.01)
	_advance(c, push / Db.rules().fasce.spinta_m_s + 0.1)
	eq(c.is_stuck(e), true)


func test_conchiglia_throws_it_again() -> void:
	var c := _helped(&"becchino")
	c.state.artifact = &"conchiglia"
	_dummy(c, 7.0)
	c.step()
	eq(_events(c, &"net").size(), 0)
	eq(c.use_artifact(), true)
	c.step()
	eq(_events(c, &"net").size(), 1)


# --- Le carte ---

func test_piercing_harpoon() -> void:
	var c := _alone(&"larga", [&"fiocina_passante"])
	var first := _dummy(c, 3.0)
	var second := _dummy(c, 4.0)
	var third := _dummy(c, 6.0)
	first.hp = 20.0
	second.hp = 34.0
	var hits := _hits(c)
	eq(hits.map(func(event: Dictionary) -> int: return event.uid), [first.uid, second.uid, third.uid])
	# 60, ne avanzano 40 e passano tutti. Poi ne avanzano 6.
	near(hits[1].amount, 40.0, 0.001)
	near(hits[2].amount, 6.0, 0.001)
	eq(c.enemies, [third] as Array[Enemy])


func test_two_hooks() -> void:
	var c := _alone(&"larga", [&"due_ami"])
	eq([c.is_stuck(_snap(c)), c.is_stuck(_snap(c)), c.is_stuck(_snap(c))], [true, true, false])
	eq(_events(c, &"hook").map(func(event: Dictionary) -> int: return event.slot), [0, 1])


func test_shallow_water() -> void:
	var c := _alone(&"larga", [&"acque_basse"])
	_dummy(c, 5.0)
	near(_hits(c)[0].amount, 60.0 * 1.3, 0.001)
	near(c.state.growth[&"pescatore"], 0.005, 0.00001)


func test_soft_bottom() -> void:
	_each_way(&"fondale_molle", &"becchino", func(c: Combat) -> void:
		near(Abilities.longer_hold_s(c.state, false), 0.3)
		near(Abilities.longer_hold_s(c.state, true), 0.1))
	var c := _with_team([&"becchino", &"pescatore", &"veggente"], &"larga", [&"fondale_molle"])
	var e := _dummy(c, 5.0)
	c.step()
	near(e.stun_t, 3.0 + 0.3, 0.06, "la Fossa")
	c = _with_team([&"veggente", &"pescatore", &"becchino"], &"larga", [&"fondale_molle"])
	_dummy(c, 7.0, 0.0, false)
	_dummy(c, 3.0, 0.0, false)
	c.step()
	near(_events(c, &"net")[0].duration_s, 1.0, 0.0001)
	near(_events(c, &"hands")[0].duration_s, Abilities.hands_s(c.state, false) + 0.3, 0.0001)


func test_sea_graveyard() -> void:
	_each_way(&"cimitero_di_mare", &"becchino", func(c: Combat) -> void:
		var free_one := _dummy(c, 5.0)
		var before: Dictionary = c.state.growth.duplicate()
		_kill(c, free_one)
		near(c.state.growth[&"pescatore"], before[&"pescatore"])
		var held := _dummy(c, 5.0)
		held.stun_t = 1.0
		_kill(c, held)
		for hero: StringName in [&"becchino", &"pescatore"]:
			near(c.state.growth[hero], before[hero] + 0.01, 0.0001, hero))


func test_still_water() -> void:
	_each_way(&"acque_ferme", &"veggente", func(c: Combat) -> void:
		near(c._slow(_dummy(c, 5.0)), 0.15)
		near(c._slow(_dummy(c, 3.0)), 0.0)
		near(c._slow(_dummy(c, 7.0)), 0.0))


func test_blood_in_the_water() -> void:
	_each_way(&"sangue_nell_acqua", &"veggente", func(c: Combat) -> void:
		var e := _dummy(c, 7.0)
		near(c.attacks.vulnerability(e), 0.0)
		e.hp = 0.49 * e.max_hp
		near(c.attacks.vulnerability(e), 0.2)
		e.is_boss = true
		near(c.attacks.vulnerability(e), 0.0))


## Amo o rete, quando lasciano sbalzano verso il buio: le creature di 2 metri, i boss di 1. Chi pende dalla corda no, sparisce.
func test_tug() -> void:
	_each_way(&"strappo", &"guardiano", func(c: Combat) -> void:
		for boss: bool in [false, true]:
			for what: String in ["hook_t", "net_t"]:
				var e := _dummy(c, 4.0)
				e.is_boss = boss
				c.attacks._hook_t.fill(INF)
				near(c.attacks.vulnerability(e), 0.0, 0.0001, "niente danni in più")
				e.set(what, 0.1)
				_advance(c, 1.0)
				near(e.r, 5.0 if boss else 6.0, 0.001, what)
				c.enemies.erase(e))


## Tirato dal buio a 4 metri, tenuto, sbalzato a 6: è ancora alla luce, e non riparte nessun giro.
func test_tug_after_the_pull() -> void:
	var c := _with_team([&"pescatore", &"guardiano", &"becchino"], &"larga", [&"strappo"])
	var e := _dummy(c, 12.0)
	_advance(c, 1.05)
	near(e.r, 4.0, 0.001)
	_advance(c, 1.5)
	near(e.r, 6.0, 0.001)
	_advance(c, 20.0)
	near(e.r, 6.0, 0.001)
	eq(_events(c, &"fished").size(), 1)


## Sbalzare la Nenia mentre canta la interrompe un momento, come la Risacca. Poi riprende.
func test_tug_interrupts_the_song() -> void:
	var c := _with_team([&"pescatore", &"guardiano", &"becchino"], &"larga", [&"strappo"])
	c.attacks._attack_t = INF
	c.attacks._hook_t.fill(INF)
	var singer := c.spawn(&"nenia", 0.0, 6.0)
	singer.bands_entered.assign(Bands.ALL)
	c.veil.fallen.append(&"naufrago")
	c.veil.sing_in(0.1)
	while not singer.is_singing:
		c.step()
	singer.hook_t = 0.1
	singer.stun_t = 0.1
	_advance(c, 0.1)
	eq([c.veil.is_hushed(), singer.is_singing], [false, true])
	_advance(c, 0.3)
	near(singer.r, 7.0, 0.05)
	eq(c.veil.is_hushed(), true)
	_advance(c, 3.0)
	eq(singer.songs, 1)


## Con la Stretta chi è sbalzato torna nel buio e può essere ripescato: intanto prende colpi, e il giro finisce.
func test_tug_has_an_end() -> void:
	for cards: Array in [[&"strappo"], [&"strappo", &"due_ami"]]:
		var c := _with_team([&"pescatore", &"guardiano", &"becchino"], &"stretta", cards)
		c.state.growth[&"pescatore"] = 1.0
		c.state.hero_upgrades[&"lenza_corta"] = 3
		var e := c.spawn(&"naufrago", 0.0, 12.0)
		e.max_hp = 600.0
		e.hp = 600.0
		while e.hp > 0.0 and c.t < 60.0:
			c.step()
		ok(e.hp <= 0.0, "morto dopo %.0f s" % c.t)


func test_black_water() -> void:
	_each_way(&"acqua_nera", &"guardiano", func(c: Combat) -> void:
		near(c._slow(_dummy(c, 7.0)), 0.0)
		near(c._slow(_dummy(c, 10.5)), 0.3)
		near(c._slow(_dummy(c, 11.5)), 0.0))


func test_fresh_catch() -> void:
	_each_way(&"pescato_fresco", &"cerusico", func(c: Combat) -> void:
		c.state.hp = 10.0
		for r: float in [3.0, 5.0, 7.0]:
			c.damage(_dummy(c, r), 2.0 * HUGE_HP, &"nessuno")
		near(c.state.hp, 12.0))


func test_lifeline() -> void:
	_each_way(&"cima_di_salvataggio", &"cerusico", func(c: Combat) -> void:
		var first := _walker(c, 0.6)
		first.bands_entered.assign(Bands.ALL)
		var second := _walker(c, 1.0)
		second.bands_entered.assign(Bands.ALL)
		c.attacks._attack_t = INF
		c.attacks._fossa_t = INF
		_advance(c, 2.0)
		eq(_events(c, &"line").map(func(event: Dictionary) -> int: return event.uid), [first.uid])
		eq(_events(c, &"tower_hit").filter(func(event: Dictionary) -> bool: return event.uid == first.uid).size(), 0)
		ok(not _events(c, &"tower_hit").is_empty(), "il secondo colpisce"))


## Nel duello di un altro la rete e le sue carte non fanno nulla.
func test_duels_ignore_him() -> void:
	var s := RunState.new_run(5)
	s.char_order.assign([&"becchino", &"pescatore", &"veggente"])
	s.cards.append_array([&"fondale_molle", &"cimitero_di_mare", &"sangue_nell_acqua"] as Array[StringName])
	s.duel = Db.nemesis_of(&"becchino")
	var duel := Duel.create(s)
	for card in s.cards:
		eq(duel.attacks._synergy_on(card), false, card)


## Il simulatore fa gli stessi conti in fretta: deve dare lo stesso combattimento.
func test_fast_combat_is_the_same() -> void:
	for team: Array in [[&"pescatore", &"guardiano", &"veggente"], [&"guardiano", &"pescatore", &"cerusico"], [&"veggente", &"becchino", &"pescatore"]]:
		var results: Array = []
		for fast: bool in [false, true]:
			var s := RunState.new_run(11)
			s.char_order.assign(team)
			s.round = 5
			for card in Db.ids(&"carte"):
				if Db.card(card).tipo == &"sincronia" and &"pescatore" in Db.card(card).di and Db.card(card).di.all(
						func(hero: StringName) -> bool: return hero in team):
					s.cards.append(card)
			var c: Combat = FastController.FastCombat.new(s, RoundGen.generate(s)) if fast else Combat.new(s, RoundGen.generate(s))
			while not c.finished:
				c.step()
			results.append([c.tick, s.hp, s.growth, s.eyes, c.repaired, c.won])
		eq(results[0], results[1], str(team))


# --- Aiuti ---

static func _edge(mode: StringName) -> float:
	return 5.0 if mode == &"media" else 7.0


func _alone(mode := &"larga", cards: Array = []) -> Combat:
	return _with_team(TRIO, mode, cards)


func _helped(active: StringName, mode := &"larga", cards: Array = []) -> Combat:
	var third := HEROES.filter(func(hero: StringName) -> bool: return hero != active and hero != &"guardiano")
	return _with_team([active, &"pescatore", third[0]], mode, cards)


## Un boss fermo nel Centro, già alla luce.
func _boss(kind: StringName, cards: Array = []) -> Combat:
	var c := _alone(&"larga", cards)
	var e := c.spawn(kind, 0.0, 5.0)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.bands_entered.assign(Bands.ALL)
	c.attacks._attack_t = INF
	c.step()
	c.events.clear()
	return c


## Un Levriero che entra adesso nella luce, e poi non si muove più.
func _snap(c: Combat, from := 8.0, kind := &"levriero") -> Enemy:
	c.attacks._attack_t = INF
	var e := _walker(c, from, kind)
	e.data = e.data.merged({velocita = 0.0}, true)
	e.bands_entered.assign(Bands.ALL)
	c.step()
	return e


## Una carta in coppia deve valere con ciascuno dei due in campo, e quando aiutano tutti e due.
func _each_way(card: StringName, partner: StringName, check: Callable) -> void:
	var third: StringName = HEROES.filter(func(hero: StringName) -> bool: return hero != partner)[0]
	for team: Array in [[&"pescatore", partner, third], [partner, &"pescatore", third], [third, partner, &"pescatore"]]:
		# Con la Media il Centro è spento: la Veggente aiuta solo con la Larga.
		var c := _with_team(team, &"larga", [card])
		c.attacks._attack_t = INF
		eq(c.state.synergy_on(card), true, "%s con %s in campo" % [card, team[0]])
		check.call(c)
