class_name Sea
## Il mare attorno all'isola del faro: dov'è la costa, i suoi colori e il moto delle onde. Lo disegna
## fog.gdshader, che è già a tutto schermo, al posto del buio oltre la costa.
## Solo due colori, a quadretti: le onde sono linee spezzate che si disfano in puntini.

## Lato di sea.png, il disegno delle onde fatto da tools/make_sea.gd, in quadretti. Si ripete. Rosso: quanto
## si è vicini a una cresta; verde: quando quella cresta si spezza; blu: dove il mare è più mosso.
const PATTERN_CELLS := 256
const DEEP := Color(0.020, 0.028, 0.043)
const WAVE := Color(0.082, 0.118, 0.150)

## La luce più larga arriva a 10 metri, 120 pixel: la costa sta sempre un po' oltre, e mai oltre 10,8 metri.
const COAST_PX := Vector2(121.6, 129.4)
const COAST_POINTS := 128
## Le punte dell'isola, in gradi, tutte alla distanza massima. Tra una e l'altra la riva va dritta: è un
## poligono storto, non un cerchio.
const HEADLANDS: Array[float] = [12.0, 47.0, 80.0, 118.0, 151.0, 190.0, 222.0, 259.0, 292.0, 330.0]
## Insenature accanto alle punte: da che parte e quanto sono larghe, in gradi, e quanto entrano, in pixel.
const INLETS: Array[Vector3] = [
	Vector3(20, 9, 6), Vector3(72, 8, 7), Vector3(126, 10, 8), Vector3(183, 8, 6), Vector3(230, 10, 8),
	Vector3(266, 7, 6), Vector3(299, 9, 7), Vector3(337, 7, 6),
]
## Dentini della riva: quanti per giro, di quanti pixel, da dove cominciano.
const TEETH: Array[Vector3] = [Vector3(29, 0.7, 1.3), Vector3(47, 0.7, 5.2)]
## Scogli davanti ai tratti dritti: da che parte, in gradi, distanza dal faro e mezza lunghezza, in pixel.
const ROCKS: Array[Vector3] = [
	Vector3(31, 126.2, 5.0), Vector3(99, 126.2, 6.5), Vector3(170, 126.2, 7.0), Vector3(241, 126.2, 5.0),
	Vector3(312, 126.2, 7.0),
]
## Mezza larghezza di ogni scoglio, dal faro verso il largo.
const ROCK_HALF_PX := 2.8

## Quadretti al secondo della corrente. Va sempre dallo stesso verso: niente si accende e si spegne.
const DRIFT := 0.35
## Ogni quanti quadretti di corrente le creste si spezzano e si riformano. Divide PATTERN_CELLS.
const SWELL_STEPS := 16
## Con meno lampi il mare va più piano di tante volte.
const GENTLE_SLOWDOWN := 3.0


## Distanza della costa dal faro, in pixel, per COAST_POINTS direzioni a partire da destra.
static func coast_px() -> PackedFloat32Array:
	var coast := PackedFloat32Array()
	for i in COAST_POINTS:
		var turn := 360.0 * i / COAST_POINTS
		var depth := 0.0
		for inlet in INLETS:
			var aside := absf(wrapf(turn - inlet.x, -180.0, 180.0)) / (inlet.y / 2.0)
			depth = maxf(depth, inlet.z * smoothstep(1.0, 0.5, aside))
		var px := _straight_px(turn) - depth
		for tooth in TEETH:
			px += tooth.y * sin(tooth.x * deg_to_rad(turn) + tooth.z)
		coast.append(clampf(px, COAST_PX.x, COAST_PX.y))
	return coast


## Gli scogli, in pixel dal faro: x, y e mezza lunghezza.
static func rocks_px() -> PackedVector3Array:
	var rocks := PackedVector3Array()
	for rock in ROCKS:
		var place := Vector2.from_angle(deg_to_rad(rock.x)) * rock.y
		rocks.append(Vector3(place.x, place.y, rock.z))
	return rocks


## La riva dritta tra le due punte ai lati di `turn`, in gradi.
static func _straight_px(turn: float) -> float:
	for i in HEADLANDS.size():
		var from := HEADLANDS[i - 1]
		var half := fposmod(HEADLANDS[i] - from, 360.0) / 2.0
		var along := fposmod(turn - from, 360.0)
		if along <= half * 2.0:
			return COAST_PX.y * cos(deg_to_rad(half)) / cos(deg_to_rad(along - half))
	return COAST_PX.y


## Di quanti quadretti la corrente ha spostato il disegno. Agli spostamenti interi pensa lo shader.
static func drift(time_s: float) -> float:
	return fposmod(DRIFT * time_s, PATTERN_CELLS)
