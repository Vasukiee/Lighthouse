class_name Coast
## La costa dell'isola: di che cosa è fatto ogni quadretto, e i suoi colori al buio. La disegna fog.gdshader;
## alla luce la roccia è coast_lit.png, sotto i corpi. Le due immagini le fa tools/make_coast.gd.

enum Kind {SEA, LAND, SPECK, TUFT, RIM, ROCK_LIGHT, ROCK_MID, ROCK_DARK, CRACK, FOAM}

## Lato di coast.png, in quadretti da CELL_PX. Rosso: il materiale; verde: quanto è lontana la riva andando
## dritti dal faro, in pixel per SHORE_STEPS; blu: quanto lì va rinforzata la linea di una fascia, da 0 a
## LINE_MORE. Più in là c'è solo mare aperto.
const CELLS := 160
const CELL_PX := 2.0
const SHORE_STEPS := 8.0
const LINE_MORE := 0.25
## A certe misure dello schermo il centro di un pixel cade proprio sul confine tra due quadretti. Lo si guarda un
## niente più in là, qui e nello shader: così la roccia alla luce e il buio sopra scelgono lo stesso quadretto.
const NUDGE_PX := 0.01
## I colori al buio, nell'ordine di Kind: netti e freddi come il mare, e sempre molto meno chiari degli occhi.
const NIGHT: Array[Color] = [
	Sea.DEEP, Color(0.030, 0.041, 0.058), Color(0.056, 0.078, 0.101), Color(0.076, 0.106, 0.134),
	Color(0.099, 0.138, 0.172), Color(0.082, 0.118, 0.150), Color(0.052, 0.075, 0.099), Color(0.032, 0.045, 0.063),
	Color(0.012, 0.017, 0.027), Sea.WAVE,
]

## I colori di giorno, nello stesso ordine.
const DAY: Array[Color] = [
	Sea.DAY_DEEP, Color("5c6b62"), Color("6d7b6e"), Color("46564f"), Color("a3aba6"), Color("8b9699"), Color("6b777d"),
	Color("4d5960"), Color("333d45"), Sea.DAY_WAVE,
]


static func is_sea(kind: int) -> bool:
	return kind == Kind.SEA or kind == Kind.FOAM


## Il centro di un quadretto di coast.png, in pixel dal faro.
static func place(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * (0.5 - CELLS / 2.0)) * CELL_PX


## I colori di tutti i materiali come li vuole lo shader.
static func colours(from: Array[Color]) -> PackedVector3Array:
	var result := PackedVector3Array()
	for colour in from:
		result.append(Vector3(colour.r, colour.g, colour.b))
	return result
