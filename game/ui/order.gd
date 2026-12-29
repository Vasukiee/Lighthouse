class_name OrderScreen
extends Control
## La scelta dell'ordine: gli occhi dei boss, senza nome, e i personaggi da toccare in sequenza.
## Chi la usa imposta `state` prima di aggiungerla.

signal chosen(ids: Array[StringName])

const ENTRY: PackedScene = preload("res://ui/entry.tscn")

var state: RunState
## I personaggi toccati finora.
var order: Array[StringName] = []
## Id del personaggio → il suo riquadro.
var entries: Dictionary[StringName, Entry] = {}


func _ready() -> void:
	var per_block: int = Db.rules().partita.round_per_blocco
	%BossTitle.text = Db.text("ordine.boss")
	for i in state.boss_order.size():
		var cell := %Bosses.get_child(i)
		cell.get_node("Eyes").texture = EnemyView.eyes_texture(state.boss_order[i])
		cell.get_node("Round").text = Db.text("ordine.round") % ((i + 1) * per_block)
	%Guide.text = Db.text("ordine.guida") % per_block
	%Confirm.text = Db.text("ordine.conferma")
	%Confirm.pressed.connect(func() -> void: chosen.emit(order))
	for id in Db.ids(&"personaggi"):
		_add_entry(id)
	_refresh()


func _add_entry(id: StringName) -> void:
	var data := Db.character(id)
	var path := "personaggi.%s." % id
	var role := Db.text(path + "ruolo")
	var entry: Entry = ENTRY.instantiate()
	%List.add_child(entry)
	entry.setup(load("res://art/%s.png" % id), Db.text(path + "nome"), Db.text("ordine.statistiche") % [
			role[0].to_lower() + role.substr(1), Db.text("fascia.%s" % data.fascia), Db.number(data.danno), Db.number(data.colpi_s)])
	entry.add_line(Db.text(path + "abilita"))
	entry.add_line(Db.text("ordine.crescita") % Db.text(path + "crescita"))
	entry.add_line(Db.text("ordine.passiva") % Db.text(path + "passiva"))
	entry.tappable = true
	entry.tapped.connect(_toggle.bind(id))
	entries[id] = entry


## Un secondo tocco toglie il personaggio, e chi veniva dopo avanza di un posto.
func _toggle(id: StringName) -> void:
	if id in order:
		order.erase(id)
	else:
		order.append(id)
	_refresh()


func _refresh() -> void:
	var per_block: int = Db.rules().partita.round_per_blocco
	for id in entries:
		var place := order.find(id)
		entries[id].mark(place >= 0, "" if place < 0 else
				Db.text("ordine.turno") % [place * per_block + 1, (place + 1) * per_block])
	%Confirm.disabled = order.size() < entries.size()
