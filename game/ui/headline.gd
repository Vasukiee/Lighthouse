class_name Headline
extends TextureRect
## Il titolo del menu: lettere di pietra, con un faro al posto della "i". Il suo fascio passa piano sulle altre.

## Quanto dura un giro, e in quale parte del giro il fascio si accende e si spegne.
const TURN_S := 12.0
const RISE := 0.16
const FALL := 0.8
## Da dove parte la luce e dove arriva, in quadretti: dalla lanterna a oltre l'ultima lettera.
const FROM_PX := 57.0
const TO_PX := 350.0

## Con "Meno lampi" il fascio non passa: resta il chiarore intorno alla lanterna.
var gentle := false
## Quanto è accesa la lanterna, da 0 a 1: si spegne insieme a quella del menu.
var burning := 1.0
var _time := 0.0


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time = fmod(_time + delta, TURN_S)
	var part := _time / TURN_S
	material.set_shader_parameter(&"spot", lerpf(FROM_PX, TO_PX, part))
	material.set_shader_parameter(&"burning", burning)
	material.set_shader_parameter(&"power", 0.0 if gentle else smoothstep(0.0, RISE, part) * (1.0 - smoothstep(FALL, 1.0, part)))
