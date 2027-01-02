extends TestCase
## Il cimitero delle navi: le navi al largo, gli agguati, i Rematori in più con il Relitto, le sfide, il patto e i salvataggi.

const MAP := &"cimitero"
const NIGHT := 103
const PACT := &"roba_altrui"
const TEAM: Array[StringName] = [&"becchino", &"guardiano"]
const HUGE_HP := 1e6


func test_the_map() -> void:
	eq([Maps.number(MAP), Nights.rounds(NIGHT), Nights.places(NIGHT), Maps.lent(NIGHT)], [NIGHT, 10, 2, PACT])
	eq(Nights.bosses(NIGHT), [&"palombaro", &"relitto"] as Array[StringName])
	eq(Maps.challenges(MAP), [&"vinci", &"nessuna_nave", &"navi_grandi"] as Array[StringName])


# --- Le navi ---

## Due per round, dal primo al nono, di livello diverso. Solo lì.
func test_two_ships_of_different_levels() -> void:
	var levels := {}
	var loot := {}
	var ambushes := 0
	var rules: Dictionary = Nights.rule(NIGHT, &"navi")
	for number in 300:
		var s := _run(number)
		for round_number in range(1, 10):
			var ships := Ships.offered(s, round_number)
			eq(ships.size(), 2)
			ok(ships[0].moons != ships[1].moons)
			for ship in ships:
				levels[ship.moons] = levels.get(ship.moons, 0) + 1
				if ship.ambush > 0.0:
					ambushes += 1
					eq([ship.loot, ship.amount, ship.crew, ship.ambush], [&"", 0, 0, rules.piu_nemici[ship.moons - 1]])
				else:
					loot[ship.loot] = loot.get(ship.loot, 0) + 1
					eq(ship.crew, rules.rematori[ship.moons - 1])
					ok(ship.amount >= 1)
		eq(Ships.offered(s, 10), [] as Array[Dictionary], "non all'ultimo")
	levels.sort()
	eq(levels.keys(), [1, 2, 3])
	for count: int in levels.values():
		ok(absi(count - 1800) < 150, "i livelli capitano uguali: %s" % levels)
	for count: int in loot.values():
		ok(absf(count * 3.0 / (5400 - ambushes) - 1.0) < 0.1, "anche i bottini: %s" % loot)
	# In media tra i tre livelli un agguato su quattro.
	ok(absf(ambushes / 5400.0 - 0.25) < 0.03, "%d agguati" % ambushes)
	for night: int in [0, 6, 101, 102]:
		eq(Ships.offered(RunState.new_run(1, night)), [] as Array[Dictionary])


## Ciò che c'è dentro sta tra il minimo e il massimo del suo livello. Olio e Occhi crescono, la salute no.
func test_amounts() -> void:
	var rules: Dictionary = Nights.rule(NIGHT, &"navi")
	for number in 200:
		for round_number: int in [1, 5, 9]:
			for ship in Ships.offered(_run(number), round_number):
				if ship.ambush > 0.0:
					continue
				var growth: float = 1.0 if ship.loot == &"salute" else 1.0 + 0.2 * (round_number - 1)
				var usual: float = {&"olio": 75.0, &"occhi": 42.0, &"salute": 60.0}[ship.loot] * rules.bottino[ship.moons - 1] * growth
				ok(ship.amount >= usual * 0.6 - 0.5 and ship.amount <= usual * 1.4 + 0.5, "round %d: %s" % [round_number, ship])


## Ciò che c'è dentro è deciso da prima: non dipende da quando si guarda, né da quello che si è fatto.
func test_reopening_the_game_changes_nothing() -> void:
	for number in 40:
		var c := _start(number)
		var before := Ships.offered(c.state)
		c.buy(&"mura", 0)
		c.set_light(&"stretta")
		c.restore(c.state.to_dict())
		eq(Ships.offered(c.state), before)
		var other := _start(number)
		# Ferito: a faro pieno la salute diventerebbe altro, vedi test_health_at_full_health().
		other.state.hp = 30.0
		c.state.hp = 30.0
		c.open_ship(0)
		other.restore(other.state.to_dict())
		other.open_ship(0)
		eq([other.state.eyes, other.state.map], [c.state.eyes, c.state.map])
		eq(Ships.offered(c.state), before, "aperta una, restano quelle")


func test_opening_one() -> void:
	var seen := {}
	for number in 60:
		for index in 2:
			var c := _start(number)
			c.state.hp = 20.0
			var ship := Ships.offered(c.state)[index]
			var oil := c.state.oil
			ok(not c.open_ship(-1) and not c.open_ship(2))
			ok(c.open_ship(index))
			eq([c.state.oil - oil, c.state.eyes, c.state.hp - 20.0], [
					ship.amount if ship.loot == &"olio" else 0, ship.amount if ship.loot == &"occhi" else 0,
					minf(ship.amount, c.state.max_hp() - 20.0) if ship.loot == &"salute" else 0.0])
			eq([Ships.opened(c.state), Ships.crew(c.state), Ships.ambush(c.state)], [ship, ship.crew, ship.ambush])
			seen[ship.loot] = true
			var after := c.state.to_dict()
			ok(not c.open_ship(index) and not c.open_ship(1 - index), "una sola, senza ripensamenti")
			eq(c.state.to_dict(), after)
	eq(seen.size(), 4, "tre bottini e un agguato")


## Non mentre si sceglie una carta o un artefatto, né a luce accesa, né dove non ci sono navi.
func test_when_it_cannot_be_opened() -> void:
	var c := RunController.new()
	c.start(3, NIGHT)
	c.choose_order(TEAM)
	ok(not c.open_ship(0), "la carta")
	c.choose_card(c.state.offered[0])
	c.state.offered_artifacts.assign([&"campana"])
	ok(not c.open_ship(0), "l'artefatto")
	c.choose_artifact(&"")
	c.ignite()
	ok(not c.open_ship(0), "a luce accesa")
	for other: RunController in [Play.debug_controller(1), Play.debug_controller(1, TEAM, 101)]:
		ok(not other.open_ship(0))
		eq(other.state.map.opened, {})


# --- L'agguato ---

## Chi viene da una nave arriva appena si accende la luce, insieme al primo gruppo, dal lato della sua nave, e pesa quanto deve.
## Gli altri restano quelli, nello stesso ordine e agli stessi istanti.
func test_ambush_comes_at_once_from_its_ship() -> void:
	var found := [0, 0]
	for number in 60:
		for index in 2:
			for round_number: int in [1, 4, 5, 9]:
				var s := _run(number)
				s.round = round_number
				if Ships.offered(s)[index].ambush <= 0.0:
					continue
				found[index] += 1
				var label := "seme %d round %d" % [number, round_number]
				var usual := Combat.new(s, RoundGen.generate(s))._queue
				s.map.opened[round_number] = index
				var more := _ambushers(s, usual, label)
				var weight := 0.0
				for entry in more:
					ok(_is_from(entry.angle, Ships.SIDES[index]), "%s: dal lato della nave" % label)
					weight += Db.enemy(entry.kind).peso
				var wave := 0.0
				for group: Dictionary in RoundGen.generate(s, true).groups:
					for id: StringName in group.enemies:
						wave += Db.enemy(id).peso
				ok(absf(weight - Ships.ambush(s) * wave) <= 1.0, "pesa %s, atteso %s" % [weight, Ships.ambush(s) * wave])
	ok(found[0] > 20 and found[1] > 20, "%s agguati" % [found])


## La prima nave è a sinistra, la seconda a destra, dove si vedono dal faro.
func test_sides_are_those_of_the_ships_at_sea() -> void:
	for index in 2:
		var seen := Vector2(SeaShips.ASIDE_PX * (-1.0 if index == 0 else 1.0), -SeaShips.ABOVE_PX)
		ok(absf(angle_difference(seen.angle(), Ships.SIDES[index])) < deg_to_rad(1.0), "nave %d" % index)


## Anche chi viene dalla nave del patto arriva subito, da un lato a caso. Se gli agguati sono due, ognuno ha il suo lato.
func test_gift_ambush_comes_at_once() -> void:
	var found := {false: 0, true: 0}
	var sides := {}
	for number in 200:
		for both: bool in [false, true]:
			var s := _run(number)
			s.round = 4
			var usual := Combat.new(s, RoundGen.generate(s))._queue
			s.cards.append(PACT)
			if Ships.gift(s).ambush <= 0.0 or (both and Ships.offered(s)[0].ambush <= 0.0):
				continue
			found[both] += 1
			var gift := _ambushers(s, usual, "seme %d" % number)
			ok(gift.all(func(entry: Dictionary) -> bool: return _is_from(entry.angle, gift[0].angle, 2.0)), "da un lato")
			if not both:
				sides[floori(fposmod(gift[0].angle, TAU) / (TAU / 4.0))] = true
				continue
			s.map.opened[4] = 0
			var more := _ambushers(s, usual, "seme %d, due navi" % number)
			var from_ship := more.filter(func(entry: Dictionary) -> bool: return _is_from(entry.angle, Ships.SIDES[0]))
			ok(more.size() > gift.size() and from_ship.size() >= more.size() - gift.size(), "chi è sulla nave aperta viene da lì")
	ok(found[false] > 60 and found[true] > 5, str(found))
	eq(sides.size(), 4, "da ogni parte")


## Il suo equipaggio non rema, e al round dopo l'agguato è finito.
func test_ambush_is_over_after_its_round() -> void:
	var s := _with_ambush()
	ok(Ships.ambush(s) > 0.0)
	eq(Ships.crew(s), 0)
	s.round += 1
	eq([Ships.ambush(s), RoundGen.ambush(s)], [0.0, [] as Array[Dictionary]])


# --- I Rematori alla fine ---

## Con dieci round il Relitto è all'ultimo: i suoi sono quelli dell'ultimo round, 27, come nella partita libera al quindicesimo.
func test_he_brings_the_rowers_of_the_last_round() -> void:
	var s := _run(1)
	s.round = 10
	var free := RunState.new_run(1)
	free.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	free.boss_order.assign([&"palombaro", &"banco", &"relitto"])
	free.round = 15
	eq(Wreck.rowers(s), Wreck.rowers(free))
	eq(_sum(Wreck.rowers(s)), 27)
	eq(Wreck._late(s), 1)
	free.boss_order.assign([&"palombaro", &"relitto", &"banco"])
	free.round = 10
	eq(Wreck._late(free), 0)
	ok(_sum(Wreck.rowers(free)) != 27)


## Chi viene dalle navi parte solo con le ondate di dopo, e solo all'ultimo round.
func test_crew_rows_after_he_sinks() -> void:
	var s := _run(1)
	s.round = 10
	var usual := Wreck.rowers(s)
	s.map.opened = _loot_everywhere(s)
	var more := Ships.crew(s)
	ok(more > 9)
	var now := Wreck.rowers(s)
	eq(_sum(now) - _sum(usual), more, "arrivano tutti")
	for i in usual.size():
		if Db.boss(&"relitto").ondate[i].fase == Wreck.COMING:
			eq(now[i], usual[i], "prima che affondi sono quelli di sempre")
	s.round = 9
	eq(Combat.new(s, RoundGen.generate(s))._queue.filter(func(entry: Dictionary) -> bool: return entry.kind == &"rematore").size(), 0)


## Anche chi lo abbatte in fretta se li trova tutti davanti: il round non finisce prima.
func test_everyone_arrives() -> void:
	for harm: float in [1e9, 4000.0]:
		var s := _run(4)
		s.round = 10
		s.hp = HUGE_HP
		s.light_mode = &"larga"
		s.map.opened = _loot_everywhere(s)
		var c := Combat.new(s, RoundGen.generate(s))
		c.attackers_enabled = false
		var met := {}
		while not c.finished and c.tick < 40000:
			c.step()
			for e in c.enemies.duplicate():
				if e.kind == &"rematore":
					met[e.uid] = true
				if e.r < 7.0 and not c.wreck.covers(e):
					c.damage(e, harm, &"becchino")
		ok(c.won, "%s: finisce" % harm)
		eq(met.size(), 27 + Ships.crew(s), "%s: sono arrivati tutti" % harm)


## Il boss dell'ultimo round ha la salute della mappa, quello del quinto la sua.
func test_last_boss_health() -> void:
	var s := _run(1)
	s.round = 10
	eq(Combat.new(s, RoundGen.generate(s))._health_multiplier(true), Nights.rule(NIGHT, &"navi").ultimo)
	s.round = 5
	eq(Combat.new(s, RoundGen.generate(s))._health_multiplier(true), Db.rules().boss.moltiplicatori_salute[0])


func test_fast_fight_is_the_same() -> void:
	for round_number: int in [4, 10]:
		var ends: Array = []
		for fast: bool in [false, true]:
			var s := _with_ambush(round_number) if round_number < 10 else _run(3)
			if round_number == 10:
				s.round = 10
				s.map.opened = _loot_everywhere(s)
				# Al buio nemmeno questa carta colpisce.
				s.char_order.assign([&"veggente", &"guardiano"])
				s.cards.append(&"occhio_nel_buio")
			s.hp = 1e5
			s.light_mode = &"media"
			s.upgrades[&"sale"] = 2
			var c: Combat = FastController.FastCombat.new(s, RoundGen.generate(s)) if fast else Combat.new(s, RoundGen.generate(s))
			if fast:
				SimMeasures.new().begin(c)
			while not c.finished and c.tick < 20000:
				c.step()
			ok(c.won, "round %d: finisce" % round_number)
			ends.append([c.tick, s.to_dict()])
		eq(ends[1], ends[0], "round %d" % round_number)


# --- Il mare si riprende la luce ---

## Anche svuotandone una ogni volta che si può, la lampada si riaccende prima che lui torni.
func test_dark_rules() -> void:
	ok(Db._is_dark(Nights.rule(NIGHT, &"navi").buio))
	for wrong: Variant in [null, {}, {oblo = 5}, {oblo = 0, secondi = 0.5}, {oblo = 5, secondi = 0.0}, {oblo = 7, secondi = 0.5},
			{oblo = 5.0, secondi = 0.5}, {oblo = 5, secondi = 1.0}, {oblo = 5, secondi = 0.5, altro = 1}]:
		ok(not Db._is_dark(wrong), str(wrong))


## Mezzo secondo per ogni nave svuotata. Gli agguati e la nave del patto non contano.
func test_how_long_it_is_dark() -> void:
	for number in 40:
		var s := _run(number)
		eq(Ships.dark_s(s), 0.0)
		s.cards.append(PACT)
		eq(Ships.dark_s(s), 0.0, "il patto non conta")
		var looted := 0
		for round_number in range(1, 10):
			s.map.opened[round_number] = number % 2
			looted += int(Ships.offered(s, round_number)[number % 2].ambush <= 0.0)
			eq(Ships.dark_s(s), looted * 0.5)
	for night: int in [0, 101]:
		eq(Ships.dark_s(RunState.new_run(1, night)), 0.0)


## Si spegne al quinto oblò, resta spenta quanto deve e si riaccende da sola, prima che lui torni. Intanto niente è alla luce.
func test_lamp_goes_out_at_the_fifth_porthole() -> void:
	for opened: bool in [true, false]:
		var s := _last_round(opened)
		var c := _sunk(s)
		var out := 0
		var seen: Array[StringName] = []
		while c.wreck.part == Wreck.AWAY:
			c.events.clear()
			c.step()
			for event in c.events:
				if event.type in [&"dark", &"relit"]:
					seen.append(event.type)
					eq(c.wreck.ship.portholes, 5 if event.type == &"dark" else 5 + floori(Ships.dark_s(s) / 2.5), str(event.type))
			if c.wreck.is_dark():
				out += 1
				eq([c.light, c.is_band_lit(&"cuore"), c.is_band_lit_for_helpers(&"cuore")], [0.0, false, false])
				ok(c.enemies.all(func(e: Enemy) -> bool: return not e.lit and not c.attacks.can_hit(e) and not c.attacks.can_trap(e)))
			else:
				eq(c.light, s.light)
		eq(out, roundi(Ships.dark_s(s) / Combat.TICK))
		eq(seen, [&"dark", &"relit"] as Array[StringName] if opened else [] as Array[StringName])
		ok(opened == (out > 0))


## Al buio nessun eroe colpisce, nemmeno con Occhio nel buio, e chi aiuta non ripara. I nemici invece camminano e colpiscono.
func test_nobody_strikes_in_the_dark() -> void:
	for hero: StringName in [&"becchino", &"veggente", &"guardiano", &"cerusico"]:
		var s := _last_round(true)
		s.char_order.assign([&"cerusico" if hero != &"cerusico" else &"guardiano", hero])
		if hero in [&"veggente", &"guardiano"]:
			s.char_order[0] = &"veggente" if hero == &"guardiano" else &"guardiano"
			s.cards.append(&"occhio_nel_buio")
		var c := _in_the_dark(s)
		s.upgrades[&"mura"] = 5
		s.hp = s.max_hp() - 50.0
		for e in c.enemies.duplicate():
			if e != c.wreck.ship:
				c.enemies.erase(e)
		c.spawn(&"rematore", 1.0, 0.5)
		c.spawn(&"rematore", 2.0, 3.0)
		var far := c.spawn(&"rematore", 3.0, 9.0)
		var before := s.hp
		var growth: float = s.growth[hero]
		while c.wreck.is_dark() and not c.finished:
			c.events.clear()
			c.step()
			if c.wreck.is_dark():
				eq(c.events.filter(func(event: Dictionary) -> bool: return event.type in [&"hit", &"die", &"fossa", &"suture"]), [], str(hero))
				eq([s.growth[hero], c.total_repaired()], [growth, 0.0], "%s: niente Quiete né Rattoppo" % hero)
		ok(s.hp < before, "%s: chi è al faro colpisce" % hero)
		ok(far.r < 9.0, "gli altri camminano")


## Gli artefatti si usano anche al buio: Campana e Catrame funzionano, Ampolla e Razzo fanno luce da sé.
func test_artifacts_in_the_dark() -> void:
	for id: StringName in [&"campana", &"catrame", &"ampolla", &"razzo"]:
		var s := _last_round(true)
		s.char_order.assign([&"becchino", &"guardiano"])
		s.artifact = id
		var c := _in_the_dark(s)
		for e in c.enemies.duplicate():
			if e != c.wreck.ship:
				c.enemies.erase(e)
		s.hp = s.max_hp() - 30.0
		ok(id == &"catrame" or not c.use_artifact(), "%s: senza nessuno resta pronta" % id)
		var near := c.spawn(&"rematore", 1.0, 1.0)
		var outside := c.spawn(&"rematore", 1.0, 6.0)
		ok(c.use_artifact(), str(id))
		c.events.clear()
		c.step()
		ok(c.wreck.is_dark())
		match id:
			&"campana":
				ok(near.r > 1.0 and near.push_left_m > 0.0 and outside.push_left_m == 0.0, "respinge chi è vicino")
			&"catrame":
				ok(s.hp > s.max_hp() - 11.0)
			&"ampolla":
				eq([c.light, near.lit, outside.lit, c.is_band_lit_for_helpers(&"cuore")], [8.0, true, true, false])
			&"razzo":
				eq([c.light, c.attacks.can_hit(near), c.attacks.can_hit(outside)], [0.0, true, false])


## Chiuso il gioco al buio, riaperto riprende da lì e finisce uguale.
func test_resuming_in_the_dark() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4, NIGHT)
	c.choose_order(TEAM)
	c.choose_card(c.state.offered.filter(func(id: StringName) -> bool: return id != PACT)[0])
	c.state.round = 10
	c.state.map.opened = _loot_everywhere(c.state)
	for id in [&"mura", &"sale", &"lente"]:
		c.state.upgrades[id] = 5
	for id in Db.hero_upgrades_of(&"guardiano"):
		c.state.hero_upgrades[id] = 3
	c.state.growth[&"guardiano"] = 1.0
	c.state.hp = c.state.max_hp()
	ok(c.ignite())
	while not c.combat.finished and not (c.combat.wreck.is_dark() and c.combat.tick % 7 == 0):
		c.combat.step()
	ok(not c.combat.finished and c.combat.wreck.is_dark(), "è arrivato il buio")
	c.save_fight()
	var other := RunController.new(store)
	ok(other.resume(RunState.Kind.MAP))
	eq([other.combat.tick, other.combat.wreck.is_dark(), other.combat.wreck.away_s(), other.combat.light], [c.combat.tick, true, c.combat.wreck.away_s(), 0.0])
	for i in 400:
		c.combat.step()
		other.combat.step()
	eq([other.combat.tick, other.state.hp, other.combat.light], [c.combat.tick, c.state.hp, c.combat.light])


# --- Le sfide ---

func test_challenges() -> void:
	var s := _run(2)
	s.phase = &"prep"
	eq(_states(s), [&"open", &"open", &"open"])
	eq(Maps.progress(s, &"navi_grandi"), {state = &"open", count = 0, of = 9})
	var big := Ships.brightest(Ships.offered(s))
	s.map.opened[1] = big
	eq(_states(s), [&"open", &"failed", &"open"])
	eq(Maps.progress(s, &"navi_grandi").count, 1)
	s.map.opened[1] = 1 - big
	eq(_states(s), [&"open", &"failed", &"failed"], "la più piccola non vale")
	s.map.opened = {}
	s.phase = &"combat"
	eq(_states(s), [&"open", &"open", &"failed"], "accesa senza aprirne, non si arriva più a nove")
	s.round = 10
	s.phase = &"prep"
	eq(_states(s), [&"open", &"open", &"failed"])
	s.map.opened = _brightest_everywhere(s)
	eq(_states(s), [&"open", &"failed", &"open"])
	s.phase = &"won"
	eq(_states(s), [&"done", &"failed", &"done"])
	s.map.opened[4] = 1 - s.map.opened[4]
	eq(_states(s), [&"done", &"failed", &"failed"])
	s.map.opened = {}
	eq(_states(s), [&"done", &"done", &"failed"])
	s.phase = &"lost"
	eq(_states(s), [&"failed", &"failed", &"failed"])


func test_end_is_recorded() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	var s := _run(9)
	s.round = 10
	s.phase = &"won"
	s.map.opened = _brightest_everywhere(s)
	eq(Maps.record_end(profile, s), [&"vinci", &"navi_grandi"] as Array[StringName])
	eq(Maps.unlocked(profile), [PACT] as Array[StringName])


# --- Il patto ---

func test_lent_and_won() -> void:
	for team: Array[StringName] in Nights.teams(NIGHT):
		for number in 10:
			var s := _run(number)
			s.char_order = team.duplicate()
			eq(Deck.offer(s).count(PACT), 1, "al primo round")
			ok(Deck.take(s, s.offered.filter(func(id: StringName) -> bool: return id != PACT)[0]))
			s.round = 6
			ok(PACT not in Deck.offer(s))
	for has_it: bool in [false, true]:
		var seen := false
		for number in 300:
			var s := RunState.new_run(number)
			s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
			if has_it:
				s.unlocked.append(PACT)
			seen = seen or PACT in Deck.offer(s)
		eq(seen, has_it)


## Ogni preparazione tranne l'ultima, da quella in cui lo si prende: metà bottini e metà agguati, del 30%, senza Rematori.
func test_gift() -> void:
	var traps := 0
	var seen := {}
	for number in 200:
		var s := RunState.new_run(number)
		s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
		eq(Ships.gift(s), {})
		s.cards.append(PACT)
		for round_number in range(1, 15):
			s.round = round_number
			var gift := Ships.gift(s)
			seen[gift.loot] = true
			traps += int(gift.ambush > 0.0)
			ok(gift.ambush in [0.0, Db.card(PACT).piu_nemici] and (gift.ambush > 0.0) == (gift.amount == 0), str(gift))
			eq([Ships.ambush(s), Ships.crew(s)], [gift.ambush, 0])
		s.round = 15
		eq([Ships.gift(s), Ships.ambush(s)], [{}, 0.0], "non all'ultimo round")
	eq(seen.size(), 4)
	ok(absf(traps / 2800.0 - 0.5) < 0.03, "%d agguati su 2800" % traps)


## Arriva una volta sola quando comincia la preparazione, anche se si chiude e si riapre.
func test_gift_arrives_once() -> void:
	var seen := {}
	for number in 30:
		var store := SaveStore.new(temp_dir())
		var c := RunController.new(store)
		c.start(number, NIGHT)
		c.choose_order(TEAM)
		c.state.hp = 30.0
		var before := [c.state.oil, c.state.eyes, c.state.hp]
		ok(c.choose_card(PACT))
		var gift := Ships.gift(c.state)
		eq([c.state.oil - before[0], c.state.eyes - before[1], c.state.hp - before[2]], [
				gift.amount if gift.loot == &"olio" else 0, gift.amount if gift.loot == &"occhi" else 0,
				minf(gift.amount, c.state.max_hp() - 30.0) if gift.loot == &"salute" else 0.0])
		seen[gift.loot] = true
		for i in 2:
			c = RunController.new(store)
			ok(c.resume(RunState.Kind.MAP))
		eq(c.state.oil, before[0] + (gift.amount if gift.loot == &"olio" else 0), "riaperta, non arriva di nuovo")
		var share: float = Ships.offered(c.state)[0].ambush
		c.open_ship(0)
		eq(Ships.ambush(c.state), gift.ambush + share, "due agguati si sommano")
		var at_first := c.state.to_dict()
		c.ignite()
		_win_round(c)
		var without := RunController.new()
		without.restore(at_first)
		without.state.cards.erase(PACT)
		without.ignite()
		_win_round(without)
		var next := Ships.gift(c.state)
		eq(c.state.oil - without.state.oil, next.amount if next.loot == &"olio" else 0, "al round dopo un'altra")
		eq(c.state.eyes - without.state.eyes, next.amount if next.loot == &"occhi" else 0)
	ok(seen.size() >= 3)


## Non conta per le sfide: sono le navi che si sceglie di aprire.
func test_gift_is_not_a_choice() -> void:
	var s := _run(5)
	s.cards.append(PACT)
	s.round = 10
	s.phase = &"won"
	eq(_states(s), [&"done", &"done", &"failed"])


## Nella partita libera un agguato può cadere nel round del Relitto: allora sono Rematori in più, dopo che è affondato.
func test_gift_ambush_with_him() -> void:
	var found := 0
	for number in 40:
		var s := RunState.new_run(number)
		s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
		s.boss_order.assign([&"palombaro", &"relitto", &"banco"])
		s.round = 10
		var usual := Wreck.rowers(s)
		s.cards.append(PACT)
		var share := Ships.ambush(s)
		var now := Wreck.rowers(s)
		eq(_sum(now) - _sum(usual), roundi(_sum(usual) * share))
		eq(now[0], usual[0])
		found += int(share > 0.0)
	ok(found > 8)


## Se al posto di un boss c'è una Nemesi, l'agguato del patto arriva con l'ondata di prima, e nel duello non c'è nessuno.
## Nemmeno al posto del Relitto arrivano Rematori.
func test_gift_ambush_before_a_duel() -> void:
	var found := 0
	for number in 20:
		var c := Play.debug_controller(10)
		c.state.seed = number
		c.state.boss_order.assign([&"palombaro", &"relitto", &"banco"])
		c.state.nemeses.round = 10
		var usual := Combat.new(c.state, RoundGen.generate(c.state))._queue.size()
		c.state.cards.append(PACT)
		if Ships.ambush(c.state) <= 0.0:
			continue
		found += 1
		ok(c.ignite())
		ok(c.combat._queue.size() > usual, "più di prima")
		eq(c.combat._queue.filter(func(entry: Dictionary) -> bool: return entry.kind == &"rematore"), [])
		_win_round(c)
		ok(c.combat is Duel)
		eq(c.combat._queue, [], "nel duello non arriva nessuno")
		c.combat.finished = true
		c.combat.won = true
		c.finish_combat()
		eq([c.state.round, c.state.phase], [11, &"card"])
	ok(found > 4, "%d agguati" % found)


# --- La salute a faro pieno ---

## A faro pieno la salute diventa olio o Occhi, quanti ne dà quel livello in quel round. Se manca anche un punto, cura. Il resto
## della nave non cambia, e nemmeno l'altra.
func test_health_at_full_health() -> void:
	var rules: Dictionary = Nights.rule(NIGHT, &"navi")
	var got := {}
	for round_number: int in [1, 4, 9]:
		for number in 60:
			for index in 2:
				var before := Ships.offered(_at(number, round_number))
				if before[index].loot != &"salute":
					continue
				var c := _at_controller(number, round_number)
				var s := c.state
				s.hp = s.max_hp() - 1.0
				ok(c.open_ship(index))
				eq([Ships.opened(s), s.hp, s.oil, s.map.swapped], [before[index], s.max_hp(), 20, [] as Array[int]], "manca un punto: cura")
				for missing: float in [0.0, 0.4]:
					c = _at_controller(number, round_number)
					s = c.state
					s.hp = s.max_hp() - missing
					ok(c.open_ship(index))
					var ship := Ships.opened(s)
					got[ship.loot] = got.get(ship.loot, 0) + 1
					ok(ship.loot in [&"olio", &"occhi"], "sulla barra il faro è pieno: %s" % ship)
					eq([s.oil - 20, s.eyes], [ship.amount if ship.loot == &"olio" else 0, ship.amount if ship.loot == &"occhi" else 0])
					ok(is_equal_approx(s.hp, s.max_hp() - missing), "la salute non cambia")
					eq([ship.moons, ship.crew, ship.ambush], [before[index].moons, before[index].crew, 0.0])
					eq(Ships.offered(s)[1 - index], before[1 - index], "l'altra resta com'era")
					var usual: float = {&"olio": 75.0, &"occhi": 42.0}[ship.loot] * rules.bottino[ship.moons - 1] * (1.0 + 0.2 * (round_number - 1))
					ok(ship.amount >= usual * 0.6 - 0.5 and ship.amount <= usual * 1.4 + 0.5, "round %d: %s" % [round_number, ship])
	ok(got.get(&"olio", 0) > 30 and got.get(&"occhi", 0) > 30, str(got))


## Gli altri bottini e gli agguati a faro pieno restano quelli.
func test_full_health_changes_only_health() -> void:
	for number in 60:
		for index in 2:
			var c := _at_controller(number, 4)
			var before := Ships.offered(c.state)
			if before[index].loot == &"salute":
				continue
			c.state.hp = c.state.max_hp()
			c.open_ship(index)
			eq([Ships.offered(c.state), c.state.map.swapped], [before, [] as Array[int]])


## Che cosa si è trovato resta scritto: non cambia comprando Mura, perdendo salute, chiudendo il gioco o passando di round.
func test_what_was_found_stays() -> void:
	for is_full: bool in [true, false]:
		var found := _health_ship()
		var store := SaveStore.new(temp_dir())
		var c := RunController.new(store)
		c.start(found[0], NIGHT)
		c.choose_order(TEAM)
		c.choose_card(c.state.offered.filter(func(id: StringName) -> bool: return id != PACT)[0])
		c.state.hp = c.state.max_hp() - (0.0 if is_full else 30.0)
		c.state.oil = 500
		ok(c.open_ship(found[1]))
		var ship := Ships.opened(c.state)
		eq(ship.loot != &"salute", is_full)
		ok(c.buy(&"mura", 0))
		eq(Ships.opened(c.state), ship, "comprate le Mura")
		c.state.hp = 5.0
		eq(Ships.opened(c.state), ship, "ferito")
		var other := RunController.new(store)
		ok(other.resume(RunState.Kind.MAP), "si riprende")
		eq([Ships.opened(other.state), other.state.map], [ship, c.state.map], "riaperto il gioco")
		eq(other.state.oil, 500 + (ship.amount if ship.loot == &"olio" else 0) - 20, "e non arriva due volte")
		other.ignite()
		_win_round(other)
		eq(Ships.offered(other.state, 1)[found[1]], ship, "al round dopo")
		eq(Ships.crew(other.state), ship.crew)


## Anche la nave del patto, con la salute di quando si apre.
func test_gift_at_full_health() -> void:
	var got := {}
	for number in 200:
		var s := _at(number, 4)
		s.cards.append(PACT)
		var before := Ships.gift(s)
		if before.loot != &"salute":
			s.hp = s.max_hp()
			Ships.receive_gift(s)
			eq([Ships.gift(s), s.map.swapped_gift], [before, [] as Array[int]])
			continue
		s.hp = s.max_hp() - 1.0
		Ships.receive_gift(s)
		eq([Ships.gift(s), s.hp, s.map.swapped_gift], [before, s.max_hp(), [] as Array[int]])
		s.hp = s.max_hp()
		Ships.receive_gift(s)
		var gift := Ships.gift(s)
		got[gift.loot] = true
		eq([s.oil - 20, s.eyes], [gift.amount if gift.loot == &"olio" else 0, gift.amount if gift.loot == &"occhi" else 0])
		ok(gift.amount > 0 and gift.ambush == 0.0)
		s.upgrades[&"mura"] = 2
		s.hp = 3.0
		eq(Ships.gift(s), gift, "resta quella")
		s.round = 5
		ok(5 not in s.map.swapped_gift)
	got.erase(&"salute")
	eq(got.size(), 2)


## Due navi di salute nello stesso round: quella del patto si apre prima, e se riempie il faro l'altra dà qualcos'altro.
func test_gift_then_ship() -> void:
	var found := 0
	for number in 600:
		var s := _at(number, 4)
		s.cards.append(PACT)
		var index := -1
		for i in 2:
			if Ships.offered(s)[i].loot == &"salute":
				index = i
		if index < 0 or Ships.gift(s).loot != &"salute":
			continue
		found += 1
		s.hp = s.max_hp() - 1.0
		Ships.receive_gift(s)
		ok(Ships.open(s, index))
		eq([Ships.gift(s).loot, s.map.swapped, s.map.swapped_gift], [&"salute", [4] as Array[int], [] as Array[int]])
		ok(Ships.opened(s).loot != &"salute")
		var both := _at(number, 4)
		both.cards.append(PACT)
		both.hp = both.max_hp()
		Ships.receive_gift(both)
		ok(Ships.open(both, index))
		eq([both.map.swapped, both.map.swapped_gift], [[4] as Array[int], [4] as Array[int]], "a faro pieno tutte e due")
		ok(Ships.gift(both).loot != &"salute" and both.oil + both.eyes == 20 + Ships.gift(both).amount + Ships.opened(both).amount)
	ok(found > 10, "%d volte" % found)


## Un salvataggio non può dire che è cambiato ciò che non era salute, o una nave che non si è aperta.
func test_impossible_swaps() -> void:
	var found := _health_ship()
	var c := _at_controller(found[0], 1)
	var s := c.state
	s.hp = s.max_hp()
	c.open_ship(found[1])
	s.round = 3
	var good := s.to_dict()
	eq([SaveStore._run_problem(good), good[&"map"].swapped], ["", [1] as Array[int]])
	for wrong: Variant in [[], [1], null, {}, [2] as Array[int], [1, 1] as Array[int], [0] as Array[int], [3] as Array[int]]:
		var data := good.duplicate(true)
		data[&"map"].swapped = wrong
		ok(SaveStore._run_problem(data) != "", "navi: %s" % [wrong])
	for wrong: Variant in [[], null, [1] as Array[int], [4] as Array[int]]:
		var data := good.duplicate(true)
		data[&"map"].swapped_gift = wrong
		ok(SaveStore._run_problem(data) != "", "patto: %s" % [wrong])
	var free := RunState.new_run(1)
	free.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	free.cards.append(PACT)
	free.seen_cards.append(PACT)
	free.unlocked.append(PACT)
	free.phase = &"prep"
	free.map.swapped_gift.append(1)
	free.round = 2
	eq(SaveStore._run_problem(free.to_dict()), "", "nella partita libera il patto c'è")


## Le partite di prima si riprendono, con ciò che si era trovato allora.
func test_saves_from_before_swaps() -> void:
	var found := _health_ship()
	var c := _at_controller(found[0], 1)
	c.state.hp = c.state.max_hp() - 1.0
	c.open_ship(found[1])
	var ship := Ships.opened(c.state)
	var old := c.state.to_dict()
	for field: StringName in [&"swapped", &"swapped_gift"]:
		ok(old[&"map"].erase(field) or old[&"map"].erase(String(field)))
	RunState.fill_later(old)
	eq(SaveStore._run_problem(old), "")
	c.restore(old)
	eq([Ships.opened(c.state), ship.loot], [ship, &"salute"])


# --- I salvataggi ---

func test_save_roundtrip() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(8, NIGHT)
	c.choose_order(TEAM)
	c.choose_card(c.state.offered.filter(func(id: StringName) -> bool: return id != PACT)[0])
	c.open_ship(1)
	c.ignite()
	_win_round(c)
	c.open_ship(0)
	var other := RunController.new(store)
	ok(other.resume(RunState.Kind.MAP))
	eq(other.state.to_dict(), c.state.to_dict())
	eq(other.state.map.opened, {1: 1, 2: 0})
	eq([Ships.ambush(other.state), Ships.crew(other.state)], [Ships.ambush(c.state), Ships.crew(c.state)])
	ok(not other.open_ship(1), "nemmeno riaprendo")


func test_impossible_saves() -> void:
	var c := _start(4)
	c.state.round = 3
	var good := c.state.to_dict()
	eq(SaveStore._run_problem(good), "")
	for fine: Dictionary in [{1: 0}, {1: 1, 3: 0}]:
		good[&"map"].opened = fine
		eq(SaveStore._run_problem(good), "", str(fine))
	for wrong: Variant in [[], null, {4: 0}, {0: 0}, {1: 2}, {1: -1}, {1: true}, {"1": 0}, {1: 0.0}]:
		var data := good.duplicate(true)
		data[&"map"].opened = wrong
		ok(SaveStore._run_problem(data) != "", str(wrong))
	for night: int in [0, 101]:
		var data := RunState.new_run(1, night).to_dict()
		data[&"round"] = 3
		eq(SaveStore._run_problem(data.merged({&"round": 1}, true)), "")
		data[&"map"].opened = {1: 0}
		ok(SaveStore._run_problem(data) != "", "navi dove non ce ne sono")


## Le partite salvate prima delle navi si riprendono, anche su un'altra mappa.
func test_runs_from_before_ships() -> void:
	for night: int in [0, 101]:
		var c := RunController.new()
		c.start(3, night)
		var team: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
		c.choose_order(TEAM if night == 101 else team)
		c.choose_card(c.state.offered[0])
		var old := c.state.to_dict()
		old[&"map"].erase("opened")
		old[&"map"].erase(&"opened")
		ok(not old[&"map"].has("opened"))
		RunState.fill_later(old)
		eq(SaveStore._run_problem(old), "")
		c.restore(old)
		c.ignite()
		_win_round(c)
		eq([c.state.round, c.state.map.opened], [2, {}])


# --- I giocatori simulati ---

func test_bots() -> void:
	var s := _run(1)
	var big := Ships.brightest(Ships.offered(s))
	var bot := BotReasoned.new()
	for case: Array in [["none", -1], ["big", big], ["small", 1 - big], ["early:1", big], ["early:0", -1], ["cap:0", -1], ["cap:99", big]]:
		bot.ship_habit = case[0]
		eq(bot.wants_ship(s), case[1], case[0])
	bot.ship_habit = "reads"
	var chosen := {}
	for number in 200:
		s = _run(number)
		s.round = number % 9 + 1
		chosen[bot.wants_ship(s)] = true
		s.round = 10
		eq(bot.wants_ship(s), -1)
	ok(chosen.has(0) and chosen.has(1))
	eq(bot.wants_ship(RunState.new_run(1)), -1)
	var random := BotRandom.new(3)
	chosen = {}
	for number in 60:
		chosen[random.wants_ship(_run(number))] = true
	chosen.sort()
	eq(chosen.keys(), [-1, 0, 1])


# --- Attrezzi ---

## Chi c'è in più in questo round rispetto a `usual`. Controlla che gli altri siano gli stessi, che la coda sia in ordine di
## tempo e che chi è in più parta con il primo gruppo.
func _ambushers(s: RunState, usual: Array[Dictionary], label: String) -> Array[Dictionary]:
	var more: Array[Dictionary] = []
	var met := 0
	var before := 0.0
	for entry in Combat.new(s, RoundGen.generate(s))._queue:
		ok(entry.t >= before, "%s: in ordine di tempo" % label)
		before = entry.t
		if met < usual.size() and entry == usual[met]:
			met += 1
		else:
			more.append(entry)
			ok(entry.t <= Db.rules().composizione.durata_gruppo_s, "%s: subito" % label)
	eq(met, usual.size(), "%s: gli altri restano quelli" % label)
	ok(not more.is_empty() and more[0].t == 0.0, "%s: arriva qualcuno, appena si accende" % label)
	return more


## L'ultimo round, con una nave svuotata ogni volta che si può o nessuna.
func _last_round(opened: bool) -> RunState:
	var s := _run(4)
	s.round = 10
	s.hp = HUGE_HP
	s.light_mode = &"larga"
	if opened:
		s.map.opened = _loot_everywhere(s)
	return s


## Un combattimento in cui il Relitto è appena affondato.
func _sunk(s: RunState) -> Combat:
	var c := Combat.new(s, RoundGen.generate(s))
	c.step()
	var ship := c.wreck.ship
	ship.r = 7.5
	c.damage(ship, 1e9, &"becchino")
	eq(c.wreck.part, Wreck.AWAY)
	return c


func _in_the_dark(s: RunState) -> Combat:
	var c := _sunk(s)
	while not c.wreck.is_dark():
		c.step()
	return c


## Una partita in preparazione in quel round, senza il patto.
func _at(number: int, round_number: int) -> RunState:
	var s := _run(number)
	s.round = round_number
	s.phase = &"prep"
	return s


func _at_controller(number: int, round_number: int) -> RunController:
	var c := RunController.new()
	c.state = _at(number, round_number)
	return c


## Una partita che al primo round ha una nave con della salute, e quale.
func _health_ship() -> Array:
	for number in range(1, 200):
		for index in 2:
			if Ships.offered(_run(number))[index].loot == &"salute":
				return [number, index]
	return []


func _is_from(angle: float, side: float, spreads := 1.0) -> bool:
	return absf(angle_difference(angle, side)) <= spreads * deg_to_rad(Db.rules().composizione.ventaglio_gradi) + 1e-9


func _run(number: int) -> RunState:
	var s := RunState.new_run(number, NIGHT)
	s.char_order = TEAM.duplicate()
	return s


## Una partita alla prima preparazione, senza il patto.
func _start(number: int) -> RunController:
	var c := RunController.new()
	c.start(number, NIGHT)
	c.choose_order(TEAM)
	c.choose_card(c.state.offered.filter(func(id: StringName) -> bool: return id != PACT)[0])
	return c


func _win_round(c: RunController) -> void:
	c.combat.finished = true
	c.combat.won = true
	c.finish_combat()


## Una partita in cui nel round dato si è appena aperta una nave con un agguato.
func _with_ambush(round_number := 4) -> RunState:
	for number in 1000:
		var s := _run(number)
		s.round = round_number
		for index in 2:
			if Ships.offered(s)[index].ambush > 0.0:
				s.map.opened[round_number] = index
				return s
	return null


## In ogni round una nave con un bottino, se c'è.
func _loot_everywhere(s: RunState) -> Dictionary:
	var result := {}
	for number in range(1, 10):
		var ships := Ships.offered(s, number)
		for index in 2:
			if ships[index].crew > 0:
				result[number] = index
	return result


func _brightest_everywhere(s: RunState) -> Dictionary:
	var result := {}
	for number in range(1, 10):
		result[number] = Ships.brightest(Ships.offered(s, number))
	return result


func _states(s: RunState) -> Array:
	return Maps.challenges(MAP).map(func(id: StringName) -> StringName: return Maps.progress(s, id).state)


func _sum(values: Array[int]) -> int:
	return values.reduce(func(total: int, value: int) -> int: return total + value, 0)
