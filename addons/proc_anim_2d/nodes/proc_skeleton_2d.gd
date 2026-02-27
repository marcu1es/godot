tool
extends Node2D

const IKSolver  = preload("res://addons/proc_anim_2d/core/ik_solver_2d.gd")
const AnimClip  = preload("res://addons/proc_anim_2d/core/anim_clip.gd")
const ProcBone2D = preload("res://addons/proc_anim_2d/nodes/proc_bone_2d.gd")

export var clips: Array = []          # Array of AnimClip resources
export var current_clip_index: int = 0

# Runtime playback state
var _playing: bool = false
var _looping: bool = true
var _current_frame: float = 0.0
var _ik_solver: Reference = null

signal frame_changed(frame)
signal playback_finished()

func _ready() -> void:
	_ik_solver = IKSolver.new()
	set_process(false)


func _process(delta: float) -> void:
	if not _playing:
		return
	var clip = get_current_clip()
	if not clip:
		return
	_current_frame += delta * clip.fps
	if _current_frame >= clip.duration_frames:
		if _looping:
			_current_frame = fmod(_current_frame, float(clip.duration_frames))
		else:
			_current_frame = clip.duration_frames
			_playing = false
			emit_signal("playback_finished")
	_apply_frame(int(_current_frame))
	emit_signal("frame_changed", int(_current_frame))


# --- Clip management ---

func add_clip(clip_name: String = "NewClip") -> Reference:
	var clip = AnimClip.new()
	clip.clip_name = clip_name
	clip.fps = 24
	clip.duration_frames = 48
	clips.append(clip)
	return clip


func remove_clip(index: int) -> void:
	if index >= 0 and index < clips.size():
		clips.remove(index)
		current_clip_index = clamp(current_clip_index, 0, clips.size() - 1)


func get_current_clip() -> Reference:
	if clips.size() == 0:
		return null
	if current_clip_index < 0 or current_clip_index >= clips.size():
		return null
	return clips[current_clip_index]


# --- Bone access ---

func get_all_bones() -> Array:
	return _collect_bones(self)


func _collect_bones(node: Node) -> Array:
	var result = []
	for child in node.get_children():
		if child is ProcBone2D:
			result.append(child)
			result += _collect_bones(child)
	return result


func get_bone_by_name(bone_name: String) -> Node:
	for bone in get_all_bones():
		if bone.name == bone_name:
			return bone
	return null


# --- Keyframing ---

func set_keyframe(bone: Node, frame: int, property: String) -> void:
	var clip = get_current_clip()
	if not clip:
		return
	clip.set_keyframe(bone.name, frame, property, bone.get(property))


func set_pose_keyframe(frame: int) -> void:
	var clip = get_current_clip()
	if not clip:
		return
	for bone in get_all_bones():
		clip.set_keyframe(bone.name, frame, "position", bone.position)
		clip.set_keyframe(bone.name, frame, "rotation", bone.rotation)
		clip.set_keyframe(bone.name, frame, "scale",    bone.scale)


func delete_keyframe(bone_name: String, frame: int, property: String) -> void:
	var clip = get_current_clip()
	if clip:
		clip.delete_keyframe(bone_name, frame, property)


# --- Playback ---

func play(loop: bool = true) -> void:
	_looping = loop
	_playing = true
	set_process(true)


func pause() -> void:
	_playing = false


func stop() -> void:
	_playing = false
	_current_frame = 0.0
	_apply_frame(0)


func seek(frame: int) -> void:
	_current_frame = float(frame)
	_apply_frame(frame)


func is_playing() -> bool:
	return _playing


func get_current_frame() -> int:
	return int(_current_frame)


func _apply_frame(frame: int) -> void:
	var clip = get_current_clip()
	if not clip:
		return
	for bone in get_all_bones():
		var pose = clip.evaluate(bone.name, frame)
		if pose.has("position"):
			bone.position = pose["position"]
		if pose.has("rotation"):
			bone.rotation = pose["rotation"]
		if pose.has("scale"):
			bone.scale = pose["scale"]
		bone.rest_rotation = bone.rotation
		bone.rest_position = bone.position


# --- IK ---

func solve_ik(chain_tip_bone: Node, target_pos: Vector2, iterations: int = 10) -> void:
	var chain = _build_bone_chain(chain_tip_bone)
	if chain.size() < 2:
		return
	_ik_solver.solve_fabrik(chain, target_pos, iterations)


func _build_bone_chain(tip: Node) -> Array:
	var chain = []
	var bone = tip
	while bone and bone is ProcBone2D:
		chain.push_front(bone)
		if bone.get_parent() is ProcBone2D:
			bone = bone.get_parent()
		else:
			break
	return chain


# --- Pose capture ---

func capture_rest_pose() -> void:
	for bone in get_all_bones():
		bone.rest_rotation = bone.rotation
		bone.rest_position = bone.position


func reset_to_rest() -> void:
	for bone in get_all_bones():
		bone.rotation = bone.rest_rotation
		bone.position = bone.rest_position
