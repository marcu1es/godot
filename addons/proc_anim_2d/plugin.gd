tool
extends EditorPlugin

const MainPanel     = preload("res://addons/proc_anim_2d/editor/main_panel.gd")
const ProcBone2D    = preload("res://addons/proc_anim_2d/nodes/proc_bone_2d.gd")
const ProcSkeleton2D = preload("res://addons/proc_anim_2d/nodes/proc_skeleton_2d.gd")

var _panel: Control
var _current_skeleton: Node = null
var _tool_mode: int = 0   # 0=select 1=add_bone 2=pose
var _selected_bone: Node = null
var _drag_start: Vector2 = Vector2.ZERO
var _drag_bone_start: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _viewport_overlay: Control = null

enum ToolMode { SELECT, ADD_BONE, POSE, IK }

func _enter_tree() -> void:
	_build_icons()

	add_custom_type("ProcSkeleton2D", "Node2D", ProcSkeleton2D, _make_icon(Color(0.2, 0.6, 1.0)))
	add_custom_type("ProcBone2D",     "Node2D", ProcBone2D,     _make_icon(Color(1.0, 0.6, 0.1)))

	_panel = MainPanel.new()
	_panel.name = "ProcAnim2D"
	_panel.set_plugin(self)
	add_control_to_bottom_panel(_panel, "Proc Anim 2D")

	get_editor_interface().get_selection().connect("selection_changed", self, "_on_selection_changed")


func _exit_tree() -> void:
	if _panel:
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()
		_panel = null

	get_editor_interface().get_selection().disconnect("selection_changed", self, "_on_selection_changed")

	remove_custom_type("ProcSkeleton2D")
	remove_custom_type("ProcBone2D")


func handles(object: Object) -> bool:
	return object is ProcSkeleton2D or object is ProcBone2D


func edit(object: Object) -> void:
	if object is ProcSkeleton2D:
		_current_skeleton = object
		if _panel:
			_panel.set_skeleton(_current_skeleton)
	elif object is ProcBone2D:
		_selected_bone = object
		if _panel:
			_panel.set_selected_bone(_selected_bone)


func make_visible(visible: bool) -> void:
	if _panel:
		if visible:
			make_bottom_panel_item_visible(_panel)
		else:
			pass


# --- Viewport overlay drawing ---

func forward_canvas_draw_over_viewport(overlay: Control) -> void:
	if not _current_skeleton:
		return
	_draw_skeleton_overlay(overlay, _current_skeleton)


func forward_canvas_gui_input(event: InputEvent) -> bool:
	if not _current_skeleton:
		return false

	var xform: Transform2D = get_editor_interface().get_edited_scene_root().get_viewport().get_canvas_transform()

	if event is InputEventMouseButton:
		if event.button_index == BUTTON_LEFT:
			if event.pressed:
				return _handle_left_click(event.position, xform)
			else:
				if _dragging:
					_dragging = false
					_commit_bone_move()
					return true

	if event is InputEventMouseMotion and _dragging:
		_handle_drag(event.position, xform)
		return true

	return false


func _handle_left_click(screen_pos: Vector2, xform: Transform2D) -> bool:
	var world_pos: Vector2 = xform.affine_inverse().xform(screen_pos)

	match _tool_mode:
		ToolMode.ADD_BONE:
			_add_bone_at(world_pos)
			return true
		ToolMode.SELECT, ToolMode.POSE:
			var bone = _pick_bone(world_pos)
			if bone:
				_selected_bone = bone
				if _panel:
					_panel.set_selected_bone(bone)
				get_editor_interface().get_selection().clear()
				get_editor_interface().get_selection().add_node(bone)
				if _tool_mode == ToolMode.POSE:
					_drag_start = screen_pos
					_drag_bone_start = bone.position
					_dragging = true
				update_overlays()
				return true

	return false


func _handle_drag(screen_pos: Vector2, xform: Transform2D) -> void:
	if not _selected_bone:
		return
	var world_pos = xform.affine_inverse().xform(screen_pos)
	var drag_world_start = xform.affine_inverse().xform(_drag_start)
	var delta = world_pos - drag_world_start
	_selected_bone.position = _drag_bone_start + delta
	update_overlays()


func _commit_bone_move() -> void:
	if not _selected_bone:
		return
	var undo = get_undo_redo()
	undo.create_action("Move ProcBone2D")
	undo.add_do_property(_selected_bone, "position", _selected_bone.position)
	undo.add_undo_property(_selected_bone, "position", _drag_bone_start)
	undo.commit_action()


func _add_bone_at(world_pos: Vector2) -> void:
	if not _current_skeleton:
		return

	var bone = ProcBone2D.new()
	bone.name = _unique_bone_name("bone")
	bone.position = world_pos

	var undo = get_undo_redo()
	undo.create_action("Add ProcBone2D")

	var parent_node = _selected_bone if _selected_bone else _current_skeleton
	undo.add_do_method(parent_node, "add_child", bone)
	undo.add_do_method(bone, "set_owner", get_editor_interface().get_edited_scene_root())
	undo.add_undo_method(parent_node, "remove_child", bone)
	undo.commit_action()

	_selected_bone = bone
	if _panel:
		_panel.refresh_bone_tree()
		_panel.set_selected_bone(bone)
	update_overlays()


func _pick_bone(world_pos: Vector2) -> Node:
	if not _current_skeleton:
		return null
	return _pick_bone_recursive(_current_skeleton, world_pos)


func _pick_bone_recursive(node: Node, world_pos: Vector2) -> Node:
	for child in node.get_children():
		if child is ProcBone2D:
			var tip = _bone_tip_world(child)
			var base = child.global_position
			# Check distance to bone line segment
			if _dist_point_to_segment(world_pos, base, tip) < 8.0:
				return child
			var deeper = _pick_bone_recursive(child, world_pos)
			if deeper:
				return deeper
	return null


func _dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab = b - a
	var len_sq = ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t = clamp((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _bone_tip_world(bone: Node) -> Vector2:
	return bone.global_position + Vector2(bone.bone_length, 0).rotated(bone.global_rotation)


func _draw_skeleton_overlay(overlay: Control, skeleton: Node) -> void:
	var vp_xform = get_editor_interface().get_edited_scene_root().get_viewport().get_canvas_transform()
	_draw_bones_recursive(overlay, skeleton, vp_xform)


func _draw_bones_recursive(overlay: Control, node: Node, vp_xform: Transform2D) -> void:
	for child in node.get_children():
		if child is ProcBone2D:
			_draw_single_bone(overlay, child, vp_xform)
			_draw_bones_recursive(overlay, child, vp_xform)


func _draw_single_bone(overlay: Control, bone: Node, vp_xform: Transform2D) -> void:
	var base_w = bone.global_position
	var tip_w = _bone_tip_world(bone)

	var base_s = vp_xform.xform(base_w)
	var tip_s = vp_xform.xform(tip_w)

	var is_selected = (bone == _selected_bone)
	var col_line = Color(1.0, 0.85, 0.3, 0.9) if is_selected else Color(0.9, 0.7, 0.2, 0.7)
	var col_joint = Color(1.0, 1.0, 1.0, 1.0) if is_selected else Color(0.8, 0.8, 0.8, 0.8)

	# Draw bone body as octagon-ish shape
	var dir = (tip_s - base_s)
	var length = dir.length()
	if length < 1.0:
		overlay.draw_circle(base_s, 5.0, col_joint)
		return

	var perp = dir.normalized().rotated(PI / 2.0) * min(length * 0.15, 8.0)
	var quarter = base_s + dir * 0.15
	var pts = PoolVector2Array([
		base_s,
		quarter + perp,
		tip_s,
		quarter - perp,
	])
	overlay.draw_colored_polygon(pts, col_line)
	overlay.draw_polyline(PoolVector2Array([base_s, quarter + perp, tip_s, quarter - perp, base_s]), Color(0, 0, 0, 0.5), 1.0)

	# Joint circles
	overlay.draw_circle(base_s, 4.0 if not is_selected else 6.0, col_joint)
	overlay.draw_circle(tip_s, 3.0, col_joint)

	# IK target indicator
	if bone.ik_enabled:
		overlay.draw_circle(tip_s, 8.0, Color(0.3, 1.0, 0.5, 0.6))


# --- Helpers ---

func set_tool_mode(mode: int) -> void:
	_tool_mode = mode
	update_overlays()


func get_tool_mode() -> int:
	return _tool_mode


func get_current_skeleton() -> Node:
	return _current_skeleton


func get_selected_bone() -> Node:
	return _selected_bone


func _on_selection_changed() -> void:
	var sel = get_editor_interface().get_selection().get_selected_nodes()
	if sel.size() > 0:
		var node = sel[0]
		if node is ProcSkeleton2D:
			_current_skeleton = node
			_selected_bone = null
			if _panel:
				_panel.set_skeleton(_current_skeleton)
			update_overlays()
		elif node is ProcBone2D:
			_selected_bone = node
			# Walk up to find skeleton
			var parent = node.get_parent()
			while parent:
				if parent is ProcSkeleton2D:
					_current_skeleton = parent
					if _panel:
						_panel.set_skeleton(_current_skeleton)
					break
				parent = parent.get_parent()
			if _panel:
				_panel.set_selected_bone(node)
			update_overlays()


func _unique_bone_name(base: String) -> String:
	if not _current_skeleton:
		return base
	var names = {}
	for c in _current_skeleton.get_children():
		names[c.name] = true
	if not names.has(base):
		return base
	var i = 1
	while names.has(base + "_" + str(i)):
		i += 1
	return base + "_" + str(i)


func _make_icon(color: Color) -> ImageTexture:
	var img = Image.new()
	img.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.lock()
	for x in range(16):
		for y in range(16):
			var cx = x - 8.0
			var cy = y - 8.0
			if cx * cx + cy * cy <= 49.0:
				img.set_pixel(x, y, color)
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img)
	return tex


func _build_icons() -> void:
	pass
