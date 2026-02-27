tool
extends VBoxContainer

# =====================================================================
#  Bone Tree Panel
#  Shows a Tree of ProcBone2D nodes under a ProcSkeleton2D.
#  Supports: select, rename, add child bone, delete bone.
# =====================================================================

signal bone_selected(bone)
signal bone_rename_requested(bone, new_name)
signal refresh_requested()

var _skeleton: Node = null
var _tree: Tree = null
var _bone_to_item: Dictionary = {}   # bone Node -> TreeItem
var _item_to_bone: Dictionary = {}   # TreeItem -> bone Node (using item.get_instance_id())

func _ready() -> void:
	_build_ui()


func set_skeleton(skeleton: Node) -> void:
	_skeleton = skeleton
	refresh()


func select_bone(bone: Node) -> void:
	if _bone_to_item.has(bone) and _bone_to_item[bone]:
		_tree.set_selected(_bone_to_item[bone], 0)


func refresh() -> void:
	_tree.clear()
	_bone_to_item.clear()
	_item_to_bone.clear()

	if not _skeleton:
		return

	var root = _tree.create_item()
	root.set_text(0, _skeleton.name)
	root.set_icon(0, _get_builtin_icon("Skeleton"))
	root.set_custom_color(0, Color(0.3, 0.8, 0.5))

	_populate_children(root, _skeleton)
	_tree.set_hide_root(false)


func _build_ui() -> void:
	# Toolbar
	var toolbar = HBoxContainer.new()
	add_child(toolbar)

	var btn_add = Button.new()
	btn_add.text = "+ Bone"
	btn_add.hint_tooltip = "Add a child bone under the selected bone or skeleton"
	btn_add.connect("pressed", self, "_on_add_bone")
	toolbar.add_child(btn_add)

	var btn_del = Button.new()
	btn_del.text = "Del"
	btn_del.hint_tooltip = "Delete selected bone and its children"
	btn_del.connect("pressed", self, "_on_delete_bone")
	toolbar.add_child(btn_del)

	var btn_dup = Button.new()
	btn_dup.text = "Dup"
	btn_dup.hint_tooltip = "Duplicate selected bone chain"
	btn_dup.connect("pressed", self, "_on_duplicate_bone")
	toolbar.add_child(btn_dup)

	var btn_up = Button.new()
	btn_up.text = "↑"
	btn_up.hint_tooltip = "Move bone up among siblings"
	btn_up.connect("pressed", self, "_on_move_up")
	toolbar.add_child(btn_up)

	var btn_down = Button.new()
	btn_down.text = "↓"
	btn_down.hint_tooltip = "Move bone down among siblings"
	btn_down.connect("pressed", self, "_on_move_down")
	toolbar.add_child(btn_down)

	# Tree
	_tree = Tree.new()
	_tree.size_flags_vertical = SIZE_EXPAND_FILL
	_tree.allow_reselect = true
	_tree.allow_rmb_select = true
	_tree.connect("item_selected", self, "_on_item_selected")
	_tree.connect("item_edited", self, "_on_item_edited")
	_tree.connect("item_rmb_selected", self, "_on_item_rmb")
	add_child(_tree)


func _populate_children(parent_item: TreeItem, parent_node: Node) -> void:
	for child in parent_node.get_children():
		var ProcBone2D = load("res://addons/proc_anim_2d/nodes/proc_bone_2d.gd")
		if not (child is ProcBone2D):
			continue
		var item = _tree.create_item(parent_item)
		item.set_text(0, child.name)
		item.set_editable(0, true)
		item.set_icon(0, _get_builtin_icon("BoneAttachment"))
		if child.ik_enabled:
			item.set_custom_color(0, Color(0.4, 1.0, 0.6))
		elif child.spring_enabled:
			item.set_custom_color(0, Color(0.4, 0.8, 1.0))
		else:
			item.set_custom_color(0, Color(1.0, 0.85, 0.5))

		_bone_to_item[child] = item
		_item_to_bone[item.get_instance_id()] = child

		_populate_children(item, child)


func _on_item_selected() -> void:
	var item = _tree.get_selected()
	if not item:
		return
	var bone = _item_to_bone.get(item.get_instance_id())
	emit_signal("bone_selected", bone)


func _on_item_edited() -> void:
	var item = _tree.get_selected()
	if not item:
		return
	var bone = _item_to_bone.get(item.get_instance_id())
	if bone:
		emit_signal("bone_rename_requested", bone, item.get_text(0))


func _on_item_rmb(pos: Vector2) -> void:
	var item = _tree.get_item_at_position(pos)
	if not item:
		return
	var menu = PopupMenu.new()
	add_child(menu)
	menu.add_item("Add Child Bone", 0)
	menu.add_item("Delete Bone",    1)
	menu.add_item("Duplicate",      2)
	menu.add_separator()
	menu.add_item("Set as IK Target", 3)
	menu.add_item("Toggle Spring",    4)
	menu.set_as_minsize()
	menu.popup(Rect2(get_global_mouse_position(), Vector2.ZERO))
	menu.connect("id_pressed", self, "_on_rmb_menu_id", [item])


func _on_rmb_menu_id(id: int, item: TreeItem) -> void:
	var bone = _item_to_bone.get(item.get_instance_id())
	if not bone:
		return
	match id:
		0: _add_child_bone(bone)
		1: _delete_bone(bone)
		2: _duplicate_bone(bone)
		3:
			bone.ik_enabled = not bone.ik_enabled
			refresh()
		4:
			bone.spring_enabled = not bone.spring_enabled
			bone.set_process(bone.spring_enabled)
			refresh()


func _on_add_bone() -> void:
	var selected = _get_selected_bone()
	if not _skeleton:
		return
	var ProcBone2D = load("res://addons/proc_anim_2d/nodes/proc_bone_2d.gd")
	var bone = ProcBone2D.new()
	bone.name = _unique_name("bone")
	if selected:
		bone.position = Vector2(selected.bone_length, 0)
		selected.add_child(bone)
	else:
		_skeleton.add_child(bone)
	bone.set_owner(get_tree().get_edited_scene_root() if get_tree() else null)
	refresh()
	emit_signal("bone_selected", bone)
	emit_signal("refresh_requested")


func _on_delete_bone() -> void:
	var bone = _get_selected_bone()
	if bone:
		_delete_bone(bone)


func _on_duplicate_bone() -> void:
	var bone = _get_selected_bone()
	if bone:
		_duplicate_bone(bone)


func _on_move_up() -> void:
	var bone = _get_selected_bone()
	if not bone:
		return
	var parent = bone.get_parent()
	var idx = bone.get_index()
	if idx > 0:
		parent.move_child(bone, idx - 1)
		refresh()


func _on_move_down() -> void:
	var bone = _get_selected_bone()
	if not bone:
		return
	var parent = bone.get_parent()
	var idx = bone.get_index()
	if idx < parent.get_child_count() - 1:
		parent.move_child(bone, idx + 1)
		refresh()


func _add_child_bone(parent_bone: Node) -> void:
	var ProcBone2D = load("res://addons/proc_anim_2d/nodes/proc_bone_2d.gd")
	var bone = ProcBone2D.new()
	bone.name = _unique_name("bone")
	bone.position = Vector2(parent_bone.bone_length, 0)
	parent_bone.add_child(bone)
	if get_tree() and get_tree().get_edited_scene_root():
		bone.set_owner(get_tree().get_edited_scene_root())
	refresh()
	emit_signal("bone_selected", bone)


func _delete_bone(bone: Node) -> void:
	var parent = bone.get_parent()
	parent.remove_child(bone)
	bone.queue_free()
	refresh()
	emit_signal("bone_selected", null)


func _duplicate_bone(bone: Node) -> void:
	var dup = bone.duplicate()
	dup.name = _unique_name(bone.name)
	bone.get_parent().add_child(dup)
	if get_tree() and get_tree().get_edited_scene_root():
		dup.set_owner(get_tree().get_edited_scene_root())
	refresh()
	emit_signal("bone_selected", dup)


func _get_selected_bone() -> Node:
	var item = _tree.get_selected()
	if not item:
		return null
	return _item_to_bone.get(item.get_instance_id())


func _unique_name(base: String) -> String:
	if not _skeleton:
		return base
	var names = {}
	for bone in _skeleton.get_all_bones():
		names[bone.name] = true
	if not names.has(base):
		return base
	var i = 1
	while names.has(base + "_" + str(i)):
		i += 1
	return base + "_" + str(i)


func _get_builtin_icon(_name: String) -> Texture:
	# Return null — tree works fine without icons; avoids Viewport type confusion
	return null
