class_name BotReasoned
extends RefCounted
## Giocatore automatico che segue una strategia sensata ma fissa. Sa solo ciò che vede un
## giocatore vero: lo stato della partita e l'anteprima. Cambiando i campi si ottengono varianti.

## Le carte dalla preferita alla meno gradita.
var ranking: Array[StringName] = [
	&"vetro_incrinato", &"olio_nero", &"doppia_pala", &"cristallo", &"faro_puntato", &"epitaffio",
	&"fossa_luminosa", &"notte_corta", &"sguardo_lungo", &"presagio", &"fossa_comune",
	&"stoppino_corto", &"occhio_nel_buio", &"terzo_occhio", &"voci_nella_nebbia", &"ultimo_metro",
	&"fame_di_terra", &"turno_di_notte", &"debito", &"occhi_chiusi", &"nome_sulla_lapide",
]
## I primi acquisti, in ordine. Finiti questi si segue `rotation`, più volte.
var plan: Array[StringName] = [
	&"riserva", &"riserva", &"mura", &"mura", &"riparazione", &"riparazione",
]
var rotation: Array[StringName] = [&"mura", &"riparazione", &"sale", &"lente"]
## Dopo questo round la Riserva non ripaga più il suo costo.
var last_reserve_round := 9
## Vero se il primo acquisto di ogni preparazione risponde agli occhi visti.
var reads_preview := true
## Luce voluta quando un personaggio è attivo, in metri. Per chi manca è la massima.
var light_by_character := {&"guardiano": 5.0}


func pick_card(_s: RunState, offered: Array[StringName]) -> StringName:
	for id in ranking:
		if id in offered:
			return id
	return offered[0]


func shop(c: RunController) -> void:
	# Anche in combattimento si segue l'elenco, ma agli occhi si è già risposto in preparazione.
	var answers := reads_preview and c.state.phase == &"prep"
	var answer := _answer_to_preview(c.state) if answers else &""
	if answer != &"" and _can_buy(c.state, answer):
		c.buy(answer, c.state.upgrades[answer])
	var wanted := {}
	for id in _shopping_list():
		wanted[id] = wanted.get(id, 0) + 1
		if c.state.upgrades[id] >= wanted[id] or not _is_useful(c.state, id):
			continue
		# Se l'olio non basta si risparmia per la prossima volta.
		if not _can_buy(c.state, id):
			return
		c.buy(id, c.state.upgrades[id])


func light(s: RunState) -> float:
	return clampf(light_by_character.get(s.active(), INF), s.min_light(), s.max_light())


## Compra sempre per primo un potenziamento, fino al massimo, senza guardare l'anteprima.
func always_first(id: StringName) -> void:
	var first: Array[StringName] = []
	first.resize(Db.upgrade(id).costi.size())
	first.fill(id)
	plan = first + plan
	reads_preview = false
	if id == &"riserva":
		last_reserve_round = Db.rules().partita.round_totali


## La Lente contro chi resta al bordo o accorcia la luce, il Sale contro chi corre.
func _answer_to_preview(s: RunState) -> StringName:
	var kinds: Array = RoundGen.preview(s).get("kinds", [])
	if &"polena" in kinds or &"falena" in kinds:
		return &"lente"
	return &"sale" if &"levriero" in kinds else &""


func _shopping_list() -> Array[StringName]:
	var list := plan.duplicate()
	for i in Db.upgrade(rotation[0]).costi.size():
		list.append_array(rotation)
	return list


func _is_useful(s: RunState, id: StringName) -> bool:
	if s.upgrade_cost(id) < 0:
		return false
	match id:
		&"riserva":
			return s.round <= last_reserve_round
		&"riparazione":
			return not s.has_card(&"olio_nero")
	return true


func _can_buy(s: RunState, id: StringName) -> bool:
	var cost := s.upgrade_cost(id)
	return cost >= 0 and cost <= s.oil
