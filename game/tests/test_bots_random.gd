extends BotsCase


func test_random_finishes() -> void:
	_check_finishes(func(number: int) -> RefCounted: return BotRandom.new(number))
