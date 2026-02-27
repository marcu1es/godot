tool
extends Control

# =====================================================================
#  Timeline Editor
#  Draws a scrollable keyframe timeline.
#  Layout:
#   [track labels | frame ruler + keyframe diamonds | scrollbar]
# =====================================================================

signal frame_selected(frame)
signal keyframe_added(bone_name, frame, prop)
signal keyframe_deleted(bone_name, frame, prop)

const TRACK_HEIGHT:    float = 20.0
const LABEL_WIDTH:     float = 140.0
const HEADER_HEIGHT:   float = 24.0
const FRAME_WIDTH:     float = 14.0   # pixels per frame at zoom=1
const KF_SIZE:         float = 6.0    # half-size of keyframe diamond

var _skeleton: Node = null
var _current_frame: int = 0
var _duration: int = 48
var _scroll_x: float = 0.0
var _zoom: float = 1.0
var _dragging_scrubber: bool = false

# Track layout: [{bone_name, prop, track_idx}]
var _tracks: Array = []

# Colors
var _col_bg          = Color(0.18, 0.18, 0.18)
var _col_header      = Color(0.12, 0.12, 0.12)
var _col_label_bg    = Color(0.14, 0.14, 0.14)
var _col_row_even    = Color(0.20, 0.20, 0.20)
var _col_row_odd     = Color(0.22, 0.22, 0.22)
var _col_ruler       = Color(0.85, 0.85, 0.85)
var _col_ruler_tick  = Color(0.5, 0.5, 0.5)
var _col_kf_normal   = Color(0.9, 0.75, 0.2)
var _col_kf_sel      = Color(1.0, 0.4, 0.4)
var _col_scrubber    = Color(1.0, 0.3, 0.3, 0.9)
var _col_gridline    = Color(0.3, 0.3, 0.3, 0.5)

var _selected_kf: Dictionary = {}  # {bone_name, prop, frame}

func _ready() -> void:
	set_custom_minimum_size(Vector2(300, 120))
	connect("gui_input", self, "_on_gui_input")
	set_clip_contents(true)

	_add_scroll_controls()


func _add_scroll_controls() -> void:
	var hscroll = HScrollBar.new()
	hscroll.set_anchors_and_margins_preset(Control.PRESET_BOTTOM_WIDE)
	hscroll.margin_top = -16
	hscroll.connect("value_changed", self, "_on_hscroll")
	add_child(hscroll)
	_hscroll = hscroll

	var zoom_hbox = HBoxContainer.new()
	zoom_hbox.set_anchor(MARGIN_RIGHT, 0)
	zoom_hbox.set_anchor(MARGIN_TOP,   0)
	zoom_hbox.rect_position = Vector2(4, 2)
	add_child(zoom_hbox)

	var zoom_out = Button.new()
	zoom_out.text = "−"
	zoom_out.set_custom_minimum_size(Vector2(22, 18))
	zoom_out.connect("pressed", self, "_on_zoom_out")
	zoom_hbox.add_child(zoom_out)

	var zoom_in = Button.new()
	zoom_in.text = "+"
	zoom_in.set_custom_minimum_size(Vector2(22, 18))
	zoom_in.connect("pressed", self, "_on_zoom_in")
	zoom_hbox.add_child(zoom_in)


var _hscroll: HScrollBar = null


func set_skeleton(skeleton: Node) -> void:
	_skeleton = skeleton
	_rebuild_tracks()
	update()


func set_current_frame(frame: int) -> void:
	_current_frame = frame
	update()


func get_current_frame() -> int:
	return _current_frame


func set_duration(frames: int) -> void:
	_duration = frames
	_update_hscroll()
	update()


func refresh() -> void:
	_rebuild_tracks()
	update()


# =====================================================================
#  Track building
# =====================================================================

func _rebuild_tracks() -> void:
	_tracks.clear()
	if not _skeleton:
		return
	var clip = _skeleton.get_current_clip()
	if not clip:
		return

	# Always show all bones in the skeleton
	var all_bones = _skeleton.get_all_bones()
	var bone_set = {}
	for bone in all_bones:
		bone_set[bone.name] = true

	# Add bones that have keyframes first
	var seen = {}
	for bone_name in clip.get_bone_names():
		if not seen.has(bone_name):
			seen[bone_name] = true
		for prop in clip.get_bone_properties(bone_name):
			_tracks.append({
				"bone_name": bone_name,
				"prop": prop,
				"header": false
			})

	# Bones with no keyframes yet get a "header" row
	for bone in all_bones:
		if not seen.has(bone.name):
			_tracks.append({
				"bone_name": bone.name,
				"prop": "",
				"header": true
			})

	_duration = _skeleton.get_current_clip().duration_frames if _skeleton.get_current_clip() else _duration
	_update_hscroll()


func _update_hscroll() -> void:
	if not _hscroll:
		return
	var total_w = _duration * _frame_w() + LABEL_WIDTH
	var visible_w = rect_size.x
	_hscroll.max_value = max(0, total_w - visible_w)
	_hscroll.page = visible_w


# =====================================================================
#  Drawing
# =====================================================================

func _draw() -> void:
	var r = Rect2(Vector2.ZERO, rect_size)
	draw_rect(r, _col_bg)

	if _tracks.size() == 0:
		draw_string(get_font("font", "Label"),
			Vector2(LABEL_WIDTH + 10, rect_size.y / 2),
			"Select a ProcSkeleton2D or add animation clips to begin.",
			Color(0.5, 0.5, 0.5))
		_draw_scrubber()
		return

	_draw_header()
	_draw_tracks()
	_draw_scrubber()
	_draw_gridlines()


func _frame_w() -> float:
	return FRAME_WIDTH * _zoom


func _frame_to_x(frame: int) -> float:
	return LABEL_WIDTH + float(frame) * _frame_w() - _scroll_x


func _x_to_frame(x: float) -> int:
	return int((x - LABEL_WIDTH + _scroll_x) / _frame_w())


func _draw_header() -> void:
	# Label area header
	draw_rect(Rect2(0, 0, LABEL_WIDTH, HEADER_HEIGHT), _col_header)
	draw_string(get_font("font", "Label"), Vector2(6, HEADER_HEIGHT - 6), "Bone / Property", Color(0.7, 0.7, 0.7))

	# Ruler background
	draw_rect(Rect2(LABEL_WIDTH, 0, rect_size.x - LABEL_WIDTH, HEADER_HEIGHT), _col_header)

	# Frame numbers and ticks
	var fw = _frame_w()
	var step = 1
	if fw < 5:   step = 10
	elif fw < 10: step = 5

	var frame_start = max(0, int(_scroll_x / fw))
	var frame_end   = min(_duration, frame_start + int(rect_size.x / fw) + 2)

	for f in range(frame_start, frame_end + 1):
		var x = _frame_to_x(f)
		if x < LABEL_WIDTH or x > rect_size.x:
			continue
		if f % step == 0:
			draw_line(Vector2(x, HEADER_HEIGHT - 8), Vector2(x, HEADER_HEIGHT), _col_ruler_tick, 1.0)
			draw_string(get_font("font", "Label"), Vector2(x + 2, HEADER_HEIGHT - 9), str(f), _col_ruler)
		else:
			draw_line(Vector2(x, HEADER_HEIGHT - 4), Vector2(x, HEADER_HEIGHT), _col_ruler_tick, 1.0)


func _draw_tracks() -> void:
	if not _skeleton:
		return
	var clip = _skeleton.get_current_clip()

	for i in range(_tracks.size()):
		var track = _tracks[i]
		var y = HEADER_HEIGHT + i * TRACK_HEIGHT
		if y > rect_size.y:
			break

		# Row background
		var row_col = _col_row_even if i % 2 == 0 else _col_row_odd
		draw_rect(Rect2(0, y, rect_size.x, TRACK_HEIGHT), row_col)

		# Label
		draw_rect(Rect2(0, y, LABEL_WIDTH, TRACK_HEIGHT), _col_label_bg)
		var label_text = track["bone_name"] if track["header"] else ("  " + track["prop"])
		var label_col = Color(0.9, 0.7, 0.3) if track["header"] else Color(0.75, 0.85, 1.0)
		draw_string(get_font("font", "Label"), Vector2(6, y + TRACK_HEIGHT - 5), label_text, label_col)

		# Keyframes
		if not track["header"] and clip:
			var kf_frames = clip.get_keyframe_frames(track["bone_name"], track["prop"])
			for f in kf_frames:
				var kx = _frame_to_x(f)
				if kx < LABEL_WIDTH or kx > rect_size.x:
					continue
				var ky = y + TRACK_HEIGHT / 2.0
				var is_sel = (
					_selected_kf.get("bone_name") == track["bone_name"]
					and _selected_kf.get("prop") == track["prop"]
					and _selected_kf.get("frame") == f
				)
				_draw_diamond(kx, ky, KF_SIZE, _col_kf_sel if is_sel else _col_kf_normal)


func _draw_diamond(cx: float, cy: float, size: float, color: Color) -> void:
	var pts = PoolVector2Array([
		Vector2(cx,        cy - size),
		Vector2(cx + size, cy       ),
		Vector2(cx,        cy + size),
		Vector2(cx - size, cy       ),
	])
	draw_colored_polygon(pts, color)
	draw_polyline(PoolVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.6), 1.0)


func _draw_scrubber() -> void:
	var x = _frame_to_x(_current_frame)
	if x < LABEL_WIDTH or x > rect_size.x:
		return
	draw_line(Vector2(x, 0), Vector2(x, rect_size.y - 16), _col_scrubber, 2.0)
	# Triangle handle at top
	var pts = PoolVector2Array([
		Vector2(x - 6, 0),
		Vector2(x + 6, 0),
		Vector2(x,     10),
	])
	draw_colored_polygon(pts, _col_scrubber)


func _draw_gridlines() -> void:
	var fw = _frame_w()
	var step = 1
	if fw < 5:   step = 10
	elif fw < 10: step = 5

	var frame_start = max(0, int(_scroll_x / fw))
	var frame_end   = min(_duration, frame_start + int(rect_size.x / fw) + 2)
	for f in range(frame_start, frame_end + 1):
		if f % step != 0:
			continue
		var x = _frame_to_x(f)
		if x < LABEL_WIDTH:
			continue
		draw_line(Vector2(x, HEADER_HEIGHT), Vector2(x, rect_size.y - 16), _col_gridline, 1.0)


# =====================================================================
#  Input
# =====================================================================

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == BUTTON_WHEEL_UP:
		_scroll_x = max(0, _scroll_x - _frame_w() * 3)
		update()
		return
	if event.button_index == BUTTON_WHEEL_DOWN:
		_scroll_x += _frame_w() * 3
		update()
		return

	if event.button_index == BUTTON_LEFT:
		if event.pressed:
			if event.position.y < HEADER_HEIGHT:
				# Click on ruler → move scrubber
				_dragging_scrubber = true
				_set_frame_from_pos(event.position.x)
				return

			# Check if clicking a keyframe
			var kf = _keyframe_at(event.position)
			if kf:
				if event.doubleclick:
					# Delete keyframe
					_delete_kf(kf)
				else:
					_selected_kf = kf
					update()
				return

			# Click in track area — move scrubber
			_dragging_scrubber = true
			_set_frame_from_pos(event.position.x)
		else:
			_dragging_scrubber = false

	if event.button_index == BUTTON_RIGHT and event.pressed:
		var kf = _keyframe_at(event.position)
		if kf:
			_delete_kf(kf)
		elif event.position.x > LABEL_WIDTH:
			# Right click in track → add keyframe for hovered track
			var ti = _track_index_at(event.position.y)
			if ti >= 0 and ti < _tracks.size():
				var track = _tracks[ti]
				if not track["header"]:
					_add_kf_at_track(ti, event.position.x)


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _dragging_scrubber:
		_set_frame_from_pos(event.position.x)


func _set_frame_from_pos(x: float) -> void:
	var frame = clamp(_x_to_frame(x), 0, _duration)
	_current_frame = frame
	emit_signal("frame_selected", frame)
	update()


func _track_index_at(y: float) -> int:
	var i = int((y - HEADER_HEIGHT) / TRACK_HEIGHT)
	return i


func _keyframe_at(mouse_pos: Vector2) -> Dictionary:
	if not _skeleton:
		return {}
	var clip = _skeleton.get_current_clip()
	if not clip:
		return {}

	var ti = _track_index_at(mouse_pos.y)
	if ti < 0 or ti >= _tracks.size():
		return {}

	var track = _tracks[ti]
	if track["header"]:
		return {}

	var frames = clip.get_keyframe_frames(track["bone_name"], track["prop"])
	for f in frames:
		var kx = _frame_to_x(f)
		var ky = HEADER_HEIGHT + ti * TRACK_HEIGHT + TRACK_HEIGHT / 2.0
		if Vector2(mouse_pos.x - kx, mouse_pos.y - ky).length() <= KF_SIZE + 3:
			return {"bone_name": track["bone_name"], "prop": track["prop"], "frame": f}

	return {}


func _add_kf_at_track(ti: int, x: float) -> void:
	if not _skeleton:
		return
	var clip = _skeleton.get_current_clip()
	if not clip:
		return
	var track = _tracks[ti]
	var frame = clamp(_x_to_frame(x), 0, _duration)

	var bone = _skeleton.get_bone_by_name(track["bone_name"])
	if bone:
		clip.set_keyframe(bone.name, frame, track["prop"], bone.get(track["prop"]))
		emit_signal("keyframe_added", bone.name, frame, track["prop"])
		refresh()


func _delete_kf(kf: Dictionary) -> void:
	if not _skeleton:
		return
	var clip = _skeleton.get_current_clip()
	if clip:
		clip.delete_keyframe(kf["bone_name"], kf["frame"], kf["prop"])
		_selected_kf = {}
		emit_signal("keyframe_deleted", kf["bone_name"], kf["frame"], kf["prop"])
		refresh()


# =====================================================================
#  Scrollbar / Zoom
# =====================================================================

func _on_hscroll(val: float) -> void:
	_scroll_x = val
	update()


func _on_zoom_in() -> void:
	_zoom = min(_zoom * 1.5, 8.0)
	_update_hscroll()
	update()


func _on_zoom_out() -> void:
	_zoom = max(_zoom / 1.5, 0.2)
	_update_hscroll()
	update()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_hscroll()
		update()
