class_name ResultScreen
extends Control
## La fine della partita, o di una notte: fin dove si è arrivati e perché. Chi la usa imposta `state`,
## `discoveries` e `achievements` prima di aggiungerla.

signal retry_requested
signal menu_requested
## Solo dopo una notte.
signal campaign_requested
## Solo dopo una notte vinta, se ce n'è un'altra.
signal next_requested

const ENTRY: PackedScene = preload("res://ui/entry.tscn")
## Oltre questo numero di scoperte si dicono solo le prime due e quante sono le altre.
const MAX_NAMES := 3

var state: RunState
## Chi si è scoperto o conosciuto meglio in questa partita, nell'ordine del bestiario.
var discoveries: Array[StringName] = []
## Gli obiettivi riusciti in questa partita.
var achievements: Array[StringName] = []
## Vero se questa notte, persa senza scorta, adesso la permette: una riga lo dice a chi ricomincia sempre da qui.
var aid_available := false


func _ready() -> void:
	var won := state.phase == &"won"
	var rounds := state.total_rounds()
	%Title.text = Db.text("gioco.vinta" if won else "gioco.persa")
	# Dopo l'ultima notte della campagna la riga è un'altra.
	var victory := "fine.vinta.ultima" if state.night == Nights.total() else "fine.vinta"
	%Round.text = Db.text(victory) % rounds if won else Db.text("fine.round") % [state.round, rounds]
	%Aid.text = Db.text("fine.scorta")
	%Aid.visible = aid_available
	%Discoveries.text = _discoveries_line()
	%Discoveries.visible = not discoveries.is_empty()
	%AchievementsTitle.text = Db.text("fine.obiettivi")
	%AchievementsTitle.visible = not achievements.is_empty()
	%Achievements.visible = not achievements.is_empty()
	for id in achievements:
		var cell: HBoxContainer = %Achievement.duplicate()
		cell.get_node("Icon").texture = load("res://art/icona_%s.png" % id)
		cell.get_node("Name").text = Db.text("obiettivi.%s.nome" % id)
		cell.visible = true
		%Achievements.add_child(cell)
	%DamageTitle.text = Db.text("fine.danno")
	%EnemyTitle.text = Db.text("fine.nemico")
	%CardsTitle.text = Db.text("fine.carte" if state.artifact == &"" else "fine.carte.artefatto")
	_show_buttons(won)
	_show_damage()
	_show_enemy()
	if state.artifact != &"":
		_add_entry(state.artifact, Db.text("artefatti.%s.nome" % state.artifact), Db.text("fine.artefatto"),
				Db.text("artefatti.%s.effetto" % state.artifact))
	for id: StringName in state.stats.cards_taken:
		_add_entry(id, Db.text("carte.%s.nome" % id), "", Db.card_effect(id))


func _show_buttons(won: bool) -> void:
	var is_night := state.night != 0
	%Menu.text = Db.text("fine.menu")
	%Campaign.text = Db.text("campagna.torna")
	%Retry.text = Db.text("fine.riprova")
	%Next.text = Db.text("campagna.successiva")
	%Menu.visible = not is_night
	%Campaign.visible = is_night
	%Retry.visible = not (is_night and won)
	%Next.visible = is_night and won and state.night < Nights.count()
	if not (%Retry.visible or %Next.visible):
		%Campaign.theme_type_variation = &"Primary"
	%Menu.pressed.connect(menu_requested.emit)
	%Campaign.pressed.connect(campaign_requested.emit)
	%Retry.pressed.connect(retry_requested.emit)
	%Next.pressed.connect(next_requested.emit)


func _add_entry(id: StringName, title: String, tag: String, effect: String) -> void:
	var entry: Entry = ENTRY.instantiate()
	%Cards.add_child(entry)
	entry.setup(load("res://art/icona_%s.png" % id), title, tag)
	entry.add_line(effect)


## Le parti in percentuali intere, che insieme fanno 100. Tutte 0 se il totale è 0.
static func percentages(amounts: Array[float]) -> Array[int]:
	var total: float = amounts.reduce(func(sum: float, amount: float) -> float: return sum + amount, 0.0)
	var result: Array[int] = []
	for amount in amounts:
		result.append(floori(100.0 * amount / total) if total > 0.0 else 0)
	if total <= 0.0:
		return result
	# Ciò che avanza va a chi ha perso di più arrotondando.
	var by_rest: Array = range(amounts.size())
	by_rest.sort_custom(func(a: int, b: int) -> bool:
		return fposmod(100.0 * amounts[a] / total, 1.0) > fposmod(100.0 * amounts[b] / total, 1.0))
	var missing: int = 100 - result.reduce(func(sum: int, part: int) -> int: return sum + part, 0)
	for i in missing:
		result[by_rest[i]] += 1
	return result


func _discoveries_line() -> String:
	if discoveries.is_empty():
		return ""
	# Un nome di più parole non si spezza tra una riga e l'altra.
	var names := discoveries.map(func(id: StringName) -> String:
		return Db.text(Db.creature_path(id) + ".nome").replace(" ", "\u00a0"))
	var list := ", ".join(names)
	if names.size() > MAX_NAMES:
		list = Db.text("fine.bestiario.altre") % [names[0], names[1], names.size() - 2]
	return Db.text("fine.bestiario") % list


func _show_damage() -> void:
	var amounts: Array[float] = []
	for id in state.char_order:
		amounts.append(state.stats.damage_by_char.get(id, 0.0))
	var parts := percentages(amounts)
	for i in %Damage.get_child_count():
		var row: Control = %Damage.get_child(i)
		row.visible = i < parts.size()
		if not row.visible:
			continue
		row.get_node("Portrait").texture = load("res://art/%s.png" % state.char_order[i])
		row.get_node("Name").text = Db.text("personaggi.%s.nome" % state.char_order[i])
		row.get_node("Bar").value = parts[i]
		row.get_node("Amount").text = Db.text("fine.percento") % parts[i]


func _show_enemy() -> void:
	var taken: Dictionary = state.stats.damage_to_tower_by_enemy
	var entry: Entry = %Enemy
	if taken.is_empty():
		entry.setup(null, Db.text("fine.nessuno"))
		return
	var amounts: Array[float] = []
	for kind: StringName in taken:
		amounts.append(taken[kind])
	var worst := amounts.find(amounts.max())
	var worst_kind: StringName = taken.keys()[worst]
	entry.setup(EnemyView.eyes_texture(worst_kind), Db.text(Db.creature_path(worst_kind) + ".nome"),
			Db.text("fine.nemico.quota") % percentages(amounts)[worst])
