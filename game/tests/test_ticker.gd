extends TestCase
## Il tempo reale diventa passi di combattimento: l'esito non dipende da velocità e fotogrammi.

const FRAME_S := 1.0 / 60.0


func test_same_result_at_any_pace() -> void:
	for round_number: int in [1, 5, 12]:
		var expected := _outcome(round_number, 1, [Combat.TICK])
		ok(expected.t > 10.0, "round %d: un combattimento vero" % round_number)
		var paces := {
			"1/60 a x1": [1, [FRAME_S]],
			"1/60 a x2": [2, [FRAME_S]],
			"1/20": [1, [1.0 / 20.0]],
			"scatti di 0,5 s": [1, [FRAME_S, FRAME_S, 0.5]],
			"scatti di 0,5 s a x2": [2, [0.5, FRAME_S]],
			"1/60 a x4": [4, [FRAME_S]],
			"0,25 s a x4": [4, [0.25]],
			"scatti di 0,5 s a x4": [4, [0.5, FRAME_S]],
			"fotogrammi irregolari a x4": [4, [0.25, 0.001, FRAME_S, 0.11, 0.0, 0.049, 0.2, 0.008]],
		}
		for label: String in paces:
			eq(_outcome(round_number, paces[label][0], paces[label][1]), expected,
					"round %d, %s" % [round_number, label])


func test_speed() -> void:
	for speed: int in [1, 2, 4]:
		var c := _combat(1)
		var ticker := Ticker.new()
		ticker.speed = speed
		for i in 60:
			ticker.advance(c, FRAME_S)
		near(c.t, speed, Combat.TICK + Combat.EPSILON, "un secondo a x%d" % speed)


## Oltre 0,25 s per chiamata il tempo si scarta: dopo uno scatto il gioco non corre per recuperare.
func test_long_frame_is_cut() -> void:
	for speed: int in [1, 2, 4]:
		var c := _combat(1)
		var ticker := Ticker.new()
		ticker.speed = speed
		ticker.advance(c, 0.5)
		near(c.t, 0.25 * speed, Combat.EPSILON)
		ticker.advance(c, 0.0)
		near(c.t, 0.25 * speed, Combat.EPSILON, "il resto non torna dopo")


func test_paused() -> void:
	var c := _combat(1)
	var ticker := Ticker.new()
	near(ticker.advance(c, 0.08), 0.6)
	var before := c.t
	ticker.paused = true
	for i in 20:
		near(ticker.advance(c, 0.2), 0.6, 0.001, "in pausa i nemici restano dove si vedono")
	eq(c.t, before)
	ticker.paused = false
	near(ticker.advance(c, 0.01), 0.8, 0.001, "si riparte da dove si era")
	eq(c.t, before)


func test_fraction_between_steps() -> void:
	var c := _combat(1)
	var ticker := Ticker.new()
	near(ticker.advance(c, 0.02), 0.4)
	eq(c.t, 0.0, "manca ancora un passo intero")
	near(ticker.advance(c, 0.02), 0.8)
	near(ticker.advance(c, 0.02), 0.2)
	near(c.t, Combat.TICK)


## Il tempo avanzato da un combattimento non passa al successivo.
func test_stops_when_finished() -> void:
	var c := _combat(1)
	var ticker := Ticker.new()
	for i in 5000:
		ticker.advance(c, 0.033)
	ok(c.finished)
	var end := c.t
	eq(ticker.advance(c, 0.2), 1.0)
	eq(c.t, end)
	near(ticker.advance(_combat(1), 0.02), 0.4)


func _outcome(round_number: int, speed: int, deltas: Array) -> Dictionary:
	var c := _combat(round_number)
	var ticker := Ticker.new()
	ticker.speed = speed
	var calls := 0
	while not c.finished and calls < 20000:
		ticker.advance(c, deltas[calls % deltas.size()])
		calls += 1
	return {hp = c.state.hp, oil = c.state.oil, t = c.t, won = c.won, stats = c.state.stats}


func _combat(round_number: int) -> Combat:
	var s := RunState.new_run(3)
	s.char_order = [&"becchino", &"veggente", &"guardiano"] as Array[StringName]
	s.round = round_number
	return Combat.new(s, RoundGen.generate(s))
