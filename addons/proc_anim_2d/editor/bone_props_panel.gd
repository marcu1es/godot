tool
extends VBoxContainer

# =====================================================================
#  Bone Properties Panel
#  Shows editable properties for the currently selected ProcBone2D.
# =====================================================================

signal property_changed(bone, prop, value)

var _bone: Node = null

# UI widgets
var _lbl_name:         Label    = null
var _spin_length:      SpinBox  = null
var _color_picker:     ColorPickerButton = null
var _section_transform: VBoxContainer = null
var _spin_pos_x:       SpinBox  = null
var _spin_pos_y:       SpinBox  = null
var _spin_rotation:    SpinBox  = null
var _section_ik:       VBoxContainer = null
var _chk_ik:           CheckButton = null
var _section_spring:   VBoxContainer = null
var _chk_spring:       CheckButton = null
var _spin_stiffness:   SpinBox  = null
var _spin_damping:     SpinBox  = null
var _spin_mass:        SpinBox  = null
var _spin_max_angle:   SpinBox  = null
var _spin_gravity_x:   SpinBox  = null
var _spin_gravity_y:   SpinBox  = null

var _updating: bool = false   # Prevent feedback loops


func _ready() -> void:
	_build_ui()


func set_bone(bone: Node) -> void:
	_bone = bone
	_refresh_from_bone()


func _refresh_from_bone() -> void:
	_updating = true

	var has_bone = (_bone != null)
	visible = true

	if _lbl_name:
		_lbl_name.text = _bone.name if has_bone else "(no bone selected)"

	if has_bone:
		if _spin_length:    _spin_length.value    = _bone.bone_length
		if _color_picker:   _color_picker.color   = _bone.bone_color
		if _spin_pos_x:     _spin_pos_x.value     = _bone.position.x
		if _spin_pos_y:     _spin_pos_y.value     = _bone.position.y
		if _spin_rotation:  _spin_rotation.value  = rad2deg(_bone.rotation)
		if _chk_ik:         _chk_ik.pressed       = _bone.ik_enabled
		if _section_ik:     _section_ik.visible   = true
		if _chk_spring:     _chk_spring.pressed   = _bone.spring_enabled
		if _section_spring: _section_spring.visible = true
		if _spin_stiffness: _spin_stiffness.value  = _bone.spring_stiffness
		if _spin_damping:   _spin_damping.value    = _bone.spring_damping
		if _spin_mass:      _spin_mass.value       = _bone.spring_mass
		if _spin_max_angle: _spin_max_angle.value  = _bone.spring_max_angle
		if _spin_gravity_x: _spin_gravity_x.value  = _bone.spring_gravity.x
		if _spin_gravity_y: _spin_gravity_y.value  = _bone.spring_gravity.y
	else:
		if _section_ik:     _section_ik.visible   = false
		if _section_spring: _section_spring.visible = false

	_updating = false


func _build_ui() -> void:
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	# Header
	_lbl_name = Label.new()
	_lbl_name.text = "(no bone selected)"
	var header_style = StyleBoxFlat.new()
	header_style.bg_color = Color(0.12, 0.12, 0.18)
	header_style.content_margin_left = 6
	header_style.content_margin_top  = 4
	header_style.content_margin_bottom = 4
	_lbl_name.add_stylebox_override("normal", header_style)
	vbox.add_child(_lbl_name)

	# ---- Shape section ----
	vbox.add_child(_section_label("Shape"))

	var row_len = _row("Length")
	_spin_length = _spinbox(1, 2000, 1)
	_spin_length.value = 50
	_spin_length.connect("value_changed", self, "_on_length_changed")
	row_len.add_child(_spin_length)
	vbox.add_child(row_len)

	var row_color = _row("Color")
	_color_picker = ColorPickerButton.new()
	_color_picker.color = Color(1.0, 0.75, 0.2)
	_color_picker.set_custom_minimum_size(Vector2(60, 22))
	_color_picker.connect("color_changed", self, "_on_color_changed")
	row_color.add_child(_color_picker)
	vbox.add_child(row_color)

	# ---- Transform section ----
	vbox.add_child(_section_label("Transform"))
	_section_transform = VBoxContainer.new()
	vbox.add_child(_section_transform)

	var row_px = _row("Pos X")
	_spin_pos_x = _spinbox(-9999, 9999, 0.5)
	_spin_pos_x.connect("value_changed", self, "_on_pos_x_changed")
	row_px.add_child(_spin_pos_x)
	_section_transform.add_child(row_px)

	var row_py = _row("Pos Y")
	_spin_pos_y = _spinbox(-9999, 9999, 0.5)
	_spin_pos_y.connect("value_changed", self, "_on_pos_y_changed")
	row_py.add_child(_spin_pos_y)
	_section_transform.add_child(row_py)

	var row_rot = _row("Rotation°")
	_spin_rotation = _spinbox(-360, 360, 0.5)
	_spin_rotation.connect("value_changed", self, "_on_rotation_changed")
	row_rot.add_child(_spin_rotation)
	_section_transform.add_child(row_rot)

	# ---- IK section ----
	vbox.add_child(_section_label("Inverse Kinematics"))
	_section_ik = VBoxContainer.new()
	_section_ik.visible = false
	vbox.add_child(_section_ik)

	var row_ik = _row("IK Tip")
	_chk_ik = CheckButton.new()
	_chk_ik.text = "Enabled"
	_chk_ik.connect("toggled", self, "_on_ik_toggled")
	row_ik.add_child(_chk_ik)
	_section_ik.add_child(row_ik)

	var btn_ik_solve = Button.new()
	btn_ik_solve.text = "Solve IK Chain"
	btn_ik_solve.hint_tooltip = "Run IK from this bone's tip to a target position"
	btn_ik_solve.connect("pressed", self, "_on_ik_solve")
	_section_ik.add_child(btn_ik_solve)

	# ---- Spring section ----
	vbox.add_child(_section_label("Spring Dynamics"))
	_section_spring = VBoxContainer.new()
	_section_spring.visible = false
	vbox.add_child(_section_spring)

	var row_sp = _row("Spring")
	_chk_spring = CheckButton.new()
	_chk_spring.text = "Enabled"
	_chk_spring.connect("toggled", self, "_on_spring_toggled")
	row_sp.add_child(_chk_spring)
	_section_spring.add_child(row_sp)

	var row_stiff = _row("Stiffness")
	_spin_stiffness = _spinbox(0, 2000, 1)
	_spin_stiffness.value = 200
	_spin_stiffness.connect("value_changed", self, "_on_stiffness_changed")
	row_stiff.add_child(_spin_stiffness)
	_section_spring.add_child(row_stiff)

	var row_damp = _row("Damping")
	_spin_damping = _spinbox(0, 500, 0.5)
	_spin_damping.value = 15
	_spin_damping.connect("value_changed", self, "_on_damping_changed")
	row_damp.add_child(_spin_damping)
	_section_spring.add_child(row_damp)

	var row_mass = _row("Mass")
	_spin_mass = _spinbox(0.01, 100, 0.01)
	_spin_mass.value = 1.0
	_spin_mass.connect("value_changed", self, "_on_mass_changed")
	row_mass.add_child(_spin_mass)
	_section_spring.add_child(row_mass)

	var row_maxang = _row("Max Angle°")
	_spin_max_angle = _spinbox(0, 180, 1)
	_spin_max_angle.value = 45
	_spin_max_angle.connect("value_changed", self, "_on_max_angle_changed")
	row_maxang.add_child(_spin_max_angle)
	_section_spring.add_child(row_maxang)

	var row_gx = _row("Gravity X")
	_spin_gravity_x = _spinbox(-2000, 2000, 1)
	_spin_gravity_x.value = 0
	_spin_gravity_x.connect("value_changed", self, "_on_gravity_x_changed")
	row_gx.add_child(_spin_gravity_x)
	_section_spring.add_child(row_gx)

	var row_gy = _row("Gravity Y")
	_spin_gravity_y = _spinbox(-2000, 2000, 1)
	_spin_gravity_y.value = 200
	_spin_gravity_y.connect("value_changed", self, "_on_gravity_y_changed")
	row_gy.add_child(_spin_gravity_y)
	_section_spring.add_child(row_gy)

	var btn_reset_spring = Button.new()
	btn_reset_spring.text = "Reset Spring State"
	btn_reset_spring.connect("pressed", self, "_on_reset_spring")
	_section_spring.add_child(btn_reset_spring)


# =====================================================================
#  Signal Handlers
# =====================================================================

func _on_length_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("bone_length", val)

func _on_color_changed(color: Color) -> void:
	if _updating or not _bone: return
	_emit("bone_color", color)

func _on_pos_x_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("position", Vector2(val, _bone.position.y))

func _on_pos_y_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("position", Vector2(_bone.position.x, val))

func _on_rotation_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("rotation", deg2rad(val))

func _on_ik_toggled(pressed: bool) -> void:
	if _updating or not _bone: return
	_emit("ik_enabled", pressed)

func _on_spring_toggled(pressed: bool) -> void:
	if _updating or not _bone: return
	_emit("spring_enabled", pressed)
	_bone.set_process(pressed)

func _on_stiffness_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("spring_stiffness", val)

func _on_damping_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("spring_damping", val)

func _on_mass_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("spring_mass", val)

func _on_max_angle_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("spring_max_angle", val)

func _on_gravity_x_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("spring_gravity", Vector2(val, _bone.spring_gravity.y))

func _on_gravity_y_changed(val: float) -> void:
	if _updating or not _bone: return
	_emit("spring_gravity", Vector2(_bone.spring_gravity.x, val))

func _on_ik_solve() -> void:
	if not _bone: return
	# Walk up to find skeleton and trigger IK solve toward mouse (placeholder)
	var parent = _bone.get_parent()
	while parent:
		if parent.has_method("solve_ik"):
			parent.solve_ik(_bone, _bone.get_bone_tip_global() + Vector2(50, 0))
			break
		parent = parent.get_parent()

func _on_reset_spring() -> void:
	if not _bone: return
	_bone._spring_velocity = 0.0
	_bone._spring_angle_offset = 0.0
	_bone._spring_pos_velocity = Vector2.ZERO
	_bone._spring_pos_offset   = Vector2.ZERO


func _emit(prop: String, value) -> void:
	emit_signal("property_changed", _bone, prop, value)


# =====================================================================
#  Helpers
# =====================================================================

func _section_label(text: String) -> Label:
	var lbl = Label.new()
	lbl.text = "  " + text
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.16, 0.22)
	style.content_margin_left   = 4
	style.content_margin_top    = 3
	style.content_margin_bottom = 3
	lbl.add_stylebox_override("normal", style)
	lbl.add_color_override("font_color", Color(0.7, 0.85, 1.0))
	return lbl


func _row(label_text: String) -> HBoxContainer:
	var hbox = HBoxContainer.new()
	var lbl = Label.new()
	lbl.text = label_text
	lbl.set_custom_minimum_size(Vector2(70, 0))
	lbl.size_flags_horizontal = SIZE_SHRINK_CENTER
	hbox.add_child(lbl)
	return hbox


func _spinbox(min_v: float, max_v: float, step: float = 1.0) -> SpinBox:
	var sb = SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max_v
	sb.step = step
	sb.size_flags_horizontal = SIZE_EXPAND_FILL
	return sb
