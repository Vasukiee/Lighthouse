extends TestCase
## I suoni: i file generati, misurati, e chi li suona. Nessuno di questi test produce audio udibile.

const Sounds := preload("res://tools/make_sounds.gd")
const RATE := 22050
const LOOPS: Array[StringName] = [&"mare", &"vento"]
const ENEMIES: Array[StringName] = [
	&"naufrago", &"levriero", &"grappolo", &"larva", &"polena", &"granchio", &"falena",
	&"palombaro", &"soffio", &"banco", &"relitto", &"rematore", &"calafato", &"nenia",
]
const OTHERS: Array[StringName] = [
	&"campana", &"colpo_becchino", &"colpo_veggente", &"colpo_guardiano", &"colpo_pescatore", &"amo", &"faro_colpito", &"fossa",
	&"carta", &"acquisto", &"vittoria", &"sconfitta", &"morte", &"esplosione", &"marea",
	&"tuffo", &"fiato", &"fiato_spezzato", &"soffio", &"divisione", &"affonda", &"riemerge", &"oblo",
	&"uovo_rintocco", &"uovo_motivetto", &"uovo_fusa", &"uovo_sonagli", &"nave_bottino", &"nave_agguato",
	&"colpo_cieco", &"lampada_spenta", &"lampada_accesa", &"canto_1", &"canto_2", &"canto_3",
]
## Quelli che non fa make_sounds.gd: vengono da tools/cieco_suoni.py e da tools/nenia.
const MADE_APART: Array[StringName] = [
	&"colpo_cieco", &"lampada_spenta", &"lampada_accesa", &"canto_1", &"canto_2", &"canto_3", &"verso_nenia",
]
## Suoni che possono far sobbalzare: devono crescere, non scattare.
const SCARY_OTHERS: Array[StringName] = [&"campana", &"faro_colpito", &"fossa", &"sconfitta",
	&"morte", &"esplosione", &"marea",
	&"tuffo", &"fiato", &"fiato_spezzato", &"soffio", &"divisione", &"affonda", &"riemerge", &"oblo",
	&"nave_bottino", &"nave_agguato"]
const MAX_PEAK := 0.5012
## Limiti per non far male a chi ascolta in cuffia, uguali per ogni suono, anche futuro.
## Volume pesato A dei 50 ms più forti, in dB: appena sopra il più forte approvato, verso_soffio.
const MAX_LOUDNESS := -14.5
## Quanto il volume vibra tra 20 e 90 Hz rispetto alla media: è ciò che si sente come ruvido.
## I suoni approvati arrivano a 0,34; le prime versioni di Polena e Falena passavano 0,6.
const MAX_ROUGHNESS := 0.45
## Quota dell'energia pesata A tra 2 e 5 kHz, dove l'orecchio è più sensibile: appena sopra carta.
const MAX_HARSHNESS := 0.5
## Di quanto sale il volume efficace da un centesimo di secondo a quello dopo, in qualunque punto:
## appena sopra il salto più rapido approvato, carta (0,177). Il più rapido tra quelli di spavento è faro_colpito (0,165).
const MAX_JUMP := 0.18
const RIGHT := 0.0
const LEFT := PI

var _sfx: Sfx
var _vibrations: Array[int] = []


func test_every_sound_exists_with_the_right_format() -> void:
	var found := Array(ResourceLoader.list_directory("res://audio")).filter(
			func(file: String) -> bool: return file.ends_with(".wav"))
	var expected := _all_ids().map(func(id: StringName) -> String: return id + ".wav")
	found.sort()
	expected.sort()
	eq(found, expected)
	for id in _all_ids():
		var stream := _stream(id)
		eq([stream.format, stream.mix_rate, stream.stereo], [AudioStreamWAV.FORMAT_16_BITS, RATE, false], id)
		var peak := _peak(_samples(id))
		ok(peak <= MAX_PEAK and peak > 0.02, "%s: picco %.3f" % [id, peak])


func test_no_sound_is_listed_twice() -> void:
	for list: Array[StringName] in [Sfx.EFFECTS, Sfx.IMPORTANT]:
		for id in list:
			eq(list.count(id), 1, id)


func test_effects_start_and_end_in_silence() -> void:
	for id in _all_ids():
		if id in LOOPS:
			continue
		var samples := _samples(id)
		eq(_stream(id).loop_mode, AudioStreamWAV.LOOP_DISABLED, id)
		ok(absf(samples[0]) < 0.002 and absf(samples[-1]) < 0.002, "%s: scatto agli estremi" % id)


func test_loops_have_no_seam() -> void:
	for id in LOOPS:
		var stream := _stream(id)
		var samples := _samples(id)
		eq(samples.size(), 12 * RATE + 1, id)
		eq([stream.loop_mode, stream.loop_begin], [AudioStreamWAV.LOOP_FORWARD, 0], id)
		eq(stream.loop_end, 12 * RATE, id)
		# Oltre la giunzione chi suona legge ancora un campione: deve essere il primo.
		eq(samples[-1], samples[0], id)
		var steps := 0.0
		for i in range(1, samples.size()):
			steps += (samples[i] - samples[i - 1]) ** 2
		var usual := sqrt(steps / samples.size())
		ok(absf(samples[-1] - samples[-2]) < 4.0 * usual, "%s: salto alla giunzione" % id)
		# Anche il livello prosegue: un quarto di secondo prima e dopo.
		@warning_ignore("integer_division")
		var part := RATE / 4
		var ratio := _rms(samples.slice(-part)) / _rms(samples.slice(0, part))
		ok(ratio > 0.6 and ratio < 1.7, "%s: livello alla giunzione %.2f" % [id, ratio])


func test_scary_sounds_do_not_jump() -> void:
	for id: StringName in ENEMIES.map(_cry) + SCARY_OTHERS:
		var attack := _attack_ms(_samples(id))
		ok(attack >= 10.0, "%s: attacco di %.1f ms" % [id, attack])


## Un suono che comincia piano, tace e poi scatta fa sobbalzare lo stesso.
func test_the_attack_is_measured_on_the_whole_sound() -> void:
	var samples := _tone(220.0, 0.4)
	for i in RATE:
		var t := float(i) / RATE
		samples[i] *= clampf(t / 0.2, 0.0, 1.0) if t < 0.4 else (0.0 if t < 0.6 else 1.0)
	ok(_attack_ms(samples.slice(0, roundi(0.4 * RATE))) >= 10.0, "la prima parte va bene")
	ok(_attack_ms(samples) < 10.0, "lo scatto dopo no: %.1f ms" % _attack_ms(samples))


## L'attacco si misura dal silenzio: chi è già partito può scattare lo stesso, e di questo si guarda il livello.
func test_no_sound_jumps_along_the_way() -> void:
	for id in _all_ids():
		var jump := _jump(_samples(id))
		ok(jump <= MAX_JUMP, "%s: salto di %.3f in 10 ms" % [id, jump])


func test_the_jump_catches_a_step_without_silence() -> void:
	var smooth := _tone(220.0, 0.45)
	var step := smooth.duplicate()
	for i in RATE:
		var t := float(i) / RATE
		smooth[i] *= clampf(t / 0.2, 0.0, 1.0)
		step[i] *= clampf(t / 0.2, 0.0, 1.0) * 0.33 if t < 0.5 else 1.0
	ok(_attack_ms(step) >= 10.0, "l'attacco da solo non se ne accorge: %.1f ms" % _attack_ms(step))
	ok(_jump(step) > MAX_JUMP, "salto di %.3f" % _jump(step))
	ok(_jump(smooth) <= MAX_JUMP, "chi sale piano va bene: %.3f" % _jump(smooth))


func test_no_sound_hurts_the_ears() -> void:
	for id in _all_ids():
		var heard := _a_weighted(_samples(id))
		var loudness := linear_to_db(_levels(heard).max())
		var roughness := _roughness(heard)
		var harshness := _share_between(heard, 2000.0, 5000.0)
		ok(loudness <= MAX_LOUDNESS, "%s: volume pesato A %.1f dB" % [id, loudness])
		ok(roughness <= MAX_ROUGHNESS, "%s: ruvidità %.2f" % [id, roughness])
		ok(harshness <= MAX_HARSHNESS, "%s: energia tra 2 e 5 kHz %.2f" % [id, harshness])


## Le misure riconoscono ciò che devono fermare: un tono a 440 Hz va bene, vibrato a 50 Hz è ruvido,
## a 3 kHz è aspro, più forte è troppo forte.
func test_the_ear_limits_catch_bad_sounds() -> void:
	var good := _a_weighted(_tone(440.0, 0.1))
	ok(linear_to_db(_levels(good).max()) <= MAX_LOUDNESS)
	ok(_roughness(good) <= 0.05, "liscio: %.2f" % _roughness(good))
	ok(_share_between(good, 2000.0, 5000.0) <= 0.01)
	ok(_roughness(_a_weighted(_tone(440.0, 0.1, 50.0))) > MAX_ROUGHNESS)
	ok(_share_between(_a_weighted(_tone(3000.0, 0.1)), 2000.0, 5000.0) > MAX_HARSHNESS)
	ok(linear_to_db(_levels(_a_weighted(_tone(1000.0, 0.4))).max()) > MAX_LOUDNESS)


## Le prime versioni di questi due versi davano fastidio in cuffia: per loro i limiti sono più stretti.
func test_polena_and_falena_are_gentle() -> void:
	for id: StringName in [&"verso_polena", &"verso_falena"]:
		var heard := _a_weighted(_samples(id))
		var levels := _levels(heard)
		var loudness := linear_to_db(levels.max())
		# Le prime versioni stavano a -17,9 dB.
		ok(loudness <= -22.9, "%s: volume pesato A %.1f dB" % [id, loudness])
		var roughness := _roughness(heard)
		ok(roughness <= 0.22, "%s: ruvidità %.2f" % [id, roughness])
		var high := _share_between(heard, 2000.0, RATE / 2.0)
		ok(high <= 0.1, "%s: energia sopra 2 kHz %.2f" % [id, high])
		var tone := _strongest_tone_above_1k(heard)
		ok(tone <= 0.03, "%s: tono sopra 1 kHz %.3f" % [id, tone])
		var rise := _rise_ms(levels)
		levels.reverse()
		var fall := _rise_ms(levels)
		ok(rise >= 150.0, "%s: salita di %.0f ms" % [id, rise])
		ok(fall >= 150.0, "%s: spegnimento di %.0f ms" % [id, fall])


## Un telefono rende poco sotto i 200 Hz: lì sopra ogni suono deve avere quasi tutta la sua forza,
## e deve emergere dal mare e dal vento messi insieme: i versi anche da dove compaiono i nemici.
func test_sounds_are_heard_on_a_phone() -> void:
	var ambience := sqrt(_rms(_above_200(_samples(&"mare"))) ** 2 + _rms(_above_200(_samples(&"vento"))) ** 2)
	for id in _all_ids():
		var samples := _samples(id)
		var above := _above_200(samples)
		var share := _rms(above) / _rms(samples)
		ok(share > 0.6, "%s: quota sopra 200 Hz %.2f" % [id, share])
		if id not in LOOPS:
			var level := linear_to_db(_loudest(above) / ambience)
			if id.begins_with("verso_"):
				level += Sfx.FAR_DB
			# La Falena sta un po' più sotto: più forte darebbe di nuovo fastidio in cuffia.
			ok(level > (3.5 if id == &"verso_falena" else 5.0), "%s: solo %.1f dB sopra il mare" % [id, level])


func test_cries_differ() -> void:
	var prints := {}
	for kind in ENEMIES:
		prints[kind] = _fingerprint(_samples(_cry(kind)))
	for i in ENEMIES.size():
		for j in i:
			var a: PackedFloat32Array = prints[ENEMIES[i]]
			var b: PackedFloat32Array = prints[ENEMIES[j]]
			var length := float(_samples(_cry(ENEMIES[i])).size()) / _samples(_cry(ENEMIES[j])).size()
			var distance := absf(log(length))
			for k in a.size():
				distance += absf(a[k] - b[k])
			ok(distance > 0.4, "%s e %s si somigliano: %.2f" % [ENEMIES[i], ENEMIES[j], distance])


## Lo script produce sempre gli stessi file, tutti quelli che fa.
func test_the_generator_is_repeatable() -> void:
	for id in _all_ids():
		if id in MADE_APART:
			ok(id not in Sounds.MIX, id)
			continue
		var made: PackedFloat32Array = Sounds.render(id)
		var saved := _samples(id)
		eq(made.size(), saved.size(), id)
		var worst := 0.0
		for i in mini(made.size(), saved.size()):
			worst = maxf(worst, absf(made[i] - saved[i]))
		ok(worst < 0.0002, "%s: scarto %.5f" % [id, worst])


func test_at_most_three_voices_of_the_same_sound() -> void:
	await _start()
	for i in 5:
		_sfx.play(&"campana")
	eq(_sfx.voices_of(&"campana").size(), 3)
	await _end()


## Tante creature uguali non si sommano senza fine: due versi al massimo, il secondo più piano.
func test_at_most_two_copies_of_the_same_cry() -> void:
	await _start()
	for kind in ENEMIES:
		for i in 4:
			_sfx.play(_cry(kind))
		var voices := _sfx.voices_of(_cry(kind))
		eq(voices.size(), 2, kind)
		eq(voices[0].player.volume_db, 0.0, kind)
		eq(voices[1].player.volume_db, -4.0, kind)
		_sfx.stop_effects()
	_sfx.play(&"verso_polena")
	eq(_sfx.voices_of(&"verso_polena")[0].player.volume_db, 0.0, "da solo torna a volume pieno")
	_sfx.stop_effects()
	for i in 2:
		_sfx.play(&"campana")
	eq(_sfx.voices_of(&"campana")[1].player.volume_db, 0.0, "vale solo per i versi")
	await _end()


func test_at_most_twelve_voices() -> void:
	await _start()
	_sfx.start_ambience()
	for round_trip in 3:
		for kind in ENEMIES:
			_sfx.play(_cry(kind))
	eq(_playing(), 12)
	_sfx.stop_effects()
	eq(_playing(), 2, "mare e vento non si fermano per far posto")
	await _end()


func test_important_sounds_take_the_place_of_the_others() -> void:
	await _start()
	_sfx.start_ambience()
	for i in 2:
		for id: StringName in [&"verso_naufrago", &"verso_grappolo", &"verso_falena", &"verso_granchio", &"verso_polena"]:
			_sfx.play(id)
	eq(_playing(), 12)
	_sfx.play(&"fossa")
	eq(_sfx.voices_of(&"fossa").size(), 0, "un suono qualunque aspetta")
	_sfx.play(&"faro_colpito")
	eq(_sfx.voices_of(&"faro_colpito").size(), 1)
	eq(_sfx.voices_of(&"verso_naufrago").size(), 1, "tace il più vecchio")
	eq(_playing(), 12)
	await _end()


func test_a_finished_sound_frees_its_voice() -> void:
	await _start()
	_sfx.play(&"colpo_becchino")
	eq(_playing(), 1)
	await _wait(1.0)
	eq(_playing(), 0)
	await _end()


func test_ambience_starts_once_and_stops() -> void:
	await _start()
	_sfx.start_ambience()
	_sfx.start_ambience()
	eq(_playing(), 2)
	_sfx.stop_effects()
	eq(_playing(), 2)
	_sfx.stop_ambience()
	eq(_playing(), 0)
	await _end()


## Un round vero: ogni verso arriva dal buio e dal lato di chi lo fa.
func test_cries_come_from_the_dark_on_the_right_side() -> void:
	await _start()
	for round_number: int in [1, 5, 11]:
		var combat := _combat(round_number)
		var heard := 0
		while not combat.finished and combat.t < 60.0:
			combat.step()
			var newborn: Enemy = null
			for event in combat.events:
				if event.type == &"spawn" and newborn == null:
					newborn = _enemy(combat, event.uid)
			_sfx.react(combat.events, combat)
			combat.events.clear()
			if newborn != null and newborn.prev_r == Db.rules().luce.comparsa_m:
				var voices := _sfx.voices_of(_cry(newborn.kind))
				eq(voices.size(), 1, newborn.kind)
				ok(newborn.r > combat.light and not newborn.lit, "nel buio")
				ok(voices[0].panner.pan * cos(newborn.angle) >= 0.0, "lato giusto")
				near(absf(voices[0].panner.pan), Sfx.PAN_MAX * absf(cos(newborn.angle)), 0.001)
				heard += 1
			_sfx.stop_effects()
		ok(heard >= 5, "round %d: %d versi" % [round_number, heard])
	await _end()


func test_every_kind_has_its_cry() -> void:
	await _start()
	for kind in ENEMIES:
		var combat := _combat(1)
		combat.spawn(kind, LEFT, 14.0)
		_sfx.react(combat.events, combat)
		eq(_sfx.voices_of(_cry(kind)).size(), 1, kind)
		_sfx.stop_effects()
	await _end()


## Il lato si misura su ciò che esce davvero.
func test_the_side_is_real() -> void:
	await _start()
	for angle: float in [LEFT, RIGHT]:
		var combat := _combat(1)
		combat.spawn(&"palombaro", angle, 14.0)
		_sfx.react(combat.events, combat)
		var peaks := await _measure(1.2)
		var difference := peaks.x - peaks.y
		ok(difference > 6.0 if angle == LEFT else difference < -6.0, "sinistra %.1f dB, destra %.1f dB" % [peaks.x, peaks.y])
		_sfx.stop_effects()
		await _wait(0.1)
	await _end()


func test_near_enemies_are_louder() -> void:
	await _start()
	var combat := _combat(1)
	combat.spawn(&"naufrago", LEFT, 14.0)
	_sfx.react(combat.events, combat)
	combat.events.clear()
	var far := _sfx.voices_of(&"verso_naufrago")[0].player.volume_db
	_sfx.stop_effects()
	combat.spawn(&"naufrago", LEFT, 5.0)
	_sfx.react(combat.events, combat)
	var close := _sfx.voices_of(&"verso_naufrago")[0].player.volume_db
	ok(far < close - 2.0)
	ok(far > -15.0, "lontano ma udibile")
	await _end()


func test_attacks_and_tower_hits_from_a_real_round() -> void:
	await _start()
	for active: StringName in Db.ids(&"personaggi"):
		var combat := _combat(3, active)
		var hits := 0
		var pits := 0
		while not combat.finished and combat.t < 60.0:
			combat.step()
			var types := combat.events.map(func(event: Dictionary) -> StringName: return event.type)
			_sfx.react(combat.events, combat)
			combat.events.clear()
			# Anche se il raggio ne colpisce più d'uno, l'attacco è uno.
			eq(_sfx.voices_of(Sfx.hit_sound(active)).size(), int(&"hit" in types))
			eq(_sfx.voices_of(&"fossa").size(), int(&"fossa" in types))
			eq(_sfx.voices_of(&"faro_colpito").size(), int(&"tower_hit" in types))
			eq(_sfx.voices_of(&"morte").size(), int(&"die" in types))
			hits += int(&"hit" in types)
			pits += int(&"fossa" in types)
			_sfx.stop_effects()
		ok(hits > 5, active)
		eq(pits > 0, active == &"becchino")
	await _end()


## I danni di un'esplosione portano la firma di chi è attivo, ma non sono un suo attacco.
func test_explosions_are_not_attacks() -> void:
	await _start()
	var combat := _combat(1, &"veggente")
	combat.state.cards.append(&"epitaffio")
	var victim := combat.spawn(&"naufrago", LEFT, 4.0)
	combat.spawn(&"granchio", LEFT, 4.5)
	victim.marked = true
	victim.hits_in_row = 2
	_sfx.react(combat.events, combat)
	combat.events.clear()
	combat.damage(victim, 1.0, &"prova")
	combat.events.clear()
	victim.hp = 0.0
	combat._die(victim, &"becchino")
	var types := combat.events.map(func(event: Dictionary) -> StringName: return event.type)
	eq(types, [&"explosion", &"hit", &"die"])
	_sfx.react(combat.events, combat)
	eq(_sfx.voices_of(&"colpo_veggente").size(), 0)
	for id: StringName in [&"esplosione", &"morte"]:
		var voices := _sfx.voices_of(id)
		eq(voices.size(), 1, id)
		near(voices[0].panner.pan, -Sfx.PAN_MAX, 0.001, "dal lato di chi muore")
	await _end()


## A velocità doppia un fotogramma contiene più passi: chi vi compare e vi muore si sente lo stesso,
## dal suo lato, anche se Combat l'ha già tolto.
func test_born_and_dead_in_the_same_frame() -> void:
	await _start()
	for angle: float in [LEFT, RIGHT]:
		var combat := _combat(1)
		_sfx.react(combat.events, combat)
		var enemy := combat.spawn(&"levriero", angle, 14.0)
		combat.damage(enemy, 999.0, &"becchino")
		eq(combat.enemies.size(), 0)
		_sfx.react(combat.events, combat)
		for id: StringName in [&"verso_levriero", &"colpo_becchino", &"morte"]:
			var voices := _sfx.voices_of(id)
			eq(voices.size(), 1, id)
			if not voices.is_empty():
				near(voices[0].panner.pan, Sfx.PAN_MAX * cos(angle), 0.001, id)
		_sfx.stop_effects()
	await _end()


## La marea arriva da tutte le parti, e si sente anche nella folla.
func test_the_tide_is_heard_in_a_crowd() -> void:
	await _start()
	for kind in ENEMIES:
		_sfx.play(_cry(kind))
	var combat := _combat(1)
	combat.emit_event({type = &"tide", uid = 0})
	_sfx.react(combat.events, combat)
	eq(_sfx.voices_of(&"marea").size(), 1)
	eq(_sfx.voices_of(&"marea")[0].panner.pan, 0.0)
	await _end()


## La lampada del Cieco si sente quando si spegne e quando si riaccende, una volta sola.
func test_the_lamp_of_the_blind_man() -> void:
	await _start()
	var s := RunState.new_run(5)
	s.char_order.assign([&"cieco", &"veggente", &"becchino"])
	var c := Combat.new(s, {groups = [], bosses = []})
	for event: Array in [[&"lamp_off", &"lampada_spenta"], [&"lamp_on", &"lampada_accesa"]]:
		_sfx.react([{type = event[0], uid = 0}] as Array[Dictionary], c)
		eq(_sfx.voices_of(event[1]).size(), 1, event[1])
	await _end()


## Gli artefatti usano suoni già approvati, uno per uso.
func test_artifacts_reuse_known_sounds() -> void:
	await _start()
	var combat := _combat(1)
	for id in Db.ids(&"artefatti"):
		var sound := Sfx.ARTIFACTS[id]
		ok(sound in Sfx.EFFECTS, id)
		_sfx.stop_effects()
		_sfx.react([{type = &"artifact", uid = 0, id = id, alone = false}] as Array[Dictionary], combat)
		eq(_sfx.voices_of(sound).size(), 1, id)
	await _end()


## Ogni suono è già in memoria prima che serva: in combattimento non si legge dal disco.
func test_every_sound_is_loaded_at_the_start() -> void:
	await _start()
	for id in _all_ids():
		ok(id in _sfx._streams, id)
	await _end()


## In un altro combattimento gli uid ricominciano da 1: non si confondono con quelli di prima.
func test_a_new_combat_forgets_the_old_one() -> void:
	await _start()
	var first := _combat(1)
	first.spawn(&"naufrago", LEFT, 14.0)
	_sfx.react(first.events, first)
	_sfx.stop_effects()
	var second := _combat(1)
	second.emit_event({type = &"hit", uid = 1, amount = 1.0, source = &"becchino"})
	_sfx.react(second.events, second)
	eq(_sfx.voices_of(&"colpo_becchino")[0].panner.pan, 0.0)
	await _end()


## La lenza trema per metà del tempo a ×2: il suono corre il doppio, e tace appena la si molla.
func test_the_line_keeps_up_with_the_speed() -> void:
	await _start()
	var s := RunState.new_run(7)
	s.char_order.assign([&"pescatore", &"becchino", &"veggente"])
	s.round = 5
	s.phase = &"combat"
	s.duel = &"sfuggita"
	for speed: int in [1, 2]:
		var d := Duel.create(s)
		_sfx.pace.speed = speed
		var hear := func(pose: StringName) -> void:
			while not d.is_open() or d.pose_of(d.main).pose != pose:
				d.step()
			_sfx.stop_effects()
			_sfx.react(d.events.slice(-3), d)
			d.events.clear()
		hear.call(&"trema")
		var voices := _sfx.voices_of(&"nemesi/lenza_trema")
		eq(voices.size(), 1)
		if voices.size() == 1:
			near(voices[0].player.pitch_scale, speed, 0.001)
		d.attacks.obey({kind = &"amo", uid = 0})
		d.step()
		_sfx.react(d.events, d)
		eq([_sfx.voices_of(&"nemesi/lenza_trema").size(), _sfx.voices_of(&"nemesi/lenza_corre").size()], [0, 1])
		_sfx.stop_effects()
	await _end()


func test_vibration_only_when_the_tower_is_hit() -> void:
	await _start()
	var combat := _combat(1)
	combat.attackers_enabled = false
	var hits := 0
	while hits == 0:
		combat.step()
		for event in combat.events:
			hits += int(event.type == &"tower_hit")
		_sfx.react(combat.events, combat)
		combat.events.clear()
		eq(_vibrations.size(), mini(hits, 1))
	eq(_vibrations, [40] as Array[int])
	await _end()


func test_vibration_at_most_every_half_second() -> void:
	await _start()
	var combat := _combat(1)
	var hit: Array[Dictionary] = [{type = &"tower_hit", uid = 1, amount = 6}, {type = &"tower_hit", uid = 2, amount = 6}]
	_sfx.react(hit, combat)
	eq(_vibrations.size(), 1)
	_sfx.advance(0.45)
	_sfx.react(hit, combat)
	eq(_vibrations.size(), 1)
	_sfx.advance(0.06)
	_sfx.react(hit, combat)
	eq(_vibrations.size(), 2)
	_sfx.vibration = false
	_sfx.advance(1.0)
	_sfx.react(hit, combat)
	eq(_vibrations.size(), 2, "spenta")
	await _end()


func test_pause_silences_and_resumes() -> void:
	await _start()
	_sfx.start_ambience()
	_sfx.play(&"sconfitta")
	await _wait(0.1)
	_sfx.paused = true
	await _wait(0.1)
	ok((await _measure(0.2)).x < -100.0, "in pausa si tace")
	_sfx.play(&"carta")
	eq(_sfx.voices_of(&"carta").size(), 0)
	_sfx.paused = false
	eq(_sfx.voices_of(&"sconfitta").size(), 1, "riprende da dov'era")
	ok((await _measure(0.3)).x > -60.0)
	await _end()


## Dal menu di pausa si può uscire dalla partita: riaprendo, i suoni di prima non tornano.
func test_changes_made_while_paused_hold() -> void:
	await _start()
	_sfx.play(&"sconfitta")
	_sfx.paused = true
	_sfx.stop_effects()
	_sfx.start_ambience()
	eq(_playing(), 0)
	_sfx.paused = false
	eq(_playing(), 2, "solo mare e vento")
	_sfx.paused = true
	_sfx.stop_ambience()
	_sfx.paused = false
	eq(_playing(), 0)
	await _end()


## Tornando nell'app non si riaccende ciò che la pausa del gioco tiene fermo.
func test_background_and_pause_are_separate() -> void:
	await _start()
	_sfx.start_ambience()
	_sfx.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(_playing(), 0)
	_sfx.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	eq(_playing(), 2)
	_sfx.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_sfx.paused = true
	_sfx.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	eq(_playing(), 0)
	_sfx.paused = false
	eq(_playing(), 2)
	await _end()


## Il volume lo regola Main sul bus 0: a zero tutto tace, e da nessun'altra parte si passa.
func test_volume_zero_is_silence() -> void:
	var store := SaveStore.new(temp_dir())
	store.save_profile({settings = {volume = 0.0, vibration = true, fewer_flashes = false}})
	var main: Main = load("res://ui/main.tscn").instantiate()
	main.store = store
	main.updates = UpdateChecker.new()
	main.updates.fetch = func(_url: String) -> void: pass
	if not _tree().root.is_inside_tree():
		await _tree().process_frame
	_tree().root.add_child(main)
	main.sfx.play(&"faro_colpito")
	var silent := await _measure(0.3)
	ok(silent.x < -100.0, "a zero %.1f dB" % silent.x)
	main._change_settings({volume = 1.0, vibration = true, fewer_flashes = false})
	ok((await _measure(0.3)).x > -60.0, "a volume pieno si sente")
	main.free()
	await _wait(0.05)
	AudioServer.set_bus_volume_db(0, 0.0)
	AudioServer.set_bus_mute(0, false)


## La folla non distorce e non assorda: il limitatore tiene la somma sotto i -6 dB.
func test_a_crowd_does_not_clip() -> void:
	await _start()
	_sfx.start_ambience()
	for i in 3:
		for id: StringName in [&"verso_banco", &"faro_colpito", &"sconfitta", &"verso_palombaro"]:
			_sfx.play(id)
	var peaks := await _measure(1.0)
	ok(maxf(peaks.x, peaks.y) <= -5.5, "picco %.1f dB" % maxf(peaks.x, peaks.y))
	await _end()


func _tree() -> SceneTree:
	return Engine.get_main_loop()


func _start() -> void:
	# Al primo fotogramma la radice non è ancora pronta.
	if not _tree().root.is_inside_tree():
		await _tree().process_frame
	_sfx = Sfx.new()
	_sfx.vibrate = func(ms: int) -> void: _vibrations.append(ms)
	_tree().root.add_child(_sfx)
	# Il tempo lo danno le prove.
	_sfx.set_process(false)


func _end() -> void:
	_sfx.free()
	# Il motore lascia le voci fermate solo al giro audio dopo.
	await _wait(0.05)


func _wait(seconds: float) -> void:
	await _tree().create_timer(seconds).timeout


## Il picco più alto uscito dal bus 0 in questo tempo, in dB: x sinistra, y destra.
func _measure(seconds: float) -> Vector2:
	# Si scarta ciò che era già in coda: con il computer occupato è di più.
	await _wait(0.15)
	var highest := Vector2(-200.0, -200.0)
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		await _tree().process_frame
		highest.x = maxf(highest.x, AudioServer.get_bus_peak_volume_left_db(0, 0))
		highest.y = maxf(highest.y, AudioServer.get_bus_peak_volume_right_db(0, 0))
	return highest


func _playing() -> int:
	return _sfx.find_children("*", "AudioStreamPlayer", true, false) \
			.filter(func(player: AudioStreamPlayer) -> bool: return player.playing).size()


func _combat(round_number: int, active: StringName = &"becchino") -> Combat:
	var state := RunState.new_run(7)
	state.round = round_number
	state.char_order = [active] as Array[StringName]
	for id: StringName in Db.ids(&"personaggi"):
		if id != active and state.char_order.size() < Nights.places(0):
			state.char_order.append(id)
	return Combat.new(state, RoundGen.generate(state))


func _enemy(combat: Combat, uid: int) -> Enemy:
	for e in combat.enemies:
		if e.uid == uid:
			return e
	return null


func _cry(kind: StringName) -> StringName:
	return StringName("verso_" + kind)


func _all_ids() -> Array[StringName]:
	var result: Array[StringName] = LOOPS + OTHERS
	for kind in ENEMIES:
		result.append(_cry(kind))
	return result


func _stream(id: StringName) -> AudioStreamWAV:
	return load("res://audio/%s.wav" % id)


func _samples(id: StringName) -> PackedFloat32Array:
	var data := _stream(id).data
	var result := PackedFloat32Array()
	@warning_ignore("integer_division")
	result.resize(data.size() / 2)
	for i in result.size():
		result[i] = data.decode_s16(i * 2) / 32768.0
	return result


func _peak(samples: PackedFloat32Array) -> float:
	var highest := 0.0
	for x in samples:
		highest = maxf(highest, absf(x))
	return highest


func _rms(samples: PackedFloat32Array) -> float:
	var total := 0.0
	for x in samples:
		total += x * x
	return sqrt(total / samples.size())


## Il volume efficace del decimo di secondo più forte.
func _loudest(samples: PackedFloat32Array) -> float:
	@warning_ignore("integer_division")
	var part := RATE / 10
	var highest := 0.0
	for start in range(0, maxi(1, samples.size() - part), part):
		highest = maxf(highest, _rms(samples.slice(start, start + part)))
	return highest


## I campioni come li pesa l'orecchio: la curva A, senza la discesa sopra i 12 kHz che qui non serve.
func _a_weighted(samples: PackedFloat32Array) -> PackedFloat32Array:
	var result := samples.duplicate()
	for hz: float in [20.6, 20.6, 107.7, 737.9]:
		var keep := 1.0 / (1.0 + TAU * hz / RATE)
		var before := 0.0
		var y := 0.0
		for i in result.size():
			var x := result[i]
			y = keep * (y + x - before)
			before = x
			result[i] = y
	for i in result.size():
		result[i] *= 1.33
	return result


## Il volume efficace di finestre di 50 ms, una ogni 5 ms.
func _levels(samples: PackedFloat32Array) -> Array[float]:
	@warning_ignore("integer_division")
	var part := RATE / 20
	@warning_ignore("integer_division")
	var hop := RATE / 200
	var sums := PackedFloat64Array([0.0])
	for x in samples:
		sums.append(sums[-1] + x * x)
	var result: Array[float] = []
	for start in range(0, samples.size() - part + 1, hop):
		result.append(sqrt(maxf(0.0, sums[start + part] - sums[start]) / part))
	return result


## Quanto ci mette il volume a passare dal 10% al 90% del massimo, in millisecondi.
func _rise_ms(levels: Array[float]) -> float:
	var highest: float = levels.max()
	var from := levels.find_custom(func(level: float) -> bool: return level >= highest * 0.1)
	var to := levels.find_custom(func(level: float) -> bool: return level >= highest * 0.9)
	return (to - from) * 5.0


## Il salto più grande del volume efficace tra due centesimi di secondo in fila, provando ogni 2,5 ms.
func _jump(samples: PackedFloat32Array) -> float:
	@warning_ignore("integer_division")
	var part := RATE / 100
	@warning_ignore("integer_division")
	var hop := part / 4
	var levels: Array[float] = []
	for start in range(0, samples.size() - part + 1, hop):
		levels.append(_rms(samples.slice(start, start + part)))
	var highest := 0.0
	for i in range(4, levels.size()):
		highest = maxf(highest, levels[i] - levels[i - 4])
	return highest


## Quanto vibra il volume tra 20 e 90 Hz, rispetto alla sua media. Conta tutta la banda e non solo
## il battito più forte: così pesa anche uno scricchiolio irregolare.
func _roughness(samples: PackedFloat32Array) -> float:
	const PART := 55
	var envelope := PackedFloat64Array()
	var mean := 0.0
	for start in range(0, samples.size() - PART + 1, PART):
		var level := 0.0
		for i in range(start, start + PART):
			level += absf(samples[i])
		envelope.append(level / PART)
		mean += level / PART
	mean /= envelope.size()
	var seconds := envelope.size() * float(PART) / RATE
	var power := 0.0
	for bin in range(ceili(20.0 * seconds), floori(90.0 * seconds) + 1):
		# Goertzel: la forza di una sola frequenza.
		var turn := 2.0 * cos(TAU * bin / envelope.size())
		var s1 := 0.0
		var s2 := 0.0
		for level in envelope:
			var s := level - mean + turn * s1 - s2
			s2 = s1
			s1 = s
		power += s1 * s1 + s2 * s2 - turn * s1 * s2
	return sqrt(2.0 * power) / envelope.size() / mean


## La quota di energia tra due frequenze.
func _share_between(samples: PackedFloat32Array, from: float, to: float) -> float:
	var band := samples
	# Due filtri in fila per lato: insieme tagliano netto.
	for q: float in [0.541, 1.307]:
		band = Sounds._filter(band, &"high", func(_t: float) -> float: return from, q)
		if to < RATE * 0.45:
			band = Sounds._filter(band, &"low", func(_t: float) -> float: return to, q)
	return (_rms(band) / _rms(samples)) ** 2


## La quota di energia della striscia di 60 Hz più forte sopra 1 kHz: alta se lì c'è un fischio.
func _strongest_tone_above_1k(samples: PackedFloat32Array) -> float:
	var highest := 0.0
	for hz in range(1030, 5000, 60):
		var band: PackedFloat32Array = Sounds._filter(samples, &"band", func(_t: float) -> float: return hz, hz / 60.0)
		highest = maxf(highest, (_rms(band) / _rms(samples)) ** 2)
	return highest


## Un secondo di tono puro. Con `beat` il volume va e viene da zero tante volte al secondo.
func _tone(hz: float, level: float, beat := 0.0) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in RATE:
		var t := float(i) / RATE
		result.append(level * sin(TAU * hz * t) * (0.5 + 0.5 * cos(TAU * beat * t)))
	return result


## Toglie i bassi, circa come l'altoparlante di un telefono: due filtri del primo ordine.
func _above_200(samples: PackedFloat32Array) -> PackedFloat32Array:
	var result := samples.duplicate()
	var keep := 1.0 / (1.0 + TAU * 200.0 / RATE)
	for times in 2:
		var before := 0.0
		var y := 0.0
		for i in result.size():
			var x := result[i]
			y = keep * (y + x - before)
			before = x
			result[i] = y
	return result


## Quanto ci mette a passare dal 10% al 90% del massimo, in millisecondi: la volta più rapida, tra
## tutte quelle in cui parte dal silenzio.
func _attack_ms(samples: PackedFloat32Array) -> float:
	var highest := _peak(samples)
	# Tra due creste di un suono grave c'è sempre un attimo più debole: non è silenzio.
	var gap := RATE * 12 / 1000.0
	var fastest := INF
	var last := -INF
	var from := 0
	var arrived := false
	for i in samples.size():
		var level := absf(samples[i])
		if level < highest * 0.1:
			continue
		if i - last > gap:
			from = i
			arrived = false
		last = i
		if level >= highest * 0.9 and not arrived:
			arrived = true
			fastest = minf(fastest, (i - from) * 1000.0 / RATE)
	return fastest


## Come si distribuisce il suono: 4 parti di tempo per 7 di frequenza, la somma vale 1.
## In fondo, quanto trema: di quanto cambia in media il volume da un centesimo di secondo all'altro.
func _fingerprint(samples: PackedFloat32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(28)
	var total := 0.0
	var once := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
	var low := once.duplicate()
	var keeps := PackedFloat32Array()
	for band in 7:
		keeps.append(1.0 - exp(-TAU * 120.0 * pow(2.0, band) / RATE))
	for i in samples.size():
		@warning_ignore("integer_division")
		var part := i * 4 / samples.size()
		for band in 7:
			once[band] += keeps[band] * (samples[i] - once[band])
			low[band] += keeps[band] * (once[band] - low[band])
			var level := low[band] - (low[band - 1] if band > 0 else 0.0)
			result[part * 7 + band] += level * level
			total += level * level
	for k in result.size():
		result[k] /= total
	@warning_ignore("integer_division")
	var part := RATE / 100
	var levels := PackedFloat32Array()
	for start in range(0, samples.size() - part, part):
		levels.append(_rms(samples.slice(start, start + part)))
	var changes := 0.0
	var sum := 0.0
	for i in range(1, levels.size()):
		changes += absf(levels[i] - levels[i - 1])
		sum += levels[i]
	result.append(changes / sum)
	return result
