extends TestCase
## Prova per test_runner.gd: un ciclo infinito, che blocca tutto il processo.


func test_loops_forever() -> void:
	while true:
		checks += 1
