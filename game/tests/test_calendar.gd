extends TestCase
## La frase del menu secondo il giorno e l'ora.


func _motto(month: int, day: int, hour: int) -> String:
	return Calendar.motto({month = month, day = day, hour = hour})


func test_usual_days_keep_the_motto() -> void:
	var usual := Db.text("menu.motto")
	eq(Calendar.motto({}), usual, "senza orologio")
	for hour in [0, 5, 12, 23]:
		eq(_motto(6, 15, hour), usual, "alle %d" % hour)


func test_late_at_night() -> void:
	for hour in [1, 2, 3, 4]:
		eq(_motto(6, 15, hour), "È tardi. Anche per te.", "alle %d" % hour)


func test_feasts_win_over_the_hour() -> void:
	for day: Vector2i in [Vector2i(1, 1), Vector2i(12, 24), Vector2i(12, 25), Vector2i(12, 26), Vector2i(12, 31)]:
		for hour in [0, 3, 12]:
			eq(_motto(day.x, day.y, hour), "Stanotte anche il mare fa festa.", "%s alle %d" % [day, hour])
	for day: Vector2i in [Vector2i(1, 2), Vector2i(12, 23), Vector2i(12, 27), Vector2i(12, 30), Vector2i(1, 25)]:
		eq(Calendar.moment({month = day.x, day = day.y, hour = 12}), Calendar.Moment.USUAL, str(day))
