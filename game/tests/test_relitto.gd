extends TestCase
## Il Relitto e i suoi. I numeri stanno in relitto.json e cambiano
## con il bilanciamento: qui si leggono da lì, e si provano le regole. Dove servono numeri fissi si impongono.

const TICK := Combat.TICK
const HUGE_HP := 1e6
const SHIP := Wreck.SHIP
const ROWER := Wreck.ROWER
const CAULKER := Wreck.CAULKER
## Quanto è lungo e mezzo largo lo scafo disegnato, remi compresi, in metri.
const HULL := Vector2(7.3, 4.5)


# --- Quando arriva ---

func test_orders_of_the_free_game() -> void:
	var orders := RunState.boss_orders()
	eq(orders.size(), 48)
	eq(RunState.boss_orders(Db.first_bosses()).size(), 6, "senza di lui e della Nenia sono quelli di sempre")
	var drawn := {}
	for number in 800:
		drawn[RunState.new_run(number).boss_order] = true
	eq(drawn.size(), 48, "capitano tutti")
	for order: Array in orders:
		ok(order in drawn, str(order))
		ok(order[0] != SHIP and order.size() == 3, str(order))
		for boss: StringName in order:
			eq(order.count(boss), 1, str(order))


func test_only_in_the_free_game() -> void:
	eq(Db.first_bosses(), [&"palombaro", &"soffio", &"banco"])
	for number: int in range(1, Nights.count() + 1) + [Maps.FIRST, Maps.FIRST + 1]:
		ok(SHIP not in Nights.bosses(number) + Nights.together(number), "notte %d" % number)
	for path in [["boss.relitto.ondate", [{fase = 1, rematori = [1, 1], calafati = [0, 0]}], "manca a_m"],
			["boss.relitto.ondate", [{fase = 4, rematori = [1, 1], calafati = [0, 0]}], "fase: non esiste"],
			["boss.relitto.ondate", [{fase = 3, rematori = [1], calafati = [0, 0]}], "rematori: servono due numeri"]]:
		Db.override(path[0], path[1])
		ok(path[2] in "\n".join(Db.validate()), "%s: %s" % [path[2], Db.validate()])
		Db.reset()


## Le partite libere cominciate prima di lui restano valide. Al quinto round non può esserci.
func test_saved_orders() -> void:
	var data := RunState.new_run(3).to_dict()
	for case: Array in [[[&"banco", &"soffio", &"palombaro"], true], [[&"banco", SHIP, &"palombaro"], true],
			[[&"banco", &"soffio", SHIP], true], [[SHIP, &"soffio", &"banco"], false], [[&"banco", SHIP, SHIP], false],
			[[&"banco", SHIP], false]]:
		data.boss_order = Array(case[0], TYPE_STRING_NAME, &"", null)
		eq(SaveStore._value_problem(data) == "", case[1], str(case[0]))


## Nel suo round ci sono solo lui e i suoi, tutti dallo stesso lato: si vede anche in preparazione.
func test_only_his_crew() -> void:
	for number: int in [10, 15]:
		var s := _state(number)
		var result := RoundGen.generate(s)
		eq(result.bosses, [SHIP])
		var first: int = Db.boss(SHIP).ondate[0].rematori[int(number == 15)]
		eq(result.groups.map(func(group: Dictionary) -> int: return group.enemies.size()), [first, 0, 0])
		ok(result.groups[0].enemies.all(func(id: StringName) -> bool: return id == ROWER))
		var shown := RoundGen.preview(s)
		eq([shown.kinds, shown.bosses, shown.boss_sides], [[ROWER], [SHIP], [Wreck.side()]])


func test_falo_adds_rowers() -> void:
	var s := _state(10)
	var usual := Wreck.rowers(s)
	s.cards.append(&"falo")
	var more := Wreck.rowers(s)
	ok(_sum(more) > _sum(usual), "%s, %s" % [more, usual])
	Db.override("boss.relitto.ondate", [{fase = 1, a_m = 14, rematori = [1, 1], calafati = [0, 0]}])
	eq(Wreck.rowers(s), [2], "almeno uno in più")
	Db.reset()


## Se al suo posto arriva una Nemesi, o se nei dati non ha ondate, ci sono le creature di sempre.
func test_common_creatures_without_his_crew() -> void:
	var s := _state(10)
	s.nemeses.round = 10
	var result := RoundGen.generate(s)
	eq(result.bosses, [])
	ok(result.groups.all(func(group: Dictionary) -> bool: return not group.enemies.is_empty() and ROWER not in group.enemies))
	s.nemeses.round = 0
	Db.override("boss.relitto.ondate", [])
	eq(RoundGen.generate(s), {groups = result.groups, bosses = [SHIP]})
	var c := _fight(s)
	c.step()
	eq(c.enemies.filter(func(e: Enemy) -> bool: return e.kind == SHIP).size(), 1, "lui c'è lo stesso")
	ok(c.enemies.size() > 1)
	Db.reset()


# --- Le ondate e il riparo ---

func test_he_comes_with_the_first_wave() -> void:
	var c := _combat()
	c.step()
	var ship := c.enemies[0]
	eq([ship.kind, ship.angle, ship.portholes], [SHIP, Wreck.side(), Db.boss(SHIP).affonda.oblo])
	near(ship.r, 14.0 - ship.data.velocita * TICK)
	near(ship.max_hp, Db.boss(SHIP).salute * Db.rules().boss.moltiplicatori_salute[1])
	eq(_of(c, ROWER).size(), Db.boss(SHIP).ondate[0].rematori[0])
	var sides := {}
	for e in _of(c, ROWER):
		var at := _from(ship, e)
		ok(e.is_hiding and at.x > ship.r + HULL.x, "dietro lo scafo")
		ok(absf(at.y) <= ship.data.ombra_mezza_m, "nella sua ombra")
		sides[signf(at.y)] = true
	eq(sides.size(), 2, "da tutte e due le parti")


## Un'ondata parte quando lui arriva alla sua distanza.
func test_waves_follow_his_way() -> void:
	var c := _combat()
	c.step()
	for wave: Dictionary in Db.boss(SHIP).ondate.filter(func(w: Dictionary) -> bool: return w.fase == Wreck.COMING and w.a_m < 14.0):
		var ship := c.wreck.ship
		ship.r = wave.a_m + 0.1
		c.step()
		var before := c.enemies.size()
		ship.r = wave.a_m
		c.step()
		eq(c.enemies.size() - before, wave.rematori[0] + wave.calafati[0], "a %s m" % wave.a_m)
		for e: Enemy in c.enemies.slice(before):
			ok(e.kind == ROWER or _from(ship, e).x < ship.r + ship.data.ombra_da_m, "i Calafati escono davanti all'ombra")


## I Rematori restano intoccabili dietro di lui finché non è abbastanza vicino, poi escono tutti insieme. Qui stanno dove arriva
## la luce: a proteggerli è la regola, non la distanza.
func test_rowers_hide_behind_him() -> void:
	Db.override("boss.relitto.escono_a_m", 4.0)
	Db.override("boss.relitto.dietro_m", [0.5, 1.5])
	var c := _combat()
	c.step()
	var ship := c.wreck.ship
	ship.r = 4.5
	var rowers := _of(c, ROWER)
	for e in rowers:
		c.wreck._place(e, ship.r + e.behind_m, e.side_m)
	for i in 30:
		c.step()
		for e in rowers:
			near(_from(ship, e).y, e.side_m, 0.001, "resta in fila")
			ok(_from(ship, e).x > ship.r, "non lo supera")
	ok(rowers.any(func(e: Enemy) -> bool: return e.r <= c.light), "qualcuno è dove arriva la luce")
	for e in rowers:
		var r := e.r
		c.damage(e, 1000.0, &"becchino")
		c.push(e, 2.0)
		eq([e.hp, e.push_left_m, e.lit, e.entered, c.band_of(e), c.attacks.can_hit(e), c.attacks.can_trap(e)],
				[e.max_hp, 0.0, false, false, &"", false, false], "a %.1f m" % r)
	ship.r = 4.0
	c.step()
	ok(rowers.all(func(e: Enemy) -> bool: return not e.is_hiding), "escono tutti insieme")
	_advance(c, 15.0)
	ok(rowers.all(func(e: Enemy) -> bool: return _from(ship, e).x < ship.r and e.entered), "e lo superano")
	c.damage(rowers[0], 1000.0, &"becchino")
	eq(rowers[0].hp, 0.0)
	Db.reset()


## Usciti, non attraversano lo scafo: lo costeggiano da tutte e due le parti, e solo dopo la prua vanno al faro. Nemmeno
## fermati o spinti a metà strada.
func test_rowers_go_round_his_flanks() -> void:
	for held: bool in [false, true]:
		var c := _combat()
		c.step()
		var ship := c.wreck.ship
		var rowers := _of(c, ROWER)
		ship.r = ship.data.escono_a_m + 0.01
		for e in rowers:
			c.wreck._place(e, ship.r + e.behind_m, e.side_m)
		_advance(c, 0.1)
		ok(rowers.all(func(e: Enemy) -> bool: return e.is_rounding and not e.is_hiding))
		var passed := {}
		for i in roundi(60.0 / TICK):
			c.step()
			if held and i == roundi(10.0 / TICK):
				rowers[0].stun_t = 3.0
				c.push(rowers[1], 2.0)
			for e in rowers:
				var at := _from(ship, e)
				ok(at.x <= ship.r + 0.001 or at.x >= ship.r + HULL.x or absf(at.y) > HULL.y, "nello scafo: %s" % at)
				if not e.is_rounding and e.uid not in passed:
					passed[e.uid] = at.y
					ok(absf(at.y) >= ship.data.fianco_m[0] - 0.5, "alla prua è ancora di lato: %s" % at)
		eq(passed.size(), rowers.size(), "passano tutti")
		for side: float in [-1.0, 1.0]:
			ok(passed.values().any(func(y: float) -> bool: return signf(y) == side), "da tutte e due le parti")
		for e in rowers:
			near(e.r, Db.rules().nemici.contatto_m, 0.001, "e arrivano al faro")


## Affondato lui, o caduto, non c'è più niente da aggirare.
func test_rowers_go_straight_without_him() -> void:
	for dies: bool in [false, true]:
		var c := _combat()
		_advance(c, 1.0)
		c.wreck.ship.act = int(dies)
		c.damage(c.wreck.ship, HUGE_HP, &"becchino")
		var e := _of(c, ROWER)[0]
		var angle := e.angle
		var r := e.r
		_advance(c, Db.enemy(ROWER).strappo.ciclo_s)
		eq([e.is_hiding, e.is_rounding, e.angle], [false, false, angle])
		ok(e.r < r)


## Dietro di lui è buio per tutti, non solo per i Rematori, in una striscia larga quanto lui. Davanti, di lato e sopra lo scafo
## no, e nemmeno ai fianchi del faro quando lui è vicino.
func test_his_shadow() -> void:
	var c := _alone(2.0)
	c.state.light_mode = &"larga"
	var data := c.wreck.ship.data
	var half: float = data.ombra_mezza_m
	var from: float = 2.0 + data.ombra_da_m
	var all: Array[Enemy] = []
	for at: Vector2 in [Vector2(from + 0.5, 0.0), Vector2(from + 0.5, half - 0.1), Vector2(from + 0.5, half + 0.1),
			Vector2(from - 0.1, 0.0), Vector2(1.0, 2.8), Vector2(1.5, 0.0), Vector2(-from - 0.5, 0.0)]:
		var e := c.spawn(&"naufrago", 0.0, 1.0)
		c.wreck._place(e, at.x, at.y)
		all.append(e)
	c.step()
	eq(all.map(func(e: Enemy) -> bool: return e.lit), [false, false, true, true, true, true, true])
	eq(all.map(c.is_untouchable), [true, true, false, false, false, false, false])
	var behind := all[0]
	ok(behind not in Artifacts.touched(_with(c, &"ampolla")), "nemmeno l'Ampolla lo raggiunge")
	# Nemmeno un'esplosione lo tocca.
	c.attackers_enabled = true
	c.attacks._explode(all[3])
	eq(behind.hp, behind.max_hp)
	c.attackers_enabled = false
	c.damage(c.wreck.ship, HUGE_HP, &"becchino")
	c.step()
	ok(behind.lit, "affondato lui, l'ombra non c'è più")


# --- Al faro ---

## Si ferma prima degli altri, per non coprire il faro, e da lì colpisce. Chi combatte lo raggiunge sempre: è nel Cuore, e la
## luce non si accorcia mai tanto da lasciarlo fuori.
func test_he_stops_farther_and_strikes() -> void:
	var stop: float = Db.boss(SHIP).si_ferma_m
	ok(stop > Db.rules().nemici.contatto_m and stop <= Db.rules().luce.effettiva_min_m and stop <= Db.rules().fasce.cuore_m)
	var c := _alone(stop + 0.05)
	c.state.light_mode = &"stretta"
	var ship := c.wreck.ship
	ok(not c.is_at_tower(ship))
	var hp := c.state.hp
	_advance(c, 1.0)
	eq([ship.r, c.is_at_tower(ship), c.band_of(ship), c.attacks.can_hit(ship)], [stop, true, &"cuore", true])
	ok(c.state.hp < hp, "colpisce")
	c.push(ship, 1.0)
	_advance(c, 0.5)
	ok(ship.r > stop and not c.is_at_tower(ship), "si può ancora respingere")
	_advance(c, 5.0)
	eq(ship.r, stop, "e torna lì")


## Chi guarda prima chi colpisce il faro si volta anche verso di lui, e la Cima lo ferma quando arriva.
func test_what_counts_him_at_the_tower() -> void:
	var stop: float = Db.boss(SHIP).si_ferma_m
	for hero: StringName in [&"veggente", &"pescatore"]:
		var c := _alone(stop)
		c.state.char_order.assign([&"becchino", hero, &"guardiano"])
		c = _keep(c)
		var ship := c.wreck.ship
		ship.hp = 1.0
		var near_one := c.spawn(&"naufrago", 0.0, stop - 0.5)
		c.step()
		eq(c.attacks._most_healthy() if hero == &"veggente" else c.attacks._nearest_kept(), ship, hero)
		near_one.r = Db.rules().nemici.contatto_m
		eq([c.is_at_tower(near_one), c.is_at_tower(ship)], [true, true])
	var s := _state(10)
	s.char_order.assign([&"cerusico", &"pescatore", &"guardiano"])
	s.cards.append(&"cima_di_salvataggio")
	var held := _fight(s)
	held.step()
	held.wreck.begin_alone(held.wreck.ship)
	held.enemies.assign([held.wreck.ship])
	held.wreck.ship.r = stop + 0.001
	held.wreck.ship.hp = held.wreck.ship.max_hp
	held.events.clear()
	held.step()
	eq(_types(held).count(&"line"), 1, "la Cima")


# --- Affonda e torna ---

func test_he_sinks_at_half_health() -> void:
	var c := _combat()
	_advance(c, 1.0)
	var ship := c.wreck.ship
	ship.r = 6.0
	c.step()
	var caulker := c.spawn(CAULKER, ship.angle, 5.0)
	var oil := c.state.oil
	ship.stun_t = 2.0
	ship.marked = true
	ship.was_pushed = true
	c.events.clear()
	c.damage(ship, HUGE_HP, &"becchino")
	near(ship.hp, ship.max_hp * Db.boss(SHIP).affonda.sotto_salute[0], 0.001, "un colpo solo non lo uccide")
	eq(_types(c), [&"hit", &"sink"])
	eq([ship.is_sunk, ship.r, ship.portholes, ship.stun_t, ship.marked, ship.was_pushed, ship.bands_entered.is_empty()],
			[true, Db.boss(SHIP).affonda.largo_m, 0, 0.0, false, false, true])
	ok(not _of(c, ROWER).any(func(e: Enemy) -> bool: return e.is_hiding), "i Rematori restano allo scoperto")
	c.step()
	ok(caulker not in c.enemies, "i Calafati vanno giù con lui")
	eq([c.state.oil, c.tally.get(CAULKER, {kills = 0}).kills], [oil, 0], "e non li ha uccisi nessuno")
	var hp := ship.hp
	c.damage(ship, 500.0, &"becchino")
	c.push(ship, 2.0)
	eq([ship.hp, ship.push_left_m], [hp, 0.0], "al largo niente lo tocca")


## Un oblò ogni tanto: all'ultimo torna. Le ondate del largo escono quando sono accesi quanti dice la loro voce.
func test_portholes_bring_him_back() -> void:
	var c := _combat()
	_advance(c, 1.0)
	var ship := c.wreck.ship
	var data: Dictionary = Db.boss(SHIP).affonda
	var waves: Array = Db.boss(SHIP).ondate
	c.damage(ship, HUGE_HP, &"becchino")
	c.events.clear()
	var came := {}
	var per_porthole := roundi(data.oblo_s / TICK)
	for i in range(1, data.oblo * per_porthole):
		var before := c.enemies.size()
		c.step()
		@warning_ignore("integer_division")
		eq(ship.portholes, i / per_porthole, "passo %d" % i)
		eq([ship.is_sunk, ship.r], [true, data.largo_m])
		if c.enemies.size() > before:
			came[ship.portholes] = c.enemies.slice(before)
	var away := waves.filter(func(wave: Dictionary) -> bool: return wave.fase == Wreck.AWAY)
	eq(came.keys(), away.map(func(wave: Dictionary) -> int: return wave.oblo))
	for wave: Dictionary in away:
		eq(came[wave.oblo].size(), wave.rematori[0] + wave.calafati[0])
		var sides := {}
		for e: Enemy in came[wave.oblo]:
			ok(not e.is_hiding, "al largo nessuno li ripara")
			sides[roundi(rad_to_deg(fposmod(e.angle - came[wave.oblo][0].angle + 0.5, TAU)) / 60.0)] = true
		ok(sides.size() >= mini(wave.lati, wave.rematori[0]), "da più lati: %s" % [sides.keys()])
	var before := c.enemies.size()
	c.step()
	eq([ship.is_sunk, ship.portholes], [false, data.oblo])
	near(ship.r, data.largo_m - ship.data.velocita * TICK, 0.001, "riparte da dove aspettava")
	eq(_types(c).count(&"rise"), 1)
	eq(_types(c).count(&"porthole"), data.oblo)
	var last: Dictionary = waves.filter(func(wave: Dictionary) -> bool: return wave.fase == Wreck.BACK)[0]
	eq(c.enemies.size() - before, last.rematori[0] + last.calafati[0], "gli ultimi partono insieme a lui")
	c.damage(ship, HUGE_HP, &"becchino")
	eq([ship in c.enemies, c.wreck.ship], [false, null], "la seconda volta muore")


## Chi non era ancora uscito quando affonda non esce più.
func test_waves_he_did_not_send() -> void:
	var c := _combat()
	_advance(c, 1.0)
	c.damage(c.wreck.ship, HUGE_HP, &"becchino")
	_advance(c, Db.boss(SHIP).affonda.oblo * Db.boss(SHIP).affonda.oblo_s + 1.0)
	var expected := 0
	for wave: Dictionary in Db.boss(SHIP).ondate:
		if wave.fase != Wreck.COMING or wave.a_m >= 14.0:
			expected += wave.rematori[0] + wave.calafati[0]
	eq(c._last_uid - 1, expected)


func test_he_pays_once_and_the_round_ends() -> void:
	var c := _combat()
	_advance(c, 1.0)
	var oil := c.state.oil
	var eyes := c.state.eyes
	var ship := c.wreck.ship
	c.damage(ship, HUGE_HP, &"becchino")
	eq(c.state.oil, oil)
	_advance(c, Db.boss(SHIP).affonda.oblo * Db.boss(SHIP).affonda.oblo_s + 1.0)
	c.damage(ship, HUGE_HP, &"becchino")
	eq([c.state.oil - oil, c.state.eyes - eyes], [Db.boss(SHIP).olio, Db.boss(SHIP).valore_occhi])
	ok(not c.finished, "ci sono ancora i suoi")
	for e: Enemy in c.enemies.duplicate():
		c.damage(e, HUGE_HP, &"becchino")
	eq(c.state.oil - oil, Db.boss(SHIP).olio + c.tally[ROWER].kills * Db.enemy(ROWER).olio)
	c.step()
	ok(c.won)


## La marea non sale, nemmeno dopo di lui.
func test_no_tide() -> void:
	var c := _combat()
	_advance(c, 1.0)
	c.t = Db.rules().marea.inizio_s + 30.0
	var hp := c.state.hp
	_advance(c, 1.0)
	eq([c.state.hp, _types(c).count(&"tide")], [hp, 0])


# --- I suoi ---

## Fermo, e poi di colpo la strada di tutto il giro: in media va alla sua velocità. Tutti nello stesso istante.
func test_rowers_go_by_strokes() -> void:
	var c := _alone(13.0)
	var data: Dictionary = Db.enemy(ROWER)
	var a := c.spawn(ROWER, 0.0, 12.0)
	var b := c.spawn(ROWER, 1.0, 11.0)
	var cycle := roundi(data.strappo.ciclo_s / TICK)
	var stroke := roundi(data.strappo.scatto_s / TICK)
	while c.tick % cycle != cycle - 1:
		c.step()
	var from := a.r
	for i in cycle:
		var before := [a.r, b.r]
		c.step()
		var rows := i >= cycle - stroke
		eq([a.r < before[0], b.r < before[1]], [rows, rows], "passo %d di %d" % [i, cycle])
	near(from - a.r, data.velocita * data.strappo.ciclo_s, 0.001)


## L'amo che coglie un Rematore mentre parte lo prende in pieno.
func test_the_hook_catches_the_stroke() -> void:
	var c := _alone(13.0)
	c.attackers_enabled = true
	c.state.char_order.assign([&"becchino", &"pescatore", &"guardiano"])
	c = _keep(c)
	var e := c.spawn(ROWER, 1.0, 5.5)
	e.hp = HUGE_HP
	var data: Dictionary = Db.enemy(ROWER).strappo
	var cycle := roundi(data.ciclo_s / TICK)
	var stroke := roundi(data.scatto_s / TICK)
	# Il primo giro lo passa tra le mani che lo fermano appena entra.
	_advance(c, data.ciclo_s)
	# La Risacca l'ha ricacciato nel buio, e l'amo è già andato a riprenderlo.
	c.attacks._hook_t.fill(0.0)
	c.events.clear()
	while c.tick % cycle != cycle - stroke:
		c.step()
	var caught := c.events.filter(func(event: Dictionary) -> bool: return event.type == &"hook" and event.uid == e.uid)
	eq(caught.map(func(event: Dictionary) -> bool: return event.caught), [true])
	ok(c.is_stuck(e))


## Il Calafato va alla prua e ripara, fino a un tetto per tutto il round. Il faro non lo tocca.
func test_caulkers_mend_him() -> void:
	var c := _alone(9.0)
	var ship := c.wreck.ship
	var data: Dictionary = Db.enemy(CAULKER).ripara
	ship.hp = ship.max_hp * 0.7
	var e := c.spawn(CAULKER, ship.angle, 9.5)
	_advance(c, 4.0)
	near(e.r, ship.r - data.prua_m, 0.02, "sta alla prua")
	var hp := ship.hp
	c.step()
	near(ship.hp - hp, data.al_secondo * ship.max_hp * TICK)
	_advance(c, 1.2 * data.tetto / data.al_secondo)
	near(c.wreck.mended, data.tetto * ship.max_hp, 0.001, "il tetto")
	near(ship.hp, (0.7 + data.tetto) * ship.max_hp, 0.001)
	ship.act = 1
	c.damage(ship, HUGE_HP, &"becchino")
	var at := e.r
	_advance(c, 2.0)
	eq(e.r, at, "senza di lui resta dov'è")
	c.damage(e, HUGE_HP, &"becchino")
	ok(c.enemies.is_empty())


func test_caulkers_push_past_no_cap() -> void:
	var c := _alone(9.0)
	var ship := c.wreck.ship
	c.spawn(CAULKER, ship.angle, 8.5)
	_advance(c, 3.0)
	eq([ship.hp, c.wreck.mended], [ship.max_hp, 0.0], "sano com'è non c'è niente da riparare")


# --- Tutto insieme ---

## Il combattimento veloce del simulatore è quello vero, passo per passo, con ogni eroe e con ciò che tocca chi è al buio.
func test_fast_fight_is_the_same() -> void:
	for case: Array in [
		# [round, chi combatte, carte, livelli del Sale, artefatto]
		[10, &"becchino", [], 2, &"campana"], [15, &"veggente", [&"epitaffio"], 0, &"ampolla"],
		[10, &"guardiano", [&"acqua_nera", &"falo"], 0, &"razzo"], [15, &"cerusico", [&"ultimo_metro", &"ossa_e_filo"], 1, &"conchiglia"],
		[15, &"pescatore", [&"strappo"], 0, &"cassa_di_sale"], [10, &"pescatore", [], 0, &""],
	]:
		var ends: Array = []
		for fast: bool in [false, true]:
			for record: bool in ([true, false] if fast else [true]):
				var s := _state(case[0])
				var others: Array = Db.ids(&"personaggi").filter(func(id: StringName) -> bool: return id != case[1])
				s.char_order.assign(others.slice(0, 2))
				@warning_ignore("integer_division")
				s.char_order.insert(case[0] / 5 - 1, case[1])
				s.hp = 1e5
				s.cards.assign(case[2])
				s.upgrades[&"sale"] = case[3]
				s.artifact = case[4]
				var c: Combat = FastController.FastCombat.new(s, RoundGen.generate(s)) if fast else Combat.new(s, RoundGen.generate(s))
				c.record_events = record
				if fast:
					SimMeasures.new().begin(c)
				var used := false
				while not c.finished and c.tick < 12000:
					c.step()
					if c.tick > 900 and not used:
						used = c.use_artifact()
				ok(c.won, "%s: finisce" % [case])
				ends.append([c.tick, s.to_dict(), c.wreck.mended])
		eq(ends[1], ends[0], "%s: veloce" % [case])
		eq(ends[2], ends[0], "%s: senza annotare gli eventi" % [case])


func test_bots_know_him() -> void:
	var s := _state(10)
	var bot := BotReasoned.new()
	bot.light_by_character[&"veggente"] = &"stretta"
	eq(bot.light(s), &"larga", "è lento: la luce larga lo fa camminare alla luce più a lungo")
	s.round = 9
	eq(bot.light(s), &"stretta")
	var attentive := BotAttentive.new()
	var view := {hero = &"veggente", order = {}, enemies = [
		{uid = 1, kind = SHIP, r = 5.0}, {uid = 2, kind = ROWER, r = 4.0}, {uid = 3, kind = CAULKER, r = 4.5}]}
	eq(attentive._target(view), {kind = &"target", uid = 3})
	view.enemies[1].r = 2.0
	eq(attentive._target(view), {kind = &"target", uid = 2})
	view.order = {kind = &"target", uid = 3}
	eq(attentive._target(view), {})


## Per provarlo subito: non al primo boss ma al secondo, con lo stesso eroe che ha già scelto la carta.
func test_the_boss_copy() -> void:
	for boss: StringName in Db.ids(&"boss"):
		for number in 6:
			var c := RunController.new()
			c.start(number)
			c.choose_order([&"becchino", &"veggente", &"guardiano"] as Array[StringName])
			c.choose_card(c.state.offered[0])
			ok(c.skip_to_boss(boss), boss)
			var s := c.state
			eq([s.round, s.active(), s.phase], [10 if boss == SHIP else 5, &"becchino", &"prep"], boss)
			eq(RoundGen.preview(s).bosses, [boss])
			ok(s.boss_order in RunState.boss_orders(), str(s.boss_order))
			eq(SaveStore._value_problem(s.to_dict()), "", boss)


func test_three_names_are_the_first_three() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	for id in Db.first_bosses():
		profile.bestiary[id] = {seen = 1, kills = 1, read = 0}
	eq(Achievements.progress(profile, &"tre_nomi"), Vector2i(3, 3))
	eq(Bestiary.ids().slice(-1), [SHIP])
	ok(ROWER in Bestiary.ids() and CAULKER in Bestiary.ids())


# --- Come si vede ---

## Nell'ombra si vedono solo gli occhi, anche dove arriva la luce. Gli oblò sullo schermo sono quelli accesi.
func test_what_is_shown() -> void:
	Db.override("boss.relitto.escono_a_m", 3.0)
	Db.override("boss.relitto.dietro_m", [0.5, 1.5])
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	arena.set_process(false)
	var c := _combat()
	c.step()
	arena.bind(c)
	var ship := c.wreck.ship
	ship.r = 4.0
	_advance(c, 3.0)
	_show(arena, c)
	var hidden := _of(c, ROWER).filter(func(e: Enemy) -> bool: return e.r <= c.light)
	ok(not hidden.is_empty())
	for e: Enemy in hidden:
		eq([arena.views[e.uid].body.visible, arena.views[e.uid].eyes.visible], [false, true])
	eq([arena.views[ship.uid].body.visible, arena.views[ship.uid].eyes.frame, arena.has_shade()], [true, 0, true])
	ship.r = 2.9
	_advance(c, 4.0)
	_show(arena, c)
	ok(arena.views[hidden[0].uid].body.visible, "fuori dalla sua ombra si vedono")
	c.damage(ship, HUGE_HP, &"becchino")
	_show(arena, c)
	_advance(c, TICK)
	_show(arena, c)
	eq([arena.views[ship.uid].look, arena.views[ship.uid].eyes.frame, arena.has_shade()], [&"relitto_squarciato", 1, false], "tutti spenti")
	_advance(c, 3.0 * Db.boss(SHIP).affonda.oblo_s)
	_show(arena, c)
	eq(arena.views[ship.uid].eyes.frame, 4, "tre accesi")
	arena.free()
	Db.reset()


## Al largo resta dentro il campo, anche sugli schermi più bassi: la barra in alto coprirebbe gli oblò.
func test_far_away_he_is_still_on_screen() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	var c := _combat()
	_advance(c, 1.0)
	arena.bind(c)
	c.damage(c.wreck.ship, HUGE_HP, &"becchino")
	var far: float = Db.boss(SHIP).affonda.largo_m * Arena.PX_PER_M + EnemyView.SHIP_OUT_PX
	for room: float in [200.0, 284.0]:
		arena.room_px = room
		_show(arena, c)
		var at := arena.views[c.wreck.ship.uid].position
		near(at.y, -minf(far, room - Arena.SUNK_EDGE_PX), 0.01, "mezzo campo di %.0f" % room)
	arena.free()


# --- Strumenti ---

func _show(arena: Arena, c: Combat) -> void:
	arena.react(c.events)
	c.events.clear()
	arena.sync(1.0)
	arena.advance(0.01)


## Il round con lui, con gli eroi spenti e il faro che non può cadere.
func _combat(number := 10) -> Combat:
	var c := _fight(_state(number))
	c.attackers_enabled = false
	return c


func _fight(s: RunState) -> Combat:
	s.hp = HUGE_HP
	return Combat.new(s, RoundGen.generate(s))


## Solo lui, a `r` metri, senza nessuna ondata.
func _alone(r: float) -> Combat:
	var c := _combat()
	c.step()
	c.wreck.begin_alone(c.wreck.ship)
	c.enemies.assign([c.wreck.ship])
	c.wreck.ship.r = r
	return c


## Lo stesso combattimento dopo aver cambiato chi combatte: gli attacchi si rifanno.
func _keep(c: Combat) -> Combat:
	c.attacks = Attacks.new(c)
	return c


func _with(c: Combat, artifact: StringName) -> Combat:
	c.state.artifact = artifact
	c.light = 4.5
	return c


func _state(number: int) -> RunState:
	var s := RunState.new_run(5)
	s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	s.boss_order.assign([&"banco", SHIP, &"soffio"] if number == 10 else [&"banco", &"soffio", SHIP])
	s.round = number
	s.light_mode = &"media"
	return s


## Dov'è `e` rispetto alla rotta di lui: a quanti metri dal faro, e a quanti di lato.
func _from(ship: Enemy, e: Enemy) -> Vector2:
	return Vector2(e.r * cos(e.angle - ship.angle), e.r * sin(e.angle - ship.angle))


func _of(c: Combat, kind: StringName) -> Array[Enemy]:
	return c.enemies.filter(func(e: Enemy) -> bool: return e.kind == kind)


func _types(c: Combat) -> Array:
	return c.events.map(func(event: Dictionary) -> StringName: return event.type)


func _advance(c: Combat, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		c.step()


func _sum(values: Array[int]) -> int:
	return values.reduce(func(total: int, value: int) -> int: return total + value, 0)
