class_name RunState
extends RefCounted
## Stato di una partita e valori che ne derivano. Non decide le fasi: lo fa RunController.

## I tipi di partita: ognuno ha il suo file, e cominciarne una non tocca le altre.
enum Kind { FREE, NIGHT, VIGIL, MAP }

## I campi salvati: tutti quelli dello stato.
const FIELDS: Array[StringName] = [
	&"seed", &"phase", &"boss_order", &"char_order", &"round", &"hp", &"oil", &"eyes", &"eyes_back", &"upgrades",
	&"hero_upgrades", &"growth",
	&"standing_order", &"cards", &"char_card", &"seen_cards", &"offered", &"debt_rounds", &"closed_eyes_kills",
	&"light_mode", &"lights_used", &"stats", &"artifact", &"offered_artifacts", &"seen_artifacts", &"night", &"aid",
	&"redrawn", &"duel", &"nemeses", &"vigil", &"map", &"unlocked", &"hook_by_hand",
	&"sea",
]
## Quelli che le prime partite della versione 2 dei salvataggi non hanno, con il valore che prendono.
const LATER_FIELDS := {
	&"eyes_back": 0, &"lights_used": [] as Array[StringName], &"artifact": &"",
	&"offered_artifacts": [] as Array[StringName], &"seen_artifacts": [] as Array[StringName],
	&"night": 0, &"aid": false, &"redrawn": false, &"duel": &"",
	&"nemeses": {"rolls": [], "bosses": 0, "rematch": [] as Array[StringName], "beaten": [] as Array[StringName],
		"round": 0, "artifact_used": false, "tally": {}, "outcome": &""},
	&"vigil": {"nemesis": &"", "theme": 0, "order": [] as Array[StringName], "place": 0},
	&"map": {"heavy": false, "heavies": [] as Array[int], "known": [] as Array[StringName], "wanted": &""},
	&"unlocked": [] as Array[StringName], &"hook_by_hand": false,
	&"sea": {"seen": 0, "counts": true},
}
## Gli eroi arrivati dopo quelle partite: a loro mancano la barra e i potenziamenti.
const LATER_HEROES: Array[StringName] = [&"cerusico", &"pescatore", &"cieco"]

@warning_ignore("shadowed_global_identifier")
var seed: int
## La notte della campagna, 0 nella partita libera, da Maps.FIRST in su una mappa. Vedi Nights.
var night := 0
## Vero se in questa notte c'è la scorta: più salute massima, e più olio all'inizio.
var aid := false
## order, card, prep, combat, won, lost.
var phase := &"order"
var boss_order: Array[StringName] = []
## Vuoto finché il giocatore non ha scelto.
var char_order: Array[StringName] = []
## Da 1 a total_rounds().
@warning_ignore("shadowed_global_identifier")
var round := 1
var hp: float
var oil: int
## Occhi: li danno i nemici uccisi e potenziano l'eroe attivo.
var eyes: int
## Quanti Occhi ha reso l'ultimo eroe uscito: sono già in `eyes`, alla scelta della carta si leggono.
var eyes_back: int
## Id del potenziamento → livello, da 0 a 5.
var upgrades := {}
## Id del potenziamento dell'eroe → livello, da 0 a 3. Solo quelli di chi è attivo possono superare lo 0.
var hero_upgrades := {}
## Id del personaggio → barra di crescita, da 0.0 a 1.0.
var growth := {}
## L'ordine in corso del giocatore, vedi Orders. {} se l'eroe fa da solo. "Accendi" lo toglie.
var standing_order := {}
## Vero se l'amo del Pescatore lo lancia solo chi gioca. Resta così da un round all'altro, finché non lo si rimette automatico.
var hook_by_hand := false
## Sincronie e patti: valgono fino a fine partita.
var cards: Array[StringName] = []
## La carta di chi è attivo, &"" se non c'è.
var char_card := &""
## Carte già proposte.
var seen_cards: Array[StringName] = []
## Le proposte tra cui scegliere adesso.
var offered: Array[StringName] = []
## Vero se le proposte si sono già cambiate: si può una volta per partita, vedi Deck.redraw().
var redrawn := false
## La Nemesi con cui si sta combattendo, &"" se nessuna: allora il combattimento in corso è un Duel.
var duel := &""
## Quando arriva una Nemesi, vedi Nemeses.empty_run().
var nemeses := Nemeses.empty_run()
## La Nemesi che si riaffronta, vedi Vigil.empty_run().
var vigil := Vigil.empty_run()
## Ciò che riguarda la mappa, vedi Maps.empty_run().
var map := Maps.empty_run()
## I premi delle mappe che in questa partita possono uscire: si decide quando comincia.
var unlocked: Array[StringName] = []
## Quanto il mare conosce questa squadra, vedi SeaMood.empty_run(). Si decide quando la si sceglie.
var sea := SeaMood.empty_run()
## Round in cui solo i boss danno ancora olio.
var debt_rounds: int
## Nemici uccisi da quando si ha la carta Occhi chiusi.
var closed_eyes_kills: int
## L'artefatto che si ha, &"" se nessuno: serve a chiunque combatta, fino a fine partita.
var artifact := &""
## Quelli portati dal mare: finché ce ne sono, in preparazione si può solo scegliere, vedi Artifacts.
var offered_artifacts: Array[StringName] = []
## Quelli già proposti.
var seen_artifacts: Array[StringName] = []
## La luce scelta in preparazione: stretta, media o larga, tra quelle che la notte permette. Si comincia dalla più larga.
var light_mode := &"larga"
## La luce di ogni round superato. In una partita cominciata prima che si annotassero, mancano i primi.
var lights_used: Array[StringName] = []
## Il raggio di `light_mode` in metri, di sola lettura.
var light: float:
	get:
		return light_radius(light_mode)
	set(_value):
		push_error("RunState.light è di sola lettura: si cambia light_mode")
## kill_times: round → istanti delle uccisioni. upgrades_bought (faro ed eroe) e cards_taken: id in ordine.
var stats := {
	damage_by_char = {},
	damage_to_tower_by_enemy = {},
	kill_times = {},
	upgrades_bought = [],
	cards_taken = [],
}


@warning_ignore("shadowed_global_identifier", "shadowed_variable")
static func new_run(seed: int, night := 0, aid := false) -> RunState:
	var s := RunState.new()
	s.seed = seed
	s.night = night
	s.aid = aid
	for id in Db.ids(&"potenziamenti"):
		s.upgrades[id] = 0
	s.lose_hero_upgrades()
	for id in Db.ids(&"personaggi"):
		s.growth[id] = 0.0
	s.boss_order = _draw_bosses(s.rng("boss")) if night == 0 else Nights.bosses(night).duplicate()
	s.light_mode = Nights.light_modes(night)[-1]
	s.oil = Db.rules().olio.iniziale + (Db.rules().campagna.scorta.olio if aid else 0) + Nights.rule(night, &"dispensa", 0)
	s.hp = s.max_hp() * Nights.rule(night, &"faro_ferito", 1.0)
	return s


## Tutti gli ordini in cui questi boss possono arrivare nella partita libera, uno per blocco, sempre nella stessa sequenza.
## Qualcuno non arriva mai prima di un certo round.
static func boss_orders(among: Array[StringName] = Db.ids(&"boss")) -> Array[Array]:
	return _boss_orders(among, [] as Array[StringName])


static func _boss_orders(among: Array[StringName], first: Array[StringName]) -> Array[Array]:
	var rules: Dictionary = Db.rules().partita
	if first.size() * rules.round_per_blocco == rules.round_totali:
		return [first]
	var result: Array[Array] = []
	for id in among:
		if id not in first and (first.size() + 1) * rules.round_per_blocco >= Db.boss(id).get("mai_prima_del_round", 0):
			var longer := first.duplicate()
			longer.append(id)
			result.append_array(_boss_orders(among, longer))
	return result


static func _draw_bosses(rng: RandomNumberGenerator) -> Array[StringName]:
	var orders := boss_orders()
	return orders[rng.randi_range(0, orders.size() - 1)]


## Aggiunge a una partita salvata prima ciò che allora non c'era.
static func fill_later(data: Dictionary) -> void:
	data.merge(LATER_FIELDS.duplicate(true))
	# Le prime rivincite non sapevano della Veglia.
	if data.vigil is Dictionary:
		data.vigil.merge(Vigil.empty_run())
	# Le prime prove sulle mappe non pagavano la luce.
	if data.map is Dictionary:
		data.map.merge(Maps.empty_run())
	for id in LATER_HEROES:
		if data.get(&"growth") is Dictionary:
			data.growth.merge({id: 0.0})
		if data.get(&"hero_upgrades") is Dictionary:
			for upgrade in Db.hero_upgrades_of(id):
				data.hero_upgrades.merge({upgrade: 0})


## Che tipo di partita è.
func kind() -> Kind:
	return kind_of(night, vigil)


@warning_ignore("shadowed_variable")
static func kind_of(night: int, vigil: Dictionary) -> Kind:
	if vigil.nemesis != &"":
		return Kind.VIGIL
	return Kind.FREE if night == 0 else Kind.MAP if Maps.is_map(night) else Kind.NIGHT


func is_vigil() -> bool:
	return kind() == Kind.VIGIL


func is_night() -> bool:
	return kind() == Kind.NIGHT


func is_map() -> bool:
	return kind() == Kind.MAP


## Le luci che si possono scegliere adesso.
func lights_now() -> Array[StringName]:
	return Expert.lights(night, lights_used)


func total_rounds() -> int:
	return Nights.rounds(night)


func is_last_round() -> bool:
	return round == total_rounds()


## Il round da cui arrivano i nemici comuni: decide quali sono e quanti. La salute segue enemy_level(). Per tutto il resto
## vale `round`.
func enemy_round() -> int:
	return floori(enemy_level() + 0.0001)


## Lo stesso con la virgola: nella campagna i nemici crescono un poco a ogni round, anche quando i tipi sono gli stessi.
func enemy_level() -> float:
	return Nights.enemy_level(night, round)


## Il personaggio attivo nel round, &"" se l'ordine non è ancora scelto.
func active() -> StringName:
	return &"" if char_order.is_empty() else hero_in(round)


## Chi combatte adesso e chi verrà dopo.
func heroes_left() -> Array[StringName]:
	return char_order.slice(char_order.find(active()))


## Il primo e l'ultimo round in cui combatte un personaggio.
func rounds_of(id: StringName) -> Vector2i:
	var rounds_per_block: int = Db.rules().partita.round_per_blocco
	var first := char_order.find(id) * rounds_per_block
	return Vector2i(first + 1, first + rounds_per_block)


## Chi combatte in un round.
@warning_ignore("shadowed_variable")
func hero_in(round: int) -> StringName:
	var rounds_per_block: int = Db.rules().partita.round_per_blocco
	@warning_ignore("integer_division")
	return char_order[(round - 1) / rounds_per_block]


func supports() -> Array[StringName]:
	var current := active()
	return char_order.filter(func(id: StringName) -> bool: return id != current)


func has_card(id: StringName) -> bool:
	return id == char_card or id in cards


## Vero se la sincronia è posseduta e uno dei suoi due personaggi combatte, o se li aiutano tutti e due: per le
## carte che potenziano i colpi di chi dei due combatte, segnate nei dati, il secondo caso non vale. Una può volere che a
## combattere sia proprio uno: `solo_con`.
func synergy_on(id: StringName) -> bool:
	if not has_card(id):
		return false
	var card := Db.card(id)
	if "solo_con" in card:
		return active() == card.solo_con
	return active() in card.di or (not card.get("solo_chi_combatte", false)
			and card.di.all(func(hero: StringName) -> bool: return Abilities.is_passive_on(self, hero)))


func max_hp() -> float:
	var total: float = Db.rules().faro.salute + Db.upgrade(&"mura").salute * upgrades[&"mura"]
	if aid:
		total += Db.rules().campagna.scorta.salute
	# Chi non può comprare le Mura comincia con un faro più robusto.
	total += Nights.rule(night, &"niente_mura", 0)
	if has_card(&"vetro_incrinato"):
		total *= 1.0 - Db.card(&"vetro_incrinato").meno_salute_max
	return total


## Vero se sulla barra la salute è già la massima: lì si arrotonda per eccesso.
func is_full() -> bool:
	return ceilf(hp - Combat.EPSILON) >= ceilf(max_hp() - Combat.EPSILON)


## Quanti metri illumina una luce, con la Lente che si ha adesso: allarga solo la Larga.
func light_radius(mode: StringName) -> float:
	var radius: float = Db.rules().luce.modi[mode].raggio_m
	if mode == &"larga":
		radius += Db.upgrade(&"lente").raggio_m * upgrades[&"lente"]
	return radius


## La forza della luce scelta, vedi Bands.strength().
func light_strength() -> float:
	return Bands.strength(light_mode)


## Livello comprato di un potenziamento, del faro o dell'eroe.
func upgrade_level(id: StringName) -> int:
	return hero_upgrades[id] if id in hero_upgrades else upgrades[id]


## Costo del prossimo livello, in olio per il faro e in Occhi per l'eroe. -1 se non ce ne sono altri.
func upgrade_cost(id: StringName) -> int:
	var costs: Array[int] = (Db.hero_upgrade(id) if id in hero_upgrades else Db.upgrade(id)).costi
	var level := upgrade_level(id)
	return costs[level] if level < costs.size() else -1


## Vero se il prossimo livello c'è e si può pagare. Quelli dell'eroe sono solo di chi è attivo, quelli del faro solo se
## la notte li vende.
func can_buy(id: StringName) -> bool:
	var is_hero := id in hero_upgrades
	var cost := upgrade_cost(id)
	return cost >= 0 and cost <= (eyes if is_hero else oil) \
			and (Db.hero_upgrade(id).eroe == active() if is_hero else id in Nights.upgrades(night))


## Il livello che vale adesso di un potenziamento dell'eroe: 0 se il suo personaggio non è attivo.
func hero_level(id: StringName) -> int:
	return hero_upgrades[id] if Db.hero_upgrade(id).eroe == active() else 0


## Quanti Occhi valgono i potenziamenti dell'eroe comprati finora: la somma dei prezzi dei livelli.
func hero_upgrades_value() -> int:
	var total := 0
	for id: StringName in hero_upgrades:
		for cost: int in Db.hero_upgrade(id).costi.slice(0, hero_upgrades[id]):
			total += cost
	return total


func lose_hero_upgrades() -> void:
	for id in Db.ids(&"potenziamenti_eroe"):
		hero_upgrades[id] = 0


## Bonus al danno per i round già superati: 0.04 = +4%.
func level_bonus() -> float:
	return Db.rules().crescita.bonus_per_round * (round - 1)


## Moltiplicatore della passiva di un personaggio, senza la forza della luce.
func passive_power(id: StringName) -> float:
	var power := lerpf(1.0, Db.rules().crescita.passiva_piena, growth[id])
	if has_card(&"voci_nella_nebbia"):
		power *= Db.card(&"voci_nella_nebbia").moltiplicatore_passive
	return power


## Generatore casuale sempre uguale a parità di seme, notte, round e scopo.
@warning_ignore("shadowed_variable", "shadowed_global_identifier")
func rng(purpose: String, round := self.round) -> RandomNumberGenerator:
	var generator := RandomNumberGenerator.new()
	generator.seed = hash([Expert.draw(night, seed), round, purpose])
	return generator


## Una copia indipendente dello stato, adatta a store_var.
func to_dict() -> Dictionary:
	var data := {}
	for field in FIELDS:
		data[field] = _copy(get(field))
	return data


## Ricrea lo stato da un risultato di to_dict(): i campi devono esserci tutti.
static func from_dict(d: Dictionary) -> RunState:
	var s := RunState.new()
	for field in FIELDS:
		s.set(field, _copy(d[field]))
	return s


## Una copia mescolata: l'ordine dipende solo dal generatore.
static func shuffled(ids: Array[StringName], generator: RandomNumberGenerator) -> Array[StringName]:
	var result: Array[StringName] = ids.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := generator.randi_range(0, i)
		var swapped := result[i]
		result[i] = result[j]
		result[j] = swapped
	return result


static func _copy(value: Variant) -> Variant:
	return value.duplicate(true) if value is Array or value is Dictionary else value
