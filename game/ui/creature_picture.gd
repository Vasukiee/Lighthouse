class_name CreaturePicture
extends Control
## Una creatura ferma, a pixel netti: alla luce con il suo aspetto, al buio solo con gli occhi.
## Si ingrandisce di un numero intero di volte. Senza `kind` resta il buio vuoto.

const DARK := Color(0.02, 0.027, 0.04)
## Il chiarore dietro chi è alla luce, dal bordo al centro.
const GLOW: Array[Color] = [Color(0.17, 0.132, 0.075), Color(0.29, 0.218, 0.115), Color(0.42, 0.315, 0.165)]

@export var lit := true
## Quante volte si può ingrandire, se c'è posto.
@export var max_times := 2

var kind := &"":
	set(value):
		kind = value
		_body = load(EnemyView.ART_PATH % [kind, "corpo"]) if kind != &"" else null
		_eyes = load(EnemyView.ART_PATH % [kind, "occhi"]) if kind != &"" else null
		queue_redraw()

## Si conservano: chi disegna non lo fa, e senza immagini resterebbe un rettangolo bianco.
var _body: Texture2D
var _eyes: Texture2D


## La misura di un fotogramma, uguale per corpo e occhi: disegnati insieme restano allineati.
func frame_size() -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(_body.get_width() / EnemyView.BODY_FRAMES, _body.get_height())


## Dove cade il disegno, al centro del riquadro.
func picture_rect() -> Rect2:
	var frame := frame_size()
	var times := clampi(floori(minf(size.x / frame.x, size.y / frame.y)), 1, max_times)
	return Rect2(((size - frame * times) / 2.0).floor(), frame * times)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DARK)
	if kind == &"":
		return
	var frame := Rect2(Vector2.ZERO, frame_size())
	if lit:
		var radius := minf(size.x, size.y) / 2.0
		for i in GLOW.size():
			draw_circle((size / 2.0).floor(), radius * (GLOW.size() - i) / GLOW.size(), GLOW[i])
		draw_texture_rect_region(_body, picture_rect(), frame)
	draw_texture_rect_region(_eyes, picture_rect(), frame)
