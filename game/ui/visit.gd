class_name Visit
extends RefCounted
## Ogni tanto una creatura del bestiario non è al suo posto: è a casa di un'altra, e da lei resta un cartello. Torna quando
## qualcuno la trova. Solo creature studiate, e non si scrive da nessuna parte.

const CHANCE := 0.125
const SIGN_MARGIN := Vector2(8.0, 4.0)
const PAPER := Color(0.79, 0.73, 0.58)
const INK := Color(0.15, 0.12, 0.09)

var away := &""
var host := &""


## `luck` dà un numero da 0 a 1. Restituisce null se sono tutti a casa.
static func roll(bestiary: Dictionary, luck: Callable) -> Visit:
	if not luck.is_valid() or luck.call() >= CHANCE:
		return null
	# Il granchio ha la campana da suonare: resta dov'è.
	var able := Db.ids(&"nemici").filter(func(id: StringName) -> bool:
		return id != BellCrab.KIND and Bestiary.level(bestiary, id) >= Bestiary.STUDIED and not Bestiary.is_new(bestiary, id))
	if able.size() < 2:
		return null
	var result := Visit.new()
	result.away = able.pop_at(mini(int(luck.call() * able.size()), able.size() - 1))
	result.host = able[mini(int(luck.call() * able.size()), able.size() - 1)]
	return result


## Il cartello al posto di chi non c'è, da mettere al centro di un riquadro.
static func make_sign() -> Control:
	var result := CenterContainer.new()
	result.set_anchors_preset(Control.PRESET_FULL_RECT)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var board := PanelContainer.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.content_margin_left = SIGN_MARGIN.x
	paper.content_margin_right = SIGN_MARGIN.x
	paper.content_margin_top = SIGN_MARGIN.y
	paper.content_margin_bottom = SIGN_MARGIN.y
	board.add_theme_stylebox_override("panel", paper)
	var words := Label.new()
	words.text = Db.text("menu.cartello")
	words.theme_type_variation = &"Small"
	words.add_theme_color_override("font_color", INK)
	board.add_child(words)
	result.add_child(board)
	return result
