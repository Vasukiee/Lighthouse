class_name BotReasoned
extends RefCounted
## Giocatore automatico che segue una strategia sensata ma fissa. Sa solo ciò che vede un
## giocatore vero: lo stato della partita e l'anteprima. Cambiando i campi si ottengono varianti.

## Le carte dalla preferita alla meno gradita.
var ranking: Array[StringName] = [
	&"vetro_incrinato", &"olio_nero", &"doppia_pala", &"mano_ferma", &"cristallo", &"marea_calma", &"faro_puntato", &"epitaffio",
	&"fossa_luminosa", &"ossa_e_filo", &"notte_corta", &"sguardo_lungo", &"presagio", &"fossa_comune",
	&"luce_pulita", &"emostasi", &"terra_di_sutura", &"diagnosi", &"sangue_amaro", &"ricucire",
	&"stoppino_corto", &"occhio_nel_buio", &"terzo_occhio", &"voci_nella_nebbia", &"ultimo_metro",
	&"fame_di_terra", &"turno_di_notte", &"debito", &"occhi_chiusi", &"nome_sulla_lapide",
]
## I primi acquisti, in ordine. Finiti questi si segue `rotation`, più volte.
var plan: Array[StringName] = [
	&"riserva", &"riserva", &"mura", &"mura", &"riparazione", &"riparazione",
]
var rotation: Array[StringName] = [&"mura", &"riparazione", &"sale", &"lente"]
## Per ogni personaggio i suoi potenziamenti, dal primo da comprare: un livello di ognuno, poi da capo.
var hero_order := {
	&"becchino": [&"pala_affilata", &"fossa_profonda", &"anime_inquiete"],
	&"veggente": [&"sguardo_ardente", &"memoria", &"pupilla_fissa"],
	&"guardiano": [&"lampada_rovente", &"fuoco_vivo", &"raggio_lungo"],
	&"cerusico": [&"bisturi_affilato", &"filo_doppio", &"sangue_freddo"],
}
## Il potenziamento dell'eroe da portare al massimo prima degli altri, &"" se nessuno.
var hero_first := &""
## Prima di questo round gli Occhi si conservano.
var spend_eyes_from := 1
## Quando mancano meno round di così la Riserva non ripaga più il suo costo.
var reserve_rounds := 6
## Vero se il primo acquisto di ogni preparazione risponde agli occhi visti.
var reads_preview := true
## Luce voluta quando un personaggio è attivo.
var light_by_character := {&"becchino": &"media", &"veggente": &"larga", &"guardiano": &"media", &"cerusico": &"larga"}
## Carta → la luce che la sfrutta, al posto di quella di sopra. Vedi light() per quando vale.
var light_by_card := {&"presagio": &"media", &"stoppino_corto": &"stretta"}

## Gli artefatti dal preferito, vedi _artifact_rank() per quando uno scende in fondo.
var artifact_ranking: Array[StringName] = [
	&"campana", &"cassa_di_sale", &"lanterna_rossa", &"catrame", &"conchiglia", &"razzo",
]


func pick_card(_s: RunState, offered: Array[StringName]) -> StringName:
	for id in ranking:
		if id in offered:
			return id
	return offered[0]


func shop(c: RunController) -> void:
	_shop_for_tower(c)
	_shop_for_hero(c)


func _shop_for_tower(c: RunController) -> void:
	# Anche in combattimento si segue l'elenco, ma agli occhi si è già risposto in preparazione.
	var answers := reads_preview and c.state.phase == &"prep"
	var answer := _answer_to_preview(c.state) if answers else &""
	if answer != &"" and _is_useful(c.state, answer) and c.state.can_buy(answer):
		c.buy(answer, c.state.upgrades[answer])
	var wanted := {}
	for id in _shopping_list():
		wanted[id] = wanted.get(id, 0) + 1
		if c.state.upgrades[id] >= wanted[id] or not _is_useful(c.state, id):
			continue
		# Se l'olio non basta si risparmia per la prossima volta.
		if not c.state.can_buy(id):
			return
		c.buy(id, c.state.upgrades[id])


## Spende tutti gli Occhi che può: se il prossimo della lista costa troppo passa a quello dopo.
func _shop_for_hero(c: RunController) -> void:
	if c.state.round < spend_eyes_from:
		return
	if hero_first in hero_order[c.state.active()]:
		while _is_useful(c.state, hero_first):
			# Se gli Occhi non bastano si risparmia per la prossima volta.
			if not c.state.can_buy(hero_first):
				return
			c.buy(hero_first, c.state.hero_upgrades[hero_first])
	for wanted in range(1, Db.HERO_COST_COUNT + 1):
		for id: StringName in hero_order[c.state.active()]:
			if c.state.hero_upgrades[id] < wanted and _is_useful(c.state, id) and c.state.can_buy(id):
				c.buy(id, c.state.hero_upgrades[id])


## Presagio dà il Bordo alla Veggente, ma con un Centro allargato dalla Lente la Larga resta meglio.
func light(s: RunState) -> StringName:
	if s.char_card in light_by_card and light_by_card[s.char_card] in Nights.light_modes(s.night) \
			and not (s.char_card == &"presagio" and s.upgrades[&"lente"] > 0):
		return light_by_card[s.char_card]
	return _hero_light(s, s.active())


## La luce voluta per un personaggio, o la più larga permessa se la notte la vieta.
func _hero_light(s: RunState, hero: StringName) -> StringName:
	var allowed := Nights.light_modes(s.night)
	if light_by_character[hero] in allowed:
		return light_by_character[hero]
	return Db.LIGHT_MODES.filter(func(mode: StringName) -> bool: return mode in allowed)[-1]


## La migliore delle proposte se vale più dell'artefatto che ha, altrimenti &"". Poi lascia che scatti da solo.
func pick_artifact(s: RunState) -> StringName:
	var best := s.artifact
	for id in s.offered_artifacts:
		if best == &"" or _artifact_rank(s, id) < _artifact_rank(s, best):
			best = id
	return &"" if best == s.artifact else best


## Il posto in graduatoria con chi combatte adesso, la sua luce e i boss di fine blocco: più è basso, meglio è.
func _artifact_rank(s: RunState, id: StringName) -> int:
	var mode := light(s)
	@warning_ignore("integer_division")
	var block: int = (s.round - 1) / Db.rules().partita.round_per_blocco
	var bosses: Array[StringName] = [s.boss_order[block]]
	if block == s.boss_order.size() - 1:
		bosses.append_array(Nights.together(s.night))
	var rank := artifact_ranking.find(id)
	match id:
		&"razzo" when mode == &"stretta" or &"soffio" in bosses:
			return -1
		&"lanterna_rossa" when Bands.lit_in(mode).size() == 1:
			return rank + artifact_ranking.size()
		&"conchiglia" when not s.supports().any(func(hero: StringName) -> bool:
				return Artifacts.is_repeatable(hero) and Db.character(hero).fascia in Bands.lit_in(mode)):
			return rank + artifact_ranking.size()
	return rank


## Compra sempre per primo un potenziamento, fino al massimo, senza guardare l'anteprima.
func always_first(id: StringName) -> void:
	var first: Array[StringName] = []
	first.resize(Db.upgrade(id).costi.size())
	first.fill(id)
	plan = first + plan
	reads_preview = false
	if id == &"riserva":
		reserve_rounds = 0


## Non compra mai un potenziamento dell'eroe.
func never_for_hero(id: StringName) -> void:
	for owned: Array in hero_order.values():
		owned.erase(id)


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
	if s.upgrade_cost(id) < 0 or (s.night != 0 and _is_wasted(s, id)):
		return false
	match id:
		&"riserva":
			return s.round <= s.total_rounds() - reserve_rounds
		&"riparazione":
			return not s.has_card(&"olio_nero")
		&"memoria":
			var level: int = s.hero_upgrades[id]
			return Abilities.focus_kept_at(s, level + 1) > Abilities.focus_kept_at(s, level)
	return true


## Vero se la notte non lo vende o se da qui all'alba non cambierebbe nulla: la Riparazione agisce a fine round, la
## Lente allarga solo la Larga. Vale solo nelle notti: nella partita libera il ragionato compra come quando si sono
## fatte le misure.
func _is_wasted(s: RunState, id: StringName) -> bool:
	if id in s.upgrades and id not in Nights.upgrades(s.night):
		return true
	match id:
		&"riparazione":
			return s.is_last_round()
		&"lente":
			var still_to_fight := s.char_order.slice(s.char_order.find(s.active()))
			return not still_to_fight.any(func(hero: StringName) -> bool: return _hero_light(s, hero) == &"larga")
	return false
