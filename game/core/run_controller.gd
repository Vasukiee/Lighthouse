class_name RunController
extends RefCounted
## Le fasi della partita e le azioni permesse in ognuna. Salva dopo ogni azione riuscita.
## Le azioni restituiscono false, senza effetti, se non sono permesse: un doppio tocco vale una volta.

## Dopo ogni cambiamento, a salvataggio già fatto.
signal changed

## null se non c'è una partita.
var state: RunState
## C'è solo in fase combat. Lo fa avanzare chi lo usa, fino a `finished`.
var combat: Combat

var _store: SaveStore


## Senza `store` non si salva nulla.
func _init(store: SaveStore = null) -> void:
	_store = store


@warning_ignore("shadowed_global_identifier")
func start(seed: int) -> void:
	state = RunState.new_run(seed)
	combat = null
	_commit()


## Riprende la partita salvata. Un combattimento interrotto ricomincia da "Accendi".
func resume() -> bool:
	var saved := _store.load_run() if _store != null else {}
	if saved.is_empty():
		return false
	state = RunState.from_dict(saved)
	combat = _new_combat() if state.phase == &"combat" else null
	changed.emit()
	return true


## Cancella la partita in corso, anche solo salvata. Non finisce nello storico.
func abandon() -> void:
	state = null
	combat = null
	if _store != null:
		_store.clear_run()
	changed.emit()


## `ids`: tutti i personaggi, una volta ciascuno.
func choose_order(ids: Array[StringName]) -> bool:
	var characters := Db.ids(&"personaggi")
	if not _in_phase(&"order") or ids.size() != characters.size() \
			or not characters.all(func(id: StringName) -> bool: return id in ids):
		return false
	state.char_order = ids.duplicate()
	_enter_character()
	_commit()
	return true


func choose_card(id: StringName) -> bool:
	if not _in_phase(&"card") or id not in state.offered:
		return false
	Deck.take(state, id)
	state.phase = &"prep"
	_commit()
	return true


## `from_level` è il livello che il giocatore vede quando compra.
func buy(id: StringName, from_level: int) -> bool:
	if not _in_phase(&"prep") or state.upgrades.get(id, -1) != from_level:
		return false
	var cost := state.upgrade_cost(id)
	if cost < 0 or cost > state.oil:
		return false
	state.oil -= cost
	state.upgrades[id] += 1
	state.stats.upgrades_bought.append(id)
	if id == &"mura":
		_heal(Db.upgrade(id).salute)
	_commit()
	return true


## Regola la luce, in metri, entro i limiti attuali.
func set_light(m: float) -> bool:
	if not _in_phase(&"prep"):
		return false
	state.light = m
	state.clamp_light()
	_commit()
	return true


## Comincia il combattimento.
func ignite() -> bool:
	if not _in_phase(&"prep"):
		return false
	state.clamp_light()
	state.phase = &"combat"
	combat = _new_combat()
	_commit()
	return true


## Chiude un combattimento finito: passa al round successivo o termina la partita.
func finish_combat() -> bool:
	if not _in_phase(&"combat") or not combat.finished:
		return false
	var won := combat.won
	combat = null
	if not won:
		_end(&"lost")
		return true
	_grow_discipline()
	_add_round_oil()
	_repair()
	_update_diary()
	if state.round == Db.rules().partita.round_totali:
		_end(&"won")
		return true
	state.round += 1
	if (state.round - 1) % Db.rules().partita.round_per_blocco == 0:
		_enter_character()
	else:
		state.phase = &"prep"
	_commit()
	return true


func _in_phase(phase: StringName) -> bool:
	return state != null and state.phase == phase


func _new_combat() -> Combat:
	return Combat.new(state, RoundGen.generate(state))


func _commit() -> void:
	if _store != null:
		_store.save_run(state.to_dict())
	changed.emit()


## Entra un personaggio: la carta di chi esce decade, e con lei il suo limite della luce.
func _enter_character() -> void:
	state.char_card = &""
	state.clamp_light()
	Deck.offer(state)
	state.phase = &"card"


func _grow_discipline() -> void:
	var id := state.active()
	var growth: Dictionary = Db.character(id).crescita
	if growth.id != &"disciplina" or state.light > growth.luce_max_m:
		return
	var amount: float = growth.per_round
	if state.has_card(&"turno_di_notte"):
		amount = Db.card(&"turno_di_notte").per_round
	state.growth[id] = minf(1.0, state.growth[id] + amount)


func _add_round_oil() -> void:
	if state.debt_rounds > 0:
		state.debt_rounds -= 1
		return
	state.oil += Db.rules().olio.fine_round + Db.upgrade(&"riserva").olio * state.upgrades[&"riserva"]


func _repair() -> void:
	if not state.has_card(&"olio_nero"):
		_heal(Db.rules().faro.recupero + Db.upgrade(&"riparazione").salute * state.upgrades[&"riparazione"])


func _heal(amount: float) -> void:
	state.hp = minf(state.max_hp(), state.hp + amount)


## Aggiunge al diario chi è comparso nel round appena finito, compresi i figli.
func _update_diary() -> void:
	if _store == null:
		return
	var round_def := RoundGen.generate(state)
	var seen: Array[StringName] = []
	for group: Dictionary in round_def.groups:
		seen.append_array(group.enemies)
	if round_def.boss != &"":
		seen.append(round_def.boss)
	var profile := _store.profile()
	for id in seen:
		var data := Db.boss(id) if id == round_def.boss else Db.enemy(id)
		for entry: StringName in [id, data.get("figlio", id)]:
			if entry not in profile.diary:
				profile.diary.append(entry)
	_store.save_profile(profile)


func _end(outcome: StringName) -> void:
	state.phase = outcome
	if _store != null:
		_store.clear_run()
		_store.append_history({
			outcome = outcome,
			order = state.char_order,
			cards = state.stats.cards_taken,
			stats = state.stats,
		})
	changed.emit()
