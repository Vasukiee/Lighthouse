class_name Vigil
extends RefCounted
## Le Nemesi già battute, da riaffrontare quando si vuole, con il loro eroe e nient'altro: una sola, ed è la rivincita, o
## tutte di fila con una sola barra della salute, ed è la Veglia. Del profilo scrivono solo la voce `veglia`:
##   theme     il tema dell'ultimo duello, 0 se non ce ne sono stati: due di fila non hanno lo stesso
##   done      quante Veglie sono state completate
##   best      la salute migliore con cui se ne è finita una
##   light     la luce che si vince con la prima: se è accesa, vedi has_light()
##   counted   il seme dell'ultimo duello dell'ultima Veglia contata, NO_SEED se nessuna

const NO_SEED := -1
## Nella partita, in RunState.vigil, vedi empty_run().


## Ciò che ne sa una partita che non è di queste:
##   nemesis   chi si riaffronta
##   theme     il tema musicale, da 1 a Nemeses.THEMES
##   order     in una Veglia tutte, nell'ordine scelto; vuoto in una rivincita
##   place     a che punto dell'ordine si è, da 0
static func empty_run() -> Dictionary:
	return {nemesis = &"", theme = 0, order = [] as Array[StringName], place = 0}


## Vero se una Nemesi si può riaffrontare: chi non è mai stato battuto si incontra solo nella partita libera.
static func can_face(id: StringName, profile: Dictionary) -> bool:
	return id in profile.nemesi.beaten


## Vero quando sono state battute tutte le sue, vedi Db.vigil_ids(): prima niente deve dire che la Veglia c'è.
static func is_open(profile: Dictionary) -> bool:
	return Db.vigil_ids().all(can_face.bind(profile))


## Vero se la luce della Veglia è stata vinta ed è accesa.
static func has_light(profile: Dictionary) -> bool:
	return profile.veglia.done > 0 and profile.veglia.light


static func is_order(order: Array[StringName]) -> bool:
	return order.size() == Db.vigil_ids().size() and Db.vigil_ids().all(func(id: StringName) -> bool: return id in order)


## La partita del duello dopo, con ciò che resta della salute e una parte ridata. `s` è quella del duello appena vinto.
static func next(s: RunState, profile: Dictionary) -> RunState:
	var result := RunState.new_run(hash([s.seed, "vigil"]))
	var place: int = s.vigil.place + 1
	prepare(result, profile, s.vigil.order[place], s.vigil.order, place)
	result.hp = minf(result.max_hp(), s.hp + Db.duel_rules().recupero_veglia * result.max_hp())
	return result


static func has_next(s: RunState) -> bool:
	return s.vigil.place + 1 < s.vigil.order.size()


## Segna una Veglia completata, una volta sola anche se la fine si rifà.
static func record_done(profile: Dictionary, s: RunState) -> void:
	if profile.veglia.counted == s.seed:
		return
	profile.veglia.counted = s.seed
	profile.veglia.done += 1
	profile.veglia.best = maxi(profile.veglia.best, ceili(s.hp - Combat.EPSILON))


## Prepara una partita nuova per un duello, e ne segna il tema nel profilo. `order` e `place` come in empty_run().
static func prepare(s: RunState, profile: Dictionary, id: StringName, order: Array[StringName] = [], place := 0) -> void:
	profile.veglia.theme = _next_theme(profile, s.seed)
	s.vigil = {nemesis = id, theme = profile.veglia.theme, order = order.duplicate(), place = place}
	s.char_order.assign([Db.nemesis(id).eroe])
	s.oil = 0
	s.eyes = 0
	s.nemeses.beaten = profile.nemesi.beaten.duplicate()
	s.nemeses.round = s.round
	s.phase = &"combat"


## La parte valida di un profilo letto dal disco.
static func read(data: Dictionary) -> Dictionary:
	var saved: Variant = data.get("veglia")
	if not saved is Dictionary:
		saved = {}
	var theme: Variant = saved.get("theme")
	var done: Variant = saved.get("done")
	var best: Variant = saved.get("best")
	var counted: Variant = saved.get("counted")
	return {
		theme = theme if theme is int and theme in range(1, Nemeses.THEMES + 1) else 0,
		done = done if done is int and done >= 0 else 0,
		best = best if best is int and best >= 0 else 0,
		light = saved.get("light") != false,
		counted = counted if counted is int else NO_SEED,
	}


## Vero se una partita letta dal disco può avere questi valori.
static func is_possible(data: Dictionary) -> bool:
	var v: Dictionary = data.vigil
	if v.nemesis == &"":
		return v.theme == 0 and v.order.is_empty() and v.place == 0
	if v.order.is_empty():
		if v.place != 0:
			return false
	elif not (v.order as Array).is_same_typed([] as Array[StringName]) or not is_order(v.order) \
			or v.place not in range(v.order.size()) or v.order[v.place] != v.nemesis:
		return false
	return v.nemesis in Db.nemesis_ids() and v.nemesis in data.nemeses.beaten and v.theme in range(1, Nemeses.THEMES + 1) \
			and data.night == 0 and not data.aid and data.round == 1 and data.phase == &"combat" and data.duel == v.nemesis \
			and data.oil == 0 and data.eyes == 0 and data.cards.is_empty() and data.char_card == &"" and data.artifact == &""


## Vero se la squadra è quella di chi si riaffronta: il suo eroe, da solo.
static func is_team(data: Dictionary) -> bool:
	return data.vigil.nemesis in Db.nemesis_ids() and data.char_order == ([Db.nemesis(data.vigil.nemesis).eroe] as Array[StringName])


@warning_ignore("shadowed_global_identifier")
static func _next_theme(profile: Dictionary, seed: int) -> int:
	var last: int = profile.veglia.theme if profile.veglia.theme > 0 else profile.nemesi.theme.get("number", 0)
	var choices := range(1, Nemeses.THEMES + 1).filter(func(number: int) -> bool: return number != last)
	return choices[posmod(hash([seed, "theme"]), choices.size())]
