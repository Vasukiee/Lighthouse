class_name NightsCase
extends TestCase
## Base dei test sulle notti 7-30: quelle non ancora in notti.json si leggono da un file di prova.

const FILE := "res://tests/dati/notti_intere.json"
const HUGE_HP := 1e6
## Le notti di prova, dalla prima all'ultima.
const FIRST := 7
const LAST := 30


## Ogni test ha un oggetto suo, quindi comincia da qui.
func _init() -> void:
	Db.reset()
	Db.load_nights(FILE)


## Una partita in preparazione a quel round, senza carte. `team` vuota: la prima squadra possibile.
func _in_prep(night: int, number: int, team: Array = [], store: SaveStore = null, seed_number := 5) -> RunController:
	var c := RunController.new(store)
	c.start(seed_number, night)
	c.state.char_order.assign(Nights.teams(night)[0] if team.is_empty() else team)
	c.state.round = number
	c.state.offered.clear()
	c.state.phase = &"prep"
	return c


## Lo stesso, appena acceso l'ultimo round: il faro non può cadere.
func _last_fight(night: int, team: Array = [], store: SaveStore = null) -> RunController:
	var c := _in_prep(night, Nights.rounds(night), team, store)
	c.state.hp = HUGE_HP
	c.ignite()
	return c


func _bosses(c: RunController) -> Array[Enemy]:
	return c.combat.enemies.filter(func(e: Enemy) -> bool: return e.is_boss)


## Vince il round senza giocarlo. Un'offerta di artefatti si rifiuta.
func _win(c: RunController) -> void:
	c.choose_artifact(&"")
	ok(c.ignite(), "round %d" % c.state.round)
	c.combat.finished = true
	c.combat.won = true
	c.finish_combat()


func _types(s: RunState) -> Array:
	return s.offered.map(func(id: StringName) -> StringName: return Db.card(id).tipo)


func _names(ids: Array) -> Array[StringName]:
	return Array(ids, TYPE_STRING_NAME, &"", null)
