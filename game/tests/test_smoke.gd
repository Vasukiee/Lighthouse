extends TestCase


func test_math() -> void:
	eq(1 + 1, 2)


func test_frame_stats() -> void:
	const LightProbe := preload("res://view/light_probe.gd")
	# 99 fotogrammi da 10 ms e uno da 30 ms: 1,02 s in tutto.
	var frames := PackedFloat32Array()
	frames.resize(99)
	frames.fill(10.0)
	frames.append(30.0)
	var stats := LightProbe.frame_stats(frames)
	near(stats.average_fps, 100.0 / 1.02)
	near(stats.min_fps, 1000.0 / 30.0)
	near(stats.worst_ms, 30.0)
	near(stats.slow_percent, 1.0)
