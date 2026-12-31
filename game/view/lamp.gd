class_name Lamp
extends RefCounted
## Il colore della luce del faro. Di solito è ambra. Con la luce della Veglia, finché un boss è in campo, è il
## complementare dei suoi occhi: il colore opposto nel cerchio, quello su cui si staccano di più. La luminosità è
## sempre la stessa, quindi si vede quanto prima.

const AMBER := Color(0.949, 0.706, 0.361)
## Quanto è vivo un complementare, da 0 a 1. Più in là alcuni sembrano insegne.
const VIVID := 0.85
## Quanto ci mette a passare da un colore all'altro, e con meno lampi.
const TURN_S := 1.2
const GENTLE_TURN_S := 2.5
## Quanto l'ambra tinge il corpo di una Nemesi, vedi nemesis_body.gdshader, e quanto si sposta con un altro colore.
const BODY_AMBER := Vector3(1.55, 1.24, 0.86)
const BODY_SHARE := 1.173


static func complement(eyes: Color) -> Color:
	var hue := fposmod(eyes.ok_hsl_h + 0.5, 1.0)
	var low := 0.0
	var high := 1.0
	for i in 24:
		var middle := (low + high) / 2.0
		if brightness(Color.from_ok_hsl(hue, VIVID, middle)) < brightness(AMBER):
			low = middle
		else:
			high = middle
	return Color.from_ok_hsl(hue, VIVID, low)


## La luce per una creatura, boss o Nemesi.
static func against(kind: StringName) -> Color:
	var data := Db.nemesis(kind) if kind in Db.nemesis_ids() else Db.boss(kind)
	return complement(Color(data.occhi.colore))


static func brightness(color: Color) -> float:
	return color.srgb_to_linear().get_luminance()


static func on_body(color: Color) -> Vector3:
	return BODY_AMBER + BODY_SHARE * Vector3(color.r - AMBER.r, color.g - AMBER.g, color.b - AMBER.b)
