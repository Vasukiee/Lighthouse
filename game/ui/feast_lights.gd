class_name FeastLights
extends Sprite2D
## Il filo di lanterne sul faro del menu, nei giorni di festa. Due fotogrammi: si accendono a turno.

const TURN_S := 0.9
const PICTURE: Texture2D = preload("res://art/uovo_lanterne.png")
## L'angolo in alto a sinistra di un fotogramma, dal centro del faro: il filo ne avvolge la torre.
const CORNER := Vector2(-17, -13)

## Con "Meno lampi" restano ferme.
var gentle := false
var _time := 0.0


func _ready() -> void:
	texture = PICTURE
	centered = false
	position = CORNER
	hframes = 2


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time = fmod(_time + delta, 2.0 * TURN_S)
	frame = 0 if gentle else int(_time / TURN_S)
