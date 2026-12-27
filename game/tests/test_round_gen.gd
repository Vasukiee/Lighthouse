extends TestCase
## I valori attesi sono quelli decisi per il gioco. Ogni regola è provata su molti semi e tutti i round.

const SEEDS := 300
const ROUNDS := 15
## Peso totale dei nemici comuni, dal round 1 al 15.
const WEIGHTS: Array[int] = [10, 11, 13, 14, 8, 18, 19, 21, 22, 12, 26, 27, 29, 30, 16]
## Peso massimo di Grappoli e Polene insieme, dal round 1 al 15.
const LIMITED_WEIGHTS: Array[int] = [3, 3, 4, 4, 2, 6, 6, 7, 7, 4, 8, 9, 9, 10, 5]
const FIRST_ROUND := {
	&"naufrago": 1, &"levriero": 2, &"grappolo": 4, &"polena": 6, &"granchio": 8, &"falena": 11,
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
		ok(limited <= LIMITED_WEIGHTS[s.round - 1], "%s: peso limitato %d" % [where, limited]))


func test_new_kind() -> void:
	_each(func(s: RunState, where: String) -> void:
		var id: Variant = FIRST_ROUND.find_key(s.round)
		if s.round == 1 or id == null:
			return
		var count: int = _counts(RoundGen.generate(s)).get(id, 0)
		ok(count >= 1 and count <= 3, "%s: %d %s" % [where, count, id]))


func test_old_unlimited_kind() -> void:
	# Ai round 8 e 11 i due vecchi estratti possono essere proprio Grappolo e Polena.
	var kept := {}
	for number: int in [8, 11]:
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
		if s.round == 11:
			first_enemies[groups[0].enemies[0]] = true)
	ok(sides.size() > SEEDS * ROUNDS, "i lati si ripetono")
	eq(first_enemies.size(), FIRST_ROUND.size(), "tipi usciti per primi al round 11")


func test_boss() -> void:
	_each(func(s: RunState, where: String) -> void:
		var expected := {5: s.boss_order[0], 10: s.boss_order[1], 15: s.boss_order[2]}
		eq(RoundGen.generate(s).boss, expected.get(s.round, &""), where))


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
		eq(preview.keys(), [&"side", &"kinds", &"boss"], where)
		eq(preview.side, first.side, where)
		eq(preview.boss, result.boss, where)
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
