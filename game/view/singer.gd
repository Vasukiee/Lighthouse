class_name Singer
extends Sprite2D
## Un Naufrago che canta, con il boccale: sta al posto del corpo di sempre e dentro di lui, così ne prende posto e lampi. Al buio
## s'intravede, o il boccale non si vedrebbe quasi mai. Lo crea EnemyView.

const PICTURE: Texture2D = preload("res://art/uovo_coro.png")
const POSES := 4
enum Pose { LOW, HALF, HIGH, DRINK }
## Una posa ogni mezzo battito: il boccale si alza sui battiti dispari, e dove la melodia prende fiato si beve.
const STEPS: Array[Pose] = [
	Pose.LOW, Pose.HALF, Pose.HIGH, Pose.HALF, Pose.LOW, Pose.HALF, Pose.HIGH, Pose.HALF,
	Pose.LOW, Pose.HALF, Pose.HIGH, Pose.HALF, Pose.HIGH, Pose.HIGH, Pose.DRINK, Pose.DRINK,
]
## Quanto si dondola da una parte e dall'altra, in pixel, e quanto ci si alza con il boccale.
const SWAY_PX := 2.5
const LIFT_PX := 1.0
## Così vicino al faro non lo copre mai, nemmeno a luce spenta.
const NEAR_PX := 40.0


func _init() -> void:
	texture = PICTURE
	material = EnemyView.HANDS_MATERIAL
	z_as_relative = false
	hframes = POSES
	vframes = EnemyView.BODY_FRAMES


static func pose_at(beats: float) -> Pose:
	return STEPS[int(floorf(fposmod(beats * 2.0, STEPS.size())))]


## Di quanto è spostato tutto il corpo: da una parte su un battito dispari, dall'altra sul prossimo.
static func sway_at(beats: float) -> Vector2:
	return Vector2(roundf(SWAY_PX * sin(beats * PI / 2.0)), -LIFT_PX if pose_at(beats) == Pose.HIGH else 0.0)


## Va chiamato dopo EnemyView.animate() e walk(), a ogni fotogramma.
func show_pose(pose: Pose, view: EnemyView) -> void:
	view.body.self_modulate.a = 0.0
	frame_coords = Vector2i(pose, view.body.frame)
	flip_h = view.body.flip_h
	# Al buio sopra la nebbia, che lo nasconderebbe; alla luce al posto dei corpi, sotto il faro.
	var lit_px: float = EnemyView.BODY_MATERIAL.get_shader_parameter("light_px")
	z_index = BossDeath.BLACK_Z if view.position.length() > maxf(lit_px, NEAR_PX) else EnemyView.BODY_Z
