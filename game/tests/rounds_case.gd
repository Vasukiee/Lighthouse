class_name RoundsCase
extends TestCase
## Base dei test che portano in fondo tutti i round: 100 semi, divisi in più file che girano insieme.


## Con i personaggi spenti ogni round finisce, per i semi da `from` a `to` escluso.
func _check_every_round_ends(from: int, to: int) -> void:
	for number_seed in range(from, to):
		for number in range(1, 16):
			var s := _state(number_seed, number)
			var c := Combat.new(s, RoundGen.generate(s))
			c.attackers_enabled = false
			c.record_events = false
			while not c.finished and c.t < 400.0:
				c.step()
			ok(c.finished and not c.won, "seme %d, round %d: aperto a %s s" % [number_seed, number, c.t])


func _state(number_seed: int, number: int) -> RunState:
	var s := RunState.new_run(number_seed)
	s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	s.round = number
	return s
