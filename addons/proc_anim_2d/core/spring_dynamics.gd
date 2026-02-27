extends Reference

# Standalone spring dynamics processor.
# Can be applied to an entire skeleton's bones in one pass.

func process_skeleton(skeleton: Node, delta: float) -> void:
	var bones = skeleton.get_all_bones()
	for bone in bones:
		if bone.spring_enabled:
			_process_bone(bone, delta)


func _process_bone(bone: Node, delta: float) -> void:
	# Spring rotational dynamics around rest_rotation
	var spring_force = (
		-bone.spring_stiffness * bone._spring_angle_offset
		- bone.spring_damping * bone._spring_velocity
	)

	# Gravity effect — project world gravity onto bone's perpendicular axis
	var perp = Vector2.RIGHT.rotated(bone.global_rotation + PI / 2.0)
	var grav_contribution = bone.spring_gravity.dot(perp) * 0.01
	spring_force += grav_contribution * bone.spring_stiffness

	# Integrate
	bone._spring_velocity += spring_force / bone.spring_mass * delta
	bone._spring_angle_offset += bone._spring_velocity * delta

	# Clamp to max angle
	var max_rad = deg2rad(bone.spring_max_angle)
	bone._spring_angle_offset = clamp(bone._spring_angle_offset, -max_rad, max_rad)

	# Apply
	bone.rotation = bone.rest_rotation + bone._spring_angle_offset


# Reset all spring state on a skeleton (e.g. when scrubbing timeline)
func reset_spring_state(skeleton: Node) -> void:
	for bone in skeleton.get_all_bones():
		bone._spring_velocity = 0.0
		bone._spring_angle_offset = 0.0
		bone._spring_pos_velocity = Vector2.ZERO
		bone._spring_pos_offset = Vector2.ZERO
		bone.rotation = bone.rest_rotation
		bone.position = bone.rest_position


# Jiggle: a simplified position-space spring for secondary motion
func process_jiggle(bone: Node, delta: float) -> void:
	if not bone.spring_enabled:
		return

	# Parent's velocity drives the jiggle
	var parent = bone.get_parent()
	var parent_vel = Vector2.ZERO
	if parent and parent.has_meta("_jiggle_vel"):
		parent_vel = parent.get_meta("_jiggle_vel")

	# Target is the rest position
	var target = bone.rest_position
	var spring_force_pos = (
		(target - bone.position) * bone.spring_stiffness
		- bone._spring_pos_velocity * bone.spring_damping
	) / bone.spring_mass

	# Add parent velocity as an inertial force
	spring_force_pos -= parent_vel * bone.spring_stiffness * 0.01

	bone._spring_pos_velocity += spring_force_pos * delta
	bone._spring_pos_offset += bone._spring_pos_velocity * delta

	# Clamp offset magnitude
	if bone._spring_pos_offset.length() > bone.bone_length * 0.3:
		bone._spring_pos_offset = bone._spring_pos_offset.normalized() * bone.bone_length * 0.3

	bone.position = bone.rest_position + bone._spring_pos_offset
	bone.set_meta("_jiggle_vel", bone._spring_pos_velocity)
