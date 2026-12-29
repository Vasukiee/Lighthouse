class_name CardsScreen
extends Control
## La scelta della carta quando entra un personaggio. Un tocco seleziona, il pulsante conferma.
## Chi la usa imposta `state` prima di aggiungerla.

signal chosen(id: StringName)
## Chiede altre carte. Chi la usa mostra una schermata nuova.
signal redraw_requested

const ENTRY: PackedScene = preload("res://ui/entry.tscn")

var state: RunState
## La carta toccata, &"" finché non se ne tocca una.
var selected := &""
## Id della carta → il suo riquadro.
var entries: Dictionary[StringName, Entry] = {}


func _ready() -> void:
	%Portrait.texture = load("res://art/%s.png" % state.active())
	%Title.text = Db.text("carta.titolo") % _name(state.active())
	# Al primo round non ce ne sono ancora: la riga serve a chi entra dopo.
	%Eyes.visible = state.round > 1
	%EyesLeft.text = Db.text("carta.occhi") % Hud.shown(state.eyes) if state.eyes_back == 0 \
			else Db.text("carta.occhi.tornati") % [Hud.shown(state.eyes), state.eyes_back]
	%Guide.text = Db.text("carta.guida")
	%Redraw.text = Db.text("carta.cambia")
	%Redraw.visible = Deck.can_redraw(state)
	%Redraw.pressed.connect(redraw_requested.emit)
	%Confirm.text = Db.text("carta.conferma")
	%Confirm.disabled = true
	%Confirm.pressed.connect(func() -> void: chosen.emit(selected))
	for id in state.offered:
		_add_entry(id)


func _add_entry(id: StringName) -> void:
	var card := Db.card(id)
	var entry: Entry = ENTRY.instantiate()
	%List.add_child(entry)
	var type := Db.text("carta.%s" % card.tipo)
	if not card.di.is_empty():
		type = type % card.di.map(_name)
	entry.setup(load("res://art/icona_%s.png" % id), Db.text("carte.%s.nome" % id), type)
	entry.add_line(Db.text("carte.%s.effetto" % id), &"Label")
	if card.tipo == &"patto":
		var price := Db.text("carte.%s.prezzo" % id)
		entry.add_line(Db.text("carta.prezzo") % (price[0].to_lower() + price.substr(1)), &"Price")
	entry.add_line(Db.text("carta.%s.durata" % card.tipo + _duration_case(card)))
	entry.tappable = true
	entry.tapped.connect(_select.bind(id))
	entries[id] = entry


## Le sincronie hanno più casi. In due combatte sempre uno dei suoi, e valgono sempre.
func _duration_case(card: Dictionary) -> String:
	if card.tipo == &"sincronia" and state.char_order.size() == 2:
		return ".in_due"
	return ".solo_chi_combatte" if card.get("solo_chi_combatte", false) else ""


func _select(id: StringName) -> void:
	selected = id
	for other in entries:
		entries[other].mark(other == id)
	%Confirm.disabled = false


static func _name(id: StringName) -> String:
	return Db.text("personaggi.%s.nome" % id)
