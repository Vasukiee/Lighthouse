class_name Shanty
extends RefCounted
## Il coro dei Naufraghi: ogni tanto arrivano cantando, a tempo e con il boccale in mano. Ognuno che cade è una voce in meno, e
## l'ultimo canta da solo. Solo musica e disegni: del combattimento legge soltanto. Lo tiene Play; i disegni sono in Singer.

const WHO := &"naufrago"
## Il brano e le sue tracce, vedi Music.PARTS.
const SONG := &"coro"
const BEAT_S := 60.0 / 138.0
## Quanto spesso, tra i round in cui ce ne sono abbastanza per un coro.
const CHANCE := 0.02
const ENOUGH := 5
## Per le prove: cantano ogni volta che sono abbastanza.
const ALWAYS := "--coro"
## In che ordine le altre tracce si uniscono a quella dell'ultimo: la seconda voce, i passi, i bassi, il coro.
const JOINING: Array[int] = [1, 4, 2, 3]
## Per quanto, dopo l'ultima voce, non si sente niente.
const HUSH_S := 1.2
## Uno ogni tanti, e mezzo battito indietro agli altri.
const CLUMSY_EVERY := 4
const CLUMSY_BEATS := 0.5

static var always := ALWAYS in OS.get_cmdline_user_args()

## Quanti ne arrivano in questo round, 0 se non cantano.
var total := 0
## Quanti ne restano, arrivati o no.
var left := 0
var _combat: Combat
var _has_begun := false
var _hush_left := 0.0
## I file pronti prima che servano: a metà di un combattimento non si aspetta.
var _kept := []


## Quanti cantano in questo round, 0 se non è uno di quelli. Dipende solo dalla partita: ripresa a metà, cantano ancora.
## Con un boss mai, quella scena è sua. E mai dove gli occhi mentono: dondolando direbbero chi sono.
static func singers(s: RunState) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s.seed, s.night, s.round, "coro"])
	if not always and rng.randf() >= CHANCE:
		return 0
	if s.is_vigil() or RoundGen.is_boss_round(s.round) or FalseEyes.are_on(s):
		return 0
	var count := 0
	for group: Dictionary in RoundGen.generate(s).groups:
		count += group.enemies.count(WHO)
	for entry in RoundGen.ambush(s):
		count += int(entry.kind == WHO)
	return count if count >= ENOUGH else 0


## Quanto si sente ogni traccia, nell'ordine di Music.PARTS, quando ne restano `some` su `all`. Chi cade porta via sempre la stessa
## parte di canto, così la sua voce manca anche quando sono in tanti. La prima traccia è dell'ultimo, e non cala mai.
static func voices(some: int, all: int) -> Array[float]:
	var result: Array[float] = [float(some >= 1), 0.0, 0.0, 0.0, 0.0]
	var singing := float(some - 1) / (all - 1) * JOINING.size()
	for i in JOINING.size():
		result[JOINING[i]] = clampf(singing - i, 0.0, 1.0)
	return result


## Fa cantare chi deve, a `song_s` secondi dall'inizio del brano. Restituisce il brano, &"" se non canta nessuno. Va chiamato
## dopo Arena.advance(). `c` è null fuori dal combattimento.
func follow(delta: float, c: Combat, views: Dictionary[int, EnemyView], song_s: float) -> StringName:
	if c != _combat:
		_bind(c)
	if total == 0:
		return &""
	left = total - c.tally.get(WHO, {}).get("kills", 0)
	for e in c.enemies:
		if e.kind == WHO and e.uid in views:
			_has_begun = true
			if c.finished:
				views[e.uid].toast()
			else:
				views[e.uid].sing(song_s / BEAT_S - (CLUMSY_BEATS if e.uid % CLUMSY_EVERY == 0 else 0.0))
	if left > 0:
		_hush_left = HUSH_S
		return SONG if _has_begun and not c.finished else &""
	_hush_left -= delta
	return SONG if _hush_left > 0.0 else &""


func levels() -> Array[float]:
	return voices(left, total)


func _bind(c: Combat) -> void:
	_combat = c
	_has_begun = false
	_hush_left = 0.0
	total = 0 if c == null or c is Duel else singers(c.state)
	_kept = [] if total == 0 else [Singer.PICTURE] + Music.PARTS[SONG].map(func(id: StringName) -> Resource: return load(Music.path_of(id)))
