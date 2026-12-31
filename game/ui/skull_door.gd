class_name SkullDoor
extends RefCounted
## La porta di una notte in Esperto, con un teschio sopra. Finché la notte non è vinta il teschio è freddo e ha due
## puntini negli occhi. Vinta, il lume li scalda e gli occhi restano vuoti.

const PIXEL := 2.0
## Da una parte e dall'altra il teschio lascia vedere l'architrave.
const SKULL_LEFT := 2
const DOOR: Array[String] = [
	".ttttttttttttt.",
	"ttttttttttttttt",
	"ssllllllllllls.",
	".sbbbdbbbdbbbss",
	"ssbbbdbbbdbbbs.",
	".siiiiiiiiiiiss",
	"ssbbbdbbbdbbbs.",
	".sbbbdbbbdbbbss",
	"ssbbbdbbbdbbbs.",
	".sbbbdbbbdbbbss",
	"ssbbbdbbbdbbbs.",
	".sbbbdbbbdbhhss",
	"ssbbbdbbbdbbbs.",
	".siiiiiiiiiiiss",
	"ssbbbdbbbdbbbs.",
	".sbbbdbbbdbbbss",
	"ssbbbdbbbdbbbs.",
	".sbbbdbbbdbbbss",
]
const SKULL: Array[String] = [
	"...#####...",
	"..#######..",
	".#########.",
	".#oo###oo#.",
	".#oe#.#eo#.",
	".-###o###-.",
	"...#####...",
	"...-#-#-...",
]
## Pietra (t sopra, s ai lati), legno (b, e d tra le assi), ferro (i), maniglia (h) e il buio sotto l'architrave (l).
const COLD := {
	"t": Color(0.235, 0.300, 0.355), "s": Color(0.150, 0.195, 0.235), "l": Color(0.012, 0.015, 0.02),
	"b": Color(0.098, 0.082, 0.072), "d": Color(0.040, 0.034, 0.032), "i": Color(0.165, 0.200, 0.230),
	"h": Color(0.30, 0.35, 0.39),
}
const WARM := {
	"t": Color(0.62, 0.44, 0.23), "s": Color(0.40, 0.285, 0.15), "l": Color(0.03, 0.02, 0.012),
	"b": Color(0.225, 0.135, 0.070), "d": Color(0.095, 0.055, 0.028), "i": Color(0.33, 0.235, 0.13),
	"h": Color(0.72, 0.52, 0.27),
}
## Osso (#, e - in ombra), orbite (o) e i puntini dentro (e).
const BONE := {
	"#": Color(0.60, 0.64, 0.63), "-": Color(0.36, 0.40, 0.42), "o": Color(0.016, 0.020, 0.028),
	"e": Color(0.80, 0.88, 0.92),
}
const BONE_WARM := {
	"#": Color(0.70, 0.58, 0.40), "-": Color(0.42, 0.32, 0.20), "o": Color(0.05, 0.03, 0.018),
	"e": Color(0.05, 0.03, 0.018),
}

## Vero se vinta → {door, skull}: le stesse per tutte le notti.
static var _textures := {}


## `foot`: dove poggia la porta, a sinistra.
static func draw(item: CanvasItem, foot: Vector2, is_won: bool) -> void:
	if is_won not in _textures:
		_textures[is_won] = {door = Pixels.texture(DOOR, WARM if is_won else COLD),
				skull = Pixels.texture(SKULL, BONE_WARM if is_won else BONE)}
	var door := foot - Vector2(0.0, DOOR.size() * PIXEL)
	# Il teschio poggia sull'architrave.
	var skull := door + Vector2(SKULL_LEFT, 1 - SKULL.size()) * PIXEL
	for part: Array in [[_textures[is_won].door, door], [_textures[is_won].skull, skull]]:
		item.draw_texture_rect(part[0], Rect2(part[1], part[0].get_size() * PIXEL), false)
