extends TestCase
## I temi dei duelli: i file, il giro senza stacco, il volume, e mai lo stesso due volte di fila.

const RATE := 22050.0
## Numero del tema → il campione in cui finisce l'apertura e quello in cui si torna indietro.
const LOOPS := {1: [126000, 990000], 2: [147000, 918750], 3: [77832, 856152]}


## Dopo la fine si riprende dal punto giusto, al campione, e dove si toccano non c'è uno scatto.
func test_the_seam_is_exact() -> void:
	var rate := AudioServer.get_mix_rate()
	for number: int in LOOPS:
		for id in Db.nemesis_ids():
			var label := "%s %d" % [id, number]
			var stream: AudioStreamOggVorbis = load(Music.theme_path(number, id))
			eq(stream.loop, true, label)
			eq(roundi(stream.get_length() * RATE), LOOPS[number][1], label)
			# Un quarto di campione in più: il motore tronca, e con il numero giusto a volte cadrebbe su quello prima.
			eq(roundi(stream.loop_offset * RATE), LOOPS[number][0], label)
			var turn := roundi((LOOPS[number][1] - LOOPS[number][0]) * rate / RATE)
			var end := roundi(LOOPS[number][1] * rate / RATE)
			var playback := stream.instantiate_playback()
			playback.start()
			var samples := PackedFloat32Array()
			while samples.size() < end + rate / 2.0:
				var frames := playback.mix_audio(1.0, 4096)
				if frames.is_empty():
					break
				for frame in frames:
					samples.append(frame.x)
			if samples.size() < end + rate / 2.0:
				ok(false, label + ": finisce invece di ricominciare")
				continue
			var difference := 0.0
			for i in range(end + 1000, end + roundi(rate / 2.0)):
				difference = maxf(difference, absf(samples[i] - samples[i - turn]))
			ok(difference < 0.001, "%s: i giri differiscono di %f" % [label, difference])
			var inside := 0.0
			for i in range(1000, end - 1000):
				inside = maxf(inside, absf(samples[i + 1] - samples[i]))
			var seam := 0.0
			for i in range(end - 200, end + 200):
				seam = maxf(seam, absf(samples[i + 1] - samples[i]))
			ok(seam <= inside, "%s: alla giunzione %f, altrove %f" % [label, seam, inside])


func test_never_twice_in_a_row() -> void:
	var profile := {nemesi = Nemeses.read({})}
	var last := 0
	var heard := {}
	for number in 60:
		var theme := Nemeses.theme(profile, number)
		ok(theme != last, "due volte il %d" % theme)
		eq(Nemeses.record_theme(profile, number), true)
		eq(Nemeses.theme(profile, number), theme, "ripresa, resta lo stesso")
		eq(Nemeses.record_theme(profile, number), false)
		last = theme
		heard[theme] = true
	eq(heard.size(), Nemeses.THEMES)


## Suona solo nel silenzio, sul bus della musica; in pausa si abbassa, finito il duello sfuma.
func test_the_theme_takes_the_silence() -> void:
	var music := Music.new()
	var sfx := Sfx.new()
	music.sfx = sfx
	Engine.get_main_loop().root.add_child(sfx)
	Engine.get_main_loop().root.add_child(music)
	await (Engine.get_main_loop() as SceneTree).process_frame
	music.set_process(false)
	music.start_theme(1, &"lungo")
	eq(music.is_theme_on(), false, "con il mare non parte")
	music.follow(RunState.new_run(1))
	music.stop(0.0)
	eq(sfx.ambience_level, 0.0)
	music.start_theme(1, &"lungo")
	var player := music.theme_player()
	eq([player.bus, player.playing, player.volume_linear], [Music.BUS, true, 1.0])
	sfx.paused = true
	music.advance(1.0)
	near(player.volume_linear, Music.PAUSED_LEVEL, 0.001)
	sfx.paused = false
	music.advance(1.0)
	music.end_theme()
	music.advance(Music.THEME_FADE_S / 2.0)
	ok(player.playing and player.volume_linear < 1.0)
	music.advance(Music.THEME_FADE_S)
	eq(player.playing, false)
	eq(sfx.ambience_level, 0.0, "resta il silenzio")
	music.start(0.0)
	eq(music.track_level(music.current), 1.0)
	music.free()
	sfx.free()
