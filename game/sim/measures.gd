class_name SimMeasures
extends RefCounted
## Ciò che si misura durante una partita simulata e che lo stato non conserva. Misurare non cambia l'esito.

## Id della creatura → i round in cui è comparsa, e quelli in cui è entrata nella luce. Ci sono tutte.
var appeared := {}
var seen := {}
## Per ogni blocco raggiunto [colpi dati, di cui già al tetto del danno].
var hits: Array[Array] = []
## I colpi dati nell'ultimo blocco con l'ultimo livello del potenziamento di danno: somma dei loro
## moltiplicatori, e quanto sarebbe con un livello in meno.
var last_level: Array[float] = [0.0, 0.0]
## Da cosa → quanta salute ha ridato al faro in combattimento, in tutta la partita.
var repaired := {}
## Per ogni round la salute del faro alla fine del combattimento, come parte della massima. 0 se è caduto.
var health: Array[float] = []

var _attacks: CountingAttacks


## Gli attacchi di sempre, che annotano ogni colpo. Ciò che in un combattimento non cambia, perché dipende da chi
## combatte, dalle carte e dalla luce scelta, lo chiedono una volta sola invece che per ogni nemico a ogni passo.
class CountingAttacks extends Attacks:
	var count := 0
	var at_cap := 0
	var with_last := 0.0
	var without_last := 0.0
	var _state: RunState
	var _hero: Dictionary
	var _synergies := {}
	## Fin dove colpisce oltre la luce senza artefatti, negativo finché non si è chiesto.
	var _beyond_m := -1.0

	func _init(c: Combat) -> void:
		super(c)
		_state = c.state
		_hero = super._active_data()

	func _active_data() -> Dictionary:
		return _hero

	func _synergy_on(id: StringName) -> bool:
		if id not in _synergies:
			_synergies[id] = super(id)
		return _synergies[id]

	## Lo stesso, ma chiede una volta sola dove arriva la luce.
	func can_hit(e: Enemy) -> bool:
		if e.hp <= 0.0:
			return false
		var c := _c()
		if c.is_untouchable(e):
			return false
		if e.r <= c.light:
			if e.lit:
				return true
		var beyond := beyond_light_m()
		return beyond > 0.0 and e.r <= c.light + beyond

	## Oltre alla carta c'è solo il Razzo. Con il Cieco invece cambia di continuo, e a lampada spenta la carta non vale.
	func beyond_light_m() -> float:
		if _c().artifact_ticks > 0 or _c().light <= 0.0 or &"cieco" in _c().state.char_order:
			return super()
		if _beyond_m < 0.0:
			_beyond_m = super()
		return _beyond_m

	func multiplier(bonus: float) -> float:
		var result := super(bonus)
		count += 1
		if 1.0 + bonus >= Db.rules().limiti.moltiplicatore_colpo - Combat.EPSILON:
			at_cap += 1
		var extra := _last_level_bonus()
		if extra > 0.0:
			with_last += result
			without_last += super.multiplier(bonus - extra)
		return result

	## Il bonus dato dall'ultimo livello del danno, 0 se non è comprato o non è l'ultimo blocco.
	func _last_level_bonus() -> float:
		if _state.round <= _state.total_rounds() - Db.rules().partita.round_per_blocco:
			return 0.0
		for id in Db.hero_upgrades_of(_state.active()):
			var upgrade := Db.hero_upgrade(id)
			if "bonus_danno" in upgrade and _state.hero_level(id) == upgrade.costi.size():
				return upgrade.bonus_danno
		return 0.0


func _init() -> void:
	for id in Bestiary.ids():
		appeared[id] = []
		seen[id] = []


## Da chiamare prima del primo passo di ogni combattimento.
func begin(c: Combat) -> void:
	_attacks = CountingAttacks.new(c)
	c.attacks = _attacks


## Da chiamare quando il combattimento è finito, vinto o perso.
func end(c: Combat) -> void:
	# Chi è comparso o è morto, e allora sta nel conteggio, o è ancora in campo.
	var alive := c.enemies.map(func(e: Enemy) -> StringName: return e.kind)
	for id: StringName in appeared:
		if id in c.tally or id in alive:
			appeared[id].append(c.state.round)
		if id in c.tally and c.tally[id].seen > 0:
			seen[id].append(c.state.round)
	@warning_ignore("integer_division")
	var block: int = (c.state.round - 1) / Db.rules().partita.round_per_blocco
	while hits.size() <= block:
		hits.append([0, 0])
	hits[block][0] += _attacks.count
	hits[block][1] += _attacks.at_cap
	last_level[0] += _attacks.with_last
	last_level[1] += _attacks.without_last
	for source: StringName in c.repaired:
		repaired[source] = repaired.get(source, 0.0) + c.repaired[source]
	health.append(c.state.hp / c.state.max_hp())
