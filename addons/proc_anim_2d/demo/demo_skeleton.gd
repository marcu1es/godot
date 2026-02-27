tool
extends Node2D

# =====================================================================
#  Demo: Shows how to create a simple procedural skeleton at runtime.
#  Attach this script to a Node2D in your scene to spawn a demo rig.
# =====================================================================

export var build_demo: bool = false setget _set_build_demo

func _set_build_demo(val: bool) -> void:
	build_demo = val
	if val:
		_build_demo_rig()


func _ready() -> void:
	if not Engine.editor_hint:
		_build_demo_rig()


func _build_demo_rig() -> void:
	# Clear previous
	for child in get_children():
		child.queue_free()

	var ProcSkeleton2D = load("res://addons/proc_anim_2d/nodes/proc_skeleton_2d.gd")
	var ProcBone2D     = load("res://addons/proc_anim_2d/nodes/proc_bone_2d.gd")

	# Create skeleton
	var skeleton = ProcSkeleton2D.new()
	skeleton.name = "DemoSkeleton"
	skeleton.position = Vector2(400, 300)
	add_child(skeleton)
	if Engine.editor_hint:
		skeleton.set_owner(get_tree().get_edited_scene_root())

	# Torso (root bone, pointing up)
	var torso = _make_bone(ProcBone2D, "torso", 0.0, 80.0, Color(0.8, 0.5, 0.2))
	skeleton.add_child(torso)
	_own(torso)

	# Head
	var head = _make_bone(ProcBone2D, "head", -PI/2.0, 30.0, Color(1.0, 0.8, 0.6))
	head.position = Vector2(0, -80)
	head.spring_enabled = true
	head.spring_stiffness = 150.0
	head.spring_damping = 10.0
	torso.add_child(head)
	_own(head)

	# Left arm chain
	var l_upper_arm = _make_bone(ProcBone2D, "l_upper_arm", PI + PI/4.0, 45.0, Color(0.5, 0.7, 1.0))
	l_upper_arm.position = Vector2(-10, -60)
	torso.add_child(l_upper_arm)
	_own(l_upper_arm)

	var l_forearm = _make_bone(ProcBone2D, "l_forearm", 0.3, 40.0, Color(0.4, 0.6, 0.9))
	l_forearm.position = Vector2(45, 0)
	l_forearm.ik_enabled = true
	l_upper_arm.add_child(l_forearm)
	_own(l_forearm)

	# Right arm chain
	var r_upper_arm = _make_bone(ProcBone2D, "r_upper_arm", -PI/4.0, 45.0, Color(0.5, 0.7, 1.0))
	r_upper_arm.position = Vector2(10, -60)
	torso.add_child(r_upper_arm)
	_own(r_upper_arm)

	var r_forearm = _make_bone(ProcBone2D, "r_forearm", -0.3, 40.0, Color(0.4, 0.6, 0.9))
	r_forearm.position = Vector2(45, 0)
	r_upper_arm.add_child(r_forearm)
	_own(r_forearm)

	# Left leg
	var l_thigh = _make_bone(ProcBone2D, "l_thigh", PI/2.0 + 0.2, 55.0, Color(0.7, 0.5, 0.9))
	l_thigh.position = Vector2(-12, 0)
	torso.add_child(l_thigh)
	_own(l_thigh)

	var l_shin = _make_bone(ProcBone2D, "l_shin", 0.2, 50.0, Color(0.6, 0.4, 0.8))
	l_shin.position = Vector2(55, 0)
	l_shin.spring_enabled = true
	l_shin.spring_stiffness = 120.0
	l_shin.spring_damping = 12.0
	l_thigh.add_child(l_shin)
	_own(l_shin)

	# Right leg
	var r_thigh = _make_bone(ProcBone2D, "r_thigh", PI/2.0 - 0.2, 55.0, Color(0.7, 0.5, 0.9))
	r_thigh.position = Vector2(12, 0)
	torso.add_child(r_thigh)
	_own(r_thigh)

	var r_shin = _make_bone(ProcBone2D, "r_shin", -0.2, 50.0, Color(0.6, 0.4, 0.8))
	r_shin.position = Vector2(55, 0)
	r_thigh.add_child(r_shin)
	_own(r_shin)

	# A simple tail with spring chain
	var tail1 = _make_bone(ProcBone2D, "tail_1", PI/2.0 + PI/6.0, 40.0, Color(1.0, 0.4, 0.4))
	tail1.position = Vector2(0, 0)
	tail1.spring_enabled = true
	tail1.spring_stiffness = 80.0
	tail1.spring_damping = 8.0
	torso.add_child(tail1)
	_own(tail1)

	var tail2 = _make_bone(ProcBone2D, "tail_2", 0.3, 30.0, Color(1.0, 0.5, 0.4))
	tail2.position = Vector2(40, 0)
	tail2.spring_enabled = true
	tail2.spring_stiffness = 60.0
	tail2.spring_damping = 6.0
	tail1.add_child(tail2)
	_own(tail2)

	var tail3 = _make_bone(ProcBone2D, "tail_3", 0.2, 20.0, Color(1.0, 0.6, 0.5))
	tail3.position = Vector2(30, 0)
	tail3.spring_enabled = true
	tail3.spring_stiffness = 40.0
	tail3.spring_damping = 4.0
	tail2.add_child(tail3)
	_own(tail3)

	# Create a default animation clip
	var clip = skeleton.add_clip("Idle")
	clip.fps = 24
	clip.duration_frames = 48

	# Set some keyframes for the idle animation
	clip.set_keyframe("torso", 0,  "rotation", 0.0)
	clip.set_keyframe("torso", 24, "rotation", deg2rad(3))
	clip.set_keyframe("torso", 48, "rotation", 0.0)

	clip.set_keyframe("l_upper_arm", 0,  "rotation", 0.2)
	clip.set_keyframe("l_upper_arm", 24, "rotation", -0.2)
	clip.set_keyframe("l_upper_arm", 48, "rotation", 0.2)

	clip.set_keyframe("r_upper_arm", 0,  "rotation", -0.2)
	clip.set_keyframe("r_upper_arm", 24, "rotation", 0.2)
	clip.set_keyframe("r_upper_arm", 48, "rotation", -0.2)

	print("[ProcAnim2D] Demo skeleton built with %d bones." % skeleton.get_all_bones().size())

	if not Engine.editor_hint:
		skeleton.play(true)


func _make_bone(BoneClass, bone_name: String, angle: float, length: float, color: Color) -> Node:
	var bone = BoneClass.new()
	bone.name = bone_name
	bone.rotation = angle
	bone.bone_length = length
	bone.bone_color = color
	return bone


func _own(node: Node) -> void:
	if Engine.editor_hint and get_tree() and get_tree().get_edited_scene_root():
		node.set_owner(get_tree().get_edited_scene_root())
