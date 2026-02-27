tool
extends Node2D

# Exported bone properties
export var bone_length: float = 50.0 setget set_bone_length
export var bone_color: Color = Color(1.0, 0.75, 0.2, 1.0) setget set_bone_color
export var ik_enabled: bool = false
export var ik_target: NodePath = NodePath("")

# Spring dynamics properties
export var spring_enabled: bool = false
export var spring_stiffness: float = 200.0
export var spring_damping: float = 15.0
export var spring_mass: float = 1.0
export var spring_gravity: Vector2 = Vector2(0, 200)
export var spring_max_angle: float = 45.0  # degrees

# Rest transform (what the keyframed/posed transform is before spring)
var rest_rotation: float = 0.0
var rest_position: Vector2 = Vector2.ZERO

# Spring state
var _spring_velocity: float = 0.0
var _spring_angle_offset: float = 0.0
var _spring_pos_velocity: Vector2 = Vector2.ZERO
var _spring_pos_offset: Vector2 = Vector2.ZERO

signal bone_changed()

func set_bone_length(val: float) -> void:
	bone_length = max(val, 1.0)
	update()
	emit_signal("bone_changed")


func set_bone_color(val: Color) -> void:
	bone_color = val
	update()


func _ready() -> void:
	rest_rotation = rotation
	rest_position = position
	set_process(spring_enabled)


func _process(delta: float) -> void:
	if spring_enabled and not Engine.editor_hint:
		_update_spring(delta)


func _update_spring(delta: float) -> void:
	# Spring rotational dynamics
	var target_angle = rest_rotation
	var current_angle = rest_rotation + _spring_angle_offset

	# Spring force: F = -k * x - b * v
	var spring_force = -spring_stiffness * _spring_angle_offset - spring_damping * _spring_velocity

	# Add gravity component (project gravity onto the bone's perpendicular)
	var bone_dir = Vector2.RIGHT.rotated(global_rotation)
	var perp = bone_dir.rotated(PI / 2.0)
	var gravity_torque = spring_gravity.dot(perp) * spring_mass * 0.05

	spring_force += gravity_torque

	# Integrate velocity and position
	_spring_velocity += spring_force / spring_mass * delta
	_spring_angle_offset += _spring_velocity * delta

	# Clamp to max angle
	_spring_angle_offset = clamp(_spring_angle_offset, deg2rad(-spring_max_angle), deg2rad(spring_max_angle))

	rotation = rest_rotation + _spring_angle_offset


func get_bone_tip_local() -> Vector2:
	return Vector2(bone_length, 0)


func get_bone_tip_global() -> Vector2:
	return global_position + Vector2(bone_length, 0).rotated(global_rotation)


func get_all_children_bones() -> Array:
	var result = []
	for child in get_children():
		if child is get_script():
			result.append(child)
			result += child.get_all_children_bones()
	return result


func get_parent_bone():
	var p = get_parent()
	if p and p.get_script() == get_script():
		return p
	return null


# --- In-editor drawing ---
func _draw() -> void:
	if not Engine.editor_hint:
		return
	if not get_tree().is_debugging_navigation_hint():
		pass
	# Draw bone in editor (lightweight version; main drawing is in plugin overlay)
	draw_line(Vector2.ZERO, Vector2(bone_length, 0), bone_color, 2.0)
	draw_circle(Vector2.ZERO, 4.0, Color.white)
	draw_circle(Vector2(bone_length, 0), 3.0, bone_color)


# Serialization helpers for animation system
func get_pose_dict() -> Dictionary:
	return {
		"position": position,
		"rotation": rotation,
		"scale": scale
	}


func apply_pose_dict(d: Dictionary) -> void:
	if d.has("position"):
		position = d["position"]
	if d.has("rotation"):
		rotation = d["rotation"]
	if d.has("scale"):
		scale = d["scale"]
	rest_rotation = rotation
	rest_position = position
