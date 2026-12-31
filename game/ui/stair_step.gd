class_name StairStep
extends Button
## Un gradino della scala: il lume, il numero della notte, il titolo e com'è andata. Una notte chiusa non si tocca e
## non dice altro che il suo numero.

const PIXEL := 2.0
## Dove sta il lume, da sinistra e dal fondo.
const LAMP_AT := Vector2(8, 2)
## Il centro della fiamma, da cui parte la luce.
const FLAME_AT := LAMP_AT + Vector2(4, 5) * PIXEL
## Il lume, un segno per quadretto: ferro, vetro e fiamma.
const LAMP: Array[String] = [
	"...##...",
	"..#..#..",
	"..####..",
	".######.",
	".#oooo#.",
	".#oFFo#.",
	".#oFFo#.",
	".#oFFo#.",
	".#oooo#.",
	".######.",
	"########",
]
const LIT := {"#": Color(0.639, 0.42, 0.169), "o": Color(0.949, 0.706, 0.361), "F": Color(1.0, 0.941, 0.784)}
const WAITING := {"#": Color(0.949, 0.706, 0.361), "o": Color(0.078, 0.063, 0.043), "F": Color(0.078, 0.063, 0.043)}
const CLOSED := {"#": Color(0.165, 0.216, 0.259), "o": Color(0.03, 0.04, 0.055), "F": Color(0.03, 0.04, 0.055)}
## Tutti così a campagna finita.
const OUT := {"#": Color(0.36, 0.43, 0.49), "o": Color(0.05, 0.065, 0.085), "F": Color(0.05, 0.065, 0.085)}
const KNOWN_COLOUR := Color(1.0, 0.941, 0.784)
const WAITING_COLOUR := Color(0.949, 0.706, 0.361)
const CLOSED_COLOUR := Color(0.47, 0.54, 0.6)
const OVER_COLOUR := Color(0.9, 0.95, 0.98)
## Quanto dista dal bordo destro la luna rossa delle notti vinte in Esperto, e quanto posto le lasciano le scritte.
const MOON_PX := 24.0
const MOON_ROOM_PX := 30.0
## In Esperto il numero sta sulla porta: dove comincia la porta, e di quanto si abbassa il numero.
const DOOR_AT := Vector2(31, 2)
const DOOR_NUMBER_PX := 14.0

var _lamp := CLOSED
var _has_moon := false
var _has_door := false
var _is_won := false


## `night` è un numero di partita, vedi Expert. `run_round`: il round a cui è arrivata, se è quella in corso, altrimenti 0. `is_over`: la campagna è finita.
func setup(night: int, profile: Dictionary, run_round: int, is_over: bool) -> void:
	var is_open := Campaign.is_open(profile, night)
	var is_won := Campaign.is_won(profile, night)
	disabled = not is_open
	mouse_filter = MOUSE_FILTER_PASS if is_open else MOUSE_FILTER_IGNORE
	_lamp = OUT if is_over else LIT if is_won else WAITING if is_open else CLOSED
	var colour := OVER_COLOUR if is_over else KNOWN_COLOUR if is_won else WAITING_COLOUR if is_open else CLOSED_COLOUR
	var title := Story.title(Expert.base(night)) if is_open else Db.text("campagna.ignoto")
	var state := ""
	%Note.text = ""
	if run_round > 0:
		state = Db.text("campagna.in_corso") % run_round
		%Note.text = state
	elif is_won and Campaign.has_aid_mark(profile, night):
		state = Db.text("campagna.vinta.scorta")
		%Note.text = Db.text("campagna.scorta.segno")
	elif is_open:
		state = Db.text("campagna.vinta" if is_won else "campagna.da_giocare")
	_has_door = Expert.is_on(night)
	_is_won = is_won
	_has_moon = is_won and _has_door
	%Number.offset_top = DOOR_NUMBER_PX if _has_door else 0.0
	%Texts.offset_right = -MOON_ROOM_PX if _has_moon else -PIXEL
	%Number.text = str(Expert.base(night))
	%Title.text = title
	%Note.visible = not %Note.text.is_empty()
	for label: Label in [%Number, %Title]:
		label.add_theme_color_override("font_color", colour)
	accessibility_name = ", ".join([Db.text("campagna.notte") % Expert.base(night), title, state].filter(
			func(part: String) -> bool: return not part.is_empty()))
	queue_redraw()


## Il gradino della notte raccontata nel riquadro.
func mark(is_chosen: bool) -> void:
	theme_type_variation = &"StepChosen" if is_chosen else &"Step"


func _draw() -> void:
	var from := Vector2(LAMP_AT.x, size.y - LAMP_AT.y - LAMP.size() * PIXEL)
	for y in LAMP.size():
		for x in LAMP[y].length():
			if LAMP[y][x] != ".":
				draw_rect(Rect2(from + Vector2(x, y) * PIXEL, Vector2(PIXEL, PIXEL)), _lamp[LAMP[y][x]])
	if _has_door:
		SkullDoor.draw(self, Vector2(DOOR_AT.x, size.y - DOOR_AT.y), _is_won)
	if _has_moon:
		Moons.draw_one(self, Vector2(size.x - MOON_PX, snappedf(size.y / 2.0, PIXEL) - Moons.SHAPE.size()), Moons.RED)
