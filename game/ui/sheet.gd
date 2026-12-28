class_name CharacterSheet
extends Control
## La scheda di un personaggio, sopra la schermata di gioco: abilità, crescita e passiva con i valori
## di adesso. Legge la partita e non la cambia; a fermare il gioco ci pensa Play.

signal closed

## Le carte da leggere accanto a ogni parte. Le parti hanno l'id che hanno in personaggi.json.
const CARDS := {
	&"fossa": [&"doppia_pala", &"fossa_comune", &"fossa_luminosa"],
	&"anime": [&"fame_di_terra", &"nome_sulla_lapide"],
	&"terra_smossa": [&"fossa_luminosa", &"ultimo_metro", &"voci_nella_nebbia"],
	&"fissare": [&"terzo_occhio", &"sguardo_lungo", &"presagio", &"epitaffio", &"faro_puntato", &"occhio_nel_buio"],
	&"visioni": [&"nome_sulla_lapide", &"vetro_incrinato"],
	&"marchio": [&"epitaffio", &"voci_nella_nebbia"],
	&"fuoco_stretto": [&"stoppino_corto", &"faro_puntato", &"occhio_nel_buio"],
	&"disciplina": [&"turno_di_notte", &"cristallo"],
	&"luce_ferma": [&"fossa_luminosa", &"ultimo_metro", &"voci_nella_nebbia"],
}
## Queste agiscono anche sulla parte spenta: la barra che sale in supporto, la forza che avrà la passiva.
const ALWAYS_CARDS: Array[StringName] = [&"nome_sulla_lapide", &"voci_nella_nebbia"]

## Il personaggio della scheda aperta.
var shown_id := &""

var _state: RunState
## Il combattimento in corso, null in preparazione.
var _combat: Combat


func _ready() -> void:
	%Close.text = Db.text("scheda.chiudi")
	%Close.pressed.connect(close)
	%Tap.pressed.connect(close)
	for i in %Tabs.get_child_count():
		%Tabs.get_child(i).pressed.connect(func() -> void: _show(_state.char_order[i]))


func open(s: RunState, id: StringName, combat: Combat = null) -> void:
	_state = s
	_combat = combat
	for i in s.char_order.size():
		var tab: Button = %Tabs.get_child(i)
		tab.icon = load("res://art/%s.png" % s.char_order[i])
		tab.text = Db.text("personaggi.%s.nome" % s.char_order[i])
	_show(id)
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _show(id: StringName) -> void:
	shown_id = id
	%Tabs.get_child(_state.char_order.find(id)).button_pressed = true
	var fighting := id == _state.active()
	%Role.text = Db.text("scheda.combatte" if fighting else "scheda.supporto") % Db.text("personaggi.%s.nome" % id)
	if fighting and Abilities.hero_damage(_state) > 0.0:
		%Role.text += " " + _damage()
	var data := Db.character(id)
	_show_part(%Ability, "abilita", data.abilita.id, fighting)
	_show_part(%Growth, "crescita", data.crescita.id, fighting)
	_show_part(%Passive, "passiva", data.passiva.id, not fighting)
	%Growth.show_bar(_state.growth[id], Crew.growth_text(_state, id))
	if data.abilita.id == &"fissare" and fighting and _combat != null:
		%Ability.show_live(Db.text("scheda.fissare.colpi") % [
				_combat.attacks.focus_stacks, _percent(_combat.attacks.focus_bonus())])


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
## la passiva in tutti gli altri.
func _when(kind: String) -> String:
	var rounds := _state.rounds_of(shown_id)
	if kind != "passiva":
		return Db.text("scheda.vale" if _state.round < rounds.x else "scheda.valeva") % [rounds.x, rounds.y]
	if rounds.y < Db.rules().partita.round_totali:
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
			return text % [_percent(Abilities.anime_per_death(s)), Db.number(Abilities.anime_radius_m(s)),
					_percent(Abilities.growth_damage(s, shown_id)), Db.number(Abilities.fossa_wait_s(s))]
		&"terra_smossa":
			return text % [Db.number(data.passiva.raggio_m), _percent(Abilities.passive_slow(s, shown_id)), _power()]
		&"fissare":
			var kept := Abilities.focus_kept(s)
			var change := Db.text("scheda.fissare.resta") % _percent(kept) if kept > 0.0 else Db.text("scheda.fissare.zero")
			return text % [_percent(Abilities.focus_per_hit(s)), _percent(data.abilita.bonus_max), change]
		&"visioni":
			return text % [_percent(data.crescita.per_colpo), data.crescita.dal_colpo,
					_percent(Abilities.growth_speed(s, shown_id))]
		&"marchio":
			return text % [_percent(Abilities.passive_vulnerability(s, shown_id)), _power()]
		&"fuoco_stretto":
			return text % [Db.number(s.light), _percent(Abilities.narrow_light_damage(s))]
		&"disciplina":
			return text % [_percent(Abilities.disciplina_per_round(s)), Db.number(data.crescita.luce_max_m),
					_percent(Abilities.growth_damage(s, shown_id)), Abilities.beam_targets(s)]
		&"luce_ferma":
			return text % [_percent(Abilities.passive_slow(s, shown_id)), Db.number(data.passiva.durata_s), _power()]
	return text


func _power() -> String:
	return Db.text("scheda.forza") % Db.number(_state.passive_power(shown_id))


func _percent(share: float) -> String:
	return Db.number(share * 100.0)
