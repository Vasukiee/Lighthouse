extends BotsCase


func test_attentive_finishes() -> void:
	_check_finishes(func(_number: int) -> RefCounted: return BotAttentive.new())
