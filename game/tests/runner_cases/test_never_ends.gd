extends TestCase
## Prova per test_runner.gd: il primo test non finisce mai, ma lascia girare gli altri.

signal never


func test_waits_forever() -> void:
	ok(false, "controllo fallito prima dell'attesa")
	await never


func test_after() -> void:
	ok(true)
