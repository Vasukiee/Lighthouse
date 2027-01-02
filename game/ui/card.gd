class_name Card
extends PanelContainer
## Una carta larga, per la scelta: a sinistra chi riguarda e il suo disegno, a destra i testi. La cornice dice il tipo e
## viene da tools/make_cards.gd: toccandola si cambia solo immagine.

signal tapped

## Tipo → i bordi della cornice che non si stirano, da sinistra in senso orario. Pezzi interi, a quadretti di 2.
const MARGINS: Dictionary[StringName, Vector4i] = {
	&"personaggio": Vector4i(82, 60, 24, 12),
	&"sincronia": Vector4i(88, 116, 6, 12),
	&"patto": Vector4i(18, 44, 108, 8),
}
## Tipo → dove stanno i testi: a sinistra, in alto, a destra, in basso.
const TEXTS: Dictionary[StringName, Vector4i] = {
	&"personaggio": Vector4i(86, 12, 5, 6), &"sincronia": Vector4i(90, 3, 5, 8), &"patto": Vector4i(82, 4, 12, 2),
}
## Tipo → l'angolo dell'icona e quante unità è un suo punto.
const ICONS: Dictionary[StringName, Vector3i] = {
	&"personaggio": Vector3i(8, 46, 4), &"sincronia": Vector3i(18, 47, 3), &"patto": Vector3i(12, 10, 4),
}
## Fin dove arrivano l'icona e la catena: i testi corti non fanno la carta più bassa.
const LEAST: Dictionary[StringName, float] = {&"personaggio": 118.0, &"sincronia": 128.0, &"patto": 76.0}
## I busti: larghi 18 punti e alti quanto dice il tipo, da 2 unità. Dove poggiano, uno per personaggio della carta.
const BUST_PX := 18
const SHELVES := {&"personaggio": [Rect2(22, 8, 36, 36)], &"sincronia": [Rect2(2, 14, 36, 30), Rect2(46, 14, 36, 30)]}
## La colonna da cui comincia il busto in ogni ritratto.
const BUST_X: Dictionary[StringName, int] = {&"guardiano": 3, &"becchino": 0, &"cerusico": 0, &"veggente": 3,
	&"pescatore": 2, &"cieco": 1}
const ART := "res://art/%s.png"

var type := &""
var selected := false

## Spenta e scelta: la cornice e, nei patti, l'asse del prezzo.
var _frames: Array[StyleBox] = []
var _prices: Array[StyleBox] = []


func _ready() -> void:
	%Tap.pressed.connect(tapped.emit)


## `heroes` sono gli id di chi riguarda, `price` è vuoto se la carta non ne ha.
func setup(card_type: StringName, heroes: Array, icon: Texture2D, title: String, tag: String, effect: String, price: String,
		duration: String) -> void:
	type = card_type
	for end: String in ["", "_scelta"]:
		_frames.append(_frame("carta_%s%s" % [type, end], MARGINS[type]))
		_prices.append(_frame("carta_prezzo" + end, Vector4i(2, 2, 2, 2)))
	%Title.text = title
	%Tag.text = tag
	%Effect.text = effect
	%Duration.text = duration
	%Icon.texture = icon
	%Icon.position = Vector2(ICONS[type].x, ICONS[type].y)
	%Icon.size = icon.get_size() * ICONS[type].z
	var shelves: Array = SHELVES.get(type, [])
	for i in shelves.size():
		%Art.add_child(_bust(heroes[i], shelves[i]))
	%Icon.move_to_front()
	var texts := TEXTS[type]
	for i in 4:
		%Texts.add_theme_constant_override(["margin_left", "margin_top", "margin_right", "margin_bottom"][i], texts[i])
	%Body.custom_minimum_size.y = LEAST[type]
	# Il prezzo passa sopra tutta la carta, e la durata va sotto.
	if price.is_empty():
		%Band.free()
		%Below.free()
	else:
		%Price.text = price
		%Duration.reparent(%Below, false)
	mark(false)


func mark(on: bool) -> void:
	selected = on
	%Frame.add_theme_stylebox_override("panel", _frames[int(on)])
	if has_node("%Band"):
		%Band.add_theme_stylebox_override("panel", _prices[int(on)])


## Una cornice che si allarga: i bordi irregolari si ripetono, gli altri si stirano.
func _frame(id: String, margins: Vector4i) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(ART % id)
	for side in 4:
		box.set_texture_margin(side, margins[side])
		box.set_content_margin(side, 0.0)
	if type == &"patto":
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return box


func _bust(id: StringName, place: Rect2) -> TextureRect:
	var part := AtlasTexture.new()
	part.atlas = load(ART % id)
	part.region = Rect2(BUST_X[id], 0, BUST_PX, place.size.y / 2.0)
	var bust := TextureRect.new()
	bust.texture = part
	bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bust.position = place.position
	bust.size = place.size
	return bust
