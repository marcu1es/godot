tool
extends Node2D

# A draggable IK target marker.
# Place this node in the scene, then assign it as the ik_target NodePath
# on a ProcBone2D to drive IK solving toward this node's position.

export var target_color: Color = Color(0.3, 1.0, 0.5, 0.85)
export var radius: float = 8.0
export var auto_solve: bool = true   # Solve every frame automatically

var _dragging: bool = false

func _ready() -> void:
	set_process_input(true)


func _draw() -> void:
	# Cross + circle gizmo
	draw_circle(Vector2.ZERO, radius, Color(target_color, 0.3))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 24, target_color, 1.5)
	draw_line(Vector2(-radius, 0), Vector2(radius, 0), target_color, 1.5)
	draw_line(Vector2(0, -radius), Vector2(0, radius),  target_color, 1.5)


func _input(event: InputEvent) -> void:
	if not Engine.editor_hint:
		return

	if event is InputEventMouseButton and event.button_index == BUTTON_LEFT:
		var local_pos = to_local(get_global_mouse_position())
		if event.pressed:
			if local_pos.length() <= radius + 6:
				_dragging = true
				get_tree().set_input_as_handled()
		else:
			_dragging = false

	if _dragging and event is InputEventMouseMotion:
		global_position = get_global_mouse_position()
		update()
		_try_solve_ik()
		get_tree().set_input_as_handled()


func _process(_delta: float) -> void:
	if auto_solve and not Engine.editor_hint:
		_try_solve_ik()


func _try_solve_ik() -> void:
	# Walk the scene tree to find a ProcSkeleton2D that owns a bone targeting us
	var root = get_tree().get_edited_scene_root() if Engine.editor_hint else get_tree().current_scene
	if not root:
		return
	_solve_recursive(root)


func _solve_recursive(node: Node) -> void:
	var ProcSkeleton2D = load("res://addons/proc_anim_2d/nodes/proc_skeleton_2d.gd")
	var ProcBone2D     = load("res://addons/proc_anim_2d/nodes/proc_bone_2d.gd")

	if node is ProcSkeleton2D:
		for bone in node.get_all_bones():
			if bone.ik_enabled and bone.ik_target != NodePath(""):
				var target_node = node.get_node_or_null(bone.ik_target)
				if target_node == self:
					node.solve_ik(bone, global_position)
	for child in node.get_children():
		_solve_recursive(child)
