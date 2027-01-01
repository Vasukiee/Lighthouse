class_name RoundGen
extends RefCounted
## Composizione dei round: dipende solo dallo stato della partita, che non viene modificato.

## Prende il posto di un tipo limitato quando quelli estratti sono tutti limitati.
const FALLBACK := &"naufrago"


## {groups: [{side: float (radianti), enemies: Array[StringName]}], bosses: Array[StringName]}.
## Se al posto del boss arriva una Nemesi il round è lo stesso, senza di lui: vedi Nemeses.
## Senza boss l'elenco è vuoto, con più di uno il primo è quello del blocco. Da che lato arrivano lo dice boss_sides().
## Dove le ondate sono due, `heavy` dice quale: senza, quella scelta.
static func generate(s: RunState, heavy: bool = s.map.heavy) -> Dictionary:
	var rules: Dictionary = Db.rules().composizione
	# L'ondata pesante è un'altra, non la stessa con qualcuno in più.
	var rng := s.rng("heavy" if heavy else "round")
	var bosses := _bosses(s)
	if Wreck.SHIP in bosses and Wreck.has_waves() and not Nemeses.is_coming(s):
		return _with_wreck(s, bosses)
	var number := s.enemy_round()
	var weight := roundi(rules.base + rules.per_round[Nights.growth_key(s.night)] * number)
	var more: float = Nights.rule(s.night, &"due_ondate", 0.0) if heavy else 0.0
	var share: float = 1.0 if bosses.is_empty() else rules.quota_con_boss
	var usual := roundi(roundi(weight * (1.0 + more)) * share)
	if s.has_card(&"falo"):
		# Almeno uno in più: arrotondando, con il boss il prezzo del patto poteva sparire.
		weight = maxi(usual + 1, roundi(roundi(weight * (1.0 + more + Db.card(&"falo").piu_nemici)) * share))
	else:
		weight = usual
	var enemies := RunState.shuffled(_draw_enemies(_draw_kinds(s, rng), 1 if FalseEyes.are_on(s) else number, weight, rng), rng)
	if not FalseEyes.are_on(s):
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


## Chi arriva in più se in preparazione si è trovato un agguato: {t, kind, angle}, in ordine di tempo. Partono appena si accende
## la luce, come il primo gruppo, e ogni agguato ha il suo lato. Vuoto senza agguato. Sono le creature di questo round, quanto
## una parte del peso dell'ondata. Con il Relitto i suoi, vedi Wreck.rowers().
static func ambush(s: RunState) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var bands := Ships.ambushes(s)
	if bands.is_empty():
		return result
	var both: Array[Array] = []
	for heavy: bool in [true, false]:
		var wave: Array[StringName] = []
		for group: Dictionary in generate(s, heavy).groups:
			wave.append_array(group.enemies)
		both.append(wave)
	var weight: float = both[0].reduce(func(sum: int, id: StringName) -> int: return sum + Db.enemy(id).peso, 0)
	var rules: Dictionary = Db.rules().composizione
	var spread := deg_to_rad(rules.ventaglio_gradi)
	var rng := s.rng("ambush")
	for band in bands:
		var side: float = rng.randf_range(0.0, TAU) if is_nan(band.side) else band.side
		var left: float = band.share * weight
		var members: Array[StringName] = []
		for id: StringName in both[0] + both[1] + both[0] + both[1]:
			if left < 0.5:
				break
			if Db.enemy(id).peso <= left + 0.5:
				members.append(id)
				left -= Db.enemy(id).peso
		for i in members.size():
			put_in_time(result, {
				t = rules.durata_gruppo_s * i / maxi(1, members.size() - 1),
				kind = members[i],
				angle = side + rng.randf_range(-spread, spread),
			})
	return result


## Mette un arrivo in una coda al suo posto nel tempo, dopo chi arriva nello stesso istante.
static func put_in_time(queue: Array[Dictionary], entry: Dictionary) -> void:
	var at := queue.find_custom(func(other: Dictionary) -> bool: return other.t > entry.t)
	queue.insert(at if at >= 0 else queue.size(), entry)


## Con il Relitto ci sono solo lui e i suoi: qui la prima ondata, che è quella che si vede in preparazione. Gli altri li manda lui.
static func _with_wreck(s: RunState, bosses: Array[StringName]) -> Dictionary:
	var groups: Array[Dictionary] = []
	for i: int in Db.rules().composizione.gruppi:
		groups.append({side = Wreck.side(), enemies = [] as Array[StringName]})
	groups[0].enemies.resize(Wreck.rowers(s)[0])
	groups[0].enemies.fill(Wreck.ROWER)
	return {groups = groups, bosses = bosses}


## Ciò che si vede in preparazione: {side, kinds: Array[StringName]} del primo gruppo, senza quantità, e
## {bosses, boss_sides}, ogni boss con il suo lato. I tipi sono quelli che si vedono: dove gli occhi mentono, i loro.
## Vuoto con la carta Occhi chiusi e nelle notti di Nebbia fitta.
static func preview(s: RunState) -> Dictionary:
	if &"occhi_chiusi" in s.cards or Nights.rule(s.night, &"nebbia_fitta"):
		return {}
	var result := generate(s)
	var first: Dictionary = result.groups[0]
	var kinds: Array[StringName] = []
	for id: StringName in first.enemies:
		var shown := FalseEyes.seen_as(s, id)
		if shown not in kinds:
			kinds.append(shown)
	return {
		side = first.side, kinds = kinds, bosses = result.bosses,
		boss_sides = boss_sides(s.night, first.side, result.bosses.size()),
	}


## Ciò che si sa delle due ondate tra cui si sceglie, prima la leggera: per ognuna, di chi sono gli occhi che si vedranno,
## quanti, e chi è davvero, &"" se non si sa ancora. Dalla più numerosa. Vuoto dove non si sceglie.
static func waves(s: RunState) -> Array[Array]:
	var result: Array[Array] = []
	if not Maps.has_two_waves(s):
		return result
	for heavy: bool in [false, true]:
		var counts := {}
		for group: Dictionary in generate(s, heavy).groups:
			for kind: StringName in group.enemies:
				counts[kind] = counts.get(kind, 0) + 1
		var wave: Array[Dictionary] = []
		for kind: StringName in counts:
			wave.append({eyes = FalseEyes.seen_as(s, kind), count = counts[kind],
					kind = kind if FalseEyes.is_known(s, kind) else &""})
		wave.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.count > b.count or a.count == b.count and String(a.eyes) < String(b.eyes))
		result.append(wave)
	return result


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
		if FalseEyes.are_on(s):
			# Tutte dal primo round: se comparissero una alla volta si capirebbe chi sono.
			if id in FalseEyes.kinds():
				old.append(id)
		elif first_round == number or (first_round < number and Db.enemy(id).garantito):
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
