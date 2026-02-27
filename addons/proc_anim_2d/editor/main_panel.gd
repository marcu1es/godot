tool
extends Control

# =====================================================================
#  Proc Anim 2D — Main Editor Panel
#  Layout:
#   [Toolbar row]
#   [Bone Tree | Timeline | Bone Properties]
# =====================================================================

const BoneTreePanel   = preload("res://addons/proc_anim_2d/editor/bone_tree_panel.gd")
const TimelineEditor  = preload("res://addons/proc_anim_2d/editor/timeline_editor.gd")
const BonePropsPanel  = preload("res://addons/proc_anim_2d/editor/bone_props_panel.gd")

var _plugin: EditorPlugin = null
var _skeleton: Node = null
var _selected_bone: Node = null

# Sub-panels
var _bone_tree: Control  = null
var _timeline:  Control  = null
var _bone_props: Control = null

# Toolbar widgets
var _btn_select: Button     = null
var _btn_add_bone: Button   = null
var _btn_pose: Button       = null
var _btn_ik: Button         = null
var _btn_play: Button       = null
var _btn_pause: Button      = null
var _btn_stop: Button       = null
var _btn_loop: Button       = null
var _btn_add_keyframe: Button = null
var _btn_del_keyframe: Button = null
var _spin_fps: SpinBox      = null
var _spin_dur: SpinBox      = null
var _lbl_frame: Label       = null
var _clip_menu: OptionButton = null
var _btn_new_clip: Button   = null
var _btn_del_clip: Button   = null
var _btn_export_anim: Button = null
var _btn_new_skeleton: Button = null


func _ready() -> void:
	set_custom_minimum_size(Vector2(0, 260))
	_build_ui()


func set_plugin(plugin: EditorPlugin) -> void:
	_plugin = plugin


func set_skeleton(skeleton: Node) -> void:
	_skeleton = skeleton
	_refresh_clip_menu()
	if _bone_tree:
		_bone_tree.set_skeleton(skeleton)
	if _timeline:
		_timeline.set_skeleton(skeleton)
	if _bone_props:
		_bone_props.set_bone(null)
	_update_toolbar_state()


func set_selected_bone(bone: Node) -> void:
	_selected_bone = bone
	if _bone_tree:
		_bone_tree.select_bone(bone)
	if _bone_props:
		_bone_props.set_bone(bone)


func refresh_bone_tree() -> void:
	if _bone_tree:
		_bone_tree.refresh()


# =====================================================================
#  UI Construction
# =====================================================================

func _build_ui() -> void:
	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	add_child(vbox)

	vbox.add_child(_build_toolbar())

	var separator = HSeparator.new()
	vbox.add_child(separator)

	var content = HBoxContainer.new()
	content.size_flags_vertical = SIZE_EXPAND_FILL
	vbox.add_child(content)

	# ---- Left: Bone tree ----
	_bone_tree = BoneTreePanel.new()
	_bone_tree.set_custom_minimum_size(Vector2(180, 0))
	_bone_tree.size_flags_vertical = SIZE_EXPAND_FILL
	_bone_tree.connect("bone_selected", self, "_on_bone_selected")
	_bone_tree.connect("bone_rename_requested", self, "_on_bone_rename_requested")
	_bone_tree.connect("refresh_requested", self, "_on_refresh_requested")
	content.add_child(_bone_tree)

	content.add_child(VSeparator.new())

	# ---- Center: Timeline ----
	_timeline = TimelineEditor.new()
	_timeline.size_flags_horizontal = SIZE_EXPAND_FILL
	_timeline.size_flags_vertical   = SIZE_EXPAND_FILL
	_timeline.connect("frame_selected", self, "_on_frame_selected")
	_timeline.connect("keyframe_added",   self, "_on_keyframe_added")
	_timeline.connect("keyframe_deleted", self, "_on_keyframe_deleted")
	content.add_child(_timeline)

	content.add_child(VSeparator.new())

	# ---- Right: Bone properties ----
	_bone_props = BonePropsPanel.new()
	_bone_props.set_custom_minimum_size(Vector2(180, 0))
	_bone_props.size_flags_vertical = SIZE_EXPAND_FILL
	_bone_props.connect("property_changed", self, "_on_bone_property_changed")
	content.add_child(_bone_props)


func _build_toolbar() -> Control:
	var hbox = HBoxContainer.new()
	hbox.add_constant_override("separation", 4)

	# ---- Skeleton controls ----
	_btn_new_skeleton = _icon_btn("New Skeleton", "", Color(0.3, 0.8, 0.4))
	_btn_new_skeleton.connect("pressed", self, "_on_new_skeleton")
	hbox.add_child(_btn_new_skeleton)

	hbox.add_child(VSeparator.new())

	# ---- Tool buttons (mutually exclusive) ----
	var tool_group = ButtonGroup.new()

	_btn_select = _toggle_btn("Select [S]", tool_group)
	_btn_select.pressed = true
	_btn_select.connect("pressed", self, "_on_tool_select")
	hbox.add_child(_btn_select)

	_btn_add_bone = _toggle_btn("Add Bone [B]", tool_group)
	_btn_add_bone.connect("pressed", self, "_on_tool_add_bone")
	hbox.add_child(_btn_add_bone)

	_btn_pose = _toggle_btn("Pose [P]", tool_group)
	_btn_pose.connect("pressed", self, "_on_tool_pose")
	hbox.add_child(_btn_pose)

	_btn_ik = _toggle_btn("IK [I]", tool_group)
	_btn_ik.connect("pressed", self, "_on_tool_ik")
	hbox.add_child(_btn_ik)

	hbox.add_child(VSeparator.new())

	# ---- Animation clip selector ----
	var clip_label = Label.new()
	clip_label.text = "Clip:"
	hbox.add_child(clip_label)

	_clip_menu = OptionButton.new()
	_clip_menu.set_custom_minimum_size(Vector2(100, 0))
	_clip_menu.connect("item_selected", self, "_on_clip_selected")
	hbox.add_child(_clip_menu)

	_btn_new_clip = Button.new()
	_btn_new_clip.text = "+"
	_btn_new_clip.hint_tooltip = "New animation clip"
	_btn_new_clip.connect("pressed", self, "_on_new_clip")
	hbox.add_child(_btn_new_clip)

	_btn_del_clip = Button.new()
	_btn_del_clip.text = "-"
	_btn_del_clip.hint_tooltip = "Delete current clip"
	_btn_del_clip.connect("pressed", self, "_on_delete_clip")
	hbox.add_child(_btn_del_clip)

	hbox.add_child(VSeparator.new())

	# ---- Playback controls ----
	_btn_play = Button.new()
	_btn_play.text = "▶"
	_btn_play.hint_tooltip = "Play"
	_btn_play.connect("pressed", self, "_on_play")
	hbox.add_child(_btn_play)

	_btn_pause = Button.new()
	_btn_pause.text = "⏸"
	_btn_pause.hint_tooltip = "Pause"
	_btn_pause.connect("pressed", self, "_on_pause")
	hbox.add_child(_btn_pause)

	_btn_stop = Button.new()
	_btn_stop.text = "⏹"
	_btn_stop.hint_tooltip = "Stop"
	_btn_stop.connect("pressed", self, "_on_stop")
	hbox.add_child(_btn_stop)

	_btn_loop = Button.new()
	_btn_loop.text = "↺"
	_btn_loop.hint_tooltip = "Toggle loop"
	_btn_loop.toggle_mode = true
	_btn_loop.pressed = true
	hbox.add_child(_btn_loop)

	hbox.add_child(VSeparator.new())

	# ---- Keyframe controls ----
	_btn_add_keyframe = Button.new()
	_btn_add_keyframe.text = "⬦ Key"
	_btn_add_keyframe.hint_tooltip = "Insert keyframe for selected bone at current frame"
	_btn_add_keyframe.connect("pressed", self, "_on_add_keyframe")
	hbox.add_child(_btn_add_keyframe)

	_btn_del_keyframe = Button.new()
	_btn_del_keyframe.text = "✖ Key"
	_btn_del_keyframe.hint_tooltip = "Delete keyframe for selected bone at current frame"
	_btn_del_keyframe.connect("pressed", self, "_on_delete_keyframe")
	hbox.add_child(_btn_del_keyframe)

	hbox.add_child(VSeparator.new())

	# ---- FPS / Duration ----
	var fps_label = Label.new()
	fps_label.text = "FPS:"
	hbox.add_child(fps_label)

	_spin_fps = SpinBox.new()
	_spin_fps.set_custom_minimum_size(Vector2(56, 0))
	_spin_fps.min_value = 1
	_spin_fps.max_value = 120
	_spin_fps.value = 24
	_spin_fps.connect("value_changed", self, "_on_fps_changed")
	hbox.add_child(_spin_fps)

	var dur_label = Label.new()
	dur_label.text = " Frames:"
	hbox.add_child(dur_label)

	_spin_dur = SpinBox.new()
	_spin_dur.set_custom_minimum_size(Vector2(64, 0))
	_spin_dur.min_value = 1
	_spin_dur.max_value = 9999
	_spin_dur.value = 48
	_spin_dur.connect("value_changed", self, "_on_duration_changed")
	hbox.add_child(_spin_dur)

	hbox.add_child(VSeparator.new())

	# ---- Current frame label ----
	var frame_label = Label.new()
	frame_label.text = "Frame:"
	hbox.add_child(frame_label)

	_lbl_frame = Label.new()
	_lbl_frame.text = "0"
	_lbl_frame.set_custom_minimum_size(Vector2(40, 0))
	hbox.add_child(_lbl_frame)

	hbox.add_child(VSeparator.new())

	# ---- Export ----
	_btn_export_anim = Button.new()
	_btn_export_anim.text = "Export → AnimationPlayer"
	_btn_export_anim.hint_tooltip = "Export current clip to an AnimationPlayer node"
	_btn_export_anim.connect("pressed", self, "_on_export_anim")
	hbox.add_child(_btn_export_anim)

	return hbox


# =====================================================================
#  Signal handlers
# =====================================================================

func _on_new_skeleton() -> void:
	if not _plugin:
		return
	var scene_root = _plugin.get_editor_interface().get_edited_scene_root()
	if not scene_root:
		return
	var ProcSkeleton2D = load("res://addons/proc_anim_2d/nodes/proc_skeleton_2d.gd")
	var skel = ProcSkeleton2D.new()
	skel.name = "ProcSkeleton2D"
	var undo = _plugin.get_undo_redo()
	undo.create_action("Add ProcSkeleton2D")
	undo.add_do_method(scene_root, "add_child", skel)
	undo.add_do_method(skel, "set_owner", scene_root)
	undo.add_undo_method(scene_root, "remove_child", skel)
	undo.commit_action()
	set_skeleton(skel)


func _on_tool_select() -> void:
	if _plugin:
		_plugin.set_tool_mode(0)


func _on_tool_add_bone() -> void:
	if _plugin:
		_plugin.set_tool_mode(1)


func _on_tool_pose() -> void:
	if _plugin:
		_plugin.set_tool_mode(2)


func _on_tool_ik() -> void:
	if _plugin:
		_plugin.set_tool_mode(3)


func _on_play() -> void:
	if _skeleton and _skeleton.has_method("play"):
		_skeleton.play(_btn_loop.pressed)
		_skeleton.connect("frame_changed", self, "_on_skeleton_frame_changed")


func _on_pause() -> void:
	if _skeleton and _skeleton.has_method("pause"):
		_skeleton.pause()


func _on_stop() -> void:
	if _skeleton and _skeleton.has_method("stop"):
		_skeleton.stop()
		_lbl_frame.text = "0"
		if _timeline:
			_timeline.set_current_frame(0)


func _on_add_keyframe() -> void:
	if not _skeleton:
		return
	var frame = _timeline.get_current_frame() if _timeline else 0
	if _selected_bone:
		var clip = _skeleton.get_current_clip()
		if clip:
			clip.set_keyframe(_selected_bone.name, frame, "position", _selected_bone.position)
			clip.set_keyframe(_selected_bone.name, frame, "rotation", _selected_bone.rotation)
			clip.set_keyframe(_selected_bone.name, frame, "scale",    _selected_bone.scale)
			if _timeline:
				_timeline.refresh()
	else:
		# Keyframe all bones
		if _skeleton.has_method("set_pose_keyframe"):
			_skeleton.set_pose_keyframe(frame)
			if _timeline:
				_timeline.refresh()


func _on_delete_keyframe() -> void:
	if not _skeleton or not _selected_bone:
		return
	var frame = _timeline.get_current_frame() if _timeline else 0
	var clip = _skeleton.get_current_clip()
	if clip:
		for prop in ["position", "rotation", "scale"]:
			clip.delete_keyframe(_selected_bone.name, frame, prop)
		if _timeline:
			_timeline.refresh()


func _on_frame_selected(frame: int) -> void:
	_lbl_frame.text = str(frame)
	if _skeleton and _skeleton.has_method("seek"):
		_skeleton.seek(frame)


func _on_keyframe_added(bone_name: String, frame: int, prop: String) -> void:
	pass


func _on_keyframe_deleted(bone_name: String, frame: int, prop: String) -> void:
	pass


func _on_bone_selected(bone: Node) -> void:
	_selected_bone = bone
	if _plugin:
		_plugin.get_editor_interface().get_selection().clear()
		if bone:
			_plugin.get_editor_interface().get_selection().add_node(bone)
	if _bone_props:
		_bone_props.set_bone(bone)
	if _plugin:
		_plugin.update_overlays()


func _on_bone_rename_requested(bone: Node, new_name: String) -> void:
	if bone:
		bone.name = new_name
		if _timeline:
			_timeline.refresh()


func _on_refresh_requested() -> void:
	if _timeline:
		_timeline.refresh()


func _on_bone_property_changed(bone: Node, prop: String, value) -> void:
	if bone:
		bone.set(prop, value)
	if _plugin:
		_plugin.update_overlays()


func _on_skeleton_frame_changed(frame: int) -> void:
	_lbl_frame.text = str(frame)
	if _timeline:
		_timeline.set_current_frame(frame)


func _on_fps_changed(val: float) -> void:
	if _skeleton:
		var clip = _skeleton.get_current_clip()
		if clip:
			clip.fps = int(val)


func _on_duration_changed(val: float) -> void:
	if _skeleton:
		var clip = _skeleton.get_current_clip()
		if clip:
			clip.duration_frames = int(val)
		if _timeline:
			_timeline.set_duration(int(val))


func _on_clip_selected(index: int) -> void:
	if _skeleton:
		_skeleton.current_clip_index = index
		var clip = _skeleton.get_current_clip()
		if clip:
			_spin_fps.value = clip.fps
			_spin_dur.value = clip.duration_frames
		if _timeline:
			_timeline.set_skeleton(_skeleton)


func _on_new_clip() -> void:
	if not _skeleton:
		return
	var clip = _skeleton.add_clip("Clip_" + str(_skeleton.clips.size()))
	_skeleton.current_clip_index = _skeleton.clips.size() - 1
	_refresh_clip_menu()
	if _timeline:
		_timeline.set_skeleton(_skeleton)


func _on_delete_clip() -> void:
	if not _skeleton or _skeleton.clips.size() == 0:
		return
	_skeleton.remove_clip(_skeleton.current_clip_index)
	_refresh_clip_menu()
	if _timeline:
		_timeline.set_skeleton(_skeleton)


func _on_export_anim() -> void:
	if not _skeleton:
		return
	var clip = _skeleton.get_current_clip()
	if not clip:
		return

	# Find or create AnimationPlayer in scene
	var scene_root = _plugin.get_editor_interface().get_edited_scene_root()
	var anim_player = _find_animation_player(scene_root)
	if not anim_player:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		scene_root.add_child(anim_player)
		anim_player.set_owner(scene_root)

	var anim = clip.to_godot_animation(_skeleton)
	anim_player.add_animation(clip.clip_name, anim)
	print("[ProcAnim2D] Exported clip '%s' to AnimationPlayer." % clip.clip_name)


func _find_animation_player(node: Node) -> Node:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var r = _find_animation_player(child)
		if r:
			return r
	return null


func _refresh_clip_menu() -> void:
	if not _clip_menu:
		return
	_clip_menu.clear()
	if not _skeleton:
		return
	for i in range(_skeleton.clips.size()):
		_clip_menu.add_item(_skeleton.clips[i].clip_name)
	if _skeleton.clips.size() > 0:
		_clip_menu.select(_skeleton.current_clip_index)
		var clip = _skeleton.get_current_clip()
		if clip:
			_spin_fps.value  = clip.fps
			_spin_dur.value  = clip.duration_frames


func _update_toolbar_state() -> void:
	var has_skel = (_skeleton != null)
	var has_clip = has_skel and _skeleton.clips.size() > 0
	if _btn_play:        _btn_play.disabled        = not has_clip
	if _btn_pause:       _btn_pause.disabled       = not has_clip
	if _btn_stop:        _btn_stop.disabled        = not has_clip
	if _btn_add_keyframe: _btn_add_keyframe.disabled = not has_clip
	if _btn_del_keyframe: _btn_del_keyframe.disabled = not has_clip
	if _btn_new_clip:    _btn_new_clip.disabled    = not has_skel
	if _btn_del_clip:    _btn_del_clip.disabled    = not has_clip
	if _btn_export_anim: _btn_export_anim.disabled = not has_clip
	if _btn_add_bone:    _btn_add_bone.disabled    = not has_skel


# =====================================================================
#  Helpers
# =====================================================================

func _icon_btn(text: String, _icon_name: String, _color: Color = Color.white) -> Button:
	var btn = Button.new()
	btn.text = text
	return btn


func _toggle_btn(text: String, group: ButtonGroup) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.toggle_mode = true
	btn.group = group
	return btn
