extends TestCase
## Il titolo del menu: il fascio passa piano e, con "Meno lampi", non passa.


func test_beam_rises_and_falls() -> void:
	var headline := _headline(false)
	near(_power(headline), 0.0, 0.01, "all'inizio il fascio è spento")
	headline.advance(Headline.TURN_S * 0.5)
	near(_power(headline), 1.0, 0.01, "a metà giro è pieno")
	headline.advance(Headline.TURN_S * 0.499)
	near(_power(headline), 0.0, 0.01, "si spegne prima di ricominciare")
	headline.free()


## Nessun lampo: in un fotogramma la luce cambia poco.
func test_beam_never_flashes() -> void:
	var headline := _headline(false)
	var before := _power(headline)
	for i in int(Headline.TURN_S * 60.0) + 5:
		headline.advance(1.0 / 60.0)
		ok(absf(_power(headline) - before) < 0.02, "al fotogramma %d" % i)
		before = _power(headline)
	headline.free()


func test_gentle_beam_stays_off() -> void:
	var headline := _headline(true)
	for i in 24:
		headline.advance(Headline.TURN_S / 24.0)
		eq(_power(headline), 0.0)
	headline.free()


func _headline(gentle: bool) -> Headline:
	var menu: Control = load("res://ui/menu.tscn").instantiate()
	var headline: Headline = menu.get_node("Page/Column/Title")
	headline.get_parent().remove_child(headline)
	menu.free()
	headline.gentle = gentle
	headline.advance(0.0)
	return headline


func _power(headline: Headline) -> float:
	return headline.material.get_shader_parameter(&"power")
