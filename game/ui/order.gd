class_name OrderScreen
extends Control
## La scelta della squadra: gli occhi dei boss, senza nome, sotto ognuno il posto di chi combatterà in quei
## round, e gli eroi da toccare. Chi la usa imposta `state` prima di aggiungerla.

signal chosen(ids: Array[StringName])

const ENTRY: PackedScene = preload("res://ui/entry.tscn")
const TILE: PackedScene = preload("res://ui/hero_tile.tscn")

var state: RunState
## Chi sta in ogni posto, &"" se è libero.
var places: Array[StringName] = []
## I posti, dal primo a combattere: toccandone uno pieno si libera.
var slots: Array[HeroTile] = []
## Id del personaggio → la casella con cui si sceglie.
var tiles: Dictionary[StringName, HeroTile] = {}
## Id del personaggio → il riquadro che lo racconta. Si vede solo quello dell'ultimo toccato.
var entries: Dictionary[StringName, Entry] = {}


func _ready() -> void:
	var per_block: int = Db.rules().partita.round_per_blocco
	%BossTitle.text = Db.text("ordine.boss" if state.night == 0 else "campagna.boss")
	for i in %Bosses.get_child_count():
		var cell: Control = %Bosses.get_child(i)
		cell.visible = i < state.boss_order.size()
		if not cell.visible:
			continue
		cell.get_node("Eyes").texture = EnemyView.eyes_texture(state.boss_order[i])
		cell.get_node("Round").text = Db.text("ordine.round") % ((i + 1) * per_block)
	%Confirm.text = Db.text("ordine.conferma")
	%Confirm.pressed.connect(func() -> void: chosen.emit(places))
	%Hint.text = Db.text("ordine.tocca")
	for i in Nights.places(state.night):
		places.append(&"")
		slots.append(_add_tile(%Slots))
		slots[i].pressed.connect(func() -> void: _toggle(places[i]))
	for id in Nights.heroes(state.night):
		tiles[id] = _add_tile(%Heroes)
		tiles[id].pressed.connect(_toggle.bind(id))
		_add_entry(id)
	_refresh()


func _add_tile(row: Control) -> HeroTile:
	var tile: HeroTile = TILE.instantiate()
	row.add_child(tile)
	return tile


func _add_entry(id: StringName) -> void:
	var data := Db.character(id)
	var path := "personaggi.%s." % id
	var role := Db.text(path + "ruolo")
	var entry: Entry = ENTRY.instantiate()
	%List.add_child(entry)
	entry.setup(null, Db.text(path + "nome"), Db.text("ordine.statistiche") % [
			role[0].to_lower() + role.substr(1), Db.text("fascia.%s" % data.fascia), Db.number(data.danno), Db.number(data.colpi_s)])
	entry.add_line(Db.text(path + "abilita"))
	entry.add_line(Db.text("ordine.crescita") % Db.text(path + "crescita"))
	entry.add_line(Db.text("ordine.passiva") % Db.text(path + "passiva"))
	entry.visible = false
	entries[id] = entry


## Il primo tocco lo mette nel primo posto libero, il secondo lo toglie e lascia lì il vuoto. Senza posti lo
## si legge soltanto.
func _toggle(id: StringName) -> void:
	if id == &"":
		return
	var full := false
	if id in places:
		places[places.find(id)] = &""
	elif &"" in places:
		places[places.find(&"")] = id
	else:
		full = true
	_read(id)
	_refresh(full)


func _read(id: StringName) -> void:
	%Hint.visible = false
	for other in entries:
		entries[other].visible = other == id
	(%List.get_parent() as ScrollContainer).scroll_vertical = 0


## `refused`: si è toccato un eroe di troppo.
func _refresh(refused := false) -> void:
	var per_block: int = Db.rules().partita.round_per_blocco
	# Se vengono tutti si decide solo l'ordine.
	var usual := Db.text("campagna.ordine") if places.size() == tiles.size() \
			else Db.text("ordine.guida") % [places.size(), tiles.size()]
	%Guide.text = Db.text("ordine.pieno") if refused else usual
	%Guide.theme_type_variation = &"Warm" if refused else &""
	for i in slots.size():
		var rounds := [i * per_block + 1, (i + 1) * per_block]
		# In quattro i posti sono stretti: il numero lo dice già la fila.
		var caption := Db.text("ordine.turno") % ([i + 1] + rounds) if slots.size() <= Crew.WIDE \
				else Db.text("campagna.turno") % rounds
		slots[i].show_hero(places[i], caption, "", places[i] != &"")
		slots[i].disabled = places[i] == &""
	for id in tiles:
		tiles[id].show_hero(id, "", Db.text("personaggi.%s.breve" % id), id in places)
		tiles[id].show_place(str(places.find(id) + 1) if id in places else "")
	%Confirm.disabled = &"" in places
