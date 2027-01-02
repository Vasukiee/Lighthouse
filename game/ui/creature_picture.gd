class_name CreaturePicture
extends Control
## Una creatura ferma, a pixel netti: alla luce con il suo aspetto, al buio solo con gli occhi.
## Si ingrandisce di un numero intero di volte. Senza `kind` resta il buio vuoto.

const DARK := Color(0.02, 0.027, 0.04)
## Il chiarore dietro chi è alla luce, dal bordo al centro.
const GLOW: Array[Color] = [Color(0.17, 0.132, 0.075), Color(0.29, 0.218, 0.115), Color(0.42, 0.315, 0.165)]

## La Nenia non è a quadretti: il suo ritratto è una figura a più punti per quadretto, e non ha una camminata.
const WAX_PATH := "res://art/nenia/ritratto_%s.webp"
const WAX_POINTS := 3.0

@export var lit := true
## Quante volte si può ingrandire, se c'è posto.
@export var max_times := 2

var kind := &"":
	set(value):
		kind = value
		_is_wax = kind == Veil.SINGER
		_body = load((WAX_PATH % "corpo") if _is_wax else EnemyView.ART_PATH % [kind, "corpo"]) if kind != &"" else null
		_eyes = load((WAX_PATH % "occhi") if _is_wax else EnemyView.ART_PATH % [kind, "occhi"]) if kind != &"" else null
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _is_wax else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		queue_redraw()

## Chi sbuca da dietro, vedi Visit.
var guest := &"":
	set(value):
		guest = value
		_guest_body = load(EnemyView.ART_PATH % [guest, "corpo"]) if guest != &"" else null
		_guest_eyes = load(EnemyView.ART_PATH % [guest, "occhi"]) if guest != &"" else null
		queue_redraw()
## Vero per lasciare il chiarore anche senza nessuno.
var is_empty_lit := false:
	set(value):
		is_empty_lit = value
		queue_redraw()

## Di quanto è spostata, in quadretti, e quale fotogramma della camminata si vede.
var shift := Vector2i.ZERO:
	set(value):
		if value != shift:
			shift = value
			queue_redraw()
var body_frame := 0:
	set(value):
		if value != body_frame:
			body_frame = value
			queue_redraw()

## Si conservano: chi disegna non lo fa, e senza immagini resterebbe un rettangolo bianco.
var _is_wax := false
var _body: Texture2D
var _eyes: Texture2D
var _guest_body: Texture2D
var _guest_eyes: Texture2D


## La misura di un fotogramma, uguale per corpo e occhi: disegnati insieme restano allineati.
func frame_size() -> Vector2:
	if _is_wax:
		return _body.get_size() / WAX_POINTS
	@warning_ignore("integer_division")
	return Vector2(_body.get_width() / EnemyView.BODY_FRAMES, _body.get_height())


## Quante volte è ingrandita.
func times() -> int:
	var frame := frame_size()
	return clampi(floori(minf(size.x / frame.x, size.y / frame.y)), 1, max_times)


## Dove cade il disegno: al centro del riquadro, se non è spostato.
func picture_rect() -> Rect2:
	var drawn := frame_size() * times()
	return Rect2(((size - drawn) / 2.0).floor() + Vector2(shift * times()), drawn)


## Di quanti quadretti va spostata perché non si veda più.
func squares_to_leave() -> int:
	return ceili((size.x + frame_size().x * times()) / 2.0 / times()) + 1


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DARK)
	if kind == &"":
		if is_empty_lit:
			_draw_glow()
		return
	var frame := Rect2(Vector2.ZERO, frame_size())
	if lit:
		_draw_glow()
	if guest != &"":
		_draw_guest()
	if _is_wax:
		if lit:
			draw_texture_rect(_body, picture_rect(), false)
		draw_texture_rect(_eyes, picture_rect(), false)
		return
	if lit:
		draw_texture_rect_region(_body, picture_rect(), Rect2(Vector2(frame.size.x * body_frame, 0.0), frame.size))
	draw_texture_rect_region(_eyes, picture_rect(), frame)


func _draw_glow() -> void:
	var radius := minf(size.x, size.y) / 2.0
	for i in GLOW.size():
		draw_circle((size / 2.0).floor(), radius * (GLOW.size() - i) / GLOW.size(), GLOW[i])


## Alla sua destra, mezzo coperto, con i piedi alla stessa altezza. Ciò che si disegna dopo si sposta con lui.
func _draw_guest() -> void:
	@warning_ignore("integer_division")
	var frame := Rect2(0.0, 0.0, _guest_body.get_width() / EnemyView.BODY_FRAMES, _guest_body.get_height())
	var own := picture_rect()
	var drawn := frame.size * times()
	var apart := roundf((own.size.x + drawn.x) * 0.36 / times()) * times()
	var at := Rect2(Vector2(floorf(own.get_center().x - drawn.x / 2.0) + apart, maxf(0.0, own.end.y - drawn.y)), drawn)
	# In due si stringono a sinistra, finché c'è posto.
	draw_set_transform(Vector2(-floorf(clampf(at.end.x - size.x, 0.0, maxf(0.0, own.position.x))), 0.0))
	if lit:
		draw_texture_rect_region(_guest_body, at, frame)
	draw_texture_rect_region(_guest_eyes, at, frame)
