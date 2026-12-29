class_name StoryPicture
extends Control
## L'immagine di una pagina della storia, al centro del riquadro e a pixel netti: un disegno di res://art
## davanti a un chiarore, oppure solo degli occhi nel buio ("occhi:<creatura>").

const ART_PATH := "res://art/%s.png"
const EYES := "occhi:"

## Quante volte si può ingrandire, se c'è posto.
@export var max_times := 5

var id := "":
	set(value):
		id = value
		_texture = EnemyView.eyes_texture(StringName(id.trim_prefix(EYES))) if id.begins_with(EYES) else load(ART_PATH % id)
		queue_redraw()

## Si conserva: chi disegna non lo fa, e senza immagine resterebbe un rettangolo bianco.
var _texture: Texture2D


## Dove cade il disegno, ingrandito di un numero intero di volte.
func picture_rect() -> Rect2:
	var original := _texture.get_size()
	var times := clampi(floori(minf(size.x / original.x, size.y / original.y)), 1, max_times)
	return Rect2(((size - original * times) / 2.0).floor(), original * times)


func _draw() -> void:
	if _texture == null:
		return
	if not id.begins_with(EYES):
		var glow := CreaturePicture.GLOW
		for i in glow.size():
			draw_circle((size / 2.0).floor(), size.y / 2.0 * (glow.size() - i) / glow.size(), glow[i])
	draw_texture_rect(_texture, picture_rect(), false)
