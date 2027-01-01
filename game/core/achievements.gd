class_name Achievements
extends RefCounted
## Gli obiettivi: quando si ottengono e quali ci sono già. Come il bestiario, non cambiano nulla in partita.
## `profile` è il risultato di SaveStore.profile(). Sotto `achievements` tiene {done, last_heroes, full_bars}:
##   done         id → {seed: il seme della partita in cui è riuscito, read: se si è già visto nella pagina}
##   last_heroes  gli eroi con cui si è vinto da ultimi
##   full_bars    gli eroi che hanno riempito la loro barra
## Chi è in `done` ci resta, anche se poi un eroe o un boss nuovo allunga l'elenco da completare.

## Il seme degli obiettivi ricavati dal passato: nessuna partita ha questo.
const NO_SEED := -1


static func ids() -> Array[StringName]:
	return Db.ids(&"obiettivi")


static func is_done(profile: Dictionary, id: StringName) -> bool:
	return id in profile.achievements.done


static func done_count(profile: Dictionary) -> int:
	return profile.achievements.done.size()


## Vero se è riuscito dopo l'ultima apertura della pagina.
static func is_new(profile: Dictionary, id: StringName) -> bool:
	return is_done(profile, id) and not profile.achievements.done[id].read


## Segna come visti quelli fatti. Vero se qualcosa è cambiato.
static func mark_read(profile: Dictionary) -> bool:
	var news := ids().filter(func(id: StringName) -> bool: return is_new(profile, id))
	for id: StringName in news:
		profile.achievements.done[id].read = true
	return not news.is_empty()


## A che punto è uno in più parti: quante ce ne sono e quante ne servono. Vector2i.ZERO per tutti gli altri.
static func progress(profile: Dictionary, id: StringName) -> Vector2i:
	var bestiary: Dictionary = profile.bestiary
	match id:
		&"cambio_della_guardia":
			return Vector2i(profile.achievements.last_heroes.size(), Db.first_heroes().size())
		&"barra_colma":
			return Vector2i(profile.achievements.full_bars.size(), Db.first_heroes().size())
		&"tre_nomi":
			var beaten := Db.first_bosses().filter(func(boss: StringName) -> bool:
				return boss in bestiary and bestiary[boss].kills > 0)
			return Vector2i(beaten.size(), Db.first_bosses().size())
		&"conoscenza":
			return Vector2i(Bestiary.discovered_count(bestiary), Bestiary.ids().size())
		&"non_avere_paura":
			var studied := Bestiary.ids().filter(func(creature: StringName) -> bool:
				return Bestiary.level(bestiary, creature) == Bestiary.STUDIED)
			return Vector2i(studied.size(), Bestiary.ids().size())
	return Vector2i.ZERO


## Segna come riusciti quelli di `reached` che mancavano, e li restituisce nell'ordine della pagina.
@warning_ignore("shadowed_global_identifier")
static func award(profile: Dictionary, reached: Array[StringName], seed: int) -> Array[StringName]:
	var fresh := ids().filter(func(id: StringName) -> bool: return id in reached and not is_done(profile, id))
	for id: StringName in fresh:
		profile.achievements.done[id] = {seed = seed, read = false}
	return fresh


## Quelli riusciti in questa partita, nell'ordine della pagina.
@warning_ignore("shadowed_global_identifier")
static func of_run(profile: Dictionary, seed: int) -> Array[StringName]:
	return ids().filter(func(id: StringName) -> bool:
		return is_done(profile, id) and profile.achievements.done[id].seed == seed)


## Assegna quelli che un combattimento ha già fatto riuscire, anche se non è finito, e li restituisce.
## In `profile` il bestiario deve già contarlo, vedi Bestiary.record().
static func record_fight(profile: Dictionary, c: Combat) -> Array[StringName]:
	for hero: StringName in c.state.growth:
		# La stessa soglia con cui la barra si legge 100%.
		if c.state.growth[hero] >= 1.0 - Combat.EPSILON:
			_add_part(profile.achievements.full_bars, hero)
	return award(profile, _completed(profile) + _where({
		&"fila_indiana": c.most_in_line >= Db.achievement(&"fila_indiana").nemici,
		&"tutti_dentro": c.most_in_fossa >= Db.achievement(&"tutti_dentro").nemici,
		&"mietitura": c.most_kills >= Db.achievement(&"mietitura").uccisioni,
		&"colpo_alla_cieca": c.killed_in_dark,
	}), c.state.seed)


## Assegna quelli di un round superato, anche con un duello perso. Va chiamata prima che il faro si ripari.
static func record_round(profile: Dictionary, c: Combat) -> Array[StringName]:
	var s := c.state
	# Contro una Nemesi vale come contro il boss, ma solo battendola.
	var with_boss := RoundGen.is_boss_round(s.round) and c.won
	return award(profile, _where({
		&"prima_campana": s.round >= Db.achievement(&"prima_campana").round,
		&"lume_di_candela": with_boss and s.light_mode == &"stretta",
		# I colpi sono annotati dal primo round. Solo per chi vince adesso: dallo storico non si ricava.
		# Una Nemesi arriva senza preavviso: i suoi non contano.
		&"mai_colpito": s.night == 0 and s.is_last_round() and s.stats.damage_to_tower_by_enemy.keys().all(
				func(id: StringName) -> bool: return id in Db.nemesis_ids()),
		&"filo_di_fumo": s.hp <= Db.achievement(&"filo_di_fumo").salute,
	}), s.seed)


## Assegna quelli di una partita libera finita. `run` è una voce dello storico, anche di una versione precedente:
## conta solo ciò che si può dire con certezza.
@warning_ignore("shadowed_global_identifier")
static func record_run(profile: Dictionary, run: Variant, seed := NO_SEED) -> Array[StringName]:
	if not _is_run(run):
		return []
	# Una carta per eroe: chi ne ha scelta un'altra ha superato i round di quello prima.
	var passed: int = (run.cards.size() - 1) * Db.rules().partita.round_per_blocco
	var won: bool = run.outcome == &"won"
	if won:
		passed = Nights.rounds(0)
		_add_part(profile.achievements.last_heroes, run.order[-1])
	var pacts: int = run.cards.filter(func(id: StringName) -> bool: return Db.card(id).tipo == &"patto").size()
	return award(profile, _completed(profile) + _where({
		&"prima_campana": passed >= Db.achievement(&"prima_campana").round,
		&"alba": won,
		&"mai_troppa_luce": won and _never_wide(run.get("lights")),
		&"mani_pulite": won and pacts == 0,
		&"tre_firme": won and pacts >= Db.achievement(&"tre_firme").patti,
		&"niente_mura": won and not _has(run.stats.upgrades_bought, &"mura"),
	}), seed)


## Assegna ciò che si ricava dal bestiario e dallo storico. Vero se il profilo è cambiato.
static func record_past(profile: Dictionary, history: Array) -> bool:
	var before: Dictionary = profile.achievements.duplicate(true)
	award(profile, _completed(profile), NO_SEED)
	for run: Variant in history:
		record_run(profile, run)
	return profile.achievements != before


## La parte valida di un profilo letto dal disco.
static func read(data: Dictionary) -> Dictionary:
	var saved: Variant = data.get("achievements")
	if not saved is Dictionary:
		saved = {}
	var result := {done = {}, last_heroes = _heroes(saved.get("last_heroes")), full_bars = _heroes(saved.get("full_bars"))}
	var done: Variant = saved.get("done")
	for id: Variant in done if done is Dictionary else {}:
		if id is StringName and id in ids() and done[id] is Dictionary \
				and done[id].get("seed") is int and done[id].get("read") is bool:
			result.done[id] = done[id]
	return result


## Quelli in più parti che hanno tutte le parti.
static func _completed(profile: Dictionary) -> Array[StringName]:
	return ids().filter(func(id: StringName) -> bool:
		var parts := progress(profile, id)
		return parts.y > 0 and parts.x >= parts.y)


## Gli id per cui la condizione è vera.
static func _where(conditions: Dictionary) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(conditions.keys().filter(func(id: StringName) -> bool: return conditions[id]))
	return result


## Chi arriva a campagna finita non conta: comparirebbe nella pagina prima del tempo.
static func _add_part(parts: Array[StringName], id: StringName) -> void:
	if id not in parts and id in Db.first_heroes():
		parts.append(id)


## Vero se di ogni round si sa che luce c'era, e non era mai la Larga.
static func _never_wide(lights: Variant) -> bool:
	return lights is Array and lights.size() == Nights.rounds(0) and not _has(lights, &"larga")


## Vero se di questa partita si conoscono esito, ordine, carte e acquisti. Con una carta che non c'è più non
## si può dire se era un patto.
static func _is_run(run: Variant) -> bool:
	return run is Dictionary and run.get("outcome") is StringName \
			and run.get("order") is Array and not run.order.is_empty() and _are_ids(run.order, &"personaggi") \
			and run.get("cards") is Array and _are_ids(run.cards, &"carte") \
			and run.get("stats") is Dictionary and run.stats.get("upgrades_bought") is Array


static func _are_ids(values: Array, kind: StringName) -> bool:
	return values.all(func(id: Variant) -> bool: return id is StringName and id in Db.ids(kind))


static func _heroes(saved: Variant) -> Array[StringName]:
	return Db.first_heroes().filter(func(id: StringName) -> bool: return saved is Array and _has(saved, id))


## Come `in`, ma senza errori se nell'elenco letto dal disco c'è altro.
static func _has(values: Array, id: StringName) -> bool:
	return values.any(func(value: Variant) -> bool: return is_same(value, id))
