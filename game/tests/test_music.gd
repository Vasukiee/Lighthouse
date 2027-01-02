extends FlowCase
## La musica della partita: quando si sente, quale brano, il suo volume e la giunzione dei brani.

const STEP_S := 0.05

var _music: Music


## Come FlowCase, ma il tempo della musica lo danno le prove.
func _open() -> void:
	await super()
	_music = _main.music
	_music.set_process(false)


func test_every_track_loops() -> void:
	ok(Music.TRACKS.size() >= 2)
	for id: StringName in Music.TRACKS + Music.OWN.values() + BossDance.BEATS_S.keys() + Music.PARTS[Shanty.SONG]:
		var stream: AudioStreamOggVorbis = load(Music.path_of(id))
		eq([stream.loop, stream.loop_offset], [true, 0.0], id)
		# I brani delle partite sono tanti e lunghi: bastano 22050. Quelli disco hanno piatti e battiti di mani.
		eq(stream.packet_sequence.sampling_rate, 22050.0 if id in Music.TRACKS + Music.OWN.values() else 44100.0, id)


## Il secondo giro è uguale al primo, campione per campione, e dove si toccano non c'è uno scatto.
func test_the_seam_is_exact() -> void:
	var rate := AudioServer.get_mix_rate()
	for id: StringName in Music.TRACKS + Music.OWN.values() + BossDance.BEATS_S.keys() + Music.PARTS[Shanty.SONG]:
		var stream: AudioStreamOggVorbis = load(Music.path_of(id))
		var file_rate := stream.packet_sequence.sampling_rate
		# La durata arriva arrotondata: prima si ricava quanti campioni ha il file.
		var period := roundi(roundi(stream.get_length() * file_rate) * rate / file_rate)
		var playback := stream.instantiate_playback()
		playback.start()
		var samples := PackedFloat32Array()
		while samples.size() < period + rate:
			var frames := playback.mix_audio(1.0, 4096)
			if frames.is_empty():
				break
			for frame in frames:
				samples.append(frame.x)
		if samples.size() < period + rate:
			ok(false, "%s: finisce invece di ricominciare" % id)
			continue
		var difference := 0.0
		# All'inizio l'interpolazione parte dal silenzio.
		for i in range(1000, roundi(rate)):
			difference = maxf(difference, absf(samples[i] - samples[period + i]))
		ok(difference < 0.0001, "%s: i giri differiscono di %f" % [id, difference])
		var inside := 0.0
		for i in range(1000, period - 1000):
			inside = maxf(inside, absf(samples[i + 1] - samples[i]))
		var seam := 0.0
		for i in range(period - 1000, period + 1000):
			seam = maxf(seam, absf(samples[i + 1] - samples[i]))
		ok(inside > 0.0 and seam <= inside * 1.5, "%s: alla giunzione %f, altrove %f" % [id, seam, inside])


## Mare fino all'ordine, musica dalle carte al risultato, senza mai ricominciare.
func test_the_music_takes_the_place_of_the_sea() -> void:
	await _open()
	_hears_sea("menu")
	for button: String in ["%Bestiary", "%Achievements", "%Settings"]:
		await _tap_on(_main.screen.get_node(button))
		_wait_fade()
		_hears_sea(button)
		await _back()
	await _tap_on(_main.screen.get_node("%Free"))
	_wait_fade()
	ok(_main.screen is OrderScreen)
	_hears_sea("ordine")
	await _choose_order()
	ok(_main.screen is CardsScreen)
	_music.advance(Music.FADE_S / 2.0)
	near(_music.sea_level, 0.5, 0.01, "a metà si sentono tutti e due")
	near(_music.track_level(_music.current), 0.5, 0.01)
	near(_main.sfx.ambience_level, sqrt(0.5), 0.01, "a metà la forza totale non cala")
	_music.advance(Music.FADE_S / 2.0)
	_hears_music("carte")
	var track := _music.current
	var starts := _music.starts
	await _tap_on(_main.screen.get_node("%Redraw"))
	_music.advance(STEP_S)
	_hears_music("carte cambiate")
	await _choose_card()
	_hears_music("preparazione")
	_ignite()
	_music.advance(STEP_S)
	_hears_music("combattimento")
	_win_round()
	eq(_main.controller.state.round, 2)
	_music.advance(STEP_S)
	_hears_music("round dopo")
	eq([_music.current, _music.starts], [track, starts], "lo stesso brano, mai ricominciato")
	_main.controller.state.round = Nights.rounds(0)
	_ignite()
	_run_play(Play.START_S + 0.3)
	_main.controller.combat.finished = true
	_main.controller.combat.won = true
	_main.screen.advance(FRAME_S)
	ok(_main.screen is Play)
	_music.advance(STEP_S)
	ok(_music.sea_level > 0.0, "finita la partita il mare torna subito")
	_run_play(Play.ending_s(Ending.Kind.DAWN) + 0.3)
	ok(_main.screen is ResultScreen, "finita la scena si apre il resoconto")
	_wait_fade()
	_hears_sea("risultato")
	await _close()


func test_a_night_too() -> void:
	await _open()
	_main._start(1)
	await _ready_to_tap()
	if _main.screen is OrderScreen:
		_hears_sea("ordine")
		_main.controller.choose_order(Nights.teams(1)[0])
		_main.show_phase()
	_wait_fade()
	_hears_music("carte della notte")
	_main._show_campaign()
	_wait_fade()
	_hears_sea("pagina della campagna")
	_main._show_diary(1)
	_wait_fade()
	_hears_sea("diario")
	await _close()


## Dall'eroe dopo un brano diverso; tutti prima di ripeterne uno, mai due volte di fila.
func test_a_new_track_for_every_hero() -> void:
	await _open()
	await _to_first_preparation()
	_wait_fade()
	var first := _music.current
	_main.controller.state.round = 5
	_ignite()
	_win_round()
	ok(_main.screen is CardsScreen)
	ok(_music.current != first, "un altro brano")
	_music.advance(Music.FADE_S / 2.0)
	near(_music.track_level(first), 0.5, 0.01, "si incrociano")
	near(_music.track_level(_music.current), 0.5, 0.01)
	eq(_music.sea_level, 0.0, "tra un brano e l'altro il mare non torna")
	_wait_fade()
	_hears_music("secondo eroe")
	await _close()


func test_all_tracks_before_repeating() -> void:
	await _open()
	for count: int in [1, 2, 3, 5]:
		var music := _alone(count)
		var played: Array[int] = []
		for i in count * 6:
			music.follow(_state(i))
			played.append(music.current)
		for i in 6:
			var turn := played.slice(i * count, (i + 1) * count)
			turn.sort()
			eq(turn, range(count), "%d brani, giro %d" % [count, i])
		for i in range(1, played.size() if count > 1 else 0):
			ok(played[i] != played[i - 1], "%d brani: %s" % [count, played])
		music.free()
	await _close()


## Chi ha un brano suo sente sempre quello, e non lo sentono gli altri né i titoli di coda.
func test_a_track_of_his_own() -> void:
	await _open()
	for hero: StringName in Music.OWN:
		var music := _alone(5)
		var place := 5 + Music.OWN.keys().find(hero)
		var his := music.player_of(place)
		eq(his.stream.resource_path, Music.path_of(Music.OWN[hero]))
		for i in 24:
			var state := _state(i)
			state.char_order.assign([hero, &"veggente", &"becchino"] if i % 3 == 0 else [&"veggente", hero, &"becchino"])
			music.follow(state)
			eq(music.current == place, i % 3 == 0, "%s %d" % [hero, i])
			for step in ceili(Music.FADE_S / STEP_S) + 1:
				music.advance(STEP_S)
			eq(his.playing and not his.stream_paused, i % 3 == 0, "%s %d" % [hero, i])
		for i in 10:
			music.play_out()
			ok(music.current < 5, "titoli di coda")
		music.free()
	await _close()


## La scelta non sposta il caso da cui nasce la partita, e nei salvataggi non lascia niente.
func test_the_match_does_not_know() -> void:
	await _open()
	seed(11)
	var expected := randi()
	seed(11)
	var music := _alone(5)
	for i in 12:
		music.follow(_state(i))
		music.advance(STEP_S)
	music.free()
	eq(randi(), expected)
	await _to_first_preparation()
	var before := _main.controller.state.to_dict()
	_music.follow(_state(99))
	_music.follow(_main.controller.state)
	eq(_main.controller.state.to_dict(), before)
	await _close()


## Chi esce e rientra subito ritrova lo stesso brano da dov'era.
func test_leaving_and_coming_back() -> void:
	await _open()
	await _to_first_preparation()
	_wait_fade()
	var track := _music.current
	var starts := _music.starts
	for wait_s: float in [Music.FADE_S / 3.0, Music.FADE_S + 1.0]:
		await _tap_on(_main.screen.get_node("%PauseButton"))
		await _tap_on(_main.screen.get_node("%Menu"))
		_music.advance(wait_s)
		await _continue_free()
		eq([_music.current, _music.starts], [track, starts], "dopo %.1f s" % wait_s)
		_wait_fade()
		_hears_music("di nuovo in partita")
	await _reopen()
	await _continue_free()
	_wait_fade()
	_hears_music("riaperta l'app")
	await _close()


## In pausa la musica si abbassa; nelle Impostazioni si sente piena, per sceglierne il volume.
func test_pause_and_settings() -> void:
	await _open()
	await _to_first_preparation()
	_wait_fade()
	var player := _music.player_of(_music.current)
	near(player.volume_linear, 1.0)
	await _tap_on(_main.screen.get_node("%PauseButton"))
	_music.advance(STEP_S)
	ok(player.volume_linear > Music.PAUSED_LEVEL and player.volume_linear < 1.0, "si abbassa piano")
	_music.advance(1.0)
	near(player.volume_linear, Music.PAUSED_LEVEL)
	eq(player.playing, true, "abbassata, non ferma")
	await _tap_on(_main.screen.get_node("%Settings"))
	_music.advance(1.0)
	near(player.volume_linear, 1.0, 0.001, "nelle Impostazioni")
	_hears_music("impostazioni dalla pausa")
	await _back()
	_music.advance(1.0)
	near(player.volume_linear, Music.PAUSED_LEVEL)
	# Chi lascia la partita non deve sentirla risalire prima di sfumare.
	await _tap_on(_main.screen.get_node("%Menu"))
	var last := player.volume_linear
	for i in 80:
		_music.advance(STEP_S)
		ok(player.volume_linear <= last + 0.0001, "%f dopo %f" % [player.volume_linear, last])
		last = player.volume_linear
	_hears_sea("menu")
	await _continue_free()
	_wait_fade()
	near(player.volume_linear, 1.0)
	await _close()


func test_background() -> void:
	await _open()
	await _to_first_preparation()
	_music.advance(1.0)
	for pair: Array in [[Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED],
			[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN]]:
		_viewport.propagate_notification(pair[0])
		eq(_playing(), 0, "in secondo piano tace")
		_music.follow(_state(pair[0]))
		_music.advance(1.0)
		eq(_playing(), 0, "anche se intanto cambia brano")
		_viewport.propagate_notification(pair[1])
		ok(_playing() > 0, "di nuovo davanti")
	await _close()


## La velocità della partita non tocca né l'altezza né il passo della musica.
func test_speed_does_not_matter() -> void:
	await _open()
	await _to_first_preparation()
	_wait_fade()
	_ignite()
	for speed in Ticker.SPEEDS:
		_main.screen.get_node("%%Speed%d" % speed).pressed.emit()
		_run_play(0.5)
		_music.advance(STEP_S)
		eq([_music.player_of(_music.current).pitch_scale, Engine.time_scale], [1.0, 1.0], "×%d" % speed)
	await _close()


## Il silenzio totale che servirà a chi arriva di sorpresa.
func test_stop_and_start() -> void:
	await _open()
	await _to_first_preparation()
	_wait_fade()
	var track := _music.current
	var starts := _music.starts
	_music.stop(1.0)
	_music.advance(0.5)
	near(_music.track_level(track), 0.5, 0.01)
	_music.advance(0.6)
	eq([_music.track_level(track), _music.sea_level, _playing()], [0.0, 0.0, 0], "né musica né mare")
	_music.follow(_main.controller.state)
	_music.advance(1.0)
	eq(_playing(), 0, "resta il silenzio anche cambiando schermata")
	_music.start(0.0)
	_hears_music("subito")
	eq([_music.current, _music.starts], [track, starts], "riprende da dov'era")
	_music.stop(0.0)
	eq([_music.sea_level, _playing()], [0.0, 0], "anche il silenzio può essere immediato")
	_music.follow(_state(50))
	_wait_fade()
	_hears_music("con un altro eroe torna da sola")
	_music.stop(0.0)
	_main.show_menu()
	_wait_fade()
	_hears_sea("nel menu torna il mare")
	_music.start()
	_wait_fade()
	_hears_sea("fuori dalla partita non parte niente")
	await _close()


## Un boss che balla porta il suo brano: quello della partita aspetta, e poi riprende da dov'era.
func test_a_boss_who_dances() -> void:
	await _open()
	var song: StringName = BossDance.SONGS.values()[0]
	_music.set_guest(song)
	eq(_music.guest_player(), null, "fuori dalla partita no")
	await _to_first_preparation()
	_wait_fade()
	var track := _music.current
	var starts := _music.starts
	_music.set_guest(song)
	near(_music.guest_player().volume_linear, 1.0, 0.001, "subito forte")
	var length := _music.guest_player().stream.get_length()
	ok(_music.guest_s() >= 0.0 and _music.guest_s() < length, "il tempo per i passi sta dentro il brano")
	_wait_fade()
	eq([_music.track_level(track), _music.sea_level, _playing()], [0.0, 0.0, 1], "si sente solo lui")
	var playback := _music.guest_player().get_stream_playback().get_instance_id()
	_music.set_guest(song)
	eq([_music.guest_player().get_stream_playback().get_instance_id(), _playing()], [playback, 1], "ripeterlo non lo fa ricominciare")
	_music.sfx.paused = true
	_music.advance(1.0)
	near(_music.guest_player().volume_linear, Music.PAUSED_LEVEL, 0.001, "in pausa si abbassa")
	_music.sfx.paused = false
	_viewport.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(_playing(), 0, "in secondo piano tace")
	_viewport.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_music.set_guest(&"")
	_wait_fade()
	_hears_music("finito il ballo")
	eq([_music.current, _music.starts], [track, starts], "lo stesso brano, senza ricominciare")
	_music.set_guest(song)
	# In secondo piano la partita si è già messa in pausa.
	await _tap_on(_main.screen.get_node("%Menu"))
	_wait_fade()
	_hears_sea("lasciata la partita")
	await _continue_free()
	_wait_fade()
	_hears_music("e tornando non è rimasto lì")
	await _close()


## Nella partita vera: arriva il boss, parte il brano; finito il round, torna quello di prima.
func test_the_match_calls_the_song() -> void:
	await _open()
	await _to_first_preparation()
	BossDance.always = true
	_wait_fade()
	_ignite()
	_run_play(Play.START_S + 0.3)
	eq(_music.guest_player(), null, "senza boss niente")
	_main.controller.combat.spawn(&"palombaro", 0.7, 9.0)
	_run_play(0.2)
	eq(_music.guest_player().playing, true)
	_wait_fade()
	eq(_playing(), 1)
	_main.controller.combat.finished = true
	_main.controller.combat.won = true
	_main.screen.advance(FRAME_S)
	_wait_fade()
	_hears_music("finito il round")
	BossDance.always = false
	await _close()


## Il coro suona in più tracce, tutte insieme: a ogni voce che manca la sua tace, e le altre non ricominciano.
func test_a_song_in_parts() -> void:
	await _open()
	await _to_first_preparation()
	_wait_fade()
	_music.set_guest(Shanty.SONG, Shanty.voices(5, 5))
	eq(_music.guest_parts(), Shanty.voices(5, 5), "subito tutte")
	var stream: AudioStreamSynchronized = _music.guest_player().stream
	near(stream.get_length(), load(Music.path_of(&"coro/ultimo")).get_length())
	var playback := _music.guest_player().get_stream_playback().get_instance_id()
	_music.set_guest(Shanty.SONG, Shanty.voices(1, 5))
	_music.advance(Music.PART_FADE_S / 2.0)
	near(_music.guest_parts()[1], 0.5, 0.01, "si strozza, non si taglia")
	_music.advance(Music.PART_FADE_S)
	eq(_music.guest_parts(), Shanty.voices(1, 5))
	eq([stream.get_sync_stream_volume(0), stream.get_sync_stream_volume(1) < -59.0], [0.0, true])
	eq(_music.guest_player().get_stream_playback().get_instance_id(), playback)
	_music.set_guest(&"")
	_wait_fade()
	_hears_music("finito il coro")
	_music.set_guest(BossDance.SONGS.values()[0])
	_wait_fade()
	eq(_playing(), 1, "e dopo un brano solo va ancora")
	await _close()


## La giostra della Nenia: due tracce insieme, più alta a ogni canto, e poi il carillon da solo. Passando dall'una all'altro non si rompe.
func test_the_carousel_and_its_end() -> void:
	await _open()
	_main.sfx.set_process(false)
	var music := _alone(5)
	music.follow(_state(0))
	music.set_guest(Carousel.SONG, Carousel.CALM)
	eq(music.guest_parts(), Carousel.CALM)
	music.set_guest(Carousel.SONG, Carousel.FULL)
	music.pitch_guest(Carousel.SEMITONE)
	for i in 20:
		music.advance(STEP_S)
	eq(music.guest_parts(), Carousel.FULL)
	music.set_guest(Carousel.END)
	for i in 10:
		music.advance(STEP_S)
	eq([music.guest_parts(), music.guest_player().pitch_scale], [[] as Array[float], 1.0])
	eq((music.guest_player().stream as AudioStreamOggVorbis).loop, false)
	music.free()
	await _close()
	var lengths := {}
	for part: StringName in Music.PARTS[Carousel.SONG]:
		var stream: AudioStreamOggVorbis = load(Music.path_of(part))
		eq(stream.loop, true, part)
		lengths[roundi(stream.get_length() * 22050.0)] = true
	eq(lengths.size(), 1, "lunghe uguali")


## Nella partita vera, con tutti e due accesi: dove c'è un boss che balla si sente solo lui.
## Mentre la Nenia canta la musica tace in un attimo, e poi torna da dov'era.
func test_it_hushes_for_the_song() -> void:
	_music = Music.new()
	eq(_music.hushed, false)
	_music._pause_level = 1.0
	_music.mode = Music.Mode.MUSIC
	_music.hushed = true
	_music.advance(Music.HUSH_FADE_S)
	eq(_music._pause_level, 0.0)
	_music.hushed = false
	_music.advance(Music.PAUSED_FADE_S)
	eq(_music._pause_level, 1.0)
	_music.free()
	_music = null


func test_one_song_at_a_time() -> void:
	await _open()
	await _to_first_preparation()
	BossDance.always = true
	Shanty.always = true
	_ignite()
	_run_play(Play.START_S + 0.3)
	ok(_music.guest_player().stream is AudioStreamSynchronized, "i Naufraghi cantano")
	_main.controller.combat.spawn(&"palombaro", 0.7, 9.0)
	_run_play(0.2)
	eq(_music.guest_player().stream.resource_path, Music.path_of(BossDance.SONGS[&"palombaro"]))
	_wait_fade()
	eq(_playing(), 1)
	BossDance.always = false
	Shanty.always = false
	await _close()


func test_its_own_volume() -> void:
	await _open()
	var bus := AudioServer.get_bus_index(Music.BUS)
	eq(AudioServer.get_bus_send(bus), AudioServer.get_bus_name(0), "sotto il volume generale")
	await _to_first_preparation()
	_wait_fade()
	eq(_music.player_of(_music.current).bus, Music.BUS)
	await _tap_on(_main.screen.get_node("%PauseButton"))
	await _tap_on(_main.screen.get_node("%Settings"))
	var slider: Slider = _main.screen.get_node("%Music")
	eq(slider.value, SettingsScreen.DEFAULTS.music * 100.0)
	slider.value = 30.0
	near(AudioServer.get_bus_volume_linear(bus), 0.3, 0.001, "si sente subito")
	near(AudioServer.get_bus_volume_linear(0), SettingsScreen.DEFAULTS.volume, 0.001, "il generale non cambia")
	ok("Musica 30%" in _texts(_main), str(_texts(_main)))
	# I brani veri possono cominciare in silenzio: si ascolta più avanti.
	_music.player_of(_music.current).seek(20.0)
	ok(await _measure_peak() > -60.0, "la musica si sente davvero")
	slider.value = 0.0
	eq([AudioServer.is_bus_mute(bus), AudioServer.is_bus_mute(0)], [true, false], "tace solo la musica")
	ok(await _measure_peak() < -100.0, "a zero la musica tace")
	_main.sfx.play(&"faro_colpito")
	ok(await _measure_peak() > -60.0, "i suoni no")
	slider.value = 60.0
	slider.drag_ended.emit(true)
	near(_main.store.profile().settings.music, 0.6)
	await _reopen()
	near(_main.settings.music, 0.6)
	near(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(Music.BUS)), 0.6, 0.001, "riaperta l'app")
	await _close()


## Un profilo di prima non ha il volume della musica: prende quello iniziale e tiene il resto.
func test_old_profiles() -> void:
	var old := {volume = 0.3, vibration = false, fewer_flashes = true}
	eq(SettingsScreen.read(old), old.merged({music = SettingsScreen.DEFAULTS.music, updates = true}))
	eq(SettingsScreen.read({music = NAN}), SettingsScreen.DEFAULTS)
	eq(SettingsScreen.read({music = -3.0}).music, 0.0)
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	profile.settings = old
	store.save_profile(profile)
	await _open()
	eq(_main.settings, old.merged({music = SettingsScreen.DEFAULTS.music, updates = true}))
	await _close()


## Suoni e musica hanno ognuno il suo limite, metà del massimo: la somma non si distorce.
func test_the_music_has_its_limit() -> void:
	await _open()
	var limiter := AudioServer.get_bus_effect(AudioServer.get_bus_index(Music.BUS), 0) as AudioEffectHardLimiter
	ok(limiter.ceiling_db <= -6.0 and Sfx.LIMIT_DB <= -6.0)
	await _close()


## Nell'app il tempo scorre da solo.
func test_it_fades_by_itself() -> void:
	await _open()
	_music.set_process(true)
	await _to_first_preparation()
	var tree: SceneTree = Engine.get_main_loop()
	var until := Time.get_ticks_msec() + 15000
	while _music.track_level(_music.current) < 1.0 and Time.get_ticks_msec() < until:
		await tree.process_frame
	_hears_music("dopo qualche secondo")
	await _close()


func _hears_sea(label: String) -> void:
	eq(_music.sea_level, 1.0, label + ": mare")
	eq(_main.sfx.ambience_level, 1.0, label + ": mare")
	eq(_playing(), 0, label + ": niente musica")


func _hears_music(label: String) -> void:
	eq(_music.sea_level, 0.0, label + ": niente mare")
	eq(_main.sfx.ambience_level, 0.0, label + ": niente mare")
	eq([_music.track_level(_music.current), _playing()], [1.0, 1], label + ": un brano solo")


## Quanti brani suonano davvero.
func _playing() -> int:
	return _music.find_children("*", "AudioStreamPlayer", true, false) \
			.filter(func(player: AudioStreamPlayer) -> bool: return player.playing).size()


func _wait_fade() -> void:
	for i in ceili(Music.FADE_S / STEP_S) + 1:
		_music.advance(STEP_S)


func _win_round() -> void:
	_run_play(Play.START_S + 0.3)
	_main.controller.combat.finished = true
	_main.controller.combat.won = true
	_main.screen.advance(FRAME_S)
	_run_play(Play.END_S + 0.3)


## Una musica con tanti brani quanti se ne chiedono, che non suona da nessuna parte.
func _alone(count: int) -> Music:
	var music := Music.new()
	for i in count:
		music.tracks.append(Music.TRACKS[i % Music.TRACKS.size()])
	_viewport.add_child(music)
	music.set_process(false)
	return music


## Una partita diversa per ogni numero.
func _state(number: int) -> RunState:
	var state := RunState.new_run(1000 + number)
	state.phase = &"card"
	return state


## Il picco più alto uscito dal bus 0, in dB.
func _measure_peak() -> float:
	var tree: SceneTree = Engine.get_main_loop()
	await tree.create_timer(0.15).timeout
	var highest := -200.0
	var until := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < until:
		await tree.process_frame
		highest = maxf(highest, AudioServer.get_bus_peak_volume_left_db(0, 0))
	return highest
