class_name CharacterSheet
extends Control
## La scheda di un personaggio, sopra la schermata di gioco: abilità, crescita e passiva con i valori
## di adesso. Legge la partita e non la cambia; a fermare il gioco ci pensa Play.

signal closed
## Il personaggio aperto mette, o toglie, il suo aspetto nuovo.
signal look_requested(hero: StringName, on: bool)

## Le carte da leggere accanto a ogni parte. Le parti hanno l'id che hanno in personaggi.json.
const CARDS := {
	&"fossa": [&"doppia_pala", &"fossa_comune", &"fossa_luminosa", &"ultimo_metro", &"terra_di_sutura", &"ossa_e_filo",
			&"fondale_molle", &"passi_nel_fango"],
	&"anime": [&"fame_di_terra", &"nome_sulla_lapide", &"cimitero_di_mare", &"sepolti_al_buio"],
	&"mani": [&"fossa_luminosa", &"ultimo_metro", &"terra_di_sutura", &"ossa_e_filo", &"fondale_molle",
			&"passi_nel_fango", &"voci_nella_nebbia"],
	&"fissare": [&"terzo_occhio", &"sguardo_lungo", &"epitaffio", &"faro_puntato", &"occhio_nel_buio",
			&"diagnosi", &"sangue_amaro", &"acque_ferme", &"sangue_nell_acqua", &"sguardo_cieco", &"voci_lontane"],
	&"visioni": [&"presagio", &"nome_sulla_lapide"],
	&"marchio": [&"epitaffio", &"diagnosi", &"sangue_amaro", &"acque_ferme", &"sangue_nell_acqua", &"sguardo_cieco",
			&"voci_lontane", &"voci_nella_nebbia"],
	&"lama_di_luce": [&"cristallo", &"faro_puntato", &"occhio_nel_buio", &"marea_calma", &"luce_pulita",
			&"strappo", &"acqua_nera", &"lume_basso", &"prima_del_raggio"],
	&"veglia": [&"turno_di_notte", &"stoppino_corto"],
	&"risacca": [&"marea_calma", &"luce_pulita", &"strappo", &"acqua_nera", &"lume_basso", &"voci_nella_nebbia"],
	&"sutura": [&"emostasi", &"ricucire", &"mano_ferma", &"terra_di_sutura", &"diagnosi", &"sangue_amaro",
			&"pescato_fresco", &"cima_di_salvataggio", &"bende_nere", &"notte_quieta"],
	&"quiete": [&"ossa_e_filo", &"marea_calma", &"luce_pulita"],
	&"rattoppo": [&"ossa_e_filo", &"terra_di_sutura", &"diagnosi", &"sangue_amaro", &"marea_calma", &"luce_pulita",
			&"pescato_fresco", &"cima_di_salvataggio", &"bende_nere", &"notte_quieta", &"voci_nella_nebbia"],
	&"amo": [&"fiocina_passante", &"due_ami", &"fondale_molle", &"acque_ferme", &"sangue_nell_acqua", &"strappo", &"acqua_nera",
			&"pescato_fresco", &"cima_di_salvataggio", &"pesca_notturna", &"passi_in_corsa"],
	&"pescata": [&"acque_basse", &"cimitero_di_mare"],
	&"rete": [&"fondale_molle", &"acque_ferme", &"sangue_nell_acqua", &"strappo", &"acqua_nera", &"pescato_fresco",
			&"cima_di_salvataggio", &"pesca_notturna", &"passi_in_corsa", &"voci_nella_nebbia"],
	&"spegni": [&"udito_fine", &"notte_lunga", &"passi_nel_fango", &"sguardo_cieco", &"voci_lontane", &"lume_basso",
			&"bende_nere", &"notte_quieta", &"pesca_notturna", &"passi_in_corsa"],
	&"silenzio": [&"penombra", &"sepolti_al_buio"],
	&"dito": [&"passi_nel_fango", &"sguardo_cieco", &"voci_lontane", &"lume_basso", &"prima_del_raggio", &"bende_nere",
			&"notte_quieta", &"pesca_notturna", &"passi_in_corsa", &"voci_nella_nebbia"],
}
## Queste agiscono anche sulla parte spenta: la barra che sale in supporto, la forza che avrà la passiva.
const ALWAYS_CARDS: Array[StringName] = [&"nome_sulla_lapide", &"cimitero_di_mare", &"sepolti_al_buio", &"voci_nella_nebbia"]

## Il personaggio della scheda aperta.
var shown_id := &""

var _state: RunState
## Il combattimento in corso, null in preparazione.
var _combat: Combat


func _ready() -> void:
	%Close.text = Db.text("scheda.chiudi")
	%Close.pressed.connect(close)
	%Tap.pressed.connect(close)
	%Look.pressed.connect(func() -> void: look_requested.emit(shown_id, shown_id not in Looks.worn))
	for i in %Tabs.get_child_count():
		%Tabs.get_child(i).pressed.connect(func() -> void: _show(_state.char_order[i]))


func open(s: RunState, id: StringName, combat: Combat = null) -> void:
	_state = s
	_combat = combat
	# Da soli non c'è un'altra scheda da aprire, e nessuno a cui dare la passiva.
	var alone := s.char_order.size() == 1
	%Tabs.visible = not alone
	%Passive.visible = not alone
	for i in %Tabs.get_child_count():
		var tab: Button = %Tabs.get_child(i)
		tab.visible = i < s.char_order.size()
		if not tab.visible:
			continue
		tab.text = Crew.short_name(s.char_order[i], s.char_order.size())
	refresh_looks()
	_show(id)
	visible = true


## I ritratti sulle linguette e il pulsante dell'aspetto, che c'è solo per chi ne ha uno nuovo.
func refresh_looks() -> void:
	if _state == null:
		return
	for i in _state.char_order.size():
		%Tabs.get_child(i).icon = Looks.portrait(_state.char_order[i]) if _state.char_order.size() <= Crew.WIDE else null
	_show_look()


func _show_look() -> void:
	%Look.visible = shown_id in Looks.owned
	%Look.text = Db.text("scheda.aspetto.vecchio" if shown_id in Looks.worn else "scheda.aspetto.nuovo")


func close() -> void:
	visible = false
	closed.emit()


func _show(id: StringName) -> void:
	shown_id = id
	_show_look()
	%Tabs.get_child(_state.char_order.find(id)).button_pressed = true
	var fighting := id == _state.active()
	%Role.text = Db.text("scheda.combatte" if fighting else "scheda.supporto") % Db.text("personaggi.%s.nome" % id)
	if fighting and Abilities.hero_damage(_state) > 0.0:
		%Role.text += " " + _damage()
	%Band.text = _bands()
	%Artifact.visible = _state.artifact != &""
	if _state.artifact != &"":
		var used := _combat != null and _combat.artifact_used
		%Artifact.text = Db.text("scheda.artefatto.usato" if used else "scheda.artefatto") % [
				Db.text("artefatti.%s.nome" % _state.artifact), Db.text("artefatti.%s.effetto" % _state.artifact)]
	var data := Db.character(id)
	_show_part(%Ability, "abilita", data.abilita.id, fighting)
	_show_part(%Growth, "crescita", data.crescita.id, fighting)
	_show_part(%Passive, "passiva", data.passiva.id, Abilities.is_passive_on(_state, id))
	if Abilities.is_passive_on(_state, id) and _band_state(Abilities.helping_band(_state, id)) == "coperta":
		# Il Marchio non ne segna altri, ma chi è già segnato lo resta.
		var still_works: bool = data.passiva.id == &"marchio"
		%Passive.mark(false, Db.text("scheda.coperta.marchio") if still_works
				else Db.text("scheda.coperta") % Db.text("fascia.%s" % Abilities.helping_band(_state, id)), still_works)
	if fighting and not _is_lantern_on() and Abilities.is_bar_still(_state, _lit_homes()):
		%Growth.mark(true, Db.text("scheda.attiva.lanterna" if _is_lantern_ready() else "scheda.attiva.ferma"))
	%Growth.visible = not _state.is_vigil()
	%Growth.show_bar(_state.growth[id], Crew.growth_text(_state, id))
	if data.abilita.id == &"fissare" and fighting and _combat != null:
		%Ability.show_live(Db.text("scheda.fissare.colpi") % [
				_combat.attacks.focus_stacks, _percent(_combat.attacks.focus_bonus())])
	if _combat != null:
		_show_repairs(data, fighting)


## Sutura, Quiete e Rattoppo in questo istante: quanto hanno già riparato, e se qualcuno nel Cuore li ferma.
func _show_repairs(data: Dictionary, fighting: bool) -> void:
	if fighting and data.abilita.id == &"sutura":
		%Ability.show_live(_repaired(&"sutura", Abilities.suture_cap(_state)))
	if fighting and data.crescita.id == &"quiete" and not _combat.heart_calm:
		%Growth.mark(true, Db.text("scheda.quiete.ferma"))
	if data.passiva.id == &"rattoppo" and Abilities.is_passive_on(_state, shown_id):
		%Passive.show_live(_repaired(&"rattoppo", Abilities.patch_cap(_state)))
		if not _combat.heart_calm:
			%Passive.mark(false, Db.text("scheda.rattoppo.ferma"), true)


func _repaired(source: StringName, cap: float) -> String:
	return Db.text("scheda.riparate") % [_tenths(_combat.repaired.get(source, 0.0)), Db.number(cap),
			_tenths(_combat.total_repaired()), Db.number(Abilities.repair_cap(_state))]


func _show_part(part: SheetPart, kind: String, part_id: StringName, on: bool) -> void:
	var path := "scheda.%s." % part_id
	part.show_texts(Db.text("scheda." + kind) % Db.text(path + "nome"), Db.text(path + "spiega"), _now(part_id))
	part.mark(on, Db.text("scheda.attiva") if on else _when(kind))
	var cards: Array[StringName] = []
	for card: StringName in CARDS[part_id]:
		var works: bool = _state.synergy_on(card) if Db.card(card).tipo == &"sincronia" else _state.has_card(card)
		if works and (on or card in ALWAYS_CARDS):
			cards.append(card)
	part.show_cards(cards)


## Quando vale una parte spenta. Abilità e crescita valgono nei round in cui il personaggio combatte,
## la passiva in tutti gli altri, se la luce accende la sua fascia.
func _when(kind: String) -> String:
	var rounds := _state.rounds_of(shown_id)
	if kind != "passiva":
		return Db.text("scheda.vale" if _state.round < rounds.x else "scheda.valeva") % [rounds.x, rounds.y]
	if shown_id != _state.active():
		return Db.text("scheda.spenta") % Db.text("fascia.%s" % Db.character(shown_id).fascia)
	if rounds.y < _state.total_rounds():
		return Db.text("scheda.vale.dal") % (rounds.y + 1)
	return Db.text("scheda.valeva.fino") % (rounds.x - 1)


## Il potenziamento del danno di chi combatte: non sta in nessuna delle tre parti.
func _damage() -> String:
	var id: StringName = Db.hero_upgrades_of(shown_id).filter(func(upgrade: StringName) -> bool:
		return "bonus_danno" in Db.hero_upgrade(upgrade))[0]
	return Db.text("scheda.danno") % [Db.text("potenziamenti_eroe.%s.nome" % id), _percent(Abilities.hero_damage(_state))]


## I valori di adesso di una parte, carte e potenziamenti compresi.
func _now(part_id: StringName) -> String:
	var s := _state
	var data := Db.character(shown_id)
	var text := Db.text("scheda.%s.adesso" % part_id)
	match part_id:
		&"fossa":
			return text % [Db.number(Abilities.fossa_wait_s(s)), Abilities.fossa_targets(s),
					Db.number(Abilities.fossa_duration_s(s, false)), Db.number(Abilities.fossa_duration_s(s, true))]
		&"anime":
			return text % [_percent(Abilities.anime_per_death(s)), _where(),
					_percent(Abilities.growth_damage(s, shown_id)), Db.number(Abilities.fossa_wait_s(s))]
		&"mani":
			return (text % _limited(part_id, [Abilities.hands_s(s, false), Abilities.hands_s(s, true)])).strip_edges()
		&"fissare":
			var kept := Abilities.focus_kept(s)
			var change := Db.text("scheda.fissare.resta") % _percent(kept) if kept > 0.0 else Db.text("scheda.fissare.zero")
			return text % [_percent(Abilities.focus_per_hit(s)), _percent(data.abilita.bonus_max), change]
		&"visioni":
			return text % [_percent(Abilities.visioni_per_hit(s)), data.crescita.dal_colpo,
					_percent(Abilities.visioni_per_death(s)), _where(), roundi(Abilities.growth_damage(s, shown_id) * 100.0)]
		&"marchio":
			return (text % _limited(part_id, [Abilities.passive_vulnerability(s, shown_id) * 100.0])).strip_edges()
		&"lama_di_luce":
			return text % _percent(Abilities.blade_damage(s, 2))
		&"veglia":
			return text % [_percent(Abilities.veglia_per_death(s)), _where(),
					_percent(Abilities.growth_damage(s, shown_id)), Abilities.beam_targets(s)]
		&"risacca":
			var push := _limited(part_id, [Abilities.push_m(s, false), Abilities.push_m(s, true)])
			# Vicino al limite dal faro la spinta si ferma prima: va detto prima della forza, che resta ultima.
			push.insert(2, Db.number(Db.rules().limiti.risacca_fino_a_m))
			return (text % push).strip_edges()
		&"sutura":
			return text % [_tenths(Abilities.suture_repair(s)), Db.number(Abilities.suture_cap(s))]
		&"quiete":
			# La barra sale di continuo: senza arrotondare si leggerebbero sempre i decimali.
			return text % [_percent(Abilities.quiete_per_s(s)), roundi(Abilities.growth_damage(s, shown_id) * 100.0),
					roundi(data.crescita.bonus_sutura * s.growth[shown_id] * 100.0)]
		&"rattoppo":
			var patch := _limited(part_id, [Abilities.patch_per_s(s)])
			patch.insert(1, Db.number(Abilities.patch_cap(s)))
			return (text % patch).strip_edges()
		&"amo":
			return text % [Db.number(Abilities.hook_to_m(s.light)), Db.number(Abilities.hook_s(s, false, true)), Db.number(Abilities.hook_s(s, true, true)),
					Db.number(snappedf(Abilities.hook_wait_s(s), 0.1))]
		&"pescata":
			return text % [_percent(Abilities.pescata_per_catch(s)), _percent(Abilities.pescata_per_snap(s)), _percent(Abilities.pescata_per_hit(s)), _where(),
					roundi(Abilities.growth_damage(s, shown_id) * 100.0)]
		&"rete":
			var net := _limited(part_id, [Abilities.net_s(s, false), Abilities.net_s(s, true)])
			net.insert(2, _percent(snappedf(Abilities.net_share(s, false), 0.001)))
			net.insert(3, _percent(snappedf(Abilities.net_share(s, true), 0.001)))
			return (text % net).strip_edges()
		&"spegni":
			return text % [Db.number(Abilities.lamp_off_s(s)), Db.number(snappedf(Abilities.lamp_wait_s(s), 0.1))]
		&"silenzio":
			return text % [_percent(Abilities.silence_per_death(s)), _where(), roundi(Abilities.growth_damage(s, shown_id) * 100.0)]
		&"dito":
			return (text % _limited(part_id, [Abilities.pointing_m(s)])).strip_edges()
	return text


## Dove si riempie la barra: "nel Cuore", o "nel Cuore o sul Bordo" con una carta.
func _where() -> String:
	var places := Abilities.home_bands(_state, shown_id).map(func(band: StringName) -> String:
		return Db.text("fascia.%s.dove" % band))
	return Db.text("fascia.o").join(places)


## Le fasce del personaggio, se sono accese e cosa gli danno adesso. Una carta può dargliene un'altra.
func _bands() -> String:
	if shown_id == _state.active() and _is_lantern_on():
		return Db.text("scheda.fascia.lanterna") % _percent(
				Abilities.home_damage(_state, Db.character(shown_id).fascia))
	var groups := PackedStringArray()
	# Le accese per ultime: il bonus che segue è il loro.
	for state: String in ["spenta", "coperta", "accesa"]:
		var names := Abilities.home_bands(_state, shown_id) \
				.filter(func(band: StringName) -> bool: return _band_state(band) == state) \
				.map(func(band: StringName) -> String: return Db.text("fascia.%s" % band))
		if not names.is_empty():
			var is_dark := Bands.DARK in Abilities.home_bands(_state, shown_id) and state == "accesa"
			groups.append(Db.text("scheda.fascia.buio" if is_dark else "scheda.fascia.%s%s" % [state, ".tutte" if names.size() > 1 else ""])
					% _list(names))
	var gives := ""
	if shown_id != _state.active():
		# La forza è della luce scelta: vale anche mentre la fascia è coperta.
		if Abilities.is_passive_on(_state, shown_id):
			gives = Db.text("scheda.fascia.forza") % Db.number(_state.light_strength())
	elif _lit_homes().is_empty():
		gives = Db.text("scheda.fascia.niente.lanterna" if _is_lantern_ready() else "scheda.fascia.niente")
	else:
		gives = Db.text("scheda.fascia.danno") % _percent(Abilities.home_damage(_state, _lit_homes()[0]))
	return (Db.text("scheda.fascia") % [", ".join(groups), gives]).strip_edges()


## «Centro», «Centro e Bordo», «Centro, Bordo e Cuore».
func _list(names: Array) -> String:
	if names.size() < 2:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + Db.text("scheda.fascia.e") + names[-1]


## Vero mentre la Lanterna rossa fa valere ogni fascia accesa come quella di chi combatte.
func _is_lantern_on() -> bool:
	return _combat != null and _combat.is_artifact_on(&"lanterna_rossa")


## Vero se in questo round la si può ancora usare.
func _is_lantern_ready() -> bool:
	return _state.artifact == &"lanterna_rossa" and (_combat == null or not _combat.artifact_used)


## Come si trova adesso una fascia: spenta se la luce scelta non ci arriva, coperta se in questo momento del
## combattimento qualcuno accorcia la luce e la nasconde.
func _band_state(band: StringName) -> String:
	# Il buio c'è sempre.
	if band == Bands.DARK:
		return "accesa"
	var fights := shown_id == _state.active()
	if fights and _combat != null and _combat.is_artifact_on(&"ampolla"):
		# Per chi combatte l'Ampolla accende anche fasce che la luce scelta non ha.
		return "accesa" if _combat.is_band_lit(band) else "spenta"
	if band not in Bands.lit_in(_state.light_mode):
		return "spenta"
	var is_lit := _combat == null or (_combat.is_band_lit(band) if fights else _combat.is_band_lit_for_helpers(band))
	return "accesa" if is_lit else "coperta"


## Le fasce del personaggio che in questo momento sono accese.
func _lit_homes() -> Array[StringName]:
	return Abilities.home_bands(_state, shown_id).filter(func(band: StringName) -> bool:
		return _band_state(band) == "accesa")


## I valori di una passiva, prima sui nemici e poi sui boss, segnando quelli arrivati al limite del gioco. Alla
## fine c'è quanto barra, carte e luce la rafforzano, ma se uno è al limite quel numero non sarebbe vero.
func _limited(part_id: StringName, values: Array[float]) -> Array[String]:
	var result: Array[String] = []
	var capped := false
	for i in values.size():
		var text := Db.text("scheda.%s.valore" % part_id) % Db.number(values[i])
		if Abilities.is_passive_capped(_state, shown_id, i == 1):
			capped = true
			text = Db.text("scheda.massimo") % text
		result.append(text)
	result.append("" if capped else Db.text("scheda.forza") % Db.number(Abilities.passive_multiplier(_state, shown_id)))
	return result


## Con un decimale solo: per ciò che cambia di continuo.
func _tenths(value: float) -> String:
	return Db.number(snappedf(value, 0.1))


func _percent(share: float) -> String:
	return Db.number(share * 100.0)
