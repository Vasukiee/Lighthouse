class_name OrderScreen
extends Control
## La scelta della squadra: gli occhi dei boss, senza nome, sotto ognuno il posto di chi combatterà in quei
## round, e gli eroi da toccare. Chi la usa imposta `state` prima di aggiungerla.

signal chosen(ids: Array[StringName])
## Vuole mettere o togliere l'aspetto nuovo a un eroe.
signal look_requested(hero: StringName, on: bool)

const ENTRY: PackedScene = preload("res://ui/entry.tscn")
const TILE: PackedScene = preload("res://ui/hero_tile.tscn")
## Quanto crescono le caselle degli eroi per dire chi non può mancare.
const REQUIRED_PX := 16.0

var state: RunState
## Un eroe già messo al primo posto, &"" se nessuno.
var first := &""
## Gli eroi arrivati più tardi che si possono scegliere, vedi Campaign.late_heroes().
var late: Array[StringName] = []
## Chi sta in ogni posto, &"" se è libero.
var places: Array[StringName] = []
## I posti, dal primo a combattere: toccandone uno pieno si libera.
var slots: Array[HeroTile] = []
## Id del personaggio → la casella con cui si sceglie.
var tiles: Dictionary[StringName, HeroTile] = {}
## Id del personaggio → il riquadro che lo racconta. Si vede solo quello dell'ultimo toccato.
var entries: Dictionary[StringName, Entry] = {}
## L'eroe che si sta leggendo, &"" se nessuno: il pulsante dell'aspetto è per lui.
var shown := &""


func _ready() -> void:
	%BossTitle.text = Db.text("ordine.boss") if state.night == 0 else BossRow.title(state.night)
	%Bosses.show_bosses(state.boss_order, Nights.together(state.night))
	%Confirm.text = Db.text("ordine.conferma")
	%Confirm.pressed.connect(func() -> void: chosen.emit(places))
	%Look.pressed.connect(func() -> void: look_requested.emit(shown, shown not in Looks.worn))
	%Hint.text = Db.text("ordine.tocca")
	for i in Nights.places(state.night):
		places.append(&"")
		slots.append(_add_tile(%Slots))
		slots[i].pressed.connect(func() -> void: _toggle(places[i]))
	if not Nights.required(state.night).is_empty():
		%Heroes.custom_minimum_size.y += REQUIRED_PX
	for id in Nights.heroes(state.night):
		if Db.is_late(id) and id not in late:
			continue
		tiles[id] = _add_tile(%Heroes)
		tiles[id].pressed.connect(_toggle.bind(id))
		_add_entry(id)
	_refresh()
	if first != &"":
		_toggle(first)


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
	shown = id
	%Hint.visible = false
	for other in entries:
		entries[other].visible = other == id
	(%List.get_parent() as ScrollContainer).scroll_vertical = 0


## Ridisegna i ritratti con gli aspetti di adesso.
func refresh_looks() -> void:
	_refresh()


## `refused`: si è toccato un eroe di troppo.
func _refresh(refused := false) -> void:
	var per_block: int = Db.rules().partita.round_per_blocco
	var required := Nights.required(state.night)
	var missing: Array[StringName] = required.filter(func(id: StringName) -> bool: return id not in places)
	var is_stuck := &"" not in places and not missing.is_empty()
	%Guide.text = Db.text("ordine.manca") % _names_of(missing) if is_stuck else Db.text("ordine.pieno") if refused \
			else _usual_guide(required)
	%Guide.theme_type_variation = &"Warm" if refused or is_stuck else &""
	for i in slots.size():
		var rounds := [i * per_block + 1, (i + 1) * per_block]
		# In quattro i posti sono stretti: il numero lo dice già la fila, e "Round" si legge sotto i boss.
		var caption := Db.text("ordine.turno") % ([i + 1] + rounds) if slots.size() <= Crew.WIDE \
				else Db.text("ordine.turno.stretto") % rounds
		slots[i].show_hero(places[i], caption, "", places[i] != &"")
		slots[i].disabled = places[i] == &""
	for id in tiles:
		var label := Db.text("personaggi.%s.breve" % id)
		if not required.is_empty():
			# Anche vuota, la riga tiene i ritratti alla stessa altezza.
			label += "\n" + (Db.text("ordine.obbligato") if id in required else "")
		tiles[id].show_hero(id, "", label, id in places)
		tiles[id].show_place(str(places.find(id) + 1) if id in places else "")
	%Look.visible = shown in Looks.owned
	%Look.text = Db.text("scheda.aspetto.vecchio" if shown in Looks.worn else "scheda.aspetto.nuovo")
	%Confirm.disabled = not Nights.is_team(places, state.night)


func _usual_guide(required: Array[StringName]) -> String:
	# Se vengono tutti si decide solo l'ordine.
	if places.size() == tiles.size():
		return Db.text("campagna.ordine")
	if required.is_empty():
		return Db.text("ordine.guida") % [places.size(), tiles.size()]
	return Db.text("ordine.guida.obbligati") % [places.size(), tiles.size(), _names_of(required)]


## In mezzo a una frase: "il Guardiano".
static func _names_of(ids: Array[StringName]) -> String:
	return Play.listed(ids.map(func(id: StringName) -> String:
		var name_text := Db.text("personaggi.%s.nome" % id)
		return name_text[0].to_lower() + name_text.substr(1)))
