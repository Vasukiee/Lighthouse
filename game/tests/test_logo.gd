extends UiCase
## Il logo di avvio: durata, salto con un tocco e disposizione.

const SHORT := Vector2i(360, 640)

var _logo: LogoScreen
var _finishes := 0


func _open(canvas := CANVASES[0]) -> void:
	_open_viewport(canvas)
	_finishes = 0
	_logo = load("res://ui/logo.tscn").instantiate()
	_logo.finish = func() -> void: _finishes += 1
	_viewport.add_child(_logo)
	await _settle()
	# Nei fotogrammi appena passati il logo è già partito: si ricomincia, e da qui lo muove il test.
	_logo.set_process(false)
	_logo._time = 0.0


func _close() -> void:
	_viewport.free()


func test_the_app_starts_from_the_logo() -> void:
	eq(ProjectSettings.get_setting("application/run/main_scene"), "res://ui/logo.tscn")


## In sottofondo il caricamento può fermarsi per sempre, e il gioco con lui.
func test_the_game_is_loaded_before_the_logo_moves() -> void:
	await _open()
	eq(ResourceLoader.load_threaded_get_status(LogoScreen.MAIN), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)
	eq(_logo._main.resource_path, LogoScreen.MAIN)
	_close()


func test_ends_alone_once() -> void:
	await _open()
	var elapsed := 0.0
	while _finishes == 0 and elapsed < 10.0:
		_logo._process(FRAME_S)
		elapsed += FRAME_S
	near(elapsed, LogoScreen.DURATION_S, 2.0 * FRAME_S)
	_tap(Vector2(100, 100))
	eq(_finishes, 1, "una volta sola")
	_close()


func test_slow_frame_does_not_skip_it() -> void:
	await _open()
	_logo._process(5.0)
	eq(_finishes, 0)
	_close()


func test_tap_skips() -> void:
	await _open()
	_touch(Vector2(180, 700), true)
	eq(_finishes, 0, "il dito è ancora giù")
	_touch(Vector2(180, 700), false)
	eq(_finishes, 1)
	_close()


func test_click_skips() -> void:
	await _open()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_viewport.push_input(click)
	eq(_finishes, 1)
	_close()


func test_volume_keys_do_not_skip() -> void:
	await _open()
	var key := InputEventKey.new()
	key.keycode = KEY_VOLUMEDOWN
	key.pressed = true
	_viewport.push_input(key)
	eq(_finishes, 0)
	_close()


## Android fa arrivare l'inizio del gesto come un tocco, poi lo annulla.
func test_back_gesture_is_not_a_tap() -> void:
	await _open()
	_touch(Vector2(2, 400), true)
	var canceled := InputEventScreenTouch.new()
	canceled.position = Vector2(60, 400)
	canceled.canceled = true
	_viewport.push_input(canceled)
	eq(_finishes, 0)
	_viewport.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	eq(_finishes, 1)
	_close()


## Aprire davvero il gioco userebbe i salvataggi veri: si guarda solo dove porta la fine del logo.
func test_leads_to_the_game() -> void:
	var logo: LogoScreen = load("res://ui/logo.tscn").instantiate()
	eq(logo.finish.get_method(), &"_open_game")
	logo.free()
	var app: Node = load(LogoScreen.MAIN).instantiate()
	ok(app is Main)
	app.free()


func test_back_skips() -> void:
	await _open()
	_viewport.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	eq(_finishes, 1)
	_close()


func test_fits_the_screen() -> void:
	for canvas in CANVASES + [SHORT]:
		await _open(canvas)
		var picture := _logo.get_node("%Picture") as Control
		var rect := picture.get_global_transform() * Rect2(Vector2.ZERO, picture.size)
		ok(Rect2(Vector2.ZERO, canvas).encloses(rect), "%s: %s" % [canvas, rect])
		near(rect.get_center().x, canvas.x / 2.0, 0.6)
		_close()


## Buio all'inizio e alla fine; in mezzo si vede tutto e la bocca è chiusa.
func test_what_is_shown() -> void:
	await _open()
	for time: float in [0.0, LogoScreen.DURATION_S]:
		_logo.show_at(time)
		near(_logo.get_node("%Eyes").modulate.a, 0.0)
		near(_strength("%Title"), 0.0)
		ok(_strength("%Skull") * _light() < 0.001, "teschio al buio a %s s" % time)
	_logo.show_at(0.7)
	near(_logo.get_node("%Eyes").modulate.a, 1.0, 0.001, "prima gli occhi da soli")
	near(_light(), 0.0)
	_logo.show_at(2.5)
	near(_strength("%Skull"), 1.0)
	near(_strength("%Title"), 1.0)
	near(_light(), LogoScreen.LIGHT_PX)
	near(_logo.get_node("%Jaw").position.y, 0.0)
	_logo.show_at(3.05)
	ok(_logo.get_node("%Eyes").modulate.a > 0.3, "gli occhi si spengono per ultimi")
	near(_strength("%Skull"), 0.0)
	near(_strength("%Title"), 0.0)
	_close()


func test_jaw_claps_twice() -> void:
	await _open()
	var claps := 0
	var was_open := false
	for i in ceili(LogoScreen.DURATION_S / FRAME_S):
		_logo.show_at(i * FRAME_S)
		var is_open: bool = _logo.get_node("%Jaw").position.y >= LogoScreen.JAW_PX
		if is_open and not was_open:
			claps += 1
		was_open = is_open
	eq(claps, 2)
	_close()


## Il primo tocco sul teschio fa volare il cappello, e il logo dura solo un poco di più.
func test_the_hat_flies_off() -> void:
	for at: float in [LogoScreen.JOKE_FROM_S + 0.01, 2.0, LogoScreen.JOKE_TO_S - 0.02]:
		await _open()
		_logo.volume = func() -> float: return 0.25
		_run_to(at)
		_touch(_on_skull(), true)
		_touch(_on_skull(), false)
		eq([_finishes, _logo.get_node("%Skull").texture, _logo.get_node("%Hat").visible], [0, LogoScreen.HEAD, true])
		near(_logo.get_node("%Jingle").volume_linear, 0.25, 0.001)
		var elapsed := at
		var looked := {}
		while _finishes == 0 and elapsed < 10.0:
			_logo._process(FRAME_S)
			elapsed += FRAME_S
			var eyes: Vector2 = _logo.get_node("%Eyes").position
			looked[eyes] = true
			ok(eyes.length() <= LogoScreen.EYES_PX * 1.5, "gli occhi restano nelle orbite: %s" % eyes)
		ok(elapsed <= LogoScreen.DURATION_S + LogoScreen.JOKE_S + 2.0 * FRAME_S, "toccato a %.2f finisce a %.2f" % [at, elapsed])
		ok(looked.size() > 2)
		eq([_logo.get_node("%Eyes").texture, _logo.get_node("%Eyes").position, _logo.get_node("%Jaw").position], [LogoScreen.EYES_FLAT, Vector2.ZERO, Vector2.ZERO], "alla fine fissa e basta")
		eq(_logo.get_node("%Hat").visible, false)
		_close()


## Chi ha fretta salta come prima: al buio, fuori dal teschio, al secondo tocco e con il gesto "indietro".
func test_the_joke_never_holds_anyone() -> void:
	for case: Array in [[0.3, true], [2.0, false], [LogoScreen.JOKE_TO_S + 0.1, true]]:
		await _open()
		_run_to(case[0])
		_touch(_on_skull() if case[1] else Vector2(180, 790), false)
		eq([_finishes, _logo.get_node("%Hat").visible], [1, false], str(case))
		_close()
	for back: bool in [false, true]:
		await _open()
		_logo.volume = func() -> float: return 0.0
		_run_to(2.0)
		_touch(_on_skull(), false)
		_logo._process(FRAME_S)
		eq(_finishes, 0)
		if back:
			_viewport.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			await _settle()
		else:
			_touch(_on_skull(), false)
		eq(_finishes, 1)
		_close()
	# Il motore lascia le voci fermate solo ai giri audio dopo.
	for i in 20:
		await (Engine.get_main_loop() as SceneTree).process_frame
		OS.delay_msec(10)


## Testa e cappello insieme sono il teschio di sempre.
func test_hat_and_head_make_the_skull() -> void:
	var made := LogoScreen.HEAD.get_image()
	made.convert(Image.FORMAT_RGBA8)
	var hat := (load("res://art/logo_cappello.png") as Texture2D).get_image()
	hat.convert(Image.FORMAT_RGBA8)
	made.blend_rect(hat, Rect2i(Vector2i.ZERO, hat.get_size()), Vector2i.ZERO)
	var whole := (load("res://art/logo_teschio.png") as Texture2D).get_image()
	whole.convert(Image.FORMAT_RGBA8)
	var different := 0
	for y in whole.get_height():
		for x in whole.get_width():
			var a := made.get_pixel(x, y)
			var b := whole.get_pixel(x, y)
			different += int(a.a != b.a or b.a > 0.0 and not a.is_equal_approx(b))
	eq(different, 0)


func _run_to(time: float) -> void:
	while _logo._time < time:
		_logo._process(FRAME_S)


func _on_skull() -> Vector2:
	return _logo.get_node("%Picture").get_global_transform() * LogoScreen.EYES_AT


func _strength(part: String) -> float:
	return _logo.get_node(part).material.get_shader_parameter(&"strength")


func _light() -> float:
	return _logo.get_node("%Skull").material.get_shader_parameter(&"light_px")
