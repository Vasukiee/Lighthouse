class_name Maps
extends RefCounted
## Le mappe: posti con una regola loro, tre sfide e un premio. Le descrive mappe.json.
## Una partita su una mappa ha come notte un numero da FIRST in su: squadre, boss e regole si leggono da Nights come per
## la campagna, ma il resto è suo, vedi RunState.Kind.
## `profile` è il risultato di SaveStore.profile(). Sotto `mappe` tiene {done, counted}: mappa → le sfide riuscite, e
## il seme dell'ultima partita annotata.

const FIRST := 101
## La notte della campagna che le apre.
const OPENS_AFTER := 6
const NO_SEED := -1

## A che punto è una sfida.
const OPEN := &"open"
const DONE := &"done"
const FAILED := &"failed"


static func ids() -> Array[StringName]:
	return Db.map_ids()


static func is_map(night: int) -> bool:
	return night >= FIRST and night < FIRST + ids().size()


static func number(id: StringName) -> int:
	return FIRST + ids().find(id)


## La mappa con questo numero di notte, &"" se non lo è.
static func id_of(night: int) -> StringName:
	return ids()[night - FIRST] if is_map(night) else &""


static func is_open(profile: Dictionary) -> bool:
	return Campaign.is_won(profile, OPENS_AFTER)


## La carta o l'artefatto che si vince.
static func prize(id: StringName) -> StringName:
	return Db.map(id).premio


static func prizes() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in ids():
		result.append(prize(id))
	return result


## I premi già vinti: possono uscire nelle partite libere cominciate da qui in poi.
static func unlocked(profile: Dictionary) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in ids():
		if is_won(profile, id):
			result.append(prize(id))
	return result


## Il premio che la mappa presta, &"" se la partita non è su una mappa.
static func lent(night: int) -> StringName:
	return prize(id_of(night)) if is_map(night) else &""


## Vero se in questa partita una carta o un artefatto può uscire: i premi solo se prestati o già vinti.
static func may_offer(unlocked_items: Array[StringName], night: int, item: StringName) -> bool:
	return item not in prizes() or item in unlocked_items or item == lent(night)


static func challenges(id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for challenge: String in Db.map(id).sfide:
		result.append(StringName(challenge))
	return result


static func is_done(profile: Dictionary, id: StringName, challenge: StringName) -> bool:
	return challenge in profile.mappe.done.get(id, [])


static func is_won(profile: Dictionary, id: StringName) -> bool:
	return is_done(profile, id, &"vinci")


## Quante mappe diverse si sono vinte.
static func won_count(profile: Dictionary) -> int:
	return ids().filter(func(id: StringName) -> bool: return is_won(profile, id)).size()


## A che punto è una sfida in questa partita: {state, count, of}. `of` è 0 se non c'è niente da contare. Finché si
## gioca nessuna è riuscita: bisogna anche vincere.
static func progress(s: RunState, challenge: StringName) -> Dictionary:
	var count := 0
	var of := 0
	# Con un combattimento in corso la scelta è fatta, ma conta solo superandolo.
	var left := 0 if s.phase in [&"won", &"lost"] else s.total_rounds() - s.round + 1
	var possible := s.phase != &"lost"
	match challenge:
		&"pesanti":
			of = Db.map(id_of(s.night)).sfide.pesanti
			count = mini(of, s.map.heavies.size())
			if s.phase == &"combat" and not s.map.heavy:
				left -= 1
			possible = possible and count + left >= of
		&"boss_pesanti":
			var bosses := range(1, s.total_rounds() + 1).filter(RoundGen.is_boss_round)
			of = bosses.size()
			count = bosses.filter(func(round: int) -> bool: return round in s.map.heavies).size()
			possible = possible and bosses.all(func(round: int) -> bool:
				return round in s.map.heavies or round > s.round \
						or round == s.round and s.phase not in [&"won", &"lost"] and (s.map.heavy or s.phase != &"combat"))
		&"senza_riserva":
			possible = possible and s.upgrades[&"riserva"] == 0
		&"nessuna_nave":
			possible = possible and s.map.opened.is_empty()
		&"navi_grandi":
			# Ogni round tranne l'ultimo, che non ne ha. Accesa la luce non se ne aprono più.
			of = s.total_rounds() - 1
			count = Ships.brightest_opened(s)
			if s.round in s.map.opened or s.phase == &"combat":
				left -= 1
			possible = possible and count + maxi(0, left - 1) >= of
		&"larga_finale":
			# Conta la luce accesa davvero, non quella che si voleva.
			possible = possible and (s.phase == &"prep" or not s.is_last_round() or s.light_mode == &"larga")
	var reached := possible and s.phase == &"won"
	return {state = DONE if reached else OPEN if possible else FAILED, count = count, of = of}


## Annota una partita finita. Restituisce le sfide riuscite in questa partita per la prima volta: chiudendo l'app prima
## che la partita si cancelli il round si rifà e si torna qui, e devono essere le stesse.
static func record_end(profile: Dictionary, s: RunState) -> Array[StringName]:
	var id := id_of(s.night)
	var fresh := fresh_of(profile, s.seed)
	if s.phase != &"won":
		return fresh
	var done: Array = profile.mappe.done.get_or_add(id, [])
	for challenge in challenges(id):
		if challenge not in done and progress(s, challenge).state == DONE:
			done.append(challenge)
			fresh.append(challenge)
	profile.mappe.last = {seed = s.seed, fresh = fresh}
	return fresh


## Le sfide riuscite per la prima volta nella partita con questo seme.
@warning_ignore("shadowed_global_identifier")
static func fresh_of(profile: Dictionary, seed: int) -> Array[StringName]:
	var result: Array[StringName] = []
	if profile.mappe.last.seed == seed:
		result.assign(profile.mappe.last.fresh)
	return result


## La parte valida di un profilo letto dal disco.
static func read(data: Dictionary) -> Dictionary:
	var result := {done = {}, last = {seed = NO_SEED, fresh = []}}
	var saved: Variant = data.get("mappe")
	if not saved is Dictionary:
		return result
	for id in ids():
		var done: Variant = saved.done.get(id) if saved.get("done") is Dictionary else null
		if not done is Array:
			continue
		var valid := challenges(id).filter(func(challenge: StringName) -> bool:
			return done.any(func(value: Variant) -> bool: return is_same(value, challenge)))
		# Le altre si fanno solo vincendo.
		if &"vinci" in valid:
			result.done[id] = Array(valid)
	var last: Variant = saved.get("last")
	if last is Dictionary and last.get("seed") is int and last.get("fresh") is Array \
			and last.fresh.all(func(value: Variant) -> bool: return value is StringName):
		result.last = {seed = last.seed, fresh = Array(last.fresh)}
	return result


## Ciò che una partita tiene della sua mappa: se si attira l'ondata pesante, in quali round lo si è fatto, e quali
## creature si sono già viste alla luce. `wanted` è la luce che si voleva in questo round, se l'olio ne ha pagata un'altra.
## `opened` dice quali navi si sono aperte, `swapped` e `swapped_gift` in quali round la salute di una nave è diventata altro,
## vedi Ships.
static func empty_run() -> Dictionary:
	return {heavy = false, heavies = [] as Array[int], known = [] as Array[StringName], wanted = &"", opened = {},
			swapped = [] as Array[int], swapped_gift = [] as Array[int]}


## Vero se una partita letta dal disco può avere questi valori.
static func is_possible(data: Dictionary) -> bool:
	var m: Dictionary = data.map
	if not (m.heavies as Array).is_same_typed([] as Array[int]) or not (m.known as Array).is_same_typed([] as Array[StringName]) \
			or not (data.unlocked as Array).all(func(id: StringName) -> bool: return id in prizes()) or not Ships.is_possible(data):
		return false
	if Nights.rule(data.night, &"due_ondate") == null and (m.heavy or not m.heavies.is_empty()):
		return false
	if Nights.rule(data.night, &"occhi_falsi") == null and not m.known.is_empty():
		return false
	if m.wanted != &"" and (Nights.rule(data.night, &"luce_a_pagamento") == null or m.wanted not in Nights.light_modes(data.night) \
			or data.phase not in [&"combat", &"won", &"lost"]):
		return false
	var passed: int = data.round if data.phase == &"won" else data.round - 1
	return m.heavies.all(func(round: int) -> bool: return round in range(1, passed + 1) and m.heavies.count(round) == 1) \
			and m.known.all(func(kind: StringName) -> bool: return kind in FalseEyes.kinds() and m.known.count(kind) == 1)


## Vero se in questa partita si sceglie quale di due ondate attirare.
static func has_two_waves(s: RunState) -> bool:
	return Nights.rule(s.night, &"due_ondate") != null
