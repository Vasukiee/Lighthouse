extends BotsCase


func test_reasoned_finishes() -> void:
	_check_finishes(func(_number: int) -> RefCounted: return BotReasoned.new())
