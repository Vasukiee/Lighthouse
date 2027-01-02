class_name BotReasoned
extends RefCounted
## Giocatore automatico che segue una strategia sensata ma fissa. Sa solo ciò che vede un
## giocatore vero: lo stato della partita e l'anteprima. Cambiando i campi si ottengono varianti.

## Le carte dalla preferita alla meno gradita.
var ranking: Array[StringName] = [
	&"vetro_incrinato", &"olio_nero", &"fiocina_passante", &"udito_fine", &"doppia_pala", &"mano_ferma", &"cristallo",
	&"cimitero_di_mare", &"marea_calma", &"faro_puntato", &"epitaffio", &"fossa_luminosa", &"ossa_e_filo",
	&"notte_corta", &"due_ami", &"sguardo_lungo", &"presagio", &"fondale_molle", &"acque_ferme", &"cima_di_salvataggio",
	&"strappo", &"acqua_nera", &"fossa_comune", &"luce_pulita", &"emostasi", &"terra_di_sutura", &"diagnosi",
	&"pescato_fresco", &"sangue_nell_acqua", &"sangue_amaro", &"notte_lunga", &"sguardo_cieco", &"lume_basso", &"prima_del_raggio",
	&"passi_nel_fango", &"voci_lontane", &"sepolti_al_buio", &"bende_nere", &"passi_in_corsa", &"notte_quieta", &"penombra",
	&"pesca_notturna", &"acque_basse", &"ricucire", &"stoppino_corto",
	&"occhio_nel_buio", &"terzo_occhio", &"voci_nella_nebbia", &"ultimo_metro", &"fame_di_terra", &"turno_di_notte",
	&"debito", &"roba_altrui", &"falo", &"occhi_chiusi", &"nome_sulla_lapide",
]
## Le carte arrivate quando le misure c'erano già: dove non possono uscire restano fuori da ogni mescolio della graduatoria,
## e le partite di prima restano uguali.
const LATE_CARDS: Array[StringName] = [
	&"roba_altrui", &"udito_fine", &"penombra", &"notte_lunga", &"sepolti_al_buio", &"passi_nel_fango", &"sguardo_cieco",
	&"voci_lontane", &"lume_basso", &"prima_del_raggio", &"bende_nere", &"notte_quieta", &"pesca_notturna", &"passi_in_corsa",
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
	&"pescatore": [&"punta_dentata", &"lenza_corta", &"mani_callose"],
	&"cieco": [&"orecchio_teso", &"stoppino_bagnato", &"abitudine"],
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
var light_by_character := {&"becchino": &"media", &"veggente": &"larga", &"guardiano": &"media", &"cerusico": &"larga",
	&"pescatore": &"larga", &"cieco": &"stretta"}
## Carta → la luce che la sfrutta, al posto di quella di sopra. Vedi light() per quando vale.
var light_by_card := {&"presagio": &"media", &"stoppino_corto": &"stretta"}

## La luce del Cieco dipende da chi ha accanto, il primo di questi che trova: nessuna è la migliore con tutti.
const BLIND_LIGHTS: Dictionary[StringName, StringName] = {&"guardiano": &"media", &"veggente": &"larga"}

## Gli artefatti dal preferito, vedi _artifact_rank() per quando uno scende in fondo.
var artifact_ranking: Array[StringName] = [
	&"campana", &"cassa_di_sale", &"lanterna_rossa", &"catrame", &"ampolla", &"conchiglia", &"razzo",
]
## Come sceglie la luce dove si paga, null altrove. Vedi pay_for_light().
var lamp: LampHabit

## Come sceglie tra due ondate, vedi simulate.gd.
var wave_habit := "reads"
var wave_rng := RandomNumberGenerator.new()
## Quanto pesa affrontare una creatura, con chi colpisce uno alla volta e con il Guardiano, che li prende in fila.
var weights := {&"naufrago": 1.0, &"levriero": 1.0, &"grappolo": 3.0, &"polena": 1.5, &"granchio": 1.8, &"falena": 1.0}
var weights_of_guardian := {&"naufrago": 1.0, &"levriero": 1.0, &"grappolo": 1.0, &"polena": 1.5, &"granchio": 1.0,
		&"falena": 1.0}
## Fino a questo round attira comunque la pesante: rende presto, e fa conoscere gli occhi.
var heavy_until := 2
## Quanto in più può pesare la pesante per sceglierla.
var heavy_slack := 1.0

## Come sceglie tra le navi al largo, vedi simulate.gd.
var ship_habit := "reads"
## Quanti Rematori in più regge ognuno, se combatte per ultimo, prima che diventino un guaio. Senza guardare chi è, `bears_any`.
var bears := {&"becchino": 22.0, &"veggente": 28.0, &"guardiano": 42.0, &"cerusico": 22.0, &"pescatore": 26.0, &"cieco": 24.0}
var bears_any := 26.0
## Quanto pesa in olio l'ultimo Rematore che regge, e quanto un agguato che raddoppia l'ondata.
var rower_price := 30.0
## Quanto pesa in più ogni nave svuotata, in olio, per il buio che aggiunge alla fine: cresce con quelle già svuotate.
var dark_price := {&"becchino": 10.0, &"veggente": 7.0, &"guardiano": 1.0, &"cerusico": 4.0, &"pescatore": 5.0}
var dark_price_any := 5.0
var ambush_price := 100.0


func pick_card(_s: RunState, offered: Array[StringName]) -> StringName:
	for id in ranking:
		if id in offered:
			return id
	return offered[0]


func shop(c: RunController) -> void:
	if lamp != null and c.state.phase == &"prep":
		lamp.decide(c.state)
	_shop_for_tower(c)
	_shop_for_hero(c)
	if lamp != null and c.state.phase == &"prep":
		lamp.note_ignite(c.state)


## Da qui la luce si paga. Con una luce che si allarga di rado la Lente non serve, e la Riserva ripaga più a lungo.
func pay_for_light(habit: LampHabit, reserve := 3) -> void:
	lamp = habit
	plan.clear()
	for i in reserve:
		plan.append(&"riserva")
	plan.append_array([&"mura", &"mura", &"riparazione", &"riparazione"])
	reserve_rounds = 3
	var often_wide := habit.plan.count("l") * 2 > habit.plan.trim_suffix("+").length()
	for id: StringName in light_by_character:
		light_by_character[id] = &"larga" if often_wide else &"media"


## Vero se può comprarlo, e con la luce da pagare senza toccare l'olio che le serve.
func _can_buy(s: RunState, id: StringName) -> bool:
	return s.can_buy(id) and (lamp == null or id in s.hero_upgrades or lamp.allows(s, id))


func _buy_for_tower(c: RunController, id: StringName) -> void:
	if lamp != null and c.state.phase == &"combat":
		lamp.note_purchase(c.state.upgrade_cost(id))
	c.buy(id, c.state.upgrades[id])


func _shop_for_tower(c: RunController) -> void:
	# Anche in combattimento si segue l'elenco, ma agli occhi si è già risposto in preparazione.
	var answers := reads_preview and c.state.phase == &"prep"
	var answer := _answer_to_preview(c.state) if answers else &""
	if answer != &"" and _is_useful(c.state, answer) and _can_buy(c.state, answer):
		_buy_for_tower(c, answer)
	var wanted := {}
	for id in _shopping_list():
		wanted[id] = wanted.get(id, 0) + 1
		if c.state.upgrades[id] >= wanted[id] or not _is_useful(c.state, id):
			continue
		# Se l'olio non basta si risparmia per la prossima volta.
		if not _can_buy(c.state, id):
			return
		_buy_for_tower(c, id)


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
	if lamp != null:
		lamp.decide(s)
		return lamp.mode
	# Chi sa usare la luce allarga contro il Relitto: è lento, e così cammina alla luce più a lungo.
	if not light_by_card.is_empty() and _meets_wreck(s):
		return &"larga"
	var wanted := _wanted_light(s)
	return _in_turn(s, wanted) if Expert.is_on(s.night) else wanted


func _meets_wreck(s: RunState) -> bool:
	@warning_ignore("integer_division")
	return RoundGen.is_boss_round(s.round) and Wreck.has_waves() \
			and s.boss_order[s.round / Db.rules().partita.round_per_blocco - 1] == Wreck.SHIP


func _wanted_light(s: RunState) -> StringName:
	if s.char_card in light_by_card and light_by_card[s.char_card] in Nights.light_modes(s.night) \
			and not (s.char_card == &"presagio" and s.upgrades[&"lente"] > 0):
		return light_by_card[s.char_card]
	return _hero_light(s, s.active())


## Dove la stessa luce non si può avere due volte di fila: la sua nei round dispari del blocco, così c'è anche con il
## boss, e nei pari un'altra. Il Becchino e il Cerusico ripiegano sulla Stretta.
func _in_turn(s: RunState, wanted: StringName) -> StringName:
	var spare: StringName = {&"larga": &"media", &"media": &"larga", &"stretta": &"media"}[wanted]
	if s.active() in [&"becchino", &"cerusico"]:
		spare = &"stretta"
	var order: Array[StringName] = [spare]
	order.append_array(Db.LIGHT_MODES.filter(func(mode: StringName) -> bool: return mode not in [wanted, spare]))
	order.insert(0 if (s.round - 1) % Db.rules().partita.round_per_blocco % 2 == 0 else order.size(), wanted)
	var allowed := s.lights_now()
	return order.filter(func(mode: StringName) -> bool: return mode in allowed)[0]


## La luce voluta per un personaggio, o la più larga permessa se la notte la vieta.
func _hero_light(s: RunState, hero: StringName) -> StringName:
	var allowed := Nights.light_modes(s.night)
	# Chi prova luci a caso ha svuotato light_by_card, e dove la luce si paga conta solo l'olio.
	if hero == &"cieco" and lamp == null and not light_by_card.is_empty():
		for other in BLIND_LIGHTS:
			if other in s.char_order and BLIND_LIGHTS[other] in allowed:
				return BLIND_LIGHTS[other]
	if light_by_character[hero] in allowed:
		return light_by_character[hero]
	return Db.LIGHT_MODES.filter(func(mode: StringName) -> bool: return mode in allowed)[-1]


## Vero se attira l'ondata pesante. Sa solo ciò che è scritto in preparazione, vedi RoundGen.waves().
func wants_heavy(s: RunState) -> bool:
	var boss := RoundGen.is_boss_round(s.round)
	match wave_habit.get_slice(":", 0):
		"light":
			return false
		"heavy":
			return true
		"early":
			return s.round <= wave_habit.get_slice(":", 1).to_int()
		"random":
			return wave_rng.randf() < 0.5
		"six":
			# Una volta arrivato a sei si comporta come sempre. Con il boss solo se non basta il resto.
			var missing: int = Maps.progress(s, &"pesanti").of - s.map.heavies.size()
			var chances := range(s.round, s.total_rounds() + 1).filter(func(round: int) -> bool:
				return not RoundGen.is_boss_round(round)).size()
			if missing > 0:
				return _reads(s) or not boss and s.round <= 4 or missing > chances - int(not boss)
		"bosses":
			return boss or _reads(s)
	return _reads(s)


func _reads(s: RunState) -> bool:
	if s.round <= heavy_until:
		return true
	var waves := RoundGen.waves(s)
	return _weigh(s, waves[1]) <= _weigh(s, waves[0]) + heavy_slack


## Quanto pesa un'ondata. Di chi non si conosce ancora prende la media di quelli che mancano.
func _weigh(s: RunState, wave: Array) -> float:
	var worth: Dictionary = weights_of_guardian if s.active() == &"guardiano" else weights
	var unknown := FalseEyes.kinds().filter(func(kind: StringName) -> bool:
		return wave_habit == "sizes" or not FalseEyes.is_known(s, kind))
	var mean := 0.0
	for kind: StringName in unknown:
		mean += worth[kind] / unknown.size()
	return wave.reduce(func(sum: float, entry: Dictionary) -> float:
		return sum + entry.count * (mean if entry.kind == &"" or wave_habit == "sizes" else worth[entry.kind]), 0.0)


## Quale nave apre, -1 se nessuna. Delle navi sa solo le lune, e che cosa c'è di solito dentro.
func wants_ship(s: RunState) -> int:
	var ships := Ships.offered(s)
	if ships.is_empty():
		return -1
	var big := Ships.brightest(ships)
	var number := ship_habit.get_slice(":", 1).to_int()
	match ship_habit.get_slice(":", 0):
		"none":
			return -1
		"big":
			return big
		"small":
			return 1 - big
		"early":
			return big if s.round <= number else -1
		"cap":
			# La più luminosa finché i Rematori in attesa non passano quel numero.
			for index: int in [big, 1 - big]:
				if Ships.crew(s) + _rowers_of(s, ships[index].moons) <= number:
					return index
			return -1
	var result := -1
	var best := 0.0
	for index in ships.size():
		var worth := _ship_worth(s, ships[index].moons)
		if worth > best:
			best = worth
			result = index
	return result


static func _rowers_of(s: RunState, moons: int) -> int:
	return Nights.rule(s.night, &"navi").rematori[moons - 1]


## Quanto conviene, in olio, una nave con quelle lune: la media di ciò che può esserci dentro, contando quanto serve adesso,
## meno i Rematori che si aggiungono e il rischio di un agguato.
func _ship_worth(s: RunState, moons: int) -> float:
	var rules: Dictionary = Nights.rule(s.night, &"navi")
	var usual: float = rules.bottino[moons - 1] * (rules.fortuna[0] + rules.fortuna[1]) / 2.0
	var growth: float = 1.0 + rules.cresce * (s.round - 1)
	var health := s.hp / s.max_hp()
	var left := float(s.total_rounds() - s.round + 1) / s.total_rounds()
	var loot: float = rules.olio * usual * growth * (0.6 + 0.8 * left) + rules.valore_occhi * usual * growth * 1.3 \
			+ minf(rules.salute * usual, s.max_hp() - s.hp) * (3.5 if health < 0.35 else 2.0 if health < 0.6 else 0.8)
	var most: float = bears_any if ship_habit == "plain" else bears[s.char_order[-1]]
	var price := 0.0
	var crew := Ships.crew(s)
	for i in _rowers_of(s, moons):
		var share := (crew + i + 1) / most
		price += rower_price * share * share * share
	var per_dark: float = dark_price_any if ship_habit == "plain" else dark_price[s.char_order[-1]]
	price += per_dark * (Ships.dark_s(s) / rules.buio.secondi + 1.0)
	var danger: float = rules.piu_nemici[moons - 1] * ambush_price \
			* (4.0 if health < 0.35 else 2.0 if health < 0.6 else 1.0 if health < 0.85 else 0.6) \
			* (1.5 if RoundGen.is_boss_round(s.round) else 1.0) * (0.5 + 0.1 * s.round)
	var risk: float = rules.agguato[moons - 1]
	return (1.0 - risk) * (loot / 3.0 - price) - risk * danger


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
		&"ampolla" when mode == &"larga":
			return rank + artifact_ranking.size()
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
	# Dove gli occhi mentono non dicono cosa comprare.
	var kinds: Array = [] if FalseEyes.are_on(s) else RoundGen.preview(s).get("kinds", [])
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
