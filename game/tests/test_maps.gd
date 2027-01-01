extends TestCase
## Le mappe: numeri, occhi scambiati, due ondate, premio prestato e vinto, sfide, salvataggi.

const MAP := &"luce_falsa"
const NIGHT := 101
const TEAM: Array[StringName] = [&"becchino", &"guardiano"]
const ALL: Array[StringName] = [&"vinci", &"pesanti", &"boss_pesanti"]


func test_map_is_a_night_of_its_own() -> void:
	eq(Db.validate(), PackedStringArray())
	eq([Maps.number(MAP), Maps.id_of(NIGHT), Maps.is_map(30), Maps.is_map(100), Maps.is_map(NIGHT + 50)], [NIGHT, MAP, false, false, false])
	eq([Nights.rounds(NIGHT), Nights.places(NIGHT), Nights.teams(NIGHT).size()], [10, 2, 12])
	eq(Nights.bosses(NIGHT), [&"banco", &"palombaro"] as Array[StringName])
	eq([Nights.count(), Nights.total()], [30, 30], "la campagna resta di trenta notti")
	eq(_run(1).kind(), RunState.Kind.MAP)


func test_opens_after_the_sixth_night() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	ok(not Maps.is_open(profile))
	profile.campagna.vinte[Campaign.NORMAL][5] = false
	ok(not Maps.is_open(profile))
	profile.campagna.vinte[Campaign.NORMAL][6] = true
	ok(Maps.is_open(profile), "anche vinta con la scorta")


func test_nobody_keeps_their_eyes() -> void:
	var circles := {}
	for number in 200:
		var s := _run(number)
		var swaps := FalseEyes.swaps(s)
		eq(swaps.size(), 6)
		var worn := {}
		for kind in swaps:
			ok(swaps[kind] != kind, "seme %d: %s" % [number, kind])
			worn[swaps[kind]] = true
		eq(worn.size(), 6, "ogni paio di occhi una volta")
		circles[swaps] = true
		s.round = 7
		s.map.heavy = true
		eq(FalseEyes.swaps(s), swaps, "gli stessi per tutta la prova")
		eq([FalseEyes.seen_as(s, &"larva"), FalseEyes.seen_as(s, &"banco")], [&"larva", &"banco"])
	ok(circles.size() > 50, "cambia da una prova all'altra: %d" % circles.size())
	eq(FalseEyes.swaps(RunState.new_run(4)), {} as Dictionary[StringName, StringName])


func test_everyone_may_come_from_the_first_round() -> void:
	var seen := {}
	for number in 60:
		for wave: Array in RoundGen.waves(_run(number)):
			for entry: Dictionary in wave:
				eq(entry.kind, &"", "nessuno si conosce")
				seen[entry.eyes] = true
	eq(seen.size(), 6)


func test_two_waves() -> void:
	var light := 0
	var heavy := 0
	for number in 40:
		for round_number: int in [1, 4, 5, 8, 10]:
			var s := _run(number)
			s.round = round_number
			var waves := RoundGen.waves(s)
			eq(waves.size(), 2)
			for i in 2:
				var counted := {}
				for group: Dictionary in RoundGen.generate(s, i == 1).groups:
					for kind: StringName in group.enemies:
						var eyes := FalseEyes.seen_as(s, kind)
						counted[eyes] = counted.get(eyes, 0) + 1
				var told := {}
				for entry: Dictionary in waves[i]:
					told[entry.eyes] = entry.count
				eq(told, counted, "ciò che si legge è ciò che arriva")
			light += _count(waves[0])
			heavy += _count(waves[1])
			var bosses: Array = [false, true].map(func(which: bool) -> Array:
				s.map.heavy = which
				return RoundGen.preview(s).bosses)
			eq(bosses[0], bosses[1])
			eq(bosses[0].size(), int(round_number in [5, 10]))
	var ratio := float(heavy) / light
	ok(ratio > 1.15 and ratio < 1.35, "circa un quarto in più: %.2f" % ratio)
	eq(RoundGen.waves(RunState.new_run(1)), [] as Array[Array])


func test_preview_follows_the_choice() -> void:
	var changed := 0
	for number in 20:
		var c := _ready_to_fight(number)
		var before := RoundGen.preview(c.state)
		eq(c.choose_wave(true), true)
		var after := RoundGen.preview(c.state)
		var eyes: Array = RoundGen.waves(c.state)[1].map(func(entry: Dictionary) -> StringName: return entry.eyes)
		ok(after.kinds.all(func(kind: StringName) -> bool: return kind in eyes))
		changed += int(before != after)
	ok(changed > 10, str(changed))


func test_choosing_a_wave() -> void:
	var c := _ready_to_fight(3)
	ok(not c.state.map.heavy, "senza scegliere arriva la leggera")
	eq([c.choose_wave(true), c.choose_wave(false), c.choose_wave(true)], [true, true, true])
	c.ignite()
	eq(c.choose_wave(false), false, "accesa la luce non si cambia")
	_win_round(c)
	eq([c.state.map.heavies, c.state.map.heavy], [[1] as Array[int], false])
	c.ignite()
	_win_round(c)
	eq(c.state.map.heavies, [1] as Array[int])
	var free := RunController.new()
	free.start(3)
	free.choose_order([&"becchino", &"veggente", &"guardiano"])
	free.choose_card(free.state.offered[0])
	eq(free.choose_wave(true), false)


func test_eyes_are_learnt_in_the_light() -> void:
	var c := _ready_to_fight(5)
	c.ignite()
	c.combat.tally = {&"falena": {seen = 1, kills = 0}, &"larva": {seen = 2, kills = 2}, &"polena": {seen = 0, kills = 0}}
	_win_round(c)
	eq(c.state.map.known, [&"falena"] as Array[StringName])
	var s := c.state
	ok(FalseEyes.is_known(s, &"falena") and not FalseEyes.is_known(s, &"polena"))
	ok(FalseEyes.is_known(s, &"banco"))
	s.map.known.assign([&"falena", &"polena", &"naufrago", &"levriero", &"granchio"])
	ok(FalseEyes.is_known(s, &"grappolo"), "l'ultima si sa per esclusione")
	for entry: Dictionary in RoundGen.waves(s)[0]:
		eq(FalseEyes.seen_as(s, entry.kind), entry.eyes)


## Nella prima scelta c'è sempre, una volta sola, e resta anche cambiando le carte. Poi si può lasciare.
func test_lent_pact() -> void:
	for team: Array[StringName] in Nights.teams(NIGHT):
		for number in 25:
			var s := _run(number)
			s.char_order = team.duplicate()
			var label := "%s, seme %d" % [team, number]
			eq(Deck.offer(s).count(&"falo"), 1, label)
			eq(s.offered.size(), 3, label)
			ok(&"occhi_chiusi" not in s.offered, label)
			if Deck.redraw(s):
				eq(s.offered.count(&"falo"), 1, label)
			var other: StringName = s.offered.filter(func(id: StringName) -> bool: return id != &"falo")[0]
			ok(Deck.take(s, other), label)
			ok(not s.has_card(&"falo"), label)
			s.round = 6
			ok(&"falo" not in Deck.offer(s) and &"occhi_chiusi" not in s.offered, label)


func test_prize_in_free_runs() -> void:
	var without := {}
	var with := {}
	for number in 200:
		for has_it: bool in [false, true]:
			var s := RunState.new_run(number)
			s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
			if has_it:
				s.unlocked.append(&"falo")
			for id in Deck.offer(s):
				(with if has_it else without)[id] = true
	ok(&"falo" in with and &"falo" not in without)
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(1)
	eq(c.state.unlocked, [] as Array[StringName])
	store.save_profile(store.profile().merged({mappe = {done = {MAP: [&"vinci"]}, last = {seed = 1, fresh = []}}}, true))
	eq(RunController.new(store).state, null)
	c.start(2)
	eq(c.state.unlocked, [&"falo"] as Array[StringName])
	c.start(3, 7)
	eq(c.state.unlocked, [] as Array[StringName], "mai nella campagna")
	c.start(4, NIGHT)
	eq(c.state.unlocked, [] as Array[StringName], "sulla mappa è un prestito")


## Il Falò rende con il tempo: all'ultimo eroe non si propone, nemmeno cambiando le carte.
func test_falo_is_not_for_the_last_hero() -> void:
	var seen := {}
	for number in 200:
		for round: int in [1, 6, 11]:
			var s := RunState.new_run(number)
			s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
			s.unlocked.append(&"falo")
			s.round = round
			var shown := Deck.offer(s).duplicate()
			eq(shown.filter(func(id: StringName) -> bool: return Db.card(id).tipo == &"patto").size(), 1, "c'è sempre un patto")
			if Deck.redraw(s):
				shown.append_array(s.offered)
			if &"falo" in shown:
				seen[round] = true
	eq([seen.has(1), seen.has(6), seen.has(11)], [true, true, false])


func test_falo_gives_oil_but_not_in_debt() -> void:
	var gains: Array[int] = []
	for cards: Array in [[], [&"falo"], [&"debito"], [&"falo", &"debito"]]:
		var c := _ready_to_fight(6)
		c.state.cards.assign(cards)
		c.state.debt_rounds = 2 if &"debito" in cards else 0
		c.ignite()
		var before := c.state.oil
		_win_round(c)
		gains.append(c.state.oil - before)
	eq(gains[1] - gains[0], 30)
	eq(gains[3], gains[2])


func test_falo_brings_more_enemies() -> void:
	var totals := [0, 0, 0, 0]
	for number in 150:
		var s := _run(number)
		s.round = 7
		for i in 4:
			s.cards.assign([&"falo"] if i % 2 == 1 else [])
			totals[i] += _count(RoundGen.waves(s)[i / 2])
	near(float(totals[1]) / totals[0], 1.08, 0.05)
	near(float(totals[3]) / totals[2], 1.38 / 1.3, 0.05)


## Anche con il boss, quando i nemici sono pochi e l'arrotondamento potrebbe mangiarsi il prezzo.
func test_falo_costs_in_every_wave() -> void:
	for night: int in [0, NIGHT]:
		for round_number in range(1, Nights.rounds(night) + 1):
			var weights := [0, 0]
			for number in 60:
				for i in 2:
					var s := RunState.new_run(number, night)
					s.char_order.assign([&"becchino", &"guardiano", &"veggente"].slice(0, Nights.places(night)))
					if night == 0:
						s.boss_order = without_wreck(s)
					s.round = round_number
					s.cards.assign([&"falo"] if i == 1 else [])
					for group: Dictionary in RoundGen.generate(s).groups:
						for kind: StringName in group.enemies:
							weights[i] += Db.enemy(kind).peso
			ok(weights[1] > weights[0], "notte %d, round %d: %s" % [night, round_number, weights])


func test_challenges() -> void:
	var s := _run(2)
	s.phase = &"prep"
	eq(_states(s), [&"open", &"open", &"open"])
	s.round = 5
	eq(Maps.progress(s, &"pesanti"), {state = &"open", count = 0, of = 6})
	s.phase = &"combat"
	eq(_states(s), [&"open", &"failed", &"failed"], "accesa la leggera, la pesante non arriva più a sei")
	s.map.heavy = true
	eq(_states(s), [&"open", &"open", &"open"])
	s.map.heavy = false
	s.phase = &"prep"
	s.round = 6
	eq(_states(s), [&"open", &"failed", &"failed"])
	s.map.heavies.assign([1, 2, 5])
	eq(Maps.progress(s, &"pesanti"), {state = &"open", count = 3, of = 6})
	eq(Maps.progress(s, &"boss_pesanti"), {state = &"open", count = 1, of = 2})
	s.round = 10
	s.map.heavies.assign([1, 2, 3, 4, 5, 6, 7])
	eq(Maps.progress(s, &"pesanti").count, 6, "più di sei non serve")
	s.phase = &"won"
	eq(_states(s), [&"done", &"done", &"failed"])
	s.map.heavies.append(10)
	eq(_states(s), [&"done", &"done", &"done"])
	s.phase = &"lost"
	eq(_states(s), [&"failed", &"failed", &"failed"])


## Chiudendo l'app prima che la partita si cancelli, l'ultimo round si rifà: ciò che si è vinto si deve rileggere.
func test_end_is_recorded_once() -> void:
	var profile := SaveStore.new(temp_dir()).profile()
	var s := _run(9)
	s.round = 10
	s.phase = &"lost"
	eq(Maps.record_end(profile, s), [] as Array[StringName])
	eq(Maps.unlocked(profile), [] as Array[StringName])
	s.phase = &"won"
	s.map.heavies.assign([5, 10])
	for i in 2:
		eq(Maps.record_end(profile, s), [&"vinci", &"boss_pesanti"] as Array[StringName])
		eq(Maps.fresh_of(profile, 9), [&"vinci", &"boss_pesanti"] as Array[StringName])
	eq(Maps.unlocked(profile), [&"falo"] as Array[StringName])
	var again := _run(10)
	again.round = 10
	again.phase = &"won"
	again.map.heavies.assign([1, 2, 3, 4, 6, 7])
	eq(Maps.record_end(profile, again), [&"pesanti"] as Array[StringName])
	eq(Maps.fresh_of(profile, 9), [] as Array[StringName])
	eq(profile.mappe.done[MAP].size(), 3)


func test_leaves_everything_else_alone() -> void:
	var store := SaveStore.new(temp_dir())
	var free := RunController.new(store)
	free.start(1)
	var night := RunController.new(store)
	night.start(2, 7)
	var map := RunController.new(store)
	map.start(3, NIGHT)
	map.choose_order(TEAM)
	map.choose_card(map.state.offered[0])
	map.ignite()
	map.combat.tally = {&"larva": {seen = 1, kills = 1}}
	_lose(map)
	eq([store.load_run(RunState.Kind.FREE).seed, store.load_run(RunState.Kind.NIGHT).seed], [1, 2])
	eq(store.load_run(RunState.Kind.MAP), {}, "finita, si cancella")
	var profile := store.profile()
	eq([store.history().size(), profile.campagna.sconfitte, profile.nemesi.bosses], [0, {}, 0])
	eq(profile.bestiary[&"larva"].kills, 1)
	eq([profile.counted, profile.counted_night, profile.counted_map.seed], [{}, {}, 3])
	# Lasciarne una a metà e ricominciare non conta niente.
	map.start(4, NIGHT)
	map.start(5, NIGHT)
	profile = store.profile()
	eq([store.history().size(), profile.campagna.sconfitte, profile.mappe.done], [0, {}, {}])


func test_save_roundtrip() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(8, NIGHT)
	c.choose_order(TEAM)
	c.choose_card(&"falo")
	c.choose_wave(true)
	c.ignite()
	c.combat.tally = {&"falena": {seen = 1, kills = 1}}
	_win_round(c)
	c.choose_wave(true)
	var other := RunController.new(SaveStore.new(temp_dir()))
	ok(other.resume(RunState.Kind.MAP))
	eq(other.state.to_dict(), c.state.to_dict())
	eq([other.state.map.heavy, other.state.map.heavies, other.state.map.known], [true, [1] as Array[int], [&"falena"] as Array[StringName]])


func test_impossible_saves() -> void:
	var good := _ready_to_fight(4).state.to_dict()
	eq(SaveStore._run_problem(good), "")
	for wrong: Variant in [{}, 3, {heavy = true}, {heavy = 1, heavies = [], known = [], opened = {}},
			{heavy = false, heavies = [1], known = [], opened = {}}, {heavy = false, heavies = [] as Array[int], known = [&"mostro"] as Array[StringName], opened = {}},
			{heavy = false, heavies = [4] as Array[int], known = [] as Array[StringName], opened = {}},
			{heavy = false, heavies = [] as Array[int], known = [&"larva"] as Array[StringName], opened = {}}]:
		var data := good.duplicate(true)
		data[&"map"] = wrong
		ok(SaveStore._run_problem(data) != "", str(wrong))
	var stolen := good.duplicate(true)
	stolen[&"unlocked"] = [&"debito"] as Array[StringName]
	ok(SaveStore._run_problem(stolen) != "")
	var free := RunState.new_run(1).to_dict()
	free[&"cards"] = [&"falo"] as Array[StringName]
	ok(SaveStore._run_problem(free) != "", "un premio mai vinto")
	free[&"unlocked"] = [&"falo"] as Array[StringName]
	eq(SaveStore._run_problem(free), "")
	free[&"map"].heavy = true
	ok(SaveStore._run_problem(free) != "", "nella partita libera non si sceglie")


## Una partita di prima delle mappe si riprende e va avanti.
func test_run_from_before_maps() -> void:
	var c := RunController.new()
	c.start(3)
	c.choose_order([&"becchino", &"veggente", &"guardiano"])
	c.choose_card(c.state.offered[0])
	var old := c.state.to_dict()
	old.erase(&"map")
	old.erase(&"unlocked")
	RunState.fill_later(old)
	eq(SaveStore._run_problem(old), "")
	c.restore(old)
	c.ignite()
	_win_round(c)
	eq([c.state.round, c.state.map], [2, Maps.empty_run()])


func test_damaged_progress() -> void:
	for wrong: Variant in [null, 3, [], {}, {done = 4}, {done = {MAP: 3}}, {done = {altra = [&"vinci"]}},
			{done = {MAP: [&"pesanti"]}}, {done = {MAP: ["vinci"]}}, {last = {seed = "a", fresh = []}}]:
		eq(Maps.read({mappe = wrong}), Maps.read({}), str(wrong))
	eq(Maps.read({mappe = {done = {MAP: [&"vinci", 4]}}}).done, {MAP: [&"vinci"]})


func _run(number: int) -> RunState:
	var s := RunState.new_run(number, NIGHT)
	s.char_order = TEAM.duplicate()
	return s


func _ready_to_fight(number: int) -> RunController:
	var c := RunController.new()
	c.start(number, NIGHT)
	c.choose_order(TEAM)
	c.choose_card(c.state.offered.filter(func(id: StringName) -> bool: return id != &"falo")[0])
	return c


func _win_round(c: RunController) -> void:
	c.combat.won = true
	c.combat.finished = true
	c.finish_combat()


func _lose(c: RunController) -> void:
	c.combat.won = false
	c.combat.finished = true
	c.state.hp = 0.0
	c.finish_combat()


func _states(s: RunState) -> Array:
	return ALL.map(func(challenge: StringName) -> StringName: return Maps.progress(s, challenge).state)


func _count(wave: Array) -> int:
	return wave.reduce(func(sum: int, entry: Dictionary) -> int: return sum + entry.count, 0)
