extends Resource

# An animation clip holds all keyframe data for all bones.
# Data layout:
#   _keyframes[bone_name][property][frame_int] = value

export var clip_name: String = "NewClip"
export var fps: int = 24
export var duration_frames: int = 48
export var looping: bool = true

# Internal storage: nested Dicts — not exported directly; use save/load methods
var _keyframes: Dictionary = {}


# --- Keyframe write ---

func set_keyframe(bone_name: String, frame: int, property: String, value) -> void:
	if not _keyframes.has(bone_name):
		_keyframes[bone_name] = {}
	if not _keyframes[bone_name].has(property):
		_keyframes[bone_name][property] = {}
	_keyframes[bone_name][property][frame] = value


func delete_keyframe(bone_name: String, frame: int, property: String) -> void:
	if _keyframes.has(bone_name) and _keyframes[bone_name].has(property):
		_keyframes[bone_name][property].erase(frame)


func clear_bone(bone_name: String) -> void:
	_keyframes.erase(bone_name)


func clear_all() -> void:
	_keyframes.clear()


# --- Keyframe read ---

func has_keyframe(bone_name: String, frame: int, property: String) -> bool:
	return (
		_keyframes.has(bone_name)
		and _keyframes[bone_name].has(property)
		and _keyframes[bone_name][property].has(frame)
	)


# Returns all keyframe frames for a given bone+property, sorted ascending
func get_keyframe_frames(bone_name: String, property: String) -> Array:
	if not _keyframes.has(bone_name):
		return []
	if not _keyframes[bone_name].has(property):
		return []
	var frames = _keyframes[bone_name][property].keys()
	frames.sort()
	return frames


# Returns all tracked properties for a bone
func get_bone_properties(bone_name: String) -> Array:
	if not _keyframes.has(bone_name):
		return []
	return _keyframes[bone_name].keys()


# Returns all bone names that have at least one keyframe
func get_bone_names() -> Array:
	return _keyframes.keys()


# --- Evaluation (interpolation) ---

# Returns a Dictionary {property: interpolated_value} for a given frame.
func evaluate(bone_name: String, frame: int) -> Dictionary:
	var result = {}
	if not _keyframes.has(bone_name):
		return result
	for prop in _keyframes[bone_name].keys():
		result[prop] = _interpolate(bone_name, prop, frame)
	return result


func _interpolate(bone_name: String, prop: String, frame: int):
	var track = _keyframes[bone_name][prop]
	if track.size() == 0:
		return null

	var frames = track.keys()
	frames.sort()

	# Exact hit
	if track.has(frame):
		return track[frame]

	# Before first keyframe
	if frame < frames[0]:
		return track[frames[0]]

	# After last keyframe
	if frame > frames[frames.size() - 1]:
		return track[frames[frames.size() - 1]]

	# Find surrounding keyframes
	var prev_f = frames[0]
	var next_f = frames[frames.size() - 1]
	for f in frames:
		if f <= frame:
			prev_f = f
		if f >= frame and f > prev_f:
			next_f = f
			break

	if prev_f == next_f:
		return track[prev_f]

	var t = float(frame - prev_f) / float(next_f - prev_f)
	return _lerp_value(track[prev_f], track[next_f], t)


func _lerp_value(a, b, t: float):
	if a is float or a is int:
		return lerp(float(a), float(b), t)
	elif a is Vector2:
		return a.linear_interpolate(b, t)
	elif a is Color:
		return a.linear_interpolate(b, t)
	elif a is Vector3:
		return a.linear_interpolate(b, t)
	# Fallback: step
	return a if t < 0.5 else b


# --- Serialization (for saving to project) ---

func to_dict() -> Dictionary:
	# Convert int keys to strings for JSON compatibility
	var out = {}
	for bone_name in _keyframes:
		out[bone_name] = {}
		for prop in _keyframes[bone_name]:
			out[bone_name][prop] = {}
			for frame in _keyframes[bone_name][prop]:
				var val = _keyframes[bone_name][prop][frame]
				out[bone_name][prop][str(frame)] = _value_to_variant(val)
	return out


func from_dict(data: Dictionary) -> void:
	_keyframes.clear()
	for bone_name in data:
		_keyframes[bone_name] = {}
		for prop in data[bone_name]:
			_keyframes[bone_name][prop] = {}
			for frame_str in data[bone_name][prop]:
				var val = data[bone_name][prop][frame_str]
				_keyframes[bone_name][prop][int(frame_str)] = _variant_from_value(val, prop)


func _value_to_variant(val) -> Dictionary:
	if val is Vector2:
		return {"type": "v2", "x": val.x, "y": val.y}
	elif val is float or val is int:
		return {"type": "f", "v": val}
	return {"type": "f", "v": float(val)}


func _variant_from_value(d: Dictionary, prop: String):
	if d.get("type") == "v2":
		return Vector2(d["x"], d["y"])
	return float(d.get("v", 0.0))


# --- AnimationPlayer export ---
# Creates a Godot Animation resource from this clip for use with AnimationPlayer.
func to_godot_animation(skeleton_node: Node) -> Animation:
	var anim = Animation.new()
	anim.loop = looping
	anim.length = float(duration_frames) / float(fps)

	for bone_name in _keyframes:
		var bone = skeleton_node.get_bone_by_name(bone_name)
		if not bone:
			continue
		var bone_path = skeleton_node.get_path_to(bone)

		for prop in _keyframes[bone_name]:
			var track_idx = anim.add_track(Animation.TYPE_VALUE)
			anim.track_set_path(track_idx, str(bone_path) + ":" + prop)
			anim.value_track_set_update_mode(track_idx, Animation.UPDATE_CONTINUOUS)

			var frames = _keyframes[bone_name][prop].keys()
			frames.sort()
			for frame in frames:
				var time = float(frame) / float(fps)
				anim.track_insert_key(track_idx, time, _keyframes[bone_name][prop][frame])

	return anim
