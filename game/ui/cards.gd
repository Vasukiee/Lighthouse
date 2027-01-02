class_name CardsScreen
extends Control
## La scelta della carta quando entra un personaggio. Un tocco seleziona, il pulsante conferma.
## Chi la usa imposta `state` prima di aggiungerla.

signal chosen(id: StringName)
## Chiede altre carte. Chi la usa mostra una schermata nuova.
signal redraw_requested

const CARD: PackedScene = preload("res://ui/card.tscn")

var state: RunState
## La carta toccata, &"" finché non se ne tocca una.
var selected := &""
## Id della carta → la carta disegnata.
var entries: Dictionary[StringName, Card] = {}


func _ready() -> void:
	%Portrait.texture = Looks.portrait(state.active())
	%Lead.text = Db.text("carta.titolo")
	%Title.text = _name(state.active())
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
		_add_card(id)


func _add_card(id: StringName) -> void:
	var data := Db.card(id)
	var type := Db.text("carta.%s" % data.tipo)
	if not data.di.is_empty():
		type = type % data.di.map(_name)
	var price := ""
	if data.tipo == &"patto":
		price = Db.text("carte.%s.prezzo" % id)
		price = Db.text("carta.prezzo") % (price[0].to_lower() + price.substr(1))
	var card: Card = CARD.instantiate()
	%List.add_child(card)
	card.setup(data.tipo, data.di, load("res://art/icona_%s.png" % id), Db.text("carte.%s.nome" % id), type,
			Db.text("carte.%s.effetto" % id), price, _duration(data))
	card.tapped.connect(_select.bind(id))
	entries[id] = card


## Per quanto vale. Le sincronie hanno più casi: in due combatte sempre uno dei suoi, e valgono sempre, tranne quella che ne
## vuole uno preciso.
func _duration(card: Dictionary) -> String:
	var path := "carta.%s.durata" % card.tipo
	if "solo_con" in card:
		var hero := _name(card.solo_con)
		return Db.text(path + ".solo_con") % (hero[0].to_lower() + hero.substr(1))
	if card.tipo == &"sincronia" and state.char_order.size() == 2:
		return Db.text(path + ".in_due")
	return Db.text(path + (".solo_chi_combatte" if card.get("solo_chi_combatte", false) else ""))


func _select(id: StringName) -> void:
	selected = id
	for other in entries:
		entries[other].mark(other == id)
	%Confirm.disabled = false


static func _name(id: StringName) -> String:
	return Db.text("personaggi.%s.nome" % id)
