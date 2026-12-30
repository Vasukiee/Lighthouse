class_name RoundGen
extends RefCounted
## Composizione dei round: dipende solo dallo stato della partita, che non viene modificato.

## Prende il posto di un tipo limitato quando quelli estratti sono tutti limitati.
const FALLBACK := &"naufrago"


## {groups: [{side: float (radianti), enemies: Array[StringName]}], bosses: Array[StringName]}.
## Se al posto del boss arriva una Nemesi il round è lo stesso, senza di lui: vedi Nemeses.
## Senza boss l'elenco è vuoto, con più di uno il primo è quello del blocco. Da che lato arrivano lo dice boss_sides().
static func generate(s: RunState) -> Dictionary:
	var rules: Dictionary = Db.rules().composizione
	var rng := s.rng("round")
	var bosses := _bosses(s)
	var number := s.enemy_round()
	var weight := roundi(rules.base + rules.per_round * number)
	if not bosses.is_empty():
		weight = roundi(weight * rules.quota_con_boss)
	var enemies := RunState.shuffled(_draw_enemies(_draw_kinds(s, rng), number, weight, rng), rng)
	_show_guaranteed_debut(enemies, number)
	var groups: Array[Dictionary] = []
	for i: int in rules.gruppi:
		var members: Array[StringName] = []
		for j in range(i, enemies.size(), rules.gruppi):
			members.append(enemies[j])
		groups.append({side = rng.randf_range(0.0, TAU), enemies = members})
	if Nights.rule(s.night, &"un_solo_lato"):
		for group in groups:
			group.side = groups[0].side
	if Nemeses.is_coming(s):
		bosses.clear()
	return {groups = groups, bosses = bosses}


## Ciò che si vede in preparazione: {side, kinds: Array[StringName]} del primo gruppo, senza quantità, e
## {bosses, boss_sides}, ogni boss con il suo lato. Vuoto con la carta Occhi chiusi e nelle notti di Nebbia fitta.
static func preview(s: RunState) -> Dictionary:
	if &"occhi_chiusi" in s.cards or Nights.rule(s.night, &"nebbia_fitta"):
		return {}
	var result := generate(s)
	var first: Dictionary = result.groups[0]
	var kinds: Array[StringName] = []
	for id: StringName in first.enemies:
		if id not in kinds:
			kinds.append(id)
	return {
		side = first.side, kinds = kinds, bosses = result.bosses,
		boss_sides = boss_sides(s.night, first.side, result.bosses.size()),
	}


## Da che lato arriva ognuno dei boss di un round: il primo con il primo gruppo, gli altri a parti uguali di giro.
## Dove il lato è uno solo, tutti da lì.
static func boss_sides(night: int, first: float, count: int) -> Array[float]:
	var turn := 0.0 if Nights.rule(night, &"un_solo_lato") else TAU / maxi(1, count)
	var result: Array[float] = []
	for i in count:
		result.append(first + turn * i)
	return result


## Un boss chiude ogni blocco.
static func is_boss_round(number: int) -> bool:
	return number % Db.rules().partita.round_per_blocco == 0


static func _bosses(s: RunState) -> Array[StringName]:
	var result: Array[StringName] = []
	if is_boss_round(s.round):
		@warning_ignore("integer_division")
		result.append(s.boss_order[s.round / Db.rules().partita.round_per_blocco - 1])
		if s.is_last_round():
			result.append_array(Nights.together(s.night))
	return result


## Al suo primo round una creatura garantita sta anche nel primo gruppo, così l'anteprima ne mostra gli occhi.
## Se manca, un esemplare fa cambio con chi ha il suo stesso posto nel primo gruppo.
static func _show_guaranteed_debut(enemies: Array[StringName], number: int) -> void:
	var groups: int = Db.rules().composizione.gruppi
	var places := range(enemies.size()).filter(func(i: int) -> bool:
		var enemy := Db.enemy(enemies[i])
		return enemy.garantito and enemy.dal_round == number)
	if places.is_empty() or places.any(func(i: int) -> bool: return i % groups == 0):
		return
	var from: int = places[0]
	var to := from - from % groups
	var moved := enemies[to]
	enemies[to] = enemies[from]
	enemies[from] = moved


## I tipi del round: quello nuovo, se c'è, quelli garantiti già comparsi e altri a caso tra i vecchi.
## Se la notte ha un branco si sceglie solo lì.
static func _draw_kinds(s: RunState, rng: RandomNumberGenerator) -> Array[StringName]:
	var number := s.enemy_round()
	var pack: Variant = Nights.rule(s.night, &"branco")
	var kinds: Array[StringName] = []
	var old: Array[StringName] = []
	for id: StringName in Db.ids(&"nemici") if pack == null else pack:
		# Chi nasce solo da altri nemici, come la Larva, non ha un round di comparsa.
		var first_round: int = Db.enemy(id).get("dal_round", number + 1)
		if first_round == number or (first_round < number and Db.enemy(id).garantito):
			kinds.append(id)
		elif first_round < number:
			old.append(id)
	var missing: int = Db.rules().composizione.tipi_max - kinds.size()
	var drawn := RunState.shuffled(old, rng).slice(0, missing)
	if not drawn.is_empty() and drawn.all(_is_limited):
		drawn[rng.randi_range(0, drawn.size() - 1)] = FALLBACK
	kinds.append_array(drawn)
	return kinds


## Un esemplare per tipo, poi a caso tra i tipi ancora ammessi fino al peso richiesto.
static func _draw_enemies(kinds: Array[StringName], number: int, weight: int,
		rng: RandomNumberGenerator) -> Array[StringName]:
	var rules: Dictionary = Db.rules().composizione
	var enemies: Array[StringName] = kinds.duplicate()
	var left := weight
	var limited_left := floori(weight * rules.quota_limitati)
	for id in kinds:
		left -= Db.enemy(id).peso
		if _is_limited(id):
			limited_left -= Db.enemy(id).peso
	while left > 0:
		var allowed := kinds.filter(func(id: StringName) -> bool:
			var enemy := Db.enemy(id)
			# Al primo round tutti i nemici sono nuovi: il limite non vale.
			var too_many_new: bool = number > 1 and enemy.dal_round == number \
					and enemies.count(id) >= rules.nuovi_max
			return enemy.peso <= left and not too_many_new \
					and (not enemy.limitato or enemy.peso <= limited_left))
		var id: StringName = allowed[rng.randi_range(0, allowed.size() - 1)]
		enemies.append(id)
		left -= Db.enemy(id).peso
		if _is_limited(id):
			limited_left -= Db.enemy(id).peso
	return enemies


static func _is_limited(id: StringName) -> bool:
	return Db.enemy(id).limitato
