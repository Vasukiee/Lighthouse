class_name Carousel
extends RefCounted
## La musica della Nenia: una giostra che zoppica. Comincia calma; mentre lei canta tace, e la sua melodia la continua lei. Dopo ogni
## canto riparte dal tema, piena, mezzo tono più su e un poco più svelta, come caricata troppo. Caduta lei, il carillon si scarica.
## Solo musica: del combattimento legge soltanto. La tiene Play.

## Il brano e le sue due tracce, vedi Music.PARTS, e quello della fine.
const SONG := &"giostra"
const END := &"nenia/fine"
const CALM: Array[float] = [1.0, 0.0]
const FULL: Array[float] = [0.0, 1.0]
const SEMITONE := 1.0594631
## Più su di così non va, in mezzi toni: i canti hanno tre versioni, e poi si alza anche la voce.
const HIGHEST := 6
## Quanto dura la fine, in secondi, all'altezza di partenza.
const END_S := 6.6

var _combat: Combat
var _songs := 0
var _is_there := false
var _end_left := 0.0


## Quale brano si deve sentire adesso, &"" se non è affar suo. Va chiamato a ogni fotogramma.
func follow(delta: float, c: Combat) -> StringName:
	if c != _combat:
		_combat = c
		_songs = 0
		_is_there = false
		_end_left = 0.0
	if c == null or c.veil == null:
		return &""
	if c.veil.singer != null:
		_is_there = true
		_songs = c.veil.singer.songs
		return SONG
	if _is_there:
		_is_there = false
		_end_left = END_S / pitch()
	_end_left = maxf(0.0, _end_left - delta)
	return END if _end_left > 0.0 else &""


## Le tracce che si sentono: calma fino al primo canto. La fine è un file solo.
func parts() -> Array[float]:
	if _end_left > 0.0:
		return []
	return CALM if _songs == 0 else FULL


func pitch() -> float:
	return pow(SEMITONE, mini(_songs, HIGHEST))


func songs() -> int:
	return _songs
