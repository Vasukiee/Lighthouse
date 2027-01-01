extends TestCase
## I valori attesi sono quelli della spec, sezione 8. Ogni regola è provata su molti semi e tutti i round. Nel round del
## Relitto ci sono solo i suoi: vedi test_relitto.gd.

const Simulate := preload("res://sim/simulate.gd")
const SEEDS := 300
const ROUNDS := 15
## Peso totale dei nemici comuni, dal round 1 al 15.
const WEIGHTS: Array[int] = [10, 10, 11, 12, 7, 13, 14, 15, 15, 8, 17, 17, 18, 19, 10]
## Peso massimo di Grappoli e Polene insieme, dal round 1 al 15.
const LIMITED_WEIGHTS: Array[int] = [2, 2, 2, 3, 1, 3, 3, 3, 3, 2, 4, 4, 4, 4, 2]
const FIRST_ROUND := {
	&"naufrago": 1, &"levriero": 2, &"grappolo": 4, &"polena": 6, &"granchio": 8, &"falena": 14,
}


func test_total_weight() -> void:
	_each(func(s: RunState, where: String) -> void:
		var counts := _counts(RoundGen.generate(s))
		eq(_weight(counts), WEIGHTS[s.round - 1], where))


func test_kinds() -> void:
	_each(func(s: RunState, where: String) -> void:
		var counts := _counts(RoundGen.generate(s))
		var available := FIRST_ROUND.values().filter(func(first: int) -> bool: return first <= s.round)
		eq(counts.size(), mini(3, available.size()), where)
		for id: StringName in counts:
			ok(FIRST_ROUND.get(id, 99) <= s.round, "%s: %s in anticipo" % [where, id]))


func test_limited_weight() -> void:
	_each(func(s: RunState, where: String) -> void:
		var counts := _counts(RoundGen.generate(s))
		var limited: int = 2 * counts.get(&"grappolo", 0) + counts.get(&"polena", 0)
		ok(limited <= maxi(LIMITED_WEIGHTS[s.round - 1], 2 * int(&"grappolo" in counts) + int(&"polena" in counts)), "%s: peso limitato %d" % [where, limited]))


func test_new_kind() -> void:
	_each(func(s: RunState, where: String) -> void:
		var id: Variant = FIRST_ROUND.find_key(s.round)
		if s.round == 1 or id == null:
			return
		var count: int = _counts(RoundGen.generate(s)).get(id, 0)
		ok(count >= 1 and count <= 3, "%s: %d %s" % [where, count, id]))


## La Falena si vede solo arrivando in fondo: mai prima del round 14, sempre al 14 e al 15.
func test_falena_only_at_the_end() -> void:
	_each(func(s: RunState, where: String) -> void:
		eq(&"falena" in _counts(RoundGen.generate(s)), s.round >= 14, where))
	for bosses: Array[StringName] in RunState.boss_orders(Db.first_bosses()):
		for number_seed in 50:
			for number: int in [14, 15]:
				var s := _state(number_seed, number)
				s.boss_order = bosses
				ok(&"falena" in _counts(RoundGen.generate(s)), "seme %d, round %d, %s" % [number_seed, number, bosses])


## Al primo round della Falena i suoi occhi si vedono già in preparazione, senza che esca sempre per prima.
func test_falena_eyes_in_the_preview() -> void:
	var first := 0
	for number_seed in SEEDS:
		var s := _state(number_seed, 14)
		ok(&"falena" in RoundGen.preview(s).kinds, "seme %d" % number_seed)
		first += int(RoundGen.generate(s).groups[0].enemies[0] == &"falena")
	ok(first > 0 and first < SEEDS / 2.0, "esce per prima in %d partite" % first)


## Su tutta la partita: al massimo 3 round di fila senza una creatura comune nuova o un boss, una comune
## nuova in ogni blocco, e ogni comune in almeno 2 round diversi in media.
func test_news_until_the_end() -> void:
	var rounds := {}
	for number_seed in SEEDS:
		var known := {}
		var blocks := {}
		var wait := 0
		for number in range(1, ROUNDS + 1):
			var result := RoundGen.generate(_state(number_seed, number))
			var found := _counts(result).keys()
			var fresh := found.filter(func(id: StringName) -> bool: return id not in known)
			for id: StringName in found:
				known[id] = true
				rounds[id] = rounds.get(id, 0) + 1
			if not fresh.is_empty():
				blocks[(number - 1) / 5] = true
			wait = 0 if not fresh.is_empty() or not result.bosses.is_empty() else wait + 1
			ok(wait <= 3, "seme %d: %d round senza novità al round %d" % [number_seed, wait, number])
		eq(blocks.size(), 3, "seme %d: blocchi con una comune nuova" % number_seed)
	for id: StringName in FIRST_ROUND:
		ok(rounds.get(id, 0) >= 2 * SEEDS, "%s: %.2f round in media" % [id, rounds.get(id, 0) / float(SEEDS)])


## Una comparsa garantita non rompe gli altri limiti, nemmeno se è di una creatura limitata.
func test_guaranteed_within_limits() -> void:
	Db.override("nemici.polena.garantito", true)
	_each(func(s: RunState, where: String) -> void:
		var counts := _counts(RoundGen.generate(s))
		eq(&"polena" in counts, s.round >= 6, where)
		ok(counts.size() <= 3, "%s: %d tipi" % [where, counts.size()])
		var limited: int = 2 * counts.get(&"grappolo", 0) + counts.get(&"polena", 0)
		ok(limited <= maxi(LIMITED_WEIGHTS[s.round - 1], 2 * int(&"grappolo" in counts) + int(&"polena" in counts)), "%s: peso limitato %d" % [where, limited])
		eq(_weight(counts), WEIGHTS[s.round - 1], where))
	Db.reset()


func test_old_unlimited_kind() -> void:
	# Ai round 8 e 14 i due vecchi estratti possono essere proprio Grappolo e Polena.
	var kept := {}
	for number: int in [8, 14]:
		for number_seed in SEEDS:
			var counts := _counts(RoundGen.generate(_state(number_seed, number)))
			var old := counts.keys().filter(func(id: StringName) -> bool:
				return FIRST_ROUND[id] < number and id not in [&"grappolo", &"polena"])
			ok(not old.is_empty(), "seme %d, round %d: %s" % [number_seed, number, counts])
			for id: StringName in counts:
				kept[id] = true
	ok(&"grappolo" in kept and &"polena" in kept, "uno dei due non esce mai")


func test_groups() -> void:
	var sides := {}
	var first_enemies := {}
	_each(func(s: RunState, where: String) -> void:
		var groups: Array = RoundGen.generate(s).groups
		eq(groups.size(), 3, where)
		var sizes := groups.map(func(group: Dictionary) -> int: return group.enemies.size())
		ok(sizes.max() - sizes.min() <= 1, "%s: gruppi %s" % [where, sizes])
		for group: Dictionary in groups:
			ok(group.side >= 0.0 and group.side <= TAU, "%s: lato %s" % [where, group.side])
			sides[group.side] = true
		# Senza mescolare, il primo a uscire sarebbe sempre il tipo nuovo.
		if s.round == 14:
			first_enemies[groups[0].enemies[0]] = true)
	ok(sides.size() > SEEDS * ROUNDS, "i lati si ripetono")
	eq(first_enemies.size(), FIRST_ROUND.size(), "tipi usciti per primi al round 14")


func test_boss() -> void:
	_each(func(s: RunState, where: String) -> void:
		var expected := {5: s.boss_order[0], 10: s.boss_order[1], 15: s.boss_order[2]}
		eq(RoundGen.generate(s).bosses, [expected[s.round]] if s.round in expected else [], where))


func test_same_state_same_result() -> void:
	_each(func(s: RunState, where: String) -> void:
		var before := s.to_dict()
		var result := RoundGen.generate(s)
		eq(RoundGen.generate(RunState.from_dict(before)), result, where)
		eq(s.to_dict(), before, where + ": stato modificato"))


func test_preview() -> void:
	_each(func(s: RunState, where: String) -> void:
		var result := RoundGen.generate(s)
		var preview := RoundGen.preview(s)
		var first: Dictionary = result.groups[0]
		eq(preview.keys(), [&"side", &"kinds", &"bosses", &"boss_sides"], where)
		eq(preview.side, first.side, where)
		eq([preview.bosses, preview.boss_sides], [result.bosses, [] if result.bosses.is_empty() else [first.side]], where)
		var expected := {}
		for id: StringName in first.enemies:
			expected[id] = true
		# Ogni tipo una volta sola: dalle ripetizioni si ricaverebbe la quantità.
		eq(preview.kinds.size(), expected.size(), where)
		ok(expected.has_all(preview.kinds), "%s: tipi %s" % [where, preview.kinds]))


func test_preview_with_closed_eyes() -> void:
	_each(func(s: RunState, where: String) -> void:
		s.cards.append(&"occhi_chiusi")
		eq(RoundGen.preview(s), {}, where))


func _each(check: Callable) -> void:
	for number_seed in SEEDS:
		for number in range(1, ROUNDS + 1):
			check.call(_state(number_seed, number), "seme %d, round %d" % [number_seed, number])


func _state(number_seed: int, number: int) -> RunState:
	var s := RunState.new_run(number_seed)
	s.boss_order = without_wreck(s)
	s.round = number
	return s


## Tipo → esemplari in tutto il round.
func _counts(result: Dictionary) -> Dictionary:
	var counts := {}
	for group: Dictionary in result.groups:
		for id: StringName in group.enemies:
			counts[id] = counts.get(id, 0) + 1
	return counts


func _weight(counts: Dictionary) -> int:
	var total := 0
	for id: StringName in counts:
		total += counts[id] * (2 if id == &"grappolo" else 1)
	return total
