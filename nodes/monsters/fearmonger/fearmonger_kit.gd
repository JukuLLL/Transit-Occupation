class_name FearmongerKit extends MonsterKit

enum State { IDLE, CHARGING, LAUNCHING, AIRBORNE }

@export_category("Basic attack")
@export var attack_damage := 10
@export var attack_interval := 0.5
@export var attack_range := 2.6
@export var attack_cone := 0.35       # how closely you must aim at the survivor (1 = dead center)
@export var swing_slow_time := 0.6    # seconds he is slowed after ANY swing, hit or miss
@export var swing_slow_mult := 0.55   # speed multiplier while slowed

@export_category("Attack sounds")
@export var hit_sound:AudioStream = preload("res://Sounds/hit.mp3")
@export var miss_sound:AudioStream = preload("res://Sounds/miss.mp3")
@export var attack_sound_db := 0.0

@export_category("Traversal nodes")
@export var node_disable_time := 40.0

@export_category("Leap: input and charge")
@export var ability_action := "brute_dash" # hold to charge, release to leap (Shift)
@export var leap_cooldown := 15.0          # seconds after landing. PLACEHOLDER, needs playtesting
@export var charge_time := 2.75            # seconds for a full charge
@export var min_charge_time := 0.4         # releasing sooner than this cancels the leap
@export var min_charge_power := 0.35       # launch power at the shortest charge (1.0 = full)
@export var charge_move_mult := 0.0        # speed while charging (0 = stationary)

@export_category("Leap: launch")
@export var horizontal_strength := 32.0    # horizontal launch speed at a full charge
@export var vertical_strength := 24.0      # vertical launch speed at a full charge
@export var base_launch_angle := 25.0      # launch angle (degrees above horizontal) when looking straight ahead
@export var min_launch_angle := 8.0        # looking far down: almost flat, all distance
@export var max_launch_angle := 75.0       # looking far up: mostly height
@export var pitch_influence := 0.9         # how much the camera pitch changes the launch angle
@export var launch_time := 0.12            # length of the LAUNCHING state

@export_category("Leap: flight")
@export var leap_gravity_mult := 1.0       # 1 = normal gravity, lower = floatier
@export var air_control := 60.0            # degrees per second you can turn your momentum (0 = none)
@export var momentum_retention := 1.0      # fraction of horizontal speed kept per second in the air (1 = no loss)
@export var landing_retention := 1.0       # fraction of horizontal speed kept on landing
@export var max_air_time := 6.0            # safety limit

@export_category("Leap: momentum and b-hopping")
@export var momentum_time := 2.0           # seconds the leap speed is protected after landing
@export var leap_bhop_decay := 0.4         # speed lost per second while protected (normal value is the player's Bhop Decay)
@export var leap_bhop_window := 28         # b-hop timing window in physics ticks while protected (normal: Max Bhop Inaccuracy)

@export_category("Leap: hitbox")
@export var leap_height_ratio := 0.5       # body height during the leap, compared to normal
@export var leap_radius_ratio := 0.7       # body width during the leap, compared to normal

# ---- local state ----
var state := State.IDLE
var held := 0.0
var cooldown_left := 0.0
var launch_timer := 0.0
var air_time := 0.0
var swing_cd := 0.0
var slow_left := 0.0
var _h_vel := Vector2.ZERO
var _orig_decay := 0.0
var _orig_window := 0
var ring:CooldownRing

# ---- host state ----
var h_attack_at := 0

func _expose() -> void:
	for c in [_host_attack, _play_attack_sound]:
		GDSync.expose_func(c)

func _setup_local() -> void:
	_orig_decay = plr.bhop_decay
	_orig_window = plr.max_bhop_inaccuracy
	if is_instance_valid(plr.plr_head) and plr.plr_head.dash_ring:
		plr.plr_head.dash_ring.hide() # the survivor dash ring isn't used by monsters
	var layer := CanvasLayer.new()
	layer.layer = 5
	plr.add_child(layer)
	var screen := plr.get_viewport().get_visible_rect().size
	ring = _make_ring(layer, Vector2(screen.x / 2 - 45, screen.y - 140), "SHIFT")

func _make_ring(layer:CanvasLayer, pos:Vector2, key:String) -> CooldownRing:
	var r := CooldownRing.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	r.size = Vector2(90, 90)
	r.position = pos
	var l := Label.new()
	l.text = key
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r

func speed_multiplier() -> float:
	var m := 1.0
	if state == State.CHARGING:
		m *= charge_move_mult
	if slow_left > 0.0:
		m *= swing_slow_mult
	return m

func blocks_jump() -> bool:
	return state == State.CHARGING or state == State.LAUNCHING

# =====================================================================
# Local tick (state machine)
# =====================================================================
func tick(delta:float) -> void:
	swing_cd = maxf(swing_cd - delta, 0.0)
	slow_left = maxf(slow_left - delta, 0.0)
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	_update_crosshair()
	_update_hud()
	_momentum_overrides()
	
	match state:
		State.IDLE:
			if Input.is_action_just_pressed(ability_action) and cooldown_left <= 0.0 and plr.is_on_floor():
				state = State.CHARGING
				held = 0.0
		State.CHARGING:
			held += delta
			if !plr.is_on_floor():
				_cancel_charge() # pushed off the ground: no leap
			elif !Input.is_action_pressed(ability_action):
				_release_charge()
		State.LAUNCHING:
			air_time += delta
			launch_timer -= delta
			if launch_timer <= 0.0 or !plr.is_on_floor():
				state = State.AIRBORNE
		State.AIRBORNE:
			air_time += delta
			plr.dash_carry = momentum_time # keeps the player's own momentum-protection active
			if (air_time > 0.15 and plr.is_on_floor()) or air_time > max_air_time:
				_land()
	
	if Input.is_action_just_pressed("left_click") and state != State.CHARGING:
		_try_attack()

func _cancel_charge() -> void:
	state = State.IDLE
	held = 0.0

func _release_charge() -> void:
	if held < min_charge_time:
		_cancel_charge() # a quick tap does nothing
		return
	var ratio := clampf(held / charge_time, 0.0, 1.0)
	_launch(lerpf(min_charge_power, 1.0, ratio))

func _launch(power:float) -> void:
	# The camera pitch (positive = looking up) decides how steep the launch is
	var pitch:float = plr.plr_head.rotation.x
	var angle := clampf(deg_to_rad(base_launch_angle) + pitch * pitch_influence,
			deg_to_rad(min_launch_angle), deg_to_rad(max_launch_angle))
	var fwd := -plr.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var h_speed := horizontal_strength * power * cos(angle)
	var v_speed := vertical_strength * power * sin(angle)
	
	plr.velocity = Vector3(fwd.x * h_speed, v_speed, fwd.z * h_speed) # a real launch, not a teleport
	_h_vel = Vector2(plr.velocity.x, plr.velocity.z)
	plr.bhop = true # so the b-hop chain can continue after landing
	plr.floor_counter = 0
	plr.dash_carry = momentum_time
	plr.set_leap_body(true, leap_height_ratio, leap_radius_ratio)
	state = State.LAUNCHING
	launch_timer = launch_time
	air_time = 0.0
	held = 0.0

func _land() -> void:
	state = State.IDLE
	cooldown_left = leap_cooldown
	plr.set_leap_body(false)
	plr.velocity.x *= landing_retention
	plr.velocity.z *= landing_retention
	plr.bhop = true
	plr.floor_counter = 0 # a fresh b-hop window right at the landing

# Anything can call this (a jumpscare, round end...) and the hitbox is always restored
func cancel_ability() -> void:
	if !is_local:
		return
	if state == State.LAUNCHING or state == State.AIRBORNE:
		plr.set_leap_body(false)
	state = State.IDLE
	held = 0.0
	_restore_overrides()

func _momentum_overrides() -> void:
	var active := state == State.LAUNCHING or state == State.AIRBORNE or plr.dash_carry > 0.0
	plr.bhop_decay = leap_bhop_decay if active else _orig_decay
	plr.max_bhop_inaccuracy = leap_bhop_window if active else _orig_window

func _restore_overrides() -> void:
	plr.bhop_decay = _orig_decay
	plr.max_bhop_inaccuracy = _orig_window

func _exit_tree() -> void:
	if is_local and is_instance_valid(plr):
		_restore_overrides()

# =====================================================================
# Flight physics (right before move_and_slide)
# =====================================================================
func before_slide(delta:float) -> void:
	if state != State.LAUNCHING and state != State.AIRBORNE:
		return
	# Gravity: the normal movement code already applied 1x, this adds the difference
	plr.velocity.y -= plr.gravity.y * float(plr.gravity_state) * (leap_gravity_mult - 1.0)
	
	# Horizontal: start from last frame's real speed, so normal movement can't erase the momentum
	var h := _h_vel
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if input != Vector2.ZERO and air_control > 0.0 and h.length() > 0.1:
		var w3:Vector3 = plr.transform.basis * Vector3(input.x, 0.0, input.y)
		var wish := Vector2(w3.x, w3.z)
		if wish.length() > 0.01:
			var step := deg_to_rad(air_control) * delta
			h = h.rotated(clampf(h.angle_to(wish), -step, step)) # steer without losing speed
	h *= pow(momentum_retention, delta)
	plr.velocity.x = h.x
	plr.velocity.z = h.y

func after_slide(_delta:float) -> void:
	if state == State.LAUNCHING or state == State.AIRBORNE:
		_h_vel = Vector2(plr.velocity.x, plr.velocity.z) # walls take speed away, as they should

# =====================================================================
# HUD
# =====================================================================
func _update_hud() -> void:
	if ring == null:
		return
	if state == State.CHARGING:
		ring.progress = clampf(held / charge_time, 0.0, 1.0)
	elif state != State.IDLE:
		ring.progress = 0.0
	else:
		ring.progress = 1.0 - cooldown_left / leap_cooldown

func _update_crosshair() -> void:
	var can := state != State.CHARGING and swing_cd <= 0.0 and _find_attack_target() != null
	plr.crosshair.modulate = Color(1.0, 0.15, 0.15) if can else Color.WHITE

# =====================================================================
# Basic attack (same rules as the Brute, different numbers)
# =====================================================================
func _aiming_at_interactable() -> bool:
	var ray:RayCast3D = plr.plr_head.interact_ray
	if !ray.is_colliding():
		return false
	var c = ray.get_collider()
	return is_instance_valid(c) and c.has_method("interact") # e.g. picking up a downed survivor

func _find_attack_target() -> player:
	var cam := plr.first_person_camera
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best:player = null
	var best_dot := attack_cone
	for p in survivors():
		if !can_target(p):
			continue
		if plr.global_position.distance_to(p.global_position) > attack_range:
			continue
		var to := p.global_position + Vector3.UP * 0.5
		var d := fwd.dot((to - from).normalized())
		if d < best_dot:
			continue
		if !_line_clear(from, to): # no hits through walls
			continue
		best = p
		best_dot = d
	return best

func _try_attack() -> void:
	if swing_cd > 0.0 or _aiming_at_interactable():
		return
	swing_cd = attack_interval
	slow_left = swing_slow_time # every swing slows him, hit or miss
	var t := _find_attack_target()
	var node:Node = null
	if t == null:
		node = _find_trav_node()
	_call_host(_host_attack, [client_id, t.name.to_int() if t else 0, node.get_path() if node else NodePath("")])

func _host_attack(sender:int, target_id:int, node_path:NodePath = NodePath("")) -> void:
	if !GDSync.is_host() or sender != client_id:
		return
	var now := Time.get_ticks_msec()
	if now < h_attack_at - 150: # small latency tolerance
		return
	h_attack_at = now + int(attack_interval * 1000.0)
	var hit := false
	var t := plr.get_parent().get_node_or_null(str(target_id)) as player
	if t != null and can_target(t):
		var close := plr.global_position.distance_to(t.global_position) <= attack_range + 2.5
		if close and _line_clear(plr.global_position + Vector3.UP * 1.0, t.global_position + Vector3.UP * 0.5):
			hit = true
			_call_on(target_id, t.hit_by_damager, [attack_damage, "Fearmonger"])
	if target_id == 0 and node_path != NodePath(""):
		var n := get_node_or_null(node_path)
		if n != null and n.is_in_group("traversal_node") \
				and plr.global_position.distance_to(n.global_position) <= attack_range + 3.0:
			hit = n.host_sabotage(sabotage_duration())
	_call_all(_play_attack_sound, [hit])

var _swing_player:AudioStreamPlayer3D

func _play_attack_sound(hit:bool) -> void:
	var s:AudioStream = hit_sound if hit else miss_sound
	if s == null:
		return
	if _swing_player == null:
		_swing_player = AudioStreamPlayer3D.new()
		_swing_player.unit_size = 12.0
		_swing_player.max_distance = 60.0
		plr.add_child(_swing_player)
	_swing_player.stream = s
	_swing_player.volume_db = attack_sound_db
	_swing_player.play()

func sabotage_duration() -> float:
	return node_disable_time

func _find_trav_node() -> Node:
	var cam := plr.first_person_camera
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best:Node = null
	var best_dot := 0.9
	for n in plr.get_tree().get_nodes_in_group("traversal_node"):
		var p:Vector3 = n.global_position
		if from.distance_to(p) > attack_range:
			continue
		var d := fwd.dot((p - from).normalized())
		if d < best_dot:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, from + (p - from) * 0.92)
		q.exclude = [plr.get_rid()]
		if !plr.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue # no sabotage through walls
		best = n
		best_dot = d
	return best
