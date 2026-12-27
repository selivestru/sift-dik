extends RefCounted

# Ускоряет весь удар: замах, рывок, возврат и паузу после него. Звук запускает само касание.
const SPEED=1.1

static func animate(board,travel,direct):
	var windup=-board.strike_direction*19
	var duration=.245 if direct else .155
	var motion=board.create_tween().set_speed_scale(SPEED)
	motion.tween_property(board,"strike_offset",windup,.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(board,"strike_offset",travel,duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	motion.parallel().tween_property(board,"trail",1.0,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_callback(board.apply_hit)
	motion.tween_interval(.085)
	motion.tween_property(board,"strike_offset",Vector2.ZERO,.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_interval(.125)
	return motion
