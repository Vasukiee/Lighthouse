class_name Expert
extends RefCounted
## L'Esperto: la campagna un'altra volta, con ogni colpo al faro più forte, mai la stessa luce due round di fila, e i
## boss che ripetono la loro mossa. Una sua partita ha come notte un numero da FIRST in su: la 201 è la notte 1.
## Squadre, boss e regole sono quelli della notte vera, vedi Db.night(); cambiano i livelli dei nemici, la loro salute
## secondo la squadra, e le ondate, che si pescano tra quelle di cui si conosce un modo di vincere.

const FIRST := 201


static func is_on(night: int) -> bool:
	return night >= FIRST and night < FIRST + Nights.count()


## Il numero di partita di una notte della campagna in Esperto.
static func number(night: int) -> int:
	return FIRST + night - 1


## La notte della campagna di un numero di partita, in Esperto o no.
static func base(night: int) -> int:
	return night - FIRST + 1 if is_on(night) else night


## Per quanto si moltiplica ogni colpo al faro.
static func blow(night: int) -> float:
	return Db.rules().campagna.esperto.colpo if is_on(night) else 1.0


## Un boss come arriva in questa notte.
static func boss(kind: StringName, night: int) -> Dictionary:
	return Db.expert_boss(kind) if is_on(night) else Db.boss(kind)


## Le luci che si possono scegliere dopo aver usato quelle in `used`, dalla più stretta alla più larga. Dove la notte ne
## concede una sola resta quella.
static func lights(night: int, used: Array[StringName]) -> Array[StringName]:
	var modes := Nights.light_modes(night)
	if not is_on(night) or used.is_empty() or modes.size() < 2:
		return modes
	return modes.filter(func(mode: StringName) -> bool: return mode != used[-1])


## Vero se due luci uguali di fila non si possono avere, e invece ci sono.
static func has_repeats(night: int, used: Array[StringName]) -> bool:
	if not is_on(night) or Nights.light_modes(night).size() < 2:
		return false
	return range(1, used.size()).any(func(i: int) -> bool: return used[i] == used[i - 1])


## Per quanto si moltiplica la salute di nemici e boss. Contro questa squadra, così ognuna ha le stesse possibilità, e in
## questa partita, così quelle nate facili non lo restano.
static func health(s: RunState) -> float:
	if not is_on(s.night):
		return 1.0
	var entry := Db.expert_night(base(s.night))
	return entry.squadre.get(team_key(s.char_order), 1.0) * entry.partite.get(str(draw(s.night, s.seed)), 1.0)


static func team_key(team: Array) -> String:
	return " ".join(team)


## Il numero da cui nasce ogni cosa a caso di una partita. In Esperto è una di quelle scelte, vedi sim/winnable.gd:
## quale, lo dice il seme, che resta diverso per ogni partita.
@warning_ignore("shadowed_global_identifier")
static func draw(night: int, seed: int) -> int:
	if not is_on(night):
		return seed
	var draws: Array = Db.expert_night(base(night)).partite.keys()
	return seed if draws.is_empty() else int(draws[posmod(seed, draws.size())])


## Un seme a caso per questa notte, che non rifà la partita di nessuno di quelli in `last`.
static func new_seed(night: int, last: Array) -> int:
	@warning_ignore("shadowed_global_identifier")
	var seed := randi()
	if is_on(night) and Db.expert_night(base(night)).partite.size() > last.size():
		while last.any(func(other: int) -> bool: return draw(night, other) == draw(night, seed)):
			seed = randi()
	return seed
