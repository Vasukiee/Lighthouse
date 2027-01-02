extends SceneTree
## Sintetizza tutti i suoni del gioco e li scrive in res://audio, mono a 22 050 Hz.
## Uso: godot --headless --path game -s tools/make_sounds.gd [-- nome ...], poi un import del progetto.
##
## Ogni suono è una funzione che restituisce i campioni. Il caso parte da un seme fisso preso dal nome:
## lo stesso script produce sempre gli stessi file, e cambiare un suono non cambia gli altri.
## Mare e vento sono periodici per costruzione: dopo 12 s esatti ricominciano. Il campione in più alla
## fine è una copia del primo: serve a chi li suona per interpolare fino alla giunzione.

const AUDIO_DIR := "res://audio"
const RATE := 22050
const LOOP_S := 12.0
## Il massimo è -6 dB, cioè 0,501. I picchi si piegano prima di arrivarci.
const CEILING := 0.49
## Ogni quanti campioni si ricalcolano i filtri.
const BLOCK := 16
## Chi ascolta da un telefono non sente quasi nulla sotto questa frequenza.
const PHONE_HZ := 200.0
## Finestra su cui si misura la forza di un suono.
const LOUDNESS_S := 0.1

## La nota della campanella degli Easter egg: un re.
const CHIME_HZ := 587.3

## Per ogni suono: forza in dB sopra PHONE_HZ (del decimo di secondo più forte; per i cicli, media)
## e secondi in cui cresce e si spegne.
const MIX := {
	&"mare": {db = -31.0}, &"vento": {db = -34.0},
	&"campana": {db = -18.0, rise = 0.015, fall = 1.2},
	&"verso_naufrago": {db = -18.0, rise = 0.12, fall = 0.35},
	&"verso_levriero": {db = -18.0, rise = 0.04, fall = 0.15},
	&"verso_grappolo": {db = -18.0, rise = 0.08, fall = 0.3},
	&"verso_larva": {db = -19.0, rise = 0.03, fall = 0.12},
	&"verso_polena": {db = -19.1, rise = 0.35, fall = 0.7},
	&"verso_granchio": {db = -18.0, rise = 0.035, fall = 0.5},
	&"verso_falena": {db = -21.1, rise = 0.35, fall = 0.6},
	&"verso_palombaro": {db = -15.0, rise = 0.3, fall = 0.7},
	&"verso_soffio": {db = -15.5, rise = 0.5, fall = 0.8},
	&"verso_banco": {db = -15.5, rise = 0.3, fall = 0.6},
	&"verso_relitto": {db = -15.5, rise = 0.4, fall = 0.7},
	&"verso_rematore": {db = -18.5, rise = 0.06, fall = 0.25},
	&"verso_calafato": {db = -18.0, rise = 0.012, fall = 0.3},
	&"colpo_becchino": {db = -21.0, rise = 0.004, fall = 0.12},
	&"colpo_veggente": {db = -21.5, rise = 0.03, fall = 0.1},
	&"colpo_guardiano": {db = -21.0, rise = 0.012, fall = 0.2},
	&"colpo_pescatore": {db = -21.0, rise = 0.006, fall = 0.15},
	&"amo": {db = -20.5, rise = 0.01, fall = 0.25},
	&"faro_colpito": {db = -15.0, rise = 0.03, fall = 0.4},
	&"fossa": {db = -18.0, rise = 0.05, fall = 0.4},
	&"carta": {db = -21.5, rise = 0.015, fall = 0.12},
	&"acquisto": {db = -22.0, rise = 0.005, fall = 0.25},
	&"vittoria": {db = -18.0, rise = 0.3, fall = 1.5},
	&"sconfitta": {db = -16.0, rise = 0.08, fall = 1.2},
	&"morte": {db = -23.3, rise = 0.03, fall = 0.2},
	&"esplosione": {db = -17.5, rise = 0.035, fall = 0.6},
	&"marea": {db = -17.5, rise = 0.9, fall = 1.6},
	&"tuffo": {db = -16.5, rise = 0.03, fall = 0.7},
	&"fiato": {db = -17.5, rise = 0.3, fall = 0.12},
	&"fiato_spezzato": {db = -17.0, rise = 0.01, fall = 0.4},
	&"soffio": {db = -16.5, rise = 0.12, fall = 0.9},
	&"divisione": {db = -17.5, rise = 0.03, fall = 0.4},
	&"affonda": {db = -16.0, rise = 0.03, fall = 0.8},
	&"riemerge": {db = -16.5, rise = 0.3, fall = 0.9},
	&"oblo": {db = -20.5, rise = 0.05, fall = 0.7},
	&"uovo_rintocco": {db = -20.0, rise = 0.005, fall = 0.2},
	&"uovo_motivetto": {db = -20.0, rise = 0.005, fall = 0.8},
	&"uovo_fusa": {db = -23.5, rise = 0.3, fall = 0.6},
	&"uovo_sonagli": {db = -22.0, rise = 0.006, fall = 0.5},
	&"nave_bottino": {db = -18.0, rise = 0.03, fall = 0.5}, &"nave_agguato": {db = -17.6, rise = 0.03, fall = 0.5},
}

static var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(AUDIO_DIR)
	var wanted := OS.get_cmdline_user_args()
	for id: StringName in MIX:
		if wanted.is_empty() or String(id) in wanted:
			_save(id, render(id))
	quit()


## I campioni di un suono, da -1 a 1, già al volume giusto.
static func render(id: StringName) -> PackedFloat32Array:
	_rng.seed = hash(String(id))
	var call := Callable(load("res://tools/make_sounds.gd"), "_" + id)
	return _master(call.call(), MIX[id])


static func _save(id: StringName, samples: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, roundi(samples[i] * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	var error := wav.save_to_wav(AUDIO_DIR.path_join(id + ".wav"))
	if error != OK:
		push_error("%s: %s" % [id, error_string(error)])


# --- Ambiente ---


## Due onde ogni 12 s, diverse tra loro: il fondo non smette mai, la schiuma arriva dopo la cresta.
static func _mare() -> PackedFloat32Array:
	var swell := func(t: float) -> float: return _wave(t, 3.4, 1.0) + _wave(t, 9.1, 0.65)
	var foam := func(t: float) -> float: return _wave(t, 4.3, 1.0) + _wave(t, 10.2, 0.6)
	var body := _filter(_noise(LOOP_S), &"low", func(t: float) -> float: return 260.0 + 340.0 * swell.call(t), 0.6, true)
	body = _filter(body, &"high", func(_t: float) -> float: return 90.0, 0.7, true)
	var wash := _filter(_noise(LOOP_S), &"band", func(t: float) -> float: return 480.0 + 700.0 * swell.call(t), 0.5, true)
	var spray := _filter(_noise(LOOP_S), &"band", func(t: float) -> float: return 3200.0 - 1500.0 * foam.call(t), 0.6, true)
	var out := _shape(body, func(t: float) -> float: return 0.55 + 0.6 * swell.call(t))
	_add(out, _shape(wash, func(t: float) -> float: return 0.1 + 0.55 * swell.call(t)))
	_add(out, _shape(spray, func(t: float) -> float: return 0.015 + 0.17 * foam.call(t) ** 2))
	return out


## Tre voci d'aria che salgono e scendono, ognuna per conto suo.
static func _vento() -> PackedFloat32Array:
	var out := _silence(LOOP_S)
	# Centro e ampiezza della voce in Hz, giri ogni 12 s, sfasamento, forza.
	for voice: Array in [[310.0, 70.0, 2, 0.4, 1.0], [530.0, 120.0, 3, 2.1, 0.7], [860.0, 190.0, 5, 4.4, 0.35]]:
		var pitch := func(t: float) -> float:
			return voice[0] + voice[1] * (0.7 * _cycle(t, voice[2], voice[3]) + 0.3 * _cycle(t, voice[2] * 2 + 1, voice[3] * 2.0))
		var gust := func(t: float) -> float:
			return voice[4] * (0.5 + 0.3 * _cycle(t, voice[2] - 1, voice[3] + 1.0) + 0.2 * _cycle(t, voice[2] + 2, voice[3])) ** 1.5
		var air := _filter(_noise(LOOP_S), &"band", pitch, 7.0, true)
		_add(out, _shape(air, gust), 2.0)
	var hiss := _filter(_noise(LOOP_S), &"band", func(_t: float) -> float: return 1500.0, 0.5, true)
	_add(out, _shape(hiss, func(t: float) -> float: return 0.05 + 0.03 * _cycle(t, 2, 1.0)))
	return out


# --- Versi ---


## Un marinaio annegato: un lamento che scende, con l'acqua in gola.
static func _verso_naufrago() -> PackedFloat32Array:
	var throat := _voice(1.6, [[0.0, 92.0], [0.4, 118.0], [1.6, 70.0]], 0.035, 0.35)
	_add(throat, _filter(_noise(1.6), &"band", _curve([[0.0, 700.0], [1.6, 400.0]]), 0.8), 0.25)
	var out := _formants(throat, [
		[[[0.0, 270.0], [0.5, 430.0], [1.6, 250.0]], 6.0, 1.0],
		[[[0.0, 620.0], [0.5, 800.0], [1.6, 560.0]], 7.0, 0.5],
		[[[0.0, 2200.0], [1.6, 2000.0]], 6.0, 0.12],
	])
	# Il gorgoglio copre e scopre la voce.
	out = _shape(out, _flutter(11.0, 0.55, 1.6))
	for i in 9:
		_bubble(out, _rng.randf_range(0.15, 1.35), _rng.randf_range(260.0, 520.0), 0.09, 0.07)
	return out


## Un cane magro: tre raschi di gola, l'ultimo si spezza in un guaito.
static func _verso_levriero() -> PackedFloat32Array:
	var out := _silence(1.0)
	for bark: Array in [[0.0, 0.24, 165.0], [0.27, 0.2, 185.0], [0.5, 0.48, 150.0]]:
		var length: float = bark[1]
		var pitch := [[0.0, bark[2]], [length * 0.3, bark[2] * 1.35], [length, bark[2] * 0.8]]
		var growl := _voice(length, pitch, 0.09, 0.6)
		_add(growl, _filter(_noise(length), &"band", _curve([[0.0, 1100.0], [length, 1700.0]]), 0.9), 0.9)
		growl = _formants(growl, [
			[[[0.0, 520.0], [length * 0.4, 800.0], [length, 480.0]], 4.0, 0.9],
			[[[0.0, 1350.0], [length * 0.4, 1750.0], [length, 1250.0]], 5.0, 0.8],
			[[[0.0, 2900.0]], 5.0, 0.25],
		])
		_add(out, _shape(growl, _curve([[0.0, 0.0], [length * 0.3, 1.0], [length, 0.0]])), 1.0, bark[0])
	var whine := _voice(0.4, [[0.0, 520.0], [0.12, 690.0], [0.4, 430.0]], 0.02, 0.1)
	whine = _formants(whine, [[[[0.0, 900.0]], 2.0, 1.0], [[[0.0, 2100.0]], 3.0, 0.2]])
	_add(out, _shape(whine, _curve([[0.0, 0.0], [0.12, 1.0], [0.4, 0.0]])), 0.35, 0.55)
	return out


## Una massa di uova e molluschi: scivola, risucchia, scoppia piano.
static func _verso_grappolo() -> PackedFloat32Array:
	var out := _silence(1.5)
	for i in 34:
		var at := 1.3 * pow(_rng.randf(), 0.8)
		_bubble(out, at, _rng.randf_range(260.0, 950.0), _rng.randf_range(0.04, 0.13), _rng.randf_range(0.2, 0.6))
	var suck := _filter(_noise(1.5), &"band", _curve([[0.0, 280.0], [0.5, 900.0], [0.8, 330.0], [1.2, 1100.0], [1.5, 300.0]]), 3.5)
	_add(out, _shape(suck, _flutter(17.0, 0.8, 1.5)), 1.1)
	return out


## Una cosa piccola e bagnata: due squittii soffocati.
static func _verso_larva() -> PackedFloat32Array:
	var out := _silence(0.5)
	for squeak: Array in [[0.0, 0.2, 430.0], [0.21, 0.27, 510.0]]:
		var length: float = squeak[1]
		var pitch := [[0.0, squeak[2]], [length * 0.35, squeak[2] * 1.45], [length, squeak[2] * 0.75]]
		var throat := _voice(length, pitch, 0.05, 0.4)
		_add(throat, _noise(length), 0.12)
		throat = _formants(throat, [[[[0.0, 800.0], [length, 620.0]], 3.0, 1.0], [[[0.0, 1900.0], [length, 1500.0]], 5.0, 0.4]])
		_add(out, _shape(throat, _curve([[0.0, 0.0], [length * 0.4, 1.0], [length, 0.0]])), 1.0, squeak[0])
	for i in 5:
		_bubble(out, _rng.randf_range(0.03, 0.4), _rng.randf_range(600.0, 1100.0), 0.04, 0.12)
	return out


## Legno marcio che geme piano: una voce chiusa dentro, che sale, si ferma e ricade, e il fiato del
## legno intorno. Niente scatti fitti: tra 20 e 90 al secondo danno fastidio in cuffia.
static func _verso_polena() -> PackedFloat32Array:
	var groan := _voice(2.0, [[0.0, 196.0], [0.7, 262.0], [1.1, 247.0], [2.0, 165.0]], 0.004, 0.0)
	var out := _formants(groan, [
		[[[0.0, 300.0], [0.8, 400.0], [2.0, 280.0]], 3.0, 1.0], [[[0.0, 560.0], [0.8, 640.0], [2.0, 520.0]], 4.0, 0.4],
	])
	var wood := _filter(_noise(2.0), &"band", _curve([[0.0, 330.0], [0.8, 480.0], [2.0, 300.0]]), 1.5)
	_add(out, wood, 0.35)
	out = _filter(out, &"low", _curve([[0.0, 900.0]]), 0.6)
	return _shape(out, _curve([[0.0, 0.0], [0.6, 1.0], [1.1, 0.8], [2.0, 0.0]]))


## Chele che battono e, dentro il guscio, una campana incrinata.
static func _verso_granchio() -> PackedFloat32Array:
	var out := _modes(1.7, 0.02, [
		[262.0, 0.55, 0.8], [267.5, 0.5, 0.7], [415.0, 0.4, 0.6], [611.0, 0.3, 0.45], [623.0, 0.28, 0.4],
		[987.0, 0.16, 0.25],
	])
	_add(out, _modes(1.1, 0.02, [[251.0, 0.45, 0.5], [398.0, 0.35, 0.45], [590.0, 0.25, 0.35]]), 0.7, 0.62)
	for at: float in [0.0, 0.11, 0.2, 0.62, 0.7, 0.83, 0.91]:
		var claw := _modes(0.09, 0.011, [[_rng.randf_range(640.0, 760.0), 0.02, 1.0], [_rng.randf_range(1150.0, 1450.0), 0.015, 0.8]])
		_add(out, claw, 0.75, at)
	return out


## Ali larghe come un uomo, morbide e piene di polvere: aria mossa piano, con battiti lenti che non
## si chiudono mai del tutto. Più in fretta di 14 al secondo darebbero fastidio in cuffia.
static func _verso_falena() -> PackedFloat32Array:
	var beat := _curve([[0.0, 5.0], [0.7, 6.0], [1.6, 5.0]])
	var phase := [0.0]
	var wings := func(t: float) -> float:
		phase[0] += beat.call(t) * BLOCK / RATE
		return 0.7 - 0.3 * cos(TAU * phase[0])
	var air := _filter(_noise(1.6), &"band", _curve([[0.0, 300.0], [0.7, 420.0], [1.6, 290.0]]), 1.0)
	air = _even(_filter(air, &"low", _curve([[0.0, 700.0]]), 0.6), 0.012)
	return _shape(_shape(air, wings), _curve([[0.0, 0.0], [0.5, 1.0], [0.95, 1.0], [1.6, 0.0]]))


## Uno scafandro pieno d'acqua: un respiro nel tubo di ottone, poi un brontolio che lo riempie.
static func _verso_palombaro() -> PackedFloat32Array:
	var breath := _filter(_noise(3.0), &"band", _curve([[0.0, 380.0], [0.9, 760.0], [1.2, 420.0], [3.0, 260.0]]), 1.2)
	breath = _shape(breath, _curve([[0.0, 0.0], [0.8, 1.0], [1.15, 0.1], [1.7, 0.5], [3.0, 0.0]]))
	var brass := _formants(breath, [[[[0.0, 311.0]], 22.0, 1.4], [[[0.0, 478.0]], 26.0, 1.0], [[[0.0, 842.0]], 24.0, 0.6]])
	_add(brass, breath, 0.5)
	var groan := _voice(2.1, [[0.0, 58.0], [0.6, 66.0], [2.1, 41.0]], 0.03, 0.5)
	groan = _formants(groan, [
		[[[0.0, 230.0], [0.7, 330.0], [2.1, 220.0]], 5.0, 1.3],
		[[[0.0, 480.0], [0.7, 620.0], [2.1, 430.0]], 6.0, 0.5],
		[[[0.0, 1500.0]], 5.0, 0.15],
	])
	_add(brass, _shape(groan, _curve([[0.0, 0.0], [0.6, 1.0], [1.4, 0.8], [2.1, 0.0]])), 1.5, 0.9)
	for i in 14:
		_bubble(brass, _rng.randf_range(1.0, 2.7), _rng.randf_range(210.0, 430.0), 0.11, 0.08)
	return brass


## Nebbia e vele strappate: un fiato lunghissimo che sussurra vocali, con la tela che sbatte.
static func _verso_soffio() -> PackedFloat32Array:
	var air := _noise(3.0)
	var out := _formants(air, [
		[[[0.0, 300.0], [0.8, 620.0], [1.6, 380.0], [2.3, 700.0], [3.0, 280.0]], 9.0, 1.2],
		[[[0.0, 900.0], [0.8, 1150.0], [1.6, 2000.0], [2.3, 1200.0], [3.0, 800.0]], 10.0, 0.9],
		[[[0.0, 2600.0], [1.6, 3100.0], [3.0, 2400.0]], 6.0, 0.25],
	])
	var sail := _filter(_noise(3.0), &"low", _curve([[0.0, 420.0]]), 0.8)
	_add(out, _shape(sail, _flutter(8.0, 1.0, 3.0)), 0.5)
	return _shape(out, _curve([[0.0, 0.0], [0.9, 1.0], [1.4, 0.55], [2.2, 0.95], [3.0, 0.0]]))


## Un branco con una sola volontà: tante gole sparse che finiscono sulla stessa nota.
static func _verso_banco() -> PackedFloat32Array:
	var out := _silence(2.8)
	for i in 11:
		var from := _rng.randf_range(90.0, 330.0)
		var to: float = [98.0, 147.0, 196.0][i % 3] * _rng.randf_range(0.985, 1.015)
		var at := _rng.randf_range(0.0, 0.5)
		var middle := _rng.randf_range(80.0, 340.0)
		var length := 2.8 - at
		var throat := _voice(length, [[0.0, from], [0.7, middle], [1.6, to], [length, to * 0.94]], 0.03, 0.3)
		var vowel := _rng.randf_range(0.8, 1.25)
		throat = _formants(throat, [
			[[[0.0, 300.0 * vowel], [1.6, 480.0], [length, 340.0]], 5.0, 1.0],
			[[[0.0, 1100.0 * vowel], [1.6, 900.0], [length, 700.0]], 6.0, 0.5],
		])
		_add(out, _shape(throat, _flutter(_rng.randf_range(4.0, 9.0), 0.7, length)), 0.4, at)
	for i in 30:
		_bubble(out, _rng.randf_range(0.0, 2.4), _rng.randf_range(300.0, 900.0), 0.05, 0.12)
	return _shape(out, _curve([[0.0, 0.3], [1.7, 1.0], [2.1, 1.0], [2.8, 0.0]]))


## Una nave che non dovrebbe esserci: la sirena sott'acqua, lontana, e lo scafo che si torce mentre fa un passo.
static func _verso_relitto() -> PackedFloat32Array:
	var out := _silence(3.4)
	for note: Array in [[98.0, 1.0], [146.5, 0.7], [197.5, 0.45]]:
		var horn := _voice(3.4, [[0.0, note[0] * 0.93], [0.7, note[0]], [2.1, note[0] * 0.99], [3.4, note[0] * 0.84]], 0.006, 0.05)
		horn = _formants(horn, [[[[0.0, 240.0], [0.8, 430.0], [3.4, 220.0]], 3.0, 1.0], [[[0.0, 620.0], [0.8, 860.0], [3.4, 560.0]], 5.0, 0.35]])
		_add(out, _shape(horn, _curve([[0.0, 0.0], [0.7, 1.0], [1.9, 0.85], [2.9, 0.0]])), note[1])
	var creak := _voice(1.7, [[0.0, 205.0], [0.5, 262.0], [0.8, 231.0], [1.7, 158.0]], 0.02, 0.1)
	creak = _formants(creak, [[[[0.0, 420.0], [0.5, 690.0], [1.7, 380.0]], 9.0, 1.0], [[[0.0, 1150.0], [0.5, 1480.0], [1.7, 980.0]], 11.0, 0.45]])
	_add(out, _shape(creak, _curve([[0.0, 0.0], [0.35, 0.9], [0.75, 0.35], [1.1, 0.8], [1.7, 0.0]])), 0.8, 1.45)
	_add(out, _modes(0.7, 0.03, [[131.0, 0.16, 1.0], [214.0, 0.12, 0.8], [337.0, 0.07, 0.4]]), 0.55, 2.5)
	for i in 12:
		_bubble(out, _rng.randf_range(0.8, 2.9), _rng.randf_range(210.0, 400.0), 0.12, 0.07)
	return out


## Rema ancora: lo strappo di fiato, lo scalmo che batte e la pala che rompe l'acqua.
static func _verso_rematore() -> PackedFloat32Array:
	var breath := _voice(0.9, [[0.0, 104.0], [0.22, 132.0], [0.9, 78.0]], 0.035, 0.3)
	_add(breath, _noise(0.9), 0.22)
	var out := _formants(breath, [[[[0.0, 380.0], [0.22, 560.0], [0.9, 330.0]], 5.0, 1.0], [[[0.0, 1000.0], [0.22, 1250.0], [0.9, 850.0]], 6.0, 0.4]])
	out = _shape(out, _curve([[0.0, 0.0], [0.2, 1.0], [0.34, 0.35], [0.9, 0.0]]))
	_add(out, _modes(0.3, 0.018, [[247.0, 0.05, 1.0], [392.0, 0.04, 0.7], [655.0, 0.025, 0.3]]), 0.45, 0.26)
	var splash := _filter(_noise(0.55), &"band", _curve([[0.0, 1100.0], [0.55, 430.0]]), 0.9)
	_add(out, _shape(splash, _curve([[0.0, 0.0], [0.1, 1.0], [0.55, 0.0]])), 0.55, 0.32)
	for i in 4:
		_bubble(out, _rng.randf_range(0.42, 0.75), _rng.randf_range(380.0, 720.0), 0.06, 0.12)
	return out


## Il mazzuolo sullo scafo vuoto: due colpi e uno più forte, e dentro la nave che risponde.
static func _verso_calafato() -> PackedFloat32Array:
	var out := _silence(1.15)
	for knock: Array in [[0.0, 0.7, 1.0], [0.24, 0.75, 1.04], [0.52, 1.0, 0.94]]:
		var high: float = knock[2]
		_add(out, _modes(0.55, 0.02, [[311.0 * high, 0.1, 1.0], [474.0 * high, 0.07, 0.8], [742.0 * high, 0.045, 0.5], [1190.0 * high, 0.025, 0.22]]), knock[1], knock[0])
	_add(out, _modes(0.6, 0.05, [[157.0, 0.2, 0.4], [233.0, 0.18, 0.7]]), 0.4, 0.55)
	return out


# --- Attacchi, faro, partita ---


## La pala nella terra bagnata: un tonfo, la ghiaia, un filo di ferro.
static func _colpo_becchino() -> PackedFloat32Array:
	var out := _modes(0.4, 0.006, [[128.0, 0.05, 0.8], [215.0, 0.045, 1.0], [340.0, 0.03, 0.6]])
	var grit := _filter(_noise(0.4), &"band", _curve([[0.0, 1500.0], [0.3, 420.0]]), 0.8)
	_add(out, _shape(grit, _curve([[0.0, 0.0], [0.012, 1.0], [0.09, 0.45], [0.3, 0.0]])), 1.1)
	_add(out, _modes(0.3, 0.004, [[1730.0, 0.05, 0.1], [2410.0, 0.035, 0.06]]))
	return out


## Uno sguardo che stringe: il suono cresce verso l'interno e si chiude di colpo.
static func _colpo_veggente() -> PackedFloat32Array:
	var whisper := _formants(_noise(0.36), [[[[0.0, 420.0], [0.26, 1050.0]], 8.0, 1.2], [[[0.0, 1500.0], [0.26, 2300.0]], 9.0, 0.6]])
	var out := _shape(whisper, _curve([[0.0, 0.0], [0.22, 1.0], [0.36, 0.0]]))
	var hum := _voice(0.36, [[0.0, 185.0], [0.36, 233.0]], 0.004, 0.0)
	_add(hum, _voice(0.36, [[0.0, 196.0], [0.36, 220.0]], 0.004, 0.0))
	hum = _filter(hum, &"low", _curve([[0.0, 700.0]]), 0.8)
	_add(out, _shape(hum, _curve([[0.0, 0.0], [0.24, 1.0], [0.36, 0.0]])), 0.35)
	return out


## Il raggio stretto: vetro caldo che ronza e aria che frigge.
static func _colpo_guardiano() -> PackedFloat32Array:
	var out := _modes(0.5, 0.014, [[294.0, 0.13, 0.8], [297.0, 0.13, 0.7], [588.0, 0.09, 0.45], [885.0, 0.06, 0.25], [1480.0, 0.04, 0.12]])
	var sizzle := _filter(_noise(0.5), &"band", _curve([[0.0, 2600.0], [0.4, 1300.0]]), 1.2)
	sizzle = _shape(sizzle, _flutter(45.0, 0.8, 0.5))
	_add(out, _shape(sizzle, _curve([[0.0, 0.0], [0.03, 1.0], [0.45, 0.0]])), 0.7)
	return out


## La fiocina: l'asta fende l'aria e si pianta, legno e ferro insieme, e resta a vibrare.
static func _colpo_pescatore() -> PackedFloat32Array:
	var swish := _filter(_noise(0.42), &"band", _curve([[0.0, 700.0], [0.09, 2300.0], [0.14, 900.0]]), 1.6)
	var out := _shape(swish, _curve([[0.0, 0.0], [0.085, 1.0], [0.12, 0.0]]))
	_add(out, _modes(0.3, 0.003, [[174.0, 0.05, 0.9], [262.0, 0.045, 1.0], [431.0, 0.03, 0.55], [1180.0, 0.025, 0.14]]), 1.0, 0.1)
	var shiver := _shape(_modes(0.3, 0.01, [[311.0, 0.1, 1.0], [466.0, 0.07, 0.4]]), _flutter(27.0, 0.9, 0.3))
	_add(out, shiver, 0.45, 0.12)
	return out


## La lenza fila via, l'amo prende con un tocco di ferro e il filo si tende, scricchiolando.
static func _amo() -> PackedFloat32Array:
	var run := _filter(_noise(0.75), &"band", _curve([[0.0, 1300.0], [0.16, 2900.0]]), 2.0)
	run = _shape(run, _flutter(38.0, 0.85, 0.75))
	var out := _shape(run, _curve([[0.0, 0.0], [0.05, 0.8], [0.15, 1.0], [0.19, 0.0]]))
	_add(out, _modes(0.35, 0.007, [[1244.0, 0.06, 0.45], [1873.0, 0.045, 0.3], [2790.0, 0.03, 0.12], [392.0, 0.03, 0.5]]), 0.55, 0.17)
	var strain := _voice(0.5, [[0.0, 118.0], [0.5, 196.0]], 0.04, 0.6)
	strain = _formants(strain, [[[[0.0, 620.0], [0.5, 1150.0]], 8.0, 1.0], [[[0.0, 1500.0], [0.5, 2100.0]], 9.0, 0.4]])
	_add(out, _shape(strain, _curve([[0.0, 0.0], [0.08, 0.9], [0.3, 0.6], [0.5, 0.0]])), 0.55, 0.22)
	return out


## Un colpo sordo sulla pietra, poi i calcinacci.
static func _faro_colpito() -> PackedFloat32Array:
	var out := _modes(1.1, 0.04, [
		[82.0, 0.16, 0.4], [157.0, 0.15, 0.6], [236.0, 0.15, 1.0], [327.0, 0.13, 1.0], [518.0, 0.09, 0.6], [760.0, 0.06, 0.3],
	])
	var crack := _filter(_noise(1.1), &"band", _curve([[0.0, 1100.0], [0.25, 420.0], [1.1, 300.0]]), 0.7)
	_add(out, _shape(crack, _curve([[0.0, 0.0], [0.05, 1.0], [0.16, 0.3], [0.5, 0.06], [1.1, 0.0]])), 1.4)
	for i in 22:
		var at := 0.12 + 0.75 * pow(_rng.randf(), 1.4)
		_add(out, _modes(0.05, 0.004, [[_rng.randf_range(700.0, 1900.0), 0.009, 1.0]]), 0.22 * (1.0 - at), at)
	return out


## La terra si apre e tira giù: un rombo che scende e zolle che cadono.
static func _fossa() -> PackedFloat32Array:
	var rumble := _filter(_noise(1.4), &"low", _curve([[0.0, 900.0], [0.5, 420.0], [1.4, 210.0]]), 1.6)
	var out := _shape(rumble, _flutter(13.0, 0.5, 1.4))
	var pull := _voice(1.2, [[0.0, 120.0], [1.2, 48.0]], 0.05, 0.4)
	pull = _formants(pull, [[[[0.0, 520.0], [1.2, 240.0]], 4.0, 1.0], [[[0.0, 1000.0], [1.2, 500.0]], 5.0, 0.4]])
	_add(out, _shape(pull, _curve([[0.0, 0.2], [0.3, 1.0], [1.2, 0.0]])), 0.7)
	for i in 16:
		var clod := _modes(0.12, 0.008, [[_rng.randf_range(200.0, 420.0), 0.02, 1.0], [_rng.randf_range(500.0, 900.0), 0.012, 0.5]])
		_add(out, clod, _rng.randf_range(0.15, 0.4), _rng.randf_range(0.1, 1.1))
	return _shape(out, _curve([[0.0, 0.4], [0.18, 1.0], [0.6, 0.6], [1.4, 0.0]]))


## Cartone umido girato sul tavolo: uno striscio e un tocco.
static func _carta() -> PackedFloat32Array:
	var rub := _filter(_noise(0.42), &"band", _curve([[0.0, 900.0], [0.2, 2300.0], [0.42, 1400.0]]), 1.1)
	rub = _shape(rub, _flutter(38.0, 0.6, 0.42))
	var out := _shape(rub, _curve([[0.0, 0.0], [0.13, 1.0], [0.24, 0.1], [0.42, 0.0]]))
	_add(out, _modes(0.17, 0.007, [[230.0, 0.035, 0.7], [385.0, 0.025, 0.5], [640.0, 0.015, 0.25]]), 0.9, 0.24)
	return out


## Il gancio di ferro di una lanterna e una goccia d'olio.
static func _acquisto() -> PackedFloat32Array:
	var out := _modes(0.65, 0.006, [[437.0, 0.05, 0.7], [712.0, 0.06, 0.5], [1130.0, 0.05, 0.3], [1890.0, 0.03, 0.12]])
	_add(out, _modes(0.5, 0.006, [[523.0, 0.09, 0.8], [846.0, 0.08, 0.45], [1322.0, 0.05, 0.2]]), 1.0, 0.13)
	_bubble(out, 0.33, 340.0, 0.12, 0.35)
	return out


## Campana di porto sentita attraverso la nebbia: gli acuti non arrivano.
static func _campana() -> PackedFloat32Array:
	var out := _bell(3.8, 277.0)
	var stroke := _filter(_noise(0.2), &"band", _curve([[0.0, 900.0]]), 0.8)
	_add(out, _shape(stroke, _curve([[0.0, 0.0], [0.02, 1.0], [0.12, 0.0]])), 0.5)
	return _filter(out, &"low", _curve([[0.0, 1500.0], [1.5, 700.0]]), 0.6)


## L'alba: un accordo largo che si apre piano, con la campana lontana.
static func _vittoria() -> PackedFloat32Array:
	var out := _silence(4.6)
	# Nota, quando entra.
	for note: Array in [[146.8, 0.0], [220.0, 0.25], [293.7, 0.7], [370.0, 1.2], [440.0, 1.7]]:
		var length: float = 4.6 - note[1]
		for detune: float in [0.996, 1.004]:
			var pipe := _voice(length, [[0.0, note[0] * detune]], 0.003, 0.0)
			pipe = _filter(pipe, &"low", _curve([[0.0, 350.0], [1.6, 1100.0], [length, 500.0]]), 0.6)
			_add(out, _shape(pipe, _curve([[0.0, 0.0], [1.3, 1.0], [2.4, 0.8], [length, 0.0]])), 0.3, note[1])
	_add(out, _filter(_bell(3.4, 293.7), &"low", _curve([[0.0, 1100.0]]), 0.6), 0.35, 1.2)
	return out


## La luce si spegne: le note scivolano giù, poi il mare copre tutto.
static func _sconfitta() -> PackedFloat32Array:
	var out := _silence(4.4)
	for note: float in [220.0, 233.1, 311.1]:
		var pipe := _voice(3.4, [[0.0, note], [0.7, note * 0.97], [3.4, note * 0.46]], 0.012, 0.15)
		pipe = _filter(pipe, &"low", _curve([[0.0, 1300.0], [3.4, 380.0]]), 0.9)
		_add(out, _shape(pipe, _curve([[0.0, 0.0], [0.25, 1.0], [1.6, 0.7], [3.4, 0.0]])), 0.4)
	var water := _filter(_noise(4.4), &"band", _curve([[0.0, 300.0], [2.4, 900.0], [4.4, 260.0]]), 0.7)
	_add(out, _shape(water, _curve([[0.0, 0.0], [1.0, 0.1], [2.5, 1.0], [4.4, 0.0]])), 1.0)
	for i in 18:
		_bubble(out, _rng.randf_range(2.0, 3.7), _rng.randf_range(220.0, 520.0), 0.1, 0.1)
	return out


## Una creatura si disfa: un fiato corto che si sgonfia, e una nota che cade. Se ne sentono tante:
## è bassa e senza spigoli.
static func _morte() -> PackedFloat32Array:
	var sigh := _filter(_noise(0.42), &"band", _curve([[0.0, 620.0], [0.42, 270.0]]), 1.2)
	sigh = _even(_filter(sigh, &"low", _curve([[0.0, 900.0]]), 0.6), 0.012)
	var out := _shape(sigh, _curve([[0.0, 0.0], [0.07, 1.0], [0.42, 0.0]]))
	var drop := _filter(_voice(0.42, [[0.0, 330.0], [0.42, 175.0]], 0.004, 0.0), &"low", _curve([[0.0, 600.0]]), 0.6)
	_add(out, _shape(drop, _curve([[0.0, 0.0], [0.06, 1.0], [0.42, 0.0]])), 0.9)
	return out


## La lapide che cede: un tonfo largo sotto terra, l'aria che esce, la terra che ricade.
static func _esplosione() -> PackedFloat32Array:
	var out := _modes(1.2, 0.035, [
		[98.0, 0.2, 0.5], [147.0, 0.2, 0.7], [220.0, 0.18, 1.0], [294.0, 0.14, 0.7], [440.0, 0.09, 0.35],
	])
	var blast := _filter(_noise(1.2), &"low", _curve([[0.0, 1300.0], [0.35, 520.0], [1.2, 240.0]]), 0.7)
	blast = _even(blast, 0.015)
	_add(out, _shape(blast, _curve([[0.0, 0.0], [0.05, 1.0], [0.3, 0.4], [1.2, 0.0]])), 0.6)
	var soil := _filter(_noise(1.2), &"band", _curve([[0.0, 1000.0], [1.2, 500.0]]), 0.8)
	_add(out, _shape(soil, _curve([[0.0, 0.0], [0.3, 0.0], [0.5, 1.0], [1.2, 0.0]])), 0.25)
	return out


## Il mare che sale fino al faro: un'onda più grande delle altre, con una nota profonda sotto.
static func _marea() -> PackedFloat32Array:
	var body := _filter(_noise(4.5), &"low", _curve([[0.0, 260.0], [2.2, 900.0], [4.5, 300.0]]), 0.7)
	var out := _shape(body, _curve([[0.0, 0.1], [2.2, 1.0], [2.8, 0.9], [4.5, 0.0]]))
	var foam := _filter(_noise(4.5), &"band", _curve([[0.0, 900.0], [2.5, 1900.0], [4.5, 900.0]]), 0.6)
	_add(out, _shape(foam, _curve([[0.0, 0.0], [1.4, 0.1], [2.5, 1.0], [4.5, 0.0]])), 0.3)
	for note: float in [110.0, 164.8, 220.0]:
		var deep := _voice(4.5, [[0.0, note * 0.94], [2.2, note], [4.5, note * 0.89]], 0.003, 0.0)
		deep = _filter(deep, &"low", _curve([[0.0, 420.0]]), 0.6)
		_add(out, _shape(deep, _curve([[0.0, 0.0], [1.8, 1.0], [2.8, 0.9], [4.5, 0.0]])), 0.3)
	return out


## Il casco che si spacca, la corda che si tende, e il Palombaro trascinato via nell'acqua.
static func _tuffo() -> PackedFloat32Array:
	var out := _modes(2.0, 0.02, [
		[311.0, 0.35, 1.0], [478.0, 0.3, 0.8], [842.0, 0.18, 0.6], [1390.0, 0.1, 0.35], [155.0, 0.3, 0.6],
	])
	var glass := _filter(_noise(2.0), &"band", _curve([[0.0, 3000.0], [0.3, 1800.0]]), 1.0)
	_add(out, _shape(glass, _curve([[0.0, 1.0], [0.05, 0.5], [0.22, 0.0]])), 0.35)
	var rope := _voice(0.7, [[0.0, 95.0], [0.6, 210.0]], 0.05, 0.7)
	rope = _formants(rope, [[[[0.0, 500.0], [0.7, 1100.0]], 7.0, 1.0]])
	_add(out, _shape(rope, _curve([[0.0, 0.0], [0.2, 0.7], [0.55, 1.0], [0.7, 0.0]])), 0.5, 0.2)
	var water := _filter(_noise(1.3), &"low", _curve([[0.0, 1500.0], [0.3, 900.0], [1.3, 300.0]]), 0.7)
	_add(out, _shape(water, _curve([[0.0, 0.0], [0.12, 1.0], [0.5, 0.45], [1.3, 0.0]])), 0.8, 0.7)
	for i in 12:
		_bubble(out, _rng.randf_range(0.9, 1.75), _rng.randf_range(220.0, 520.0), 0.09, 0.1)
	return out


## Il Soffio si riempie d'aria: un risucchio che sale e resta sospeso.
static func _fiato() -> PackedFloat32Array:
	var out := _formants(_noise(2.0), [
		[[[0.0, 320.0], [1.6, 760.0], [2.0, 800.0]], 8.0, 1.2],
		[[[0.0, 850.0], [1.6, 1900.0], [2.0, 2000.0]], 10.0, 0.9],
		[[[0.0, 2300.0], [2.0, 3300.0]], 6.0, 0.25],
	])
	return _shape(out, _curve([[0.0, 0.0], [0.5, 0.35], [1.6, 1.0], [2.0, 0.6]]))


## Il fiato che si spezza: un colpo di tosse, l'aria che scappa e la tela che si affloscia.
static func _fiato_spezzato() -> PackedFloat32Array:
	var throat := _voice(1.1, [[0.0, 190.0], [0.15, 120.0], [1.1, 62.0]], 0.08, 0.8)
	_add(throat, _noise(1.1), 0.5)
	var out := _formants(throat, [
		[[[0.0, 820.0], [0.2, 520.0], [1.1, 280.0]], 5.0, 1.2],
		[[[0.0, 1800.0], [0.2, 1200.0], [1.1, 800.0]], 6.0, 0.6],
	])
	out = _shape(out, _curve([[0.0, 1.0], [0.12, 0.9], [0.2, 0.15], [0.3, 0.75], [0.5, 0.2], [1.1, 0.0]]))
	var sail := _filter(_noise(1.1), &"low", _curve([[0.0, 500.0], [1.1, 250.0]]), 0.8)
	_add(out, _shape(_shape(sail, _flutter(11.0, 1.0, 1.1)), _curve([[0.0, 0.0], [0.3, 0.8], [1.1, 0.0]])), 0.5)
	return out


## Il soffio: una folata che arriva addosso, piena all'inizio e poi sempre più larga.
static func _soffio() -> PackedFloat32Array:
	var air := _filter(_noise(2.4), &"low", _curve([[0.0, 700.0], [0.3, 1500.0], [2.4, 350.0]]), 0.7)
	var out := _formants(_noise(2.4), [
		[[[0.0, 800.0], [0.3, 620.0], [2.4, 300.0]], 6.0, 1.0],
		[[[0.0, 2000.0], [0.3, 1300.0], [2.4, 700.0]], 7.0, 0.6],
	])
	_add(out, air, 0.7)
	return _shape(out, _curve([[0.0, 0.0], [0.15, 1.0], [0.8, 0.6], [2.4, 0.0]]))


## Il Banco che si apre in due: uno strappo bagnato, con i pesci che guizzano via.
static func _divisione() -> PackedFloat32Array:
	var tear := _filter(_noise(1.0), &"band", _curve([[0.0, 500.0], [0.35, 1500.0], [1.0, 600.0]]), 0.9)
	var out := _shape(tear, _curve([[0.0, 0.2], [0.3, 1.0], [0.4, 0.4], [1.0, 0.0]]))
	out = _shape(out, _flutter(24.0, 0.8, 1.0))
	for note: float in [98.0, 147.0]:
		var throat := _voice(1.0, [[0.0, note], [0.3, note * 1.6], [1.0, note * 0.9]], 0.04, 0.4)
		throat = _formants(throat, [[[[0.0, 350.0], [0.3, 700.0], [1.0, 350.0]], 5.0, 1.0]])
		_add(out, _shape(throat, _curve([[0.0, 0.3], [0.3, 1.0], [1.0, 0.0]])), 0.5)
	for i in 22:
		_bubble(out, _rng.randf_range(0.2, 0.85), _rng.randf_range(400.0, 1100.0), 0.05, 0.14)
	return out


## Il Relitto affonda: il fasciame che cede, il mare che entra, la nave che geme sempre più in basso.
static func _affonda() -> PackedFloat32Array:
	var out := _modes(3.2, 0.02, [[123.0, 0.3, 0.5], [219.0, 0.22, 1.0], [352.0, 0.14, 0.7], [571.0, 0.08, 0.4]])
	_add(out, _modes(1.0, 0.02, [[167.0, 0.2, 0.55], [283.0, 0.14, 0.8], [466.0, 0.08, 0.45]]), 0.8, 0.3)
	var wood := _filter(_noise(0.9), &"band", _curve([[0.0, 1700.0], [0.4, 800.0], [0.9, 500.0]]), 1.1)
	_add(out, _shape(_shape(wood, _flutter(13.0, 0.9, 0.9)), _curve([[0.0, 0.0], [0.06, 0.7], [0.4, 0.6], [0.9, 0.0]])), 0.45)
	var water := _filter(_noise(2.8), &"low", _curve([[0.0, 500.0], [0.8, 1300.0], [2.8, 260.0]]), 0.7)
	_add(out, _shape(water, _curve([[0.0, 0.0], [0.7, 1.0], [1.5, 0.6], [2.8, 0.0]])), 0.85, 0.4)
	var groan := _voice(2.4, [[0.0, 176.0], [0.6, 158.0], [2.4, 74.0]], 0.012, 0.15)
	groan = _formants(groan, [[[[0.0, 520.0], [2.4, 230.0]], 5.0, 1.2], [[[0.0, 1100.0], [2.4, 600.0]], 7.0, 0.45]])
	_add(out, _shape(groan, _curve([[0.0, 0.0], [0.5, 1.0], [1.5, 0.7], [2.4, 0.0]])), 0.85, 0.6)
	for i in 26:
		_bubble(out, _rng.randf_range(1.0, 2.95), _rng.randf_range(210.0, 560.0), 0.1, 0.1)
	return out


## Torna su: l'acqua che cola via dallo scafo, lo stesso gemito che risale, e un colpo di campana di bordo.
static func _riemerge() -> PackedFloat32Array:
	var out := _silence(3.0)
	var groan := _voice(2.6, [[0.0, 78.0], [1.5, 151.0], [2.6, 131.0]], 0.012, 0.15)
	groan = _formants(groan, [[[[0.0, 230.0], [1.5, 540.0], [2.6, 380.0]], 5.0, 1.2], [[[0.0, 600.0], [1.5, 1150.0], [2.6, 820.0]], 7.0, 0.45]])
	_add(out, _shape(groan, _curve([[0.0, 0.0], [1.3, 1.0], [1.8, 0.7], [2.6, 0.0]])), 1.0)
	var pour := _filter(_noise(2.6), &"band", _curve([[0.0, 400.0], [1.2, 1250.0], [2.6, 700.0]]), 0.7)
	_add(out, _shape(_shape(pour, _flutter(9.0, 0.5, 2.6)), _curve([[0.0, 0.0], [1.2, 1.0], [1.7, 0.55], [2.6, 0.0]])), 0.55, 0.15)
	_add(out, _modes(1.5, 0.025, [[329.0, 0.5, 0.9], [333.5, 0.45, 0.7], [662.0, 0.3, 0.4], [987.0, 0.16, 0.2]]), 0.6, 1.45)
	return out


## Un oblò che si accende: uno sfiato, e un vetro che prende a risuonare. Il gioco lo alza un poco ogni volta.
static func _oblo() -> PackedFloat32Array:
	var puff := _filter(_noise(1.3), &"band", _curve([[0.0, 420.0], [0.16, 980.0], [0.5, 500.0]]), 1.6)
	var out := _shape(puff, _curve([[0.0, 0.0], [0.13, 1.0], [0.5, 0.0]]))
	_add(out, _modes(1.2, 0.05, [[220.0, 0.4, 0.8], [293.5, 0.38, 1.0], [296.0, 0.36, 0.8], [588.0, 0.2, 0.3]]), 0.75, 0.1)
	return out


# --- La Nenia: provvisori. Una voce di donna sola, e sotto chi le risponde. ---


static func _lament(length: float, notes: Array, low: float, high: float) -> PackedFloat32Array:
	var throat := _voice(length, notes, 0.008, 0.12)
	_add(throat, _noise(length), 0.05)
	throat = _formants(throat, [[[[0.0, low * 0.8], [length * 0.35, low], [length, low * 0.75]], 4.0, 1.0],
			[[[0.0, high * 0.9], [length * 0.35, high], [length, high * 0.8]], 7.0, 0.45]])
	return _shape(throat, _curve([[0.0, 0.0], [length * 0.25, 1.0], [length * 0.6, 0.8], [length, 0.0]]))


# --- Easter egg ---


## La campanella del granchio, battuta con una chela: corta, perché la si possa suonare a ritmo.
static func _uovo_rintocco() -> PackedFloat32Array:
	return _chime(CHIME_HZ, 0.46, 0.6)


## Il motivetto del granchio, con la stessa campanella: un valzer lento da carillon, in battute da 0,9 s. L'ultima nota
## entra a 5,4 s, poi c'è solo la coda. Ogni nota: semitoni dal rintocco, quando entra in terzi di battuta, forza.
static func _uovo_motivetto() -> PackedFloat32Array:
	return _tune(0.3, 7.4, [
		[7, 0, 1.0], [3, 2, 0.6], [5, 3, 0.9], [3, 4, 0.6], [2, 5, 0.6],
		[3, 6, 1.0], [0, 8, 0.6], [-4, 9, 0.9], [-1, 11, 0.6],
		[0, 12, 0.9], [2, 13, 0.6], [3, 14, 0.7], [2, 15, 0.9], [-1, 17, 0.6], [0, 18, 1.0],
		[-12, 0, 0.5], [-16, 3, 0.45], [-12, 6, 0.5], [-16, 9, 0.45], [-9, 12, 0.5], [-17, 15, 0.5], [-12, 18, 0.5],
	])


static func _tune(step: float, seconds: float, notes: Array) -> PackedFloat32Array:
	var out := _silence(seconds)
	for note: Array in notes:
		_add(out, _chime(CHIME_HZ * 2.0 ** (note[0] / 12.0), 1.8, 1.0), note[2], note[1] * step)
	return out


## Le fusa del gatto: un respiro che entra e uno che esce, tremanti venticinque volte al secondo. Le note tra 150 e 500 Hz
## si sentono anche da un telefono.
static func _uovo_fusa() -> PackedFloat32Array:
	const SECONDS := 2.3
	var out := _silence(SECONDS)
	var air := _noise(SECONDS)
	_add(out, _to_peak(_filter(air, &"band", _curve([[0.0, 165.0], [1.1, 185.0], [1.25, 150.0], [SECONDS, 140.0]]), 2.2)))
	_add(out, _to_peak(_filter(air, &"band", _curve([[0.0, 330.0], [1.1, 370.0], [1.25, 300.0], [SECONDS, 280.0]]), 2.6)), 0.8)
	_add(out, _to_peak(_filter(air, &"band", _curve([[0.0, 640.0]]), 1.6)), 0.34)
	# Ogni colpetto parte pieno e si spegne; tra un respiro e l'altro c'è un attimo di quiete.
	var breath := _curve([[0.0, 0.5], [0.35, 1.0], [0.95, 0.85], [1.13, 0.3], [1.3, 0.9], [1.9, 0.75], [SECONDS, 0.4]])
	var beat := [0.0]
	var last := [0.0]
	return _shape(out, func(t: float) -> float:
		beat[0] += (t - last[0]) * (26.0 if t < 1.13 else 23.0)
		last[0] = t
		return breath.call(t) * (0.45 + 0.55 * exp(-2.2 * fposmod(beat[0], 1.0)) * minf(1.0, fposmod(beat[0], 1.0) / 0.12)))


## I sonagli del berretto: saltano via insieme, tintinnano in aria e ricadono, sempre più piano.
static func _uovo_sonagli() -> PackedFloat32Array:
	var out := _silence(1.5)
	# Quando, quanti colpi vicini, forza.
	for shake: Array in [[0.0, 5, 1.0], [0.24, 4, 0.55], [0.5, 3, 0.38], [0.86, 3, 0.62], [1.02, 2, 0.26]]:
		for i: int in shake[1]:
			var hz: float = [1046.5, 1244.5, 1396.9][i % 3] * _rng.randf_range(0.985, 1.015)
			var bell := _modes(0.5, 0.005, [[hz, 0.10, 1.0], [hz * 1.34, 0.07, 0.5], [hz * 1.98, 0.04, 0.22], [hz * 0.5, 0.05, 0.3]])
			_add(out, bell, shake[2] * _rng.randf_range(0.55, 0.9), shake[0] + 0.032 * i + _rng.randf_range(0.0, 0.012))
	return out


## Una campanella un poco incrinata, e il tocco della chela. `ring` allunga o smorza la coda.
static func _chime(hz: float, seconds: float, ring: float) -> PackedFloat32Array:
	var out := _modes(seconds, 0.008, [
		[hz * 0.5, 0.3 * ring, 0.25], [hz, 0.38 * ring, 0.9], [hz * 1.007, 0.34 * ring, 0.45], [hz * 1.19, 0.16 * ring, 0.2],
		[hz * 2.0, 0.2 * ring, 0.35], [hz * 2.66, 0.1 * ring, 0.16], [hz * 3.01, 0.07 * ring, 0.1],
	])
	_add(out, _modes(0.06, 0.006, [[700.0, 0.015, 0.5], [1300.0, 0.01, 0.35]]), 0.5)
	return out


# --- Le navi del cimitero ---


## Una nave aperta con qualcosa dentro: il legno cede, entra un po' d'acqua, e tre note calde.
static func _nave_bottino() -> PackedFloat32Array:
	var out := _silence(2.6)
	_break_open(out)
	var water := _filter(_noise(1.7), &"band", _curve([[0.0, 480.0]]), 0.8)
	_add(out, _to_peak(_shape(water, func(t: float) -> float: return sin(PI * minf(t / 1.7, 1.0)) ** 2)), 0.22, 0.7)
	var notes: Array[float] = [293.7, 440.0, CHIME_HZ]
	for i in notes.size():
		_add(out, _modes(1.5, 0.03, [[notes[i], 0.45, 1.0], [notes[i] * 2.01, 0.45, 0.3]]), 0.2, 0.95 + i * 0.11)
	return out


## Una nave aperta con qualcuno dentro: il legno cede, tre colpi da dentro, e un coro di voci che si sveglia.
static func _nave_agguato() -> PackedFloat32Array:
	var out := _silence(3.0)
	_break_open(out)
	for knock: Array in [[1.0, 0.56], [1.28, 0.63], [1.5, 0.7]]:
		_add(out, _modes(0.3, 0.012, [[122.0, 0.07, 1.0], [233.0, 0.045, 0.45]]), knock[1], knock[0])
		_add(out, _crack(330.0), knock[1] * 0.35, knock[0])
	var breath := _noise(2.0)
	var choir := _silence(2.0)
	var voices: Array[float] = [311.0, 330.0, 466.0, 495.0, 740.0]
	for i in voices.size():
		var voice := _filter(breath, &"band", _curve([[0.0, voices[i]]]), 14.0)
		_add(choir, _shape(voice, func(t: float) -> float: return 1.0 + 0.5 * sin(TAU * (4.0 + i) * t + i)))
	_add(out, _to_peak(_shape(choir, func(t: float) -> float: return sin(PI * minf(t / 2.0, 1.0)) ** 1.5)), 0.55, 0.95)
	return out


## Il fianco di una nave si squarcia: il fasciame geme, poi si spezza in cinque schianti.
static func _break_open(out: PackedFloat32Array) -> void:
	var creak := _silence(0.5)
	var phase := 0.0
	for i in creak.size():
		var t := float(i) / RATE
		phase += (38.0 + 57.0 * (t / 0.5) ** 1.6 + 6.0 * sin(t * 23.0)) / RATE
		if phase >= 1.0:
			phase -= 1.0
			creak[i] = _rng.randf_range(0.5, 1.0)
	creak = _formants(creak, [[[[0.0, 520.0]], 9.0, 1.0], [[[0.0, 930.0]], 11.0, 0.8], [[[0.0, 1650.0]], 12.0, 0.5]])
	_add(out, _to_peak(_shape(creak, _curve([[0.0, 0.0], [0.06, 1.0], [0.42, 1.0], [0.5, 0.0]]))), 0.5)
	for hit: Array in [[0.3, 420.0, 0.72], [0.39, 610.0, 0.56], [0.47, 340.0, 0.8], [0.58, 760.0, 0.4], [0.69, 500.0, 0.28]]:
		_add(out, _crack(hit[1]), hit[2], hit[0])


## Un'asse che si spezza.
static func _crack(hz: float) -> PackedFloat32Array:
	var snap := _shape(_noise(0.35), func(t: float) -> float: return minf(t / 0.006, 1.0) * exp(-t / 0.07))
	return _to_peak(_formants(snap, [[[[0.0, hz]], 2.2, 1.0], [[[0.0, hz * 2.7]], 3.0, 0.6]]))


# --- Attrezzi ---


static func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(roundi(seconds * RATE))
	return out


static func _noise(seconds: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	for i in out.size():
		out[i] = _rng.randf_range(-1.0, 1.0)
	return out


## Somma `other` a `out`, a partire da `at` secondi. Ciò che esce dalla fine si perde.
static func _add(out: PackedFloat32Array, other: PackedFloat32Array, gain := 1.0, at := 0.0) -> void:
	var start := roundi(at * RATE)
	for i in mini(other.size(), out.size() - start):
		out[start + i] += other[i] * gain


## Una curva morbida per i punti [secondi, valore]; prima e dopo resta ferma.
static func _curve(points: Array) -> Callable:
	return func(t: float) -> float:
		for i in range(1, points.size()):
			if t < points[i][0]:
				var from: Array = points[i - 1]
				return lerpf(from[1], points[i][1], smoothstep(from[0], points[i][0], t))
		return points[-1][1]


## Un'ampiezza che trema senza ripetersi: `rate` colpi al secondo, profonda da 0 a 1.
static func _flutter(rate: float, depth: float, seconds: float) -> Callable:
	var points := []
	var t := 0.0
	while t < seconds + 1.0 / rate:
		points.append([t, 1.0 - depth * _rng.randf()])
		t += _rng.randf_range(0.6, 1.4) / rate
	return _curve(points)


## Moltiplica i campioni per una curva nel tempo.
static func _shape(samples: PackedFloat32Array, curve: Callable) -> PackedFloat32Array:
	var out := samples.duplicate()
	var level: float = curve.call(0.0)
	for start in range(0, out.size(), BLOCK):
		var next: float = curve.call(float(start + BLOCK) / RATE)
		for i in mini(BLOCK, out.size() - start):
			out[start + i] *= lerpf(level, next, float(i) / BLOCK)
		level = next
	return out


## Toglie al rumore gli sbalzi di volume: lo divide per la sua forza nei `seconds` attorno.
static func _even(samples: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var out := samples.duplicate()
	var half := roundi(seconds * RATE / 2.0)
	var total := 0.0
	for i in range(-half, samples.size()):
		if i + half < samples.size():
			total += samples[i + half] ** 2
		if i - half - 1 >= 0:
			total -= samples[i - half - 1] ** 2
		if i >= 0:
			out[i] /= sqrt(maxf(total, 0.0) / (2 * half + 1)) + 0.001
	return out


## Porta a 1 il picco più alto.
static func _to_peak(samples: PackedFloat32Array) -> PackedFloat32Array:
	var highest := 0.0
	for sample in samples:
		highest = maxf(highest, absf(sample))
	var out := samples.duplicate()
	for i in out.size():
		out[i] /= highest
	return out


## Filtro a frequenza variabile: "low", "band" (guadagno 1 al centro) o "high". Se `looped`, i campioni
## sono un ciclo: la prima passata porta il filtro a regime, così fine e inizio combaciano.
static func _filter(samples: PackedFloat32Array, kind: StringName, hz: Callable, q: float, looped := false) -> PackedFloat32Array:
	var out := samples.duplicate()
	var k := 1.0 / q
	var s1 := 0.0
	var s2 := 0.0
	for passage in 2 if looped else 1:
		for start in range(0, samples.size(), BLOCK):
			var g := tan(PI * minf(hz.call(float(start) / RATE), 0.45 * RATE) / RATE)
			var a1 := 1.0 / (1.0 + g * (g + k))
			var a2 := g * a1
			var a3 := g * a2
			for i in range(start, mini(start + BLOCK, samples.size())):
				var x := samples[i]
				var v3 := x - s2
				var v1 := a1 * s1 + a2 * v3
				var v2 := s2 + a2 * s1 + a3 * v3
				s1 = 2.0 * v1 - s1
				s2 = 2.0 * v2 - s2
				if kind == &"low":
					out[i] = v2
				elif kind == &"band":
					out[i] = k * v1
				else:
					out[i] = x - k * v1 - v2
	return out


## Le risonanze di una gola o di una cassa, in parallelo: [punti della frequenza, q, forza].
static func _formants(samples: PackedFloat32Array, list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(samples.size())
	for formant: Array in list:
		_add(out, _filter(samples, &"band", _curve(formant[0]), formant[1]), formant[2])
	return out


## Corde vocali: impulsi d'aria con la chiusura brusca. `jitter` è quanto sbaglia ogni ciclo,
## `rough` quanto si indeboliscono i cicli alterni: è ciò che fa sembrare vivo e rauco il suono.
static func _voice(seconds: float, pitch: Array, jitter: float, rough: float) -> PackedFloat32Array:
	const OPEN := 0.62
	var out := _silence(seconds)
	var hz := _curve(pitch)
	var phase := 0.0
	var wobble := 1.0
	var strength := 1.0
	var weak := false
	var step := 0.0
	for i in out.size():
		if i % BLOCK == 0:
			step = hz.call(float(i) / RATE) / RATE
		phase += step * wobble
		if phase >= 1.0:
			phase -= 1.0
			weak = not weak
			wobble = 1.0 + jitter * _rng.randf_range(-1.0, 1.0)
			strength = (1.0 - rough if weak else 1.0) * (1.0 - 2.0 * jitter * _rng.randf())
		if phase < OPEN:
			var u := phase / OPEN
			out[i] = strength * (2.0 * u - 3.0 * u * u)
	return out


## Un corpo colpito: somma di [Hz, secondi in cui si smorza, forza], con un attacco morbido.
static func _modes(seconds: float, attack: float, list: Array) -> PackedFloat32Array:
	var out := _silence(seconds)
	for mode: Array in list:
		var turn: float = TAU * mode[0] / RATE
		var decay := exp(-1.0 / (mode[1] * RATE))
		var level: float = mode[2]
		for i in out.size():
			out[i] += sin(turn * i) * level
			level *= decay
	var rise := roundi(attack * RATE)
	for i in mini(rise, out.size()):
		out[i] *= 0.5 - 0.5 * cos(PI * i / rise)
	return out


static func _bell(seconds: float, hz: float) -> PackedFloat32Array:
	return _modes(seconds, 0.02, [
		[hz * 0.5, 1.6, 0.5], [hz, 1.1, 0.8], [hz * 1.004, 1.0, 0.6], [hz * 1.19, 0.9, 0.7], [hz * 1.506, 0.6, 0.35],
		[hz * 2.0, 0.6, 0.6], [hz * 2.008, 0.55, 0.4], [hz * 2.66, 0.35, 0.25], [hz * 3.01, 0.3, 0.2],
	])


## Una bolla: una nota corta che sale mentre si stringe.
static func _bubble(out: PackedFloat32Array, at: float, hz: float, seconds: float, gain: float) -> void:
	var start := roundi(at * RATE)
	var count := mini(roundi(seconds * RATE), out.size() - start)
	var phase := 0.0
	for i in count:
		var u := i / (seconds * RATE)
		phase += TAU * hz * (1.0 + 0.7 * u * u) / RATE
		out[start + i] += gain * sin(phase) * sin(PI * sqrt(u)) ** 2


## Un'onda che si alza in fretta e si ritira piano, con la cresta a `at` secondi. Si ripete ogni 12 s.
static func _wave(t: float, at: float, height: float) -> float:
	var d := fposmod(t - at + LOOP_S / 2.0, LOOP_S) - LOOP_S / 2.0
	return height * exp(-(d / (1.1 if d < 0.0 else 2.0)) ** 2)


## Un'oscillazione tra -1 e 1 che fa `turns` giri interi in 12 s.
static func _cycle(t: float, turns: int, phase: float) -> float:
	return sin(TAU * turns * t / LOOP_S + phase)


## Toglie i bassi inutili, porta il suono alla forza voluta e arrotonda picchi ed estremi.
static func _master(samples: PackedFloat32Array, mix: Dictionary) -> PackedFloat32Array:
	var looped := "rise" not in mix
	var out := _filter(samples, &"high", _curve([[0.0, 60.0]]), 0.7, looped)
	if not looped:
		_fade(out, mix.rise, mix.fall)
	# Piegare i picchi toglie un po' di forza: si aggiusta in più giri.
	var gain := db_to_linear(mix.db) / _loudness(out, looped)
	var bent := out
	for passage in 4:
		bent = out.duplicate()
		for i in bent.size():
			bent[i] = CEILING * tanh(bent[i] * gain / CEILING)
		gain *= db_to_linear(mix.db) / _loudness(bent, looped)
	if looped:
		bent.append(bent[0])
	return bent


static func _fade(samples: PackedFloat32Array, rise: float, fall: float) -> void:
	var up := roundi(rise * RATE)
	var down := roundi(fall * RATE)
	for i in up:
		samples[i] *= 0.5 - 0.5 * cos(PI * i / up)
	for i in down:
		samples[-1 - i] *= 0.5 - 0.5 * cos(PI * i / down)


static func _loudness(samples: PackedFloat32Array, looped: bool) -> float:
	var heard := _filter(samples, &"high", _curve([[0.0, PHONE_HZ]]), 0.7, looped)
	var part := samples.size() if looped else roundi(LOUDNESS_S * RATE)
	var highest := 0.0
	for start in range(0, samples.size() - part + 1, part):
		var total := 0.0
		for i in range(start, start + part):
			total += heard[i] * heard[i]
		highest = maxf(highest, sqrt(total / part))
	return highest
