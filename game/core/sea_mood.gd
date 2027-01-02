class_name SeaMood
## Il mare guarda chi gli si mette davanti, solo nella partita libera: quanto sono robusti i nemici comuni dipende dalla
## squadra e dal suo ordine, e di più se con quegli eroi si è vinto da poco. I numeri stanno in regole.mare.
## Nel profilo, sotto `mare`, tiene {wins, last}: le squadre delle ultime vittorie, dalla più vecchia, e il seme dell'ultima
## partita finita contata, NO_SEED se nessuna.

const NO_SEED := -1


## Ciò che ne sa una partita: `seen`, quanti occhi la riconoscono, e `counts`, falso se alla fine il mare non la ricorda.
static func empty_run() -> Dictionary:
	return {seen = 0, counts = true}


## Quanto pesa una squadra: un peso per eroe e per posto, più le coppie. 0 finché non è al completo.
static func points(order: Array[StringName]) -> int:
	if order.size() != Nights.places(0) or &"" in order:
		return 0
	var rules: Dictionary = Db.rules().mare
	var total := 0
	for i in order.size():
		total += int(rules.pesi[order[i]][i])
	for pair: Dictionary in rules.coppie:
		if pair.di.all(func(id: StringName) -> bool: return id in order):
			total += pair.punti
	return total


## Quanti occhi riconoscono questa squadra. `wins` sono le squadre delle ultime vittorie.
static func eyes(wins: Array, order: Array[StringName]) -> int:
	var rules: Dictionary = Db.rules().mare
	var known := 0.0
	for team: Array in wins:
		if team == order:
			known += 1.0
		elif team.size() == order.size() and team.all(func(id: StringName) -> bool: return id in order):
			known += rules.altro_ordine
	return mini(rules.occhi_max, floori(known))


## Quanto cresce la salute dei nemici comuni a ogni round, se di solito cresce `usual`. Sommata in quest'ordine anche nel
## simulatore veloce.
static func growth(s: RunState, usual: float) -> float:
	return usual + Db.rules().mare.per_punto * points(s.char_order) + Db.rules().mare.per_occhio * s.sea.seen


## Ciò che si legge di una squadra, "" se non c'è niente da dire. Prima quanto il mare la conosce, poi chi manda: contano
## insieme il peso e gli occhi.
static func line(order: Array[StringName], seen: int) -> String:
	if order.size() != Nights.places(0) or &"" in order:
		return ""
	var change: float = Db.rules().mare.per_punto * points(order) + Db.rules().mare.per_occhio * seen
	var start := Db.text("mare.occhi.%d" % seen)
	if is_zero_approx(change):
		return "" if seen == 0 else Db.text("mare.pari") % start
	return Db.text("mare.duri" if change > 0.0 else "mare.fragili") % start


## Annota una partita finita: una vittoria si ricorda, una sconfitta fa dimenticare la più vecchia. Chiudendo l'app prima
## che la partita si cancelli si torna qui, e vale la prima volta.
static func record_end(profile: Dictionary, s: RunState) -> void:
	if not s.sea.counts or profile.mare.last == s.seed:
		return
	profile.mare.last = s.seed
	var wins: Array = profile.mare.wins
	if s.phase == &"won":
		wins.append(s.char_order.duplicate())
	if s.phase == &"lost" or wins.size() > Db.rules().mare.vittorie:
		wins.pop_front()


## La parte valida di un profilo letto dal disco.
static func read(data: Dictionary) -> Dictionary:
	var result := {wins = [], last = NO_SEED}
	var saved: Variant = data.get("mare")
	if not saved is Dictionary:
		return result
	if saved.get("last") is int:
		result.last = saved.last
	if saved.get("wins") is Array:
		for team: Variant in saved.wins:
			if team is Array and team.all(func(id: Variant) -> bool: return id is StringName):
				var order: Array[StringName] = []
				order.assign(team)
				if Nights.is_team(order, 0):
					result.wins.append(order)
		result.wins = result.wins.slice(-Db.rules().mare.vittorie)
	return result


## Vero se ciò che ne sa una partita salvata è possibile: gli occhi ci sono solo nella libera, scelta la squadra.
static func is_possible(data: Dictionary) -> bool:
	var seen: int = data.sea.seen
	return seen == 0 or (seen > 0 and seen <= Db.rules().mare.occhi_max and data.sea.counts and data.phase != &"order"
			and RunState.kind_of(data.night, data.vigil) == RunState.Kind.FREE)
