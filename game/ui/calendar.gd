class_name Calendar
## Il menu sa che giorno è e che ora è. Si legge l'orologio del telefono, una volta, quando si apre.

enum Moment {USUAL, LATE, FEAST}

## Mese e giorno, tutti gli anni.
const FEASTS: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(12, 24), Vector2i(12, 25), Vector2i(12, 26), Vector2i(12, 31),
]
## Da che ora è notte fonda, e da quale non più.
const LATE_H := Vector2i(1, 5)


## `now` ha month, day e hour, come Time.get_datetime_dict_from_system(). Vuoto, è un momento qualunque. La festa vince.
static func moment(now: Dictionary) -> Moment:
	if now.is_empty():
		return Moment.USUAL
	if Vector2i(now.month, now.day) in FEASTS:
		return Moment.FEAST
	return Moment.LATE if now.hour >= LATE_H.x and now.hour < LATE_H.y else Moment.USUAL


## La frase sotto il titolo.
static func motto(now: Dictionary) -> String:
	return Db.text({Moment.USUAL: "menu.motto", Moment.LATE: "menu.motto.tardi", Moment.FEAST: "menu.motto.festa"}[moment(now)])
