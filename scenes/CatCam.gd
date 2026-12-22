extends Camera2D

class_name CatCam

## Camera panning speed in pixels per second when using keyboard arrow keys.
@export var pan_speed: float = 800.0
## Screen-space pointer movement in pixels before a press becomes a camera drag.
@export var drag_threshold: float = 8.0

var shake_amount: float = 1.0
var shaking: bool = false
var timers: Array[Timer] = []
var bounds: Rect2 = Rect2(0.0, 0.0, 1664.0, 768.0)

var _pointer_down: bool = false
var _active_touch_id: int = -1
var _drag_moved: bool = false
var _drag_distance: float = 0.0
var _suppress_emulated_mouse: bool = false


func _ready() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	clamp_position()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_drag()
		_suppress_emulated_mouse = false


## Sets the world rectangle the camera viewport is allowed to show and clamps position.
func set_bounds(new_bounds: Rect2) -> void:
	bounds = new_bounds
	clamp_position()


## Returns the maximum top-left camera scroll offset allowed for the current viewport size.
func get_max_scroll() -> Vector2:
	var vp_size: Vector2 = _get_viewport_size()
	return Vector2(
		maxf(0.0, bounds.size.x - vp_size.x),
		maxf(0.0, bounds.size.y - vp_size.y)
	)


## Moves the camera by `delta_world` pixels and clamps it within map bounds.
func pan_by(delta_world: Vector2) -> void:
	position += delta_world
	clamp_position()


## Clamps the camera top-left position inside `bounds`.
func clamp_position() -> void:
	var max_scroll: Vector2 = get_max_scroll()
	position.x = clampf(position.x, bounds.position.x, bounds.position.x + max_scroll.x)
	position.y = clampf(position.y, bounds.position.y, bounds.position.y + max_scroll.y)
	if is_inside_tree():
		force_update_scroll()


func _process(delta: float) -> void:
	if shaking:
		offset = Vector2(
			randf_range(-1.0, 1.0) * shake_amount,
			randf_range(-1.0, 1.0) * shake_amount
		)
	if not _can_pan():
		return
	var dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_action_pressed("ui_left"):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_action_pressed("ui_right"):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_action_pressed("ui_up"):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_action_pressed("ui_down"):
		dir.y += 1.0
	if dir != Vector2.ZERO:
		if dir.length_squared() > 1.0:
			dir = dir.normalized()
		var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
		pan_by(dir * pan_speed * real_delta)


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == -1:
		if _suppress_emulated_mouse:
			get_viewport().set_input_as_handled()
			if event is InputEventMouseButton and not event.is_pressed():
				_suppress_emulated_mouse = false
		return

	if not _can_pan():
		_reset_drag()
		return

	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_event.pressed:
			_suppress_emulated_mouse = false
			if _active_touch_id == -1:
				_pointer_down = true
				_active_touch_id = touch_event.index
				_drag_moved = false
				_drag_distance = 0.0
		elif touch_event.index == _active_touch_id:
			var was_drag: bool = _drag_moved
			_reset_drag()
			if was_drag:
				get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var drag_event: InputEventScreenDrag = event as InputEventScreenDrag
		if _pointer_down and drag_event.index == _active_touch_id:
			_accumulate_and_pan(drag_event.relative, true)
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pointer_down = true
				_active_touch_id = -1
				_drag_moved = false
				_drag_distance = 0.0
			elif _pointer_down and _active_touch_id == -1:
				var was_drag: bool = _drag_moved
				_reset_drag()
				if was_drag:
					get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _pointer_down and _active_touch_id == -1:
			if mm.button_mask != 0 and not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
				_reset_drag()
				return
			_accumulate_and_pan(mm.relative, false)


func _accumulate_and_pan(relative: Vector2, is_touch: bool) -> void:
	_drag_distance += relative.length()
	if not _drag_moved:
		if _drag_distance < drag_threshold:
			return
		_drag_moved = true
	if is_touch:
		_suppress_emulated_mouse = true
	var safe_zoom: Vector2 = Vector2(
		zoom.x if not is_zero_approx(zoom.x) else 1.0,
		zoom.y if not is_zero_approx(zoom.y) else 1.0
	)
	pan_by(-relative / safe_zoom)
	get_viewport().set_input_as_handled()


func _reset_drag() -> void:
	_pointer_down = false
	_active_touch_id = -1
	_drag_moved = false
	_drag_distance = 0.0


func _can_pan() -> bool:
	if not is_inside_tree() or get_tree().paused:
		return false
	var map_node: Node = get_parent()
	if map_node != null:
		if map_node.get("cat_building") != null:
			return false
		var st: Variant = map_node.get("state")
		if st != null and int(st) != 0:
			return false
		var tooltips: Node = map_node.get_node_or_null("UI/Tooltips")
		if tooltips != null:
			for child: Node in tooltips.get_children():
				if child is CatDialog and (child as CanvasItem).visible:
					return false
	return true


func _get_viewport_size() -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 100.0 or vp_size.y <= 100.0:
		vp_size = Vector2(
			float(ProjectSettings.get_setting("display/window/size/viewport_width", 1664)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 768))
		)
	return vp_size


func _on_viewport_size_changed() -> void:
	clamp_position()


func shake(amplitude: float = 5.0, duration: float = 0.12) -> void:
	shaking = true
	shake_amount = amplitude
	
	var t: Timer = Timer.new()
	add_child(t)
	timers.append(t)
	# warning-ignore:return_value_discarded
	t.connect("timeout", Callable(self, "shake_timer_timeout").bind(t))
	t.start(duration)

func shake_timer_timeout(timer: Timer) -> void:
	set_offset(Vector2(0, 0))
	var i: int = timers.find(timer)
	timers.remove_at(i)
	timer.stop()
	timer.queue_free()
	if timers.size() == 0:
		shaking = false
