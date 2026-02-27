extends Reference

# FABRIK (Forward And Backward Reaching Inverse Kinematics) solver for 2D bone chains.
# Works on an array of ProcBone2D nodes ordered root -> tip.
# After solving, bone rotations are updated to match the solved positions.

const TOLERANCE: float = 0.5  # Pixels — stop if tip is this close to target

func solve_fabrik(chain: Array, target_pos: Vector2, max_iterations: int = 10) -> void:
	if chain.size() < 2:
		return

	var n = chain.size()
	var lengths = []   # Length of segment from bone[i] to bone[i+1]
	var positions = [] # World position of each joint (n+1 positions including tip)

	# Collect lengths and positions
	for i in range(n):
		var bone = chain[i]
		positions.append(bone.global_position)
		lengths.append(bone.bone_length)

	# Add tip position
	var last_bone = chain[n - 1]
	positions.append(last_bone.global_position + Vector2(last_bone.bone_length, 0).rotated(last_bone.global_rotation))

	var root_pos = positions[0]

	# Check reachability
	var total_length = 0.0
	for l in lengths:
		total_length += l

	var dist_to_target = root_pos.distance_to(target_pos)

	if dist_to_target >= total_length:
		# Target unreachable — stretch chain straight toward target
		var dir = (target_pos - root_pos).normalized()
		for i in range(1, positions.size()):
			positions[i] = positions[i - 1] + dir * lengths[i - 1]
		_apply_positions_to_bones(chain, positions)
		return

	# FABRIK iterations
	for _iter in range(max_iterations):
		# --- Forward pass: move tip to target ---
		positions[n] = target_pos
		for i in range(n - 1, -1, -1):
			var dir = (positions[i] - positions[i + 1]).normalized()
			positions[i] = positions[i + 1] + dir * lengths[i]

		# --- Backward pass: keep root fixed ---
		positions[0] = root_pos
		for i in range(0, n):
			var dir = (positions[i + 1] - positions[i]).normalized()
			positions[i + 1] = positions[i] + dir * lengths[i]

		# Check convergence
		if positions[n].distance_to(target_pos) < TOLERANCE:
			break

	_apply_positions_to_bones(chain, positions)


func _apply_positions_to_bones(chain: Array, positions: Array) -> void:
	# Convert world positions back to bone rotations
	for i in range(chain.size()):
		var bone = chain[i]
		var from_pos = positions[i]
		var to_pos   = positions[i + 1]
		var dir = to_pos - from_pos
		var world_angle = dir.angle()

		# Convert world angle to local angle relative to parent
		var parent = bone.get_parent()
		if parent and parent.has_method("get_global_rotation"):
			bone.global_rotation = world_angle
		else:
			bone.global_rotation = world_angle

		# Update global position for non-root bones (let parent do this)
		if i == 0:
			bone.global_position = positions[0]


# CCD (Cyclic Coordinate Descent) IK — alternative to FABRIK, good for angle constraints
func solve_ccd(chain: Array, target_pos: Vector2, max_iterations: int = 20) -> void:
	if chain.size() < 2:
		return

	for _iter in range(max_iterations):
		# Work from tip upward
		for i in range(chain.size() - 1, -1, -1):
			var bone = chain[i]
			var joint_pos = bone.global_position
			var tip_pos   = chain[chain.size() - 1].get_bone_tip_global()

			var to_tip    = (tip_pos - joint_pos).normalized()
			var to_target = (target_pos - joint_pos).normalized()

			var angle = to_tip.angle_to(to_target)
			bone.global_rotation += angle

		var tip_pos = chain[chain.size() - 1].get_bone_tip_global()
		if tip_pos.distance_to(target_pos) < TOLERANCE:
			break


# Solve a two-bone IK chain analytically (faster, exact solution)
func solve_two_bone(bone_a: Object, bone_b: Object, target_pos: Vector2, flip: bool = false) -> void:
	var root = bone_a.global_position
	var len_a = bone_a.bone_length
	var len_b = bone_b.bone_length

	var dist = root.distance_to(target_pos)
	dist = clamp(dist, abs(len_a - len_b) + 0.001, len_a + len_b - 0.001)

	# Law of cosines for angle at root
	var cos_a = (dist * dist + len_a * len_a - len_b * len_b) / (2.0 * dist * len_a)
	cos_a = clamp(cos_a, -1.0, 1.0)
	var angle_a = acos(cos_a)

	var base_angle = (target_pos - root).angle()
	var sign = -1.0 if flip else 1.0

	bone_a.global_rotation = base_angle + sign * angle_a

	var elbow_pos = root + Vector2(len_a, 0).rotated(bone_a.global_rotation)
	bone_b.global_position = elbow_pos
	bone_b.global_rotation = (target_pos - elbow_pos).angle()
