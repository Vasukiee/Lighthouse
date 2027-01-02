extends "res://tools/make_sounds.gd"
## I suoni della Sfuggita e della sua lenza, con gli attrezzi di make_sounds.gd. Mono a 22050 Hz, 16 bit.
## Uso: godot --headless --path game -s res://tools/sfuggita_sounds.gd [-- nome ...], poi un import del progetto.
## Il seme viene dal nome: i file restano identici.

const DIR := "res://audio/nemesi/%s.wav"
## Come MIX. I versi stanno appena sotto quelli dei boss: si sentono nel silenzio, e non serve gridare. La lenza che si
## spezza cresce in un centesimo di secondo: è un colpo, ma non deve far male in cuffia.
const SOUNDS := {
	&"verso_sfuggita": {db = -17.0, rise = 0.05, fall = 0.5},
	&"morte_sfuggita": {db = -17.5, rise = 0.05, fall = 0.5},
	&"momento_sfuggita": {db = -18.0, rise = 0.022, fall = 0.2},
	&"lenza_trema": {db = -18.5, rise = 0.04, fall = 0.12},
	&"lenza_spezzata": {db = -18.0, rise = 0.01, fall = 0.15},
	&"lenza_corre": {db = -19.5, rise = 0.01, fall = 0.14},
}


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	for id: StringName in SOUNDS:
		if wanted.is_empty() or String(id) in wanted:
			_rng.seed = hash(String(id))
			_store(DIR % id, _master(Callable(get_script(), "_" + id).call(), SOUNDS[id]))
	quit()


static func _store(path: String, samples: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, roundi(samples[i] * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	var error := wav.save_to_wav(path)
	if error != OK:
		push_error("%s: %s" % [path, error_string(error)])


## La gola si apre: un gorgoglio dal fondo, poi una chiamata che sale e si spalanca, e gli ami che le tintinnano in bocca.
static func _verso_sfuggita() -> PackedFloat32Array:
	var out := _silence(2.0)
	for i in 7:
		_bubble(out, 0.05 + 0.07 * i, _rng.randf_range(170.0, 300.0), 0.13, 0.3)
	_add(out, _gape(1.7, [[0.0, 58.0], [0.5, 73.0], [0.85, 110.0], [1.2, 103.0], [1.7, 69.0]], 0.5), 1.0, 0.28)
	for i in 9:
		_add(out, _hook_ring(), _rng.randf_range(0.05, 0.11), 0.75 + 0.1 * i + _rng.randf_range(0.0, 0.05))
	return out


## La chiamata si strozza e cala; il corpo cede nell'acqua, e gli ami cadono uno alla volta, per ultimi.
static func _morte_sfuggita() -> PackedFloat32Array:
	var out := _silence(1.9)
	_add(out, _gape(1.25, [[0.0, 116.0], [0.2, 123.0], [0.7, 82.0], [1.25, 44.0]], 0.15), 1.0)
	var water := _even(_filter(_noise(1.0), &"band", _curve([[0.0, 380.0], [0.3, 760.0], [1.0, 300.0]]), 0.8), 0.03)
	_add(out, _shape(water, _curve([[0.0, 0.0], [0.3, 1.0], [1.0, 0.0]])), 0.11, 0.6)
	for i in 12:
		_bubble(out, _rng.randf_range(0.7, 1.6), _rng.randf_range(210.0, 480.0), 0.1, 0.12)
	var at := 0.85
	for i in 7:
		_add(out, _hook_ring(), 0.24 - 0.02 * i, at)
		at += 0.09 + 0.017 * i
	return out


## In secca: il corpo cade sulla roccia bagnata, due volte, e gli ami sbattono.
static func _momento_sfuggita() -> PackedFloat32Array:
	var out := _silence(0.6)
	for fall: Array in [[0.0, 1.0], [0.2, 0.5]]:
		_add(out, _modes(0.3, 0.022, [[104.0, 0.06, 0.45], [216.0, 0.06, 1.0], [334.0, 0.05, 0.9], [540.0, 0.035, 0.5]]), fall[1], fall[0])
		var slap := _shape(_filter(_noise(0.22), &"band", _curve([[0.0, 900.0], [0.22, 480.0]]), 0.9),
				func(t: float) -> float: return minf(t / 0.022, 1.0) * exp(-t / 0.05))
		_add(out, _to_peak(slap), 0.75 * fall[1], fall[0])
		_add(out, _hook_ring(), 0.24 * fall[1], fall[0] + 0.05)
	return out


## La lenza tesa: scricchiola a scatti sempre più fitti mentre la nota sale. A velocità doppia sale di un'ottava, e resta
## comunque sotto i 2500 Hz.
static func _lenza_trema() -> PackedFloat32Array:
	const SECONDS := 1.3
	var out := _silence(SECONDS)
	var t := 0.0
	while t < SECONDS - 0.06:
		var u := t / SECONDS
		var hz := 300.0 * pow(2.0, 1.15 * u) * _rng.randf_range(0.97, 1.03)
		var tick := _modes(0.09, 0.004, [[hz, 0.026, 1.0], [hz * 1.52, 0.018, 0.6], [hz * 2.31, 0.011, 0.28]])
		_add(out, tick, 0.45 + 0.55 * u, t)
		t += lerpf(0.062, 0.026, u) * _rng.randf_range(0.85, 1.15)
	var strain := _harmonics(SECONDS, [[0.0, 196.0], [SECONDS, 415.0]], [0.5, 1.0, 0.45, 0.2])
	_add(out, _shape(_shape(strain, _flutter(13.0, 0.5, SECONDS)), _curve([[0.0, 0.15], [SECONDS, 1.0]])), 0.26)
	return out


## Il filo cede: uno schiocco, e la coda che frusta l'aria e cala.
static func _lenza_spezzata() -> PackedFloat32Array:
	var out := _silence(0.4)
	_add(out, _crack(640.0), 0.9)
	var whip := _harmonics(0.36, [[0.0, 620.0], [0.07, 430.0], [0.36, 190.0]], [1.0, 0.5, 0.25])
	_add(out, _shape(whip, func(t: float) -> float: return minf(t / 0.012, 1.0) * exp(-t / 0.10)), 0.6, 0.015)
	var air := _filter(_noise(0.3), &"band", _curve([[0.0, 1300.0], [0.3, 480.0]]), 1.6)
	_add(out, _to_peak(_shape(air, func(t: float) -> float: return minf(t / 0.02, 1.0) * exp(-t / 0.08))), 0.35, 0.02)
	return out


## Il mulinello che gira libero: denti di legno e ferro, velocissimi e poi più radi.
static func _lenza_corre() -> PackedFloat32Array:
	const SECONDS := 0.5
	var out := _silence(SECONDS)
	var t := 0.0
	var tooth := 0
	while t < SECONDS - 0.03:
		var hz := (560.0 if tooth % 2 == 0 else 505.0) * _rng.randf_range(0.985, 1.015)
		_add(out, _modes(0.05, 0.003, [[hz, 0.016, 1.0], [hz * 1.9, 0.010, 0.5], [hz * 3.1, 0.005, 0.2]]), 1.0 - 0.9 * t, t)
		t += lerpf(0.019, 0.034, t / SECONDS)
		tooth += 1
	var run := _filter(_noise(SECONDS), &"band", _curve([[0.0, 820.0], [SECONDS, 520.0]]), 2.0)
	_add(out, _to_peak(_shape(run, _curve([[0.0, 0.4], [0.1, 1.0], [SECONDS, 0.0]]))), 0.5)
	return out


## Una gola enorme che chiama: le corde vocali, e la bocca che passa da chiusa a spalancata. `opens`: quando è aperta del tutto.
static func _gape(seconds: float, pitch: Array, opens: float) -> PackedFloat32Array:
	var voice := _voice(seconds, pitch, 0.018, 0.3)
	var wide := minf(opens + 0.35, seconds - 0.1)
	voice = _formants(voice, [
		[[[0.0, 250.0], [wide, 620.0], [seconds, 290.0]], 4.5, 1.2],
		[[[0.0, 560.0], [wide, 1080.0], [seconds, 600.0]], 6.0, 0.7],
		[[[0.0, 1900.0]], 5.0, 0.1],
	])
	return _to_peak(_shape(voice, _curve([[0.0, 0.0], [minf(0.3, opens + 0.1), 0.55], [wide, 1.0], [seconds * 0.8, 0.6], [seconds, 0.0]])))


## Un amo che batte contro un altro.
static func _hook_ring() -> PackedFloat32Array:
	var hz := _rng.randf_range(880.0, 1320.0)
	return _modes(0.3, 0.005, [[hz, 0.07, 1.0], [hz * 1.48, 0.05, 0.5], [hz * 2.2, 0.025, 0.2]])


## Armonici su un'altezza che si muove: `pitch` come in _curve, `levels` la forza di ognuno.
static func _harmonics(seconds: float, pitch: Array, levels: Array) -> PackedFloat32Array:
	var out := _silence(seconds)
	var hz := _curve(pitch)
	var phase := 0.0
	var step := 0.0
	for i in out.size():
		if i % BLOCK == 0:
			step = TAU * hz.call(float(i) / RATE) / RATE
		phase += step
		for k in levels.size():
			out[i] += levels[k] * sin(phase * (k + 1))
	return out
