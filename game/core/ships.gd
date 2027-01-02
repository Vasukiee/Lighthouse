class_name Ships
extends RefCounted
## Le navi naufragate al largo, dove la regola `navi` c'è: in ogni preparazione tranne l'ultima se ne vedono due, di livello
## diverso, e se ne può aprire una. Del livello si vedono le lune, da 1 a 3. Dentro c'è un bottino, che arriva subito e il cui
## equipaggio remerà con il Relitto nell'ultimo round, o un agguato: allora i suoi arrivano in questo round, appena si
## accende la luce, e non remano.
## Il patto Roba d'altri ne apre una da sé in ogni preparazione tranne l'ultima, anche nella partita libera: il suo equipaggio
## non rema mai, e per le sfide non conta.
## A faro pieno la salute non serve: diventa olio o Occhi.
## Che cosa c'è in ognuna lo decidono il seme e il round: nella partita resta scritto solo quale si è aperta, in
## `map.opened`, round → 0 o 1, e in quali round la salute è diventata altro, in `map.swapped` e per la nave del patto in
## `map.swapped_gift`. Il resto si ricava da lì.
## Lo stesso fa `veloce/lampo.cpp`: una regola cambiata qui va cambiata anche lì.

const LEVELS := 3
const COUNT := 2
const PACT := &"roba_altrui"
## Da che parte del faro sta ognuna delle due: a sinistra e a destra, un po' in alto, dove le disegna SeaShips.
static var SIDES: Array[float] = [deg_to_rad(216.0), deg_to_rad(324.0)]
## Ciò che può essere un bottino, e il campo dei dati che ne dice la quantità.
const LOOT: Array[StringName] = [&"olio", &"occhi", &"salute"]
const AMOUNT_FIELDS: Array[String] = ["olio", "valore_occhi", "salute"]


static func are_on(s: RunState) -> bool:
	return Nights.rule(s.night, &"navi") != null


## Le navi di un round: {moons, loot, amount, crew, ambush}. Un agguato ha `ambush`, quanti nemici in più porta come parte
## dei soliti, e niente altro. Vuoto dove non ce ne sono, e all'ultimo round. Di quella aperta dice ciò che si è avuto davvero.
@warning_ignore("shadowed_global_identifier")
static func offered(s: RunState, round: int = s.round) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not are_on(s) or round >= s.total_rounds():
		return result
	var rules: Dictionary = Nights.rule(s.night, &"navi")
	var rng := s.rng("ships", round)
	var levels := range(LEVELS)
	for i in COUNT:
		var level: int = levels.pop_at(mini(floori(rng.randf_range(0.0, levels.size())), levels.size() - 1))
		var ship := _draw(rules, rng, round, rules.bottino[level], rules.agguato[level], rules.piu_nemici[level],
				s.rng("ships_full", round) if round in s.map.swapped and s.map.opened.get(round, -1) == i else null)
		ship.moons = level + 1
		ship.crew = 0 if ship.ambush > 0.0 else rules.rematori[level]
		result.append(ship)
	return result


## Quale delle due ha più lune.
static func brightest(ships: Array[Dictionary]) -> int:
	return 0 if ships[0].moons > ships[1].moons else 1


## Quella aperta in questo round, {} se nessuna.
static func opened(s: RunState) -> Dictionary:
	return offered(s)[s.map.opened[s.round]] if s.round in s.map.opened else {}


## Apre una nave, e non si torna indietro. Falso, senza effetti, se non si può.
static func open(s: RunState, index: int) -> bool:
	var ships := offered(s)
	if index < 0 or index >= ships.size() or s.round in s.map.opened:
		return false
	s.map.opened[s.round] = index
	if ships[index].loot == &"salute" and _is_full(s):
		s.map.swapped.append(s.round)
	_take(s, opened(s))
	return true


## Quella che il patto apre in questo round, {} se non c'è: {loot, amount, ambush}.
static func gift(s: RunState) -> Dictionary:
	if PACT not in s.cards or s.is_last_round():
		return {}
	var card := Db.card(PACT)
	return _draw(card, s.rng("gift"), s.round, 1.0, card.agguato, card.piu_nemici,
			s.rng("gift_full") if s.round in s.map.swapped_gift else null)


## Da chiamare una volta sola, quando comincia una preparazione.
static func receive_gift(s: RunState) -> void:
	if gift(s).get("loot", &"") == &"salute" and _is_full(s):
		s.map.swapped_gift.append(s.round)
	_take(s, gift(s))


## Gli agguati di questo round, prima quello della nave aperta: {share, side}. `share` è quanti nemici porta come parte dei
## soliti, `side` da dove. La nave del patto non si vede: il suo lato è NAN, e lo decide il caso.
static func ambushes(s: RunState) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ship := opened(s)
	if ship.get("ambush", 0.0) > 0.0:
		result.append({share = ship.ambush, side = SIDES[s.map.opened[s.round]]})
	var given := gift(s)
	if given.get("ambush", 0.0) > 0.0:
		result.append({share = given.ambush, side = NAN})
	return result


## Quanti nemici in più arrivano in questo round, come parte dei soliti. 0 se non c'è nessun agguato.
static func ambush(s: RunState) -> float:
	return ambushes(s).reduce(func(sum: float, band: Dictionary) -> float: return sum + band.share, 0.0)


## Quanti Rematori in più aspettano l'ultimo round.
static func crew(s: RunState) -> int:
	var total := 0
	for number: int in s.map.opened:
		total += offered(s, number)[s.map.opened[number]].crew
	return total


## Per quanti secondi il mare si riprende la luce nell'ultimo round, con il Relitto al largo: tanti per ogni nave svuotata. Gli
## agguati e le navi del patto non contano. Lo fa succedere Wreck.
static func dark_s(s: RunState) -> float:
	var looted: int = s.map.opened.keys().filter(func(number: int) -> bool:
		return offered(s, number)[s.map.opened[number]].crew > 0).size()
	return looted * Nights.rule(s.night, &"navi").buio.secondi if looted > 0 else 0.0


## In quanti round si è aperta quella con più lune.
static func brightest_opened(s: RunState) -> int:
	return s.map.opened.keys().filter(func(number: int) -> bool:
		return s.map.opened[number] == brightest(offered(s, number))).size()


## Vero se una partita letta dal disco può avere aperto queste navi.
static func is_possible(data: Dictionary) -> bool:
	return _are_opened_possible(data) and _are_swapped_possible(data)


static func _are_opened_possible(data: Dictionary) -> bool:
	var chosen: Dictionary = data.map.opened
	if chosen.is_empty():
		return true
	# In questo round se ne può già aver aperta una, ma non mentre si sceglie la carta.
	var latest: int = mini(Nights.rounds(data.night) - 1, data.round - int(data.phase in [&"order", &"card"]))
	return Nights.rule(data.night, &"navi") != null and not chosen.is_typed() and chosen.keys().all(func(number: Variant) -> bool:
		return number is int and number >= 1 and number <= latest \
				and chosen[number] is int and chosen[number] in range(COUNT))


## Cambia solo una nave aperta che aveva della salute, una volta per round. Del patto si sa solo che c'è, e fino a che round.
static func _are_swapped_possible(data: Dictionary) -> bool:
	for swapped: Array in [data.map.swapped, data.map.swapped_gift]:
		if not swapped.is_same_typed([] as Array[int]) or swapped.any(func(number: int) -> bool: return swapped.count(number) > 1):
			return false
	var s := RunState.new_run(data.seed, data.night)
	s.map.opened = data.map.opened
	for number: int in data.map.swapped:
		if number not in s.map.opened or offered(s, number)[s.map.opened[number]].loot != &"salute":
			return false
	var latest: int = mini(s.total_rounds() - 1, data.round - int(data.phase in [&"order", &"card"]))
	return data.map.swapped_gift.is_empty() or PACT in data.cards and data.map.swapped_gift.all(func(number: int) -> bool:
		return number >= 1 and number <= latest)


## Vero se sulla barra la salute è già la massima: lì si arrotonda per eccesso.
static func _is_full(s: RunState) -> bool:
	return ceilf(s.hp - Combat.EPSILON) >= ceilf(s.max_hp() - Combat.EPSILON)


## Una nave con ciò che ha dentro. L'olio e gli Occhi crescono di round in round, la salute no. Con `instead` la salute diventa
## una delle altre due cose, tirata da lì: gli altri tiri restano quelli.
@warning_ignore("shadowed_global_identifier")
static func _draw(rules: Dictionary, rng: RandomNumberGenerator, round: int, worth: float, risk: float, more: float,
		instead: RandomNumberGenerator = null) -> Dictionary:
	var kind := rng.randi_range(0, LOOT.size() - 1)
	var luck := rng.randf_range(rules.fortuna[0], rules.fortuna[1])
	if rng.randf() < risk:
		return {loot = &"", amount = 0, ambush = more}
	if instead != null and LOOT[kind] == &"salute":
		kind = instead.randi_range(0, LOOT.size() - 2)
	var growth: float = 1.0 if LOOT[kind] == &"salute" else 1.0 + rules.cresce * (round - 1)
	return {loot = LOOT[kind], amount = maxi(1, roundi(rules[AMOUNT_FIELDS[kind]] * worth * growth * luck)), ambush = 0.0}


static func _take(s: RunState, ship: Dictionary) -> void:
	match ship.get("loot", &""):
		&"olio":
			s.oil += ship.amount
		&"occhi":
			s.eyes += ship.amount
		&"salute":
			s.hp = minf(s.max_hp(), s.hp + ship.amount)
