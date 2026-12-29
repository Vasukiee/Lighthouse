class_name CardStrip
extends HBoxContainer
## Le icone delle carte possedute. Toccandone una si apre, ritoccandola si chiude.

## La carta aperta è cambiata: &"" se nessuna lo è.
signal opened(id: StringName)

const IDLE_ALPHA := 0.45
## Lo spazio tra due icone. Quando ci sono tutte e quattro non ce n'è.
const GAP_PX := 6

## Le carte mostrate, da sinistra, chi è attivo e la luce scelta: finché non cambiano non si tocca nulla.
var _cards: Array[StringName] = []
var _active := &""
var _light := &""


func _ready() -> void:
	for i in get_child_count():
		var button: Button = get_child(i)
		button.toggled.connect(func(on: bool) -> void:
			# Passando da una all'altra si spegne anche la prima: conta solo quella che si accende.
			if on or not get_children().any(func(other: Button) -> bool: return other.button_pressed):
				opened.emit(_cards[i] if on else &""))


func show_state(s: RunState) -> void:
	var cards: Array[StringName] = s.cards.duplicate()
	if s.char_card != &"":
		cards.push_front(s.char_card)
	if cards == _cards and s.active() == _active and s.light_mode == _light:
		return
	close()
	_cards = cards
	_active = s.active()
	_light = s.light_mode
	add_theme_constant_override("separation", GAP_PX if cards.size() < get_child_count() else 0)
	for i in get_child_count():
		var button: Button = get_child(i)
		button.visible = i < cards.size()
		if not button.visible:
			continue
		var icon: TextureRect = button.get_node("Icon")
		icon.texture = load("res://art/icona_%s.png" % cards[i])
		# Una sincronia può dormire: dipende da chi combatte e dalla luce.
		var works: bool = Db.card(cards[i]).tipo != &"sincronia" or s.synergy_on(cards[i])
		icon.modulate.a = 1.0 if works else IDLE_ALPHA


## I pulsanti delle carte possedute, da sinistra.
func shown_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for button: Button in get_children():
		if button.visible:
			result.append(button)
	return result


## Chiude la carta aperta, se c'è.
func close() -> void:
	for button: Button in get_children():
		button.button_pressed = false
