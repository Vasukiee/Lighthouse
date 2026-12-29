class_name Story
extends RefCounted
## La storia della campagna (res://data/storia.json): capitoli, titoli e pagine di ogni notte.
## Tutto ciò che restituisce è in sola lettura. Per una notte senza storia è vuoto.
## Una pagina è {testo, immagine}: come si disegna `immagine` lo sa StoryPicture.

const FILE := "res://data/storia.json"

static var _data: Dictionary = _load()


static func title(night: int) -> String:
	return _night(night).get("titolo", "")


## `part` è &"prima" o &"dopo".
static func pages(night: int, part: StringName) -> Array:
	return _night(night).get(part, [])


## {nome, notti: [prima, ultima]} del capitolo di una notte.
static func chapter_of(night: int) -> Dictionary:
	for chapter: Dictionary in _data.capitoli:
		if night >= chapter.notti[0] and night <= chapter.notti[1]:
			return chapter
	return {}


## Le notti che hanno una storia, in ordine.
static func nights() -> Array[int]:
	var result: Array[int] = []
	for key: String in _data.notti:
		result.append(key.to_int())
	result.sort()
	return result


static func _night(night: int) -> Dictionary:
	return _data.notti.get(str(night), {})


static func _load() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	# JSON legge ogni numero come float.
	for chapter: Dictionary in data.capitoli:
		chapter.notti = chapter.notti.map(func(night: float) -> int: return int(night))
	_freeze(data)
	return data


static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		for key: Variant in value:
			_freeze(value[key])
		value.make_read_only()
	elif value is Array:
		for item: Variant in value:
			_freeze(item)
		value.make_read_only()
