class_name player extends CharacterBody3D

#region Variables
@export var trav_range := 14.0
@export var trav_pull_speed := 32.0
@export var trav_accel := 70.0
@export var trav_hold_distance := 1.4
@export var trav_launch_min := 12.0
@export var trav_launch_max := 22.0
@export var trav_release_distance := 3.0 # you let go this far from the handle
var trav_node:Node   # typed as Node on purpose, to avoid a circular type error
var trav_target:Node
var trav_speed := 0.0
var trav_time := 0.0
@export var tight_speed_mult := 0.4      # walking speed inside a tight space
@export var crouch_height_ratio := 0.5   # body height while squeezing through
@export var crouch_anim := "crouch"      # optional AnimationPlayer animation
var tight_count := 0                     # how many tight spaces the monster is inside
var crouched := false
var _capsule:CapsuleShape3D
var _body_shape:CollisionShape3D
var _stand_height := 0.0
var _shape_stand_y := 0.0
var _head_stand_y := 0.0
var _mesh_stand_y := 0.0
var _mesh_stand_scale_y := 1.0
var _crouch_tween:Tween
var leap_body := false          # a monster ability is using a smaller body (see set_leap_body)
var leap_height_ratio := 1.0
var leap_radius_ratio := 1.0
var _stand_radius := 0.0
var _mesh_stand_scale := Vector3.ONE
var _death_announced := false
var escaped := false
var _escape_sent := false
signal escaped_changed(value:bool)
var trapped := false
var dead := false
var nest:Nest
var rescue_target:Nest
var rescue_progress := 0.0
var rescue_ring:CooldownRing
var latest_damage_source:String="NULL"

var downed:bool = false
var picked_up:bool = false
var downed_interact:interactable

var indicators:Node

# GRAB HANDLES
var handle_vmax := 0.0   # top speed of this swing
var handle_phi := 0.0    # swing angle from straight down (radians)
var handle_omega := 0.0  # angular speed (radians/s)
var handle_dir := Vector3.ZERO # horizontal direction from the handle to where you grabbed it
var handle_expect := Vector3.ZERO
var grab_handle:GrabHandle
var handle_target:GrabHandle
var handle_len := 0.0
var handle_t := 0.0 # progress along a Rush path (meters)
var handle_speed := 0.0
var handle_cooldown_left := 0.0
var handle_pulling := false
var handle_entry_vel := Vector3.ZERO # your velocity at the moment you grabbed

@export var ping_lifetime:float = 7.0
@export var ping_max_distance:float = 300.0
var current_ping:PingMarker
var teammate_hud:Node
@export var health :int=100
@export var lives :int=3
@export var speed := 5.0
@export var sprint_speed := 10.0
@export var jump_multiplier:float=1
@export var monster_jump_multiplier := 0.75 # the Brute's jump power compared to survivors (1.0 = same)
@export var max_bhop_inaccuracy:int=20
@export var mouse_sensitivity := 0.002
@export var grapple_ray:RayCast3D
@export var grapple_force:float=1
@export var in_grapple = false
@export var grapple_sensitivity := 300
@export var grapple_distance:float=1.0

@export var grab_time := 0.6 # seconds to hold right-click to pick it up
@export var grab_reach := 3.0
@export var carry_speed_mult := 0.55
var carried_item:Node # typed as Node on purpose, to avoid error
var rc_consumed := false
var grab_hold := 0.0

@export var monster:bool=false
@export var monster_hold_spot:Marker3D
@export var jumpscare:Jumpscare # this monster's jumpscare settings (set on the monster's scene)
var jumpscare_left := 0.0
var jumpscare_pos := Vector3.ZERO
var jumpscare_yaw := 0.0
@export var grav_area:CollisionShape3D
@export var down_timer: Timer


@onready var plr_head = $Head
@onready var crosshair = $Head.crosshair
@onready var first_person_camera:Camera3D = $Head.first_person_camera
@onready var third_person_camera_spot = $Head.third_person_camera
@export var player_mesh:MeshInstance3D

@export var kit:Node # the monster's ability kit (BruteKit), empty for survivors
var speed_mult := 1.0

# DASH
@export var dash_duration := 1.5     # seconds the dash lasts
@export var dash_move_speed := 14.0  # horizontal speed at the start of the dash
var dash_left := 0.0
var dash_dir := Vector3.ZERO
const DASH_COOLDOWN := 4.25 # seconds
@export var dash_speed = 10
var dash_cooldown:float = 0.0
@export var bhop_decay := 1.2 # speed lost per second while above running speed during a b-hop
var first_person := true


var dash_carry := 0.0
@export var dash_carry_time := 2.0 # seconds the dash surplus takes to fade

# JUMP
@export var gravity :Vector3= Vector3(0,0.4,0)
var bhop = false
var floor_counter = 0
var jump_velocity := 7.0
var new_speed = 5.0
var new_velocity = Vector3.ZERO
var friction = 5
@export var jump_spam_penalty := 0.4 # seconds you can't jump after pressing in the air
var jump_lockout := 0.0

var cross_hair_regular_pos:Vector2
var grapple_area:Rect2
var gravity_state = 1

var last_movement:float=0

@export var min_bhop_speed := 4.0 # horizontal speed needed for the combo to count


#endregion


#region Bhop_combo

# B-HOP COMBO
var bhop_combo := 0
var best_bhop_combo := 0
var combo_label: Label
var combo_tween: Tween

func _create_combo_ui():
	if combo_label != null: return # owner_changed can fire more than once
	var layer := CanvasLayer.new()
	add_child(layer)
	
	combo_label = Label.new()
	combo_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	combo_label.offset_left = -420
	combo_label.offset_right = -24
	combo_label.offset_top = 24
	combo_label.offset_bottom = 80
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	combo_label.add_theme_font_size_override("font_size", 32)
	combo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	combo_label.add_theme_constant_override("outline_size", 6)
	combo_label.visible = false
	layer.add_child(combo_label)

func set_bhop_combo(value: int):
	bhop_combo = value
	best_bhop_combo = max(best_bhop_combo, bhop_combo)
	if combo_label == null: return
	
	if bhop_combo <= 0:
		combo_label.visible = false
		return
	
	combo_label.visible = true
	combo_label.text = "Successful B-Hop: x%d" % bhop_combo
	
	# Little "pop" every time the combo goes up
	combo_label.pivot_offset = Vector2(combo_label.size.x, combo_label.size.y * 0.5)
	if combo_tween: combo_tween.kill()
	combo_label.scale = Vector2(1.3, 1.3)
	combo_tween = create_tween()
	combo_tween.tween_property(combo_label, "scale", Vector2.ONE, 0.15)
#endregion


#region Initalization
func owner_changed(id:int):
	print("owner_changed")
	var is_owner:bool=GDSync.is_gdsync_owner(self)
	if !is_owner:
		plr_head.queue_free()
	if is_owner:
		_create_combo_ui()
		$OmniLight3D.visible = true
		first_person_camera.make_current()
		$OmniLight3D.visible = true
		first_person_camera.make_current()
		var screen:Rect2=get_viewport().get_visible_rect()
		crosshair.position = screen.size / 2
		cross_hair_regular_pos = crosshair.position
		grapple_area = screen
		grapple_area.position = grapple_area.end * 1.5
		first_person_camera.current = true
		player_mesh.visible = false
		first_person_camera.make_current()
		await get_tree().physics_frame
		if GDSync.player_get_data(GDSync.get_gdsync_owner(self),"TEAM") == "MONSTER":
			monster = true
			grapple_ray.set_collision_mask_value(32,false)
			plr_head.enable_monster()
		else:
			monster = false
			_create_teammate_hud()
			first_person_camera.compositor = load("res://shaders/comp/plr.res")
		print(GDSync.player_get_data(GDSync.get_gdsync_owner(self),"TEAM"))
		_create_indicators()
	pass
	
func _create_teammate_hud():
	if teammate_hud != null: return # owner_changed can fire more than once
	teammate_hud = load("res://nodes/teammate_hud.gd").new()
	teammate_hud.me = self
	add_child(teammate_hud)
	
func _create_indicators():
	if indicators != null: return
	indicators = load("res://nodes/indicator_system.gd").new()
	indicators.viewer = self
	add_child(indicators)
	
func _init() -> void:
	dash_cooldown = 0
	_init_dev()

func _ready():
	GDSync.connect_gdsync_owner_changed(self,owner_changed)
	GDSync.expose_node(self)
	
	grapple_ray = plr_head.grapple_ray
	if monster:
		grapple_ray.target_position.z = (25 * grapple_distance) * -1
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	new_speed = speed
#endregion

func visibility_to_blind():
	return
	$MeshInstance3D.set_layer_mask_value(1,true)
	return
	if velocity.length() > 0:
		last_movement = 1500
		$MeshInstance3D.set_layer_mask_value(1,true)
	elif last_movement < 1:
		$MeshInstance3D.set_layer_mask_value(1,false)
	else:
		last_movement -= 1
		
#region movement_and_camera
func _unhandled_input(event):
	if !GDSync.is_gdsync_owner(self) or Network.round_over or jumpscare_left > 0.0: return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look_mult := 1.0
		if kit != null and kit.has_method("look_multiplier"):
			look_mult = kit.look_multiplier()
		var sens := mouse_sensitivity * look_mult
		
		# Turn the player left/right
		rotation.y += (-event.relative.x * sens) * gravity_state
		
		# Look up/down
		plr_head.rotation.x += (-event.relative.y * sens)
		
		# Prevent the camera from flipping upside down
		plr_head.rotation.x = clamp(
			plr_head.rotation.x,
			deg_to_rad(-80),
			deg_to_rad(80)
		)
	
	if event.is_action_pressed("toggle_camera"):
		toggle_camera()
		
	if event.is_action_pressed("ping"):
		do_ping()
			
func do_ping():
	var cam:Camera3D = first_person_camera
	var from:Vector3 = cam.global_position
	var to:Vector3 = from - cam.global_transform.basis.z * ping_max_distance
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit:Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var ping_name:String = str(Network.plr_name)
	if ping_name == "":
		ping_name = "Player"
	GDSync.call_func_all(show_ping, hit.position, ping_name)

func show_ping(world_pos:Vector3, sender_name:String):
	# One ping per player: a new ping replaces the old one
	if is_instance_valid(current_ping):
		current_ping.queue_free()
	var marker := PingMarker.new()
	marker.world_pos = world_pos
	marker.display_name = sender_name
	marker.lifetime = ping_lifetime
	add_child(marker)
	current_ping = marker

func toggle_camera():
	first_person = not first_person
	var third_transform:Vector3=plr_head.to_local(third_person_camera_spot.global_position)
	
	if first_person:
		create_tween().tween_property(first_person_camera,"position",third_transform,0.2)
		# Don't see our own body in first person
		player_mesh.visible = true
	
	else:
		create_tween().tween_property(first_person_camera,"position",Vector3.ZERO,0.2)
		# Show body in third person
		player_mesh.visible = false
		
func movement(delta):
	var input := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_backward"
	)
	
	var direction := Vector3(input.x, 0, input.y)
	direction = transform.basis * direction
	direction.y = 0
	if direction.length() > 0:
		direction = direction.normalized()
	
	floor_counter = clampi(floor_counter,0,max_bhop_inaccuracy + 1)
		
	if Input.is_action_pressed("sprint") and !(kit != null and kit.disable_sprint):
		if !bhop:
			new_speed = lerpf(new_speed,sprint_speed,delta * 5)
	else:
		if !bhop:
			new_speed = lerpf(new_speed,speed,delta * 5)
			
	var eff_speed:float = new_speed * speed_mult
			
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	if plr_head:
		plr_head.update_dash(dash_cooldown, DASH_COOLDOWN)
	
	if kit == null and carried_item == null and Input.is_action_just_pressed("dash"):
		dash()
		
	jump_lockout = maxf(jump_lockout - delta, 0.0)
	if !is_on_floor() and carried_item == null and Input.is_action_just_pressed("jump"):
		jump_lockout = jump_spam_penalty
		
	if is_on_floor():
		
		floor_counter += 1
		if Input.is_action_just_pressed("jump") and jump_lockout <= 0.0 and tight_count == 0 and carried_item == null and !(kit != null and kit.has_method("blocks_jump") and kit.blocks_jump()):
			var was_chained: bool = bhop
			var jump_mult:float = jump_multiplier * (monster_jump_multiplier if monster else 1.0)
			velocity.y += (jump_velocity * gravity_state) * jump_mult
			var horizontal_speed := Vector2(velocity.x, velocity.z).length()
			if horizontal_speed >= min_bhop_speed:
				bhop = true
				floor_counter = 0
				if was_chained:
					set_bhop_combo(bhop_combo +1)
			else:
				# Too slow: the chain breaks
				bhop = false
				if bhop_combo != 0:
					set_bhop_combo(0)
		else:
			velocity.y = 0
		if floor_counter > max_bhop_inaccuracy - 1:
			bhop = false
			if bhop_combo != 0:
				set_bhop_combo(0)
		if input:
			var rate := 3.0 if dash_carry > 0.0 else 40.0
			velocity.x = move_toward(velocity.x,direction.x * eff_speed,delta * rate)
			velocity.z = move_toward(velocity.z,direction.z * eff_speed,delta * rate)
		else:
			if !bhop:
				velocity.x -= velocity.x / (friction / 2)
				velocity.z -= velocity.z / (friction / 2)
		
	else:
		velocity.y -= gravity.y * gravity_state
		new_velocity = velocity
		if input:
			if !bhop:
				velocity.x = move_toward(velocity.x,direction.x * eff_speed,delta * 35)
				velocity.z = move_toward(velocity.z,direction.z * eff_speed, delta * 35)
			else:
				var horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
				var current_horizontal_speed = horizontal_velocity.length()
				var new_horizontal_velocity = direction * current_horizontal_speed
				velocity.x = move_toward(velocity.x,new_horizontal_velocity.x,delta * 35)
				velocity.z = move_toward(velocity.z,new_horizontal_velocity.z, delta * 35)
		else:
			if !bhop:
				velocity.x -= velocity.x / 10
				velocity.z -= velocity.z / 10
				
	# B-hop momentum slowly fades back to normal running speed
	if bhop and dash_left <= 0.0:
		var base := sprint_speed * speed_mult
		var flat := Vector2(velocity.x, velocity.z)
		var spd := flat.length()
		if spd > base:
			var new_spd := maxf(spd - bhop_decay * delta, base)
			flat = flat * (new_spd / spd)
			velocity.x = flat.x
			velocity.z = flat.y
				
	if dash_left > 0.0:
		dash_left -= delta
		dash_carry = dash_carry_time
		if is_on_wall() or downed or trapped:
			dash_left = 0.0
		else:
			bhop = true          # keep the b-hop chain alive during the dash
			floor_counter = 0    # and give a fresh hop window when the dash ends
			var s := dash_move_speed
			var cur := Vector2(velocity.x, velocity.z)
			if cur.length() < s:
				velocity.x = dash_dir.x * s
				velocity.z = dash_dir.z * s
				
	dash_carry = maxf(dash_carry - delta, 0.0)
	
	# Leftover momentum can't carry the monster through at full speed
	if tight_count > 0 and !leap_body:
		var flat := Vector2(velocity.x, velocity.z).limit_length(eff_speed)
		velocity.x = flat.x
		velocity.z = flat.y
				
				
func dash():
	if dash_cooldown > 0.0:
		return
	bhop = true
	floor_counter = 0
	dash_cooldown = DASH_COOLDOWN
	var f := -transform.basis.z
	f.y = 0.0
	dash_dir = f.normalized()
	dash_left = dash_duration
#endregion

func _physics_process(delta):
	if Network.round_over:
		velocity = Vector3.ZERO
		return
	downed_check()
	if jumpscare_left > 0.0:
		jumpscare_left -= delta
		if GDSync.is_gdsync_owner(self):
			velocity = Vector3.ZERO
			global_position = jumpscare_pos
			rotation.y = jumpscare_yaw
		return # no movement, abilities or attacks while the jumpscare plays
	if !GDSync.is_gdsync_owner(self):
		return
	
	visibility_to_blind()
	escape_check()
	update_state_ui()
	
	# Downed or trapped: no normal controls
	if downed or trapped:
		trav_node = null
		trav_node = null
		handle_release()
		release_socket()
		cancel_rescue()
		if downed and !picked_up:
			velocity.x = 0
			velocity.z = 0
			velocity.y -= gravity.y * gravity_state
			move_and_slide()
		return
	
	$Label.text = str(velocity.length())
	$Label2.text = str(grappling_target)
	
	speed_mult = kit.speed_multiplier() if kit != null and kit.ready_done else 1.0
	if tight_count > 0 and !leap_body:
		speed_mult *= tight_speed_mult
	
	if grab_handle == null:
		movement(delta)
	else:
		handle_tick_timers(delta)
	
	if grapple_pos != null:
		grapple_ray.look_at(grapple_pos)
	if grapple_ray.is_colliding():
		grappling_target = grapple_ray.get_collider()
	
	var busy := trav_check(delta)
	if !busy:
		busy = handle_check(delta)
	if !busy:
		busy = carry_check(delta)
	if !busy:
		socket_check()
		rescue_check(delta)
	grappling_hook(delta)
	if carried_item == null:
		update_trav_lock()
		update_socket_lock()
		update_rescue_lock()
	if carried_item == null:
		update_trav_lock()
		update_socket_lock()
		update_rescue_lock()
		update_handle_lock()
	if monster:
		if kit != null:
			if kit.ready_done:
				kit.tick(delta)
		else:
			ability_check()
			if Input.is_action_just_pressed("left_click"):
				attack()
	
	# While carrying, nothing else on the map can be interacted with
	if carried_item == null:
		interact_check()
	else:
		plr_head.allow_interact("", false)
	if kit != null and kit.ready_done:
		kit.before_slide(delta)
	move_and_slide()
	if kit != null and kit.ready_done:
		kit.after_slide(delta)
	
	
#region Downed
func interact(plr_path:NodePath):
	var plr:player=get_node(plr_path)
	if downed:
		if plr.monster:
			GDSync.call_func_on(GDSync.get_gdsync_owner(self),pickup,plr_path)
		else:
			if !picked_up:
				GDSync.call_func_on(GDSync.get_gdsync_owner(self),revive)
	pass
	
func revive(halved:bool=false):
	if !GDSync.is_gdsync_owner(self) or !downed:
		return
	GDSync.call_func_all(sync_revive, halved)

func sync_revive(halved:bool):
	downed = false
	if GDSync.is_gdsync_owner(self):
		down_timer.stop()
		health = 50 if halved else 100
		GDSync.sync_var(self,"health",true)
		plr_head.update_health(health)
		plr_head.interact_ray.enabled = true

func pickup(monster_path:NodePath):
	# Only downed players can be picked up
	if !downed or trapped or dead:
		return
	if !picked_up:
		down_timer.stop()
		GDSync.call_func_all(sync_pick_up, true, monster_path)
	else:
		GDSync.call_func_all(sync_pick_up, false)
		down_timer.start()

func sync_pick_up(on:bool, monster_path:NodePath = NodePath("")):
	var old_spot := monster_hold_spot
	picked_up = on
	monster_hold_spot = null
	if on:
		var carrier := get_node_or_null(monster_path) as player
		if carrier != null:
			monster_hold_spot = carrier.monster_hold_spot
	for plr:player in get_tree().get_nodes_in_group("plr"):
		if plr != self:
			if on:
				add_collision_exception_with(plr)
			else:
				remove_collision_exception_with(plr)
	
	# Being put down: land right at the monster's feet, so you can't throw anyone out of bounds
	if !on:
		var former_carrier:player = null
		if is_instance_valid(old_spot):
			former_carrier = _carrier_of(old_spot)
		if former_carrier == null:
			former_carrier = _find_monster()
		if former_carrier != null:
			global_position = former_carrier.global_position + Vector3.UP * 0.05
			velocity = Vector3.ZERO
		print("DROP: carrier=", former_carrier, " position=", global_position)
		
func get_jumpscare() -> Jumpscare:
	if jumpscare != null:
		return jumpscare
	if kit != null:
		var j = kit.get("jumpscare") # also works if you put the setting on the kit later
		if j is Jumpscare:
			return j
	return null

# Runs on the downed survivor's own machine: decides the layout and tells everyone
func _start_jumpscare() -> void:
	var m := _find_monster()
	if m == null or m.get_jumpscare() == null:
		return
	var js := m.get_jumpscare()
	var away := m.global_position - global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = transform.basis.z
		away.y = 0.0
	away = away.normalized()
	
	# Don't put the monster inside a wall
	var stand := js.stand_distance
	var from := global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(from, from + away * (stand + 0.4))
	query.exclude = [get_rid(), m.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if !hit.is_empty():
		stand = maxf(from.distance_to(hit.position) - 0.5, 0.0)
	
	GDSync.call_func_all(sync_jumpscare, m.get_path(), global_position, away, stand)

# Runs on every client
func sync_jumpscare(monster_path:NodePath, spot:Vector3, away:Vector3, stand:float) -> void:
	var m := get_node_or_null(monster_path) as player
	if m == null or jumpscare_left > 0.0:
		return
	var js := m.get_jumpscare()
	if js == null:
		return
	var monster_spot := spot + away * stand
	var yaw_survivor := atan2(-away.x, -away.z) # the survivor faces the monster
	var yaw_monster := atan2(away.x, away.z)    # the monster faces the survivor
	_jumpscare_lock(js.duration, spot, yaw_survivor)
	m._jumpscare_lock(js.duration, monster_spot, yaw_monster)
	_jumpscare_react(js, monster_spot)
	m._jumpscare_attack(js)

func _jumpscare_lock(duration:float, pos:Vector3, yaw:float) -> void:
	if kit != null and kit.has_method("cancel_ability"):
		kit.cancel_ability() # a leap in progress is cancelled and the hitbox restored
	jumpscare_left = duration
	jumpscare_pos = pos
	jumpscare_yaw = yaw
	velocity = Vector3.ZERO
	dash_left = 0.0
	global_position = pos
	rotation.y = yaw

# The survivor's reaction (called on the survivor)
func _jumpscare_react(js:Jumpscare, monster_spot:Vector3) -> void:
	# Body, which other players see: your animation if you set one, otherwise a lean back
	var played := false
	if js.survivor_anim != "":
		var ap := find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation(js.survivor_anim):
			ap.play(js.survivor_anim)
			played = true
	if !played and player_mesh != null:
		var rest := player_mesh.rotation.x
		var body := create_tween()
		body.tween_property(player_mesh, "rotation:x", rest + deg_to_rad(js.recoil_degrees), 0.12)
		body.tween_interval(maxf(js.duration - 0.5, 0.0))
		body.tween_property(player_mesh, "rotation:x", rest, 0.3)
	
	# Camera: only on the survivor's own screen, still the first-person camera
	if !GDSync.is_gdsync_owner(self) or !is_instance_valid(plr_head):
		return
	var eye := first_person_camera.global_position
	var target := monster_spot + Vector3.UP * js.look_height
	var flat := Vector2(target.x - eye.x, target.z - eye.z).length()
	var pitch := clampf(atan2(target.y - eye.y, maxf(flat, 0.01)), deg_to_rad(-80), deg_to_rad(80))
	plr_head.rotation.x = pitch # look straight at the monster
	if js.shake > 0.0:
		plr_head.shake(js.shake)
	var kick := create_tween()
	kick.tween_property(plr_head, "rotation:x", pitch + deg_to_rad(js.camera_kick), 0.08)
	kick.tween_property(plr_head, "rotation:x", pitch, 0.5)
	var roll := create_tween()
	roll.tween_property(first_person_camera, "rotation:z", deg_to_rad(js.camera_roll), 0.1)
	roll.tween_property(first_person_camera, "rotation:z", 0.0, js.duration * 0.7)

# The monster's attack (called on the monster)
func _jumpscare_attack(js:Jumpscare) -> void:
	# Sound, once, coming from the monster
	if js.sound != null:
		var sfx := AudioStreamPlayer3D.new()
		sfx.stream = js.sound
		sfx.volume_db = js.volume_db
		sfx.unit_size = 12.0
		add_child(sfx)
		sfx.finished.connect(sfx.queue_free)
		sfx.play()
	
	# Your animation if you set one, otherwise a quick lunge
	var played := false
	if js.monster_anim != "":
		var ap := find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation(js.monster_anim):
			ap.play(js.monster_anim)
			played = true
	if !played and player_mesh != null:
		var rest := player_mesh.position
		var lunge := create_tween()
		lunge.tween_property(player_mesh, "position", rest + Vector3(0, 0, -js.lunge_distance), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		lunge.tween_interval(maxf(js.duration - 0.5, 0.0))
		lunge.tween_property(player_mesh, "position", rest, 0.3)

func _carrier_of(spot:Node) -> player:
	var n:Node = spot
	while n != null:
		if n is player:
			return n
		n = n.get_parent()
	return null
	
func _find_monster() -> player:
	for p in get_tree().get_nodes_in_group("plr"):
		if p is player and p.monster:
			return p
	return null

func set_trapped(n:Nest) -> void:
	dash_left = 0.0
	trapped = true
	downed = false
	picked_up = false
	monster_hold_spot = null
	nest = n
	velocity = Vector3.ZERO
	for plr:player in get_tree().get_nodes_in_group("plr"):
		if plr != self:
			remove_collision_exception_with(plr)
	if is_instance_valid(downed_interact):
		downed_interact.queue_free()
	downed_interact = null
	if GDSync.is_gdsync_owner(self):
		down_timer.stop()
		plr_head.interact_ray.enabled = false

# Runs on every client (called from Nest.sync_rescue)
func set_rescued(pos:Vector3) -> void:
	trapped = false
	downed = false
	nest = null
	velocity = Vector3.ZERO
	global_position = pos
	if GDSync.is_gdsync_owner(self):
		health = 50
		GDSync.sync_var(self,"health",true)
		plr_head.update_health(health)
		plr_head.interact_ray.enabled = true

# Runs on every client, so lives stay consistent
func lose_life() -> void:
	lives = maxi(lives - 1, 0)
	if GDSync.is_gdsync_owner(self) and is_instance_valid(plr_head):
		plr_head.update_lives(lives)
	if lives <= 0:
		death()


	
#endregion

#region hit_reactions

func _hit_by_phyics():
	if monster: return
	velocity /= 10
	if plr_head:
		plr_head.damage_indicator()
		plr_head.shake(1)
	
func hit_by_damager(damage:int=1,damage_cause:String="NULL",force:Vector3=Vector3.ZERO,debug:Variant=null):
	if downed or trapped or dead or monster or Network.round_over: return
	print("hit")
	latest_damage_source = damage_cause
	if debug:
		print(str(debug))
	velocity /= 2
	if force:
		velocity += force
	health -= damage
	GDSync.sync_var(self,"health",true)
	if plr_head:
		plr_head.damage_indicator()
		plr_head.shake(0.01 * (damage / 5))
		plr_head.update_health(health)
	
	if health < 1:
		GDSync.call_func_all(down_player)

func down_player():
	dash_left = 0.0
	if monster or downed or trapped or dead: return
	downed = true # note: no life is lost here any more
	velocity = Vector3.ZERO
	if !is_instance_valid(downed_interact):
		downed_interact = interactable.new()
	add_child(downed_interact)
	downed_interact.synced = false
	var shp := SphereShape3D.new()
	shp.radius = 1
	var col := CollisionShape3D.new()
	col.shape = shp
	downed_interact.add_child(col)
	downed_interact.interacting.connect(interact)
	if GDSync.is_gdsync_owner(self):
		if down_timer.is_stopped():
			down_timer.start()
		_start_jumpscare()

func _on_down_timer_timeout() -> void:
	if !picked_up and !trapped:
		revive(true)

func downed_check():
	if trapped:
		velocity = Vector3.ZERO
		if is_instance_valid(nest) and nest.is_inside_tree():
			global_position = nest.spot_position()
		return
	if downed:
		if GDSync.is_gdsync_owner(self):
			plr_head.interact_ray.enabled = false
			velocity = Vector3(0, velocity.y, 0)
		if picked_up:
			velocity = Vector3.ZERO
			if is_instance_valid(monster_hold_spot) and monster_hold_spot.is_inside_tree():
				global_position = monster_hold_spot.global_position
	elif is_instance_valid(downed_interact):
		downed_interact.queue_free()
		downed_interact = null

func death():
	grab_handle = null
	trav_node = null
	if is_instance_valid(indicators):
		indicators.queue_free()
	escaped = false
	dead = true
	_announce_death()
	trapped = false
	downed = false
	nest = null
	update_state_ui()
	cancel_rescue()
	release_socket()
	if GDSync.is_gdsync_owner(self):
		var scene:PackedScene=load("res://nodes/entities/charachters/spectator.scn")
		var cam:FreeLookCamera=scene.instantiate()
		get_tree().current_scene.add_child(cam)
		cam.global_position = global_position
		cam.make_current()
	self.hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	set_process_input(false)
	set_physics_process(false)
	set_process(false)
	
func _announce_death() -> void:
	if monster or _death_announced:
		return
	_death_announced = true
	var pname := str(GDSync.player_get_username(name.to_int()))
	if pname == "":
		pname = "Player"
	var notice := DeathNotice.new()
	notice.message = "%s has been consumed." % pname
	get_tree().current_scene.add_child(notice)
#endregion
	
#region grapple
var grappling_target:Node3D=self

var grapple_pos:Vector3=Vector3.ZERO

func is_in_range(pos:Vector2) -> bool:
	$Label3.text = str(cross_hair_regular_pos.distance_to(pos))
	if cross_hair_regular_pos.distance_to(pos) < grapple_sensitivity:
		return true
	else:
		return false
	
var grapple_spots:Array[grabble_point]
	
func set_grapple_target(pos:Vector3):
	grapple_pos = pos
	if first_person_camera.is_position_in_frustum(grapple_pos):
		in_grapple = true
	if grappling_target != null and !first_person_camera.is_position_behind(grapple_pos):
		if grappling_target.is_in_group("grapple") and is_in_range(first_person_camera.unproject_position(grapple_pos)):
			crosshair.position = first_person_camera.unproject_position(grapple_pos)
			crosshair.play("interact")
		
func grappling_hook(_delta:float):
	if is_inside_tree():
		if grapple_spots.is_empty():
			grapple_spots.append_array(get_tree().get_nodes_in_group("grapple"))
		grapple_spots = grapple_spots.filter(func(s): return is_instance_valid(s) and s.is_inside_tree())
		if grapple_spots.is_empty():
			return
		var closest:grabble_point = grapple_spots.get(0)
		for spot:grabble_point in grapple_spots:
			if global_position.distance_squared_to(spot.global_position) < global_position.distance_squared_to(closest.global_position):
				closest = spot
		set_grapple_target(closest.global_position)
		var mouse = Input.is_action_pressed("right_click") and !is_instance_valid(held_socket) and rescue_target == null and carried_item == null and !rc_consumed and grab_hold <= 0.0 and grab_handle == null
		if mouse and grapple_ray.is_colliding() and grappling_target.is_in_group("grapple") and is_in_range(first_person_camera.unproject_position(grapple_pos)) and first_person_camera.is_position_in_frustum(grapple_pos) and trav_node == null:
			if !closest.allow_pull:
				pass
			else:
				var direction:Vector3=global_position.direction_to(grapple_ray.get_collision_point())
				velocity += direction * (grapple_force * (global_position.distance_to(grapple_ray.get_collision_point()) / 7)) - Vector3(0,0.1,0)
			if !monster:
					GDSync.emit_signal_remote_all(closest.grabbled)
		elif !grappling_target.is_in_group("grapple") or !is_in_range(first_person_camera.unproject_position(grapple_pos)):
			#grapple_ray.rotation = Vector3.ZERO
			in_grapple = false
			crosshair.position = cross_hair_regular_pos
			crosshair.play("default")
			pass
#endregion

#region interacting

@export var socket_lock_sensitivity := 150.0 # pixels from the screen center
@export var socket_lock_distance := 8.0      # meters
var socket_target:PowerSocket

func update_rescue_lock():
	if downed or trapped or monster or picked_up:
		return
	var n := find_rescue_nest()
	if n == null:
		return
	var pos := n.spot_position()
	if first_person_camera.is_position_behind(pos):
		return
	crosshair.position = first_person_camera.unproject_position(pos)
	crosshair.play("interact")

func find_rescue_nest() -> Nest:
	for node in get_tree().get_nodes_in_group("nest"):
		var n := node as Nest
		if n != null and n.can_be_rescued_by(self):
			return n
	return null

func rescue_check(delta:float):
	if monster or picked_up:
		cancel_rescue()
		return
	if rescue_target == null:
		# Rescue starts on a right click press inside range
		if !Input.is_action_just_pressed("right_click") or is_instance_valid(held_socket):
			return
		var n := find_rescue_nest()
		if n == null:
			return
		rescue_target = n
		rescue_progress = 0.0
	else:
		# Cancelled by releasing right click or leaving the range
		if !Input.is_action_pressed("right_click") or !is_instance_valid(rescue_target) or !rescue_target.can_be_rescued_by(self):
			cancel_rescue()
			return
	
	rescue_progress += delta
	_update_rescue_ui(rescue_progress / rescue_target.rescue_time)
	if rescue_progress >= rescue_target.rescue_time:
		var done := rescue_target
		cancel_rescue()
		done.request_rescue()

func cancel_rescue():
	rescue_target = null
	rescue_progress = 0.0
	if is_instance_valid(rescue_ring):
		rescue_ring.hide()

func _update_rescue_ui(ratio:float):
	if !is_instance_valid(rescue_ring):
		var layer := CanvasLayer.new()
		add_child(layer)
		rescue_ring = CooldownRing.new()
		rescue_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(rescue_ring)
		rescue_ring.size = Vector2(100, 100)
		var screen := get_viewport().get_visible_rect().size
		rescue_ring.position = Vector2(screen.x / 2 - 50, screen.y / 2 + 60)
	rescue_ring.show()
	rescue_ring.progress = ratio

func find_socket_target() -> PowerSocket:
	var best:PowerSocket = null
	var best_d := socket_lock_sensitivity
	var group := get_tree().get_nodes_in_group("power_socket")
	if Input.is_action_just_pressed("ping"):
		print("sockets in group: ", group.size())
	for node in group:
		var sock := node as PowerSocket
		if sock == null:
			if Input.is_action_just_pressed("ping"): print("not a PowerSocket: ", node)
			continue
		if sock.puzzle == null:
			if Input.is_action_just_pressed("ping"): print("puzzle is null on ", sock.get_path())
			continue
		var why := ""
		if sock.puzzle.finished:
			why = "finished"
		elif sock.puzzle.worker != 0:
			why = "worker=" + str(sock.puzzle.worker)
		elif global_position.distance_to(sock.global_position) > socket_lock_distance:
			why = "too far"
		elif first_person_camera.is_position_behind(sock.global_position):
			why = "behind"
		else:
			var d := first_person_camera.unproject_position(sock.global_position).distance_to(cross_hair_regular_pos)
			if d >= best_d:
				why = "off-center by " + str(roundi(d)) + "px"
			else:
				best_d = d
				best = sock
		if why != "" and Input.is_action_just_pressed("ping"):
			print(sock.puzzle.name, " skipped: ", why)
	return best

func update_socket_lock():
	if Input.is_action_just_pressed("ping"):
		print("held_socket: ", held_socket, " | downed: ", downed, " | target: ", socket_target)
	if downed or monster or is_instance_valid(held_socket):
		socket_target = null
		return
	socket_target = find_socket_target()
	if socket_target != null:
		crosshair.position = first_person_camera.unproject_position(socket_target.global_position)
		crosshair.play("interact")

var held_socket:PowerSocket
@export var socket_max_distance := 6.0

func socket_check():
	if monster:
		return
	if Input.is_action_just_pressed("right_click"):
		print("RC pressed | monster=", monster, " downed=", downed, " rescue_target=", rescue_target, " lock=", socket_target, " held=", held_socket)
	if is_instance_valid(held_socket):
		var too_far := global_position.distance_to(held_socket.global_position) > socket_max_distance
		var locked:bool = held_socket.puzzle == null or held_socket.puzzle.finished
		if !Input.is_action_pressed("right_click") or downed or too_far or locked:
			release_socket()
		return
	held_socket = null
	if downed or rescue_target != null or !Input.is_action_just_pressed("right_click"):
		return
	
	# Prefer the crosshair lock, fall back to the ray
	var target:PowerSocket = socket_target
	if target == null:
		var ray:RayCast3D = plr_head.interact_ray
		if ray.is_colliding() and ray.get_collider() is PowerSocket:
			target = ray.get_collider()
	if target == null:
		return
	
	print("claiming socket ", target.get_path())
	held_socket = target
	held_socket.begin_hold(name.to_int())

func release_socket():
	if is_instance_valid(held_socket):
		held_socket.end_hold(name.to_int())
	held_socket = null
		
var last_interactable:interactable
		
func interact_check():
	if !is_instance_valid(last_interactable):
		last_interactable = null
	var ray:RayCast3D = plr_head.interact_ray
	var collider:Object = null
	var interactable_object:interactable = null
	if ray.is_colliding():
		collider = ray.get_collider()
		if is_instance_valid(collider) and collider.has_method("interact"):
			interactable_object = collider
			last_interactable = interactable_object
			plr_head.allow_interact(last_interactable.KEY, true)
	if Input.is_action_pressed("left_click"):
		if interactable_object != null:
			interactable_object.interact(self)
	elif Input.is_action_just_released("left_click") or !ray.is_colliding() or collider != last_interactable:
		var key:String = ""
		if last_interactable != null:
			last_interactable.lose_focus()
			key = last_interactable.KEY
		plr_head.allow_interact(key, false)
#endregion
		
#region monster abilities

func ability_check():
	fling_object()
	gravity_flip()
	pass
	

func attack():
	$Damager._damage()
	
	
var grab_held = false

var fling_target:flingable_object
		
func fling_object():
	if !monster: return
	var ray:RayCast3D=plr_head.monster_grab_ray
	
	if grab_held:
		if !fling_target.cooldown:
			$selection_ring.visible = true
			$selection_ring.global_position = fling_target.global_position
		if fling_target.global_position.distance_to(global_position) > 25:
				grab_held = false
				$selection_ring.visible = false
				fling_target = null
	if Input.is_action_just_pressed("grab") and !grab_held:
		if ray.is_colliding():
			if ray.get_collider().owner.has_method("_pull_and_throw"):
				fling_target = ray.get_collider().owner
				grab_held = true

				
	elif Input.is_action_just_pressed("grab") and grab_held:
		if fling_target != null:
			grab_held = false
			$selection_ring.visible = false
			ray.force_raycast_update()
			await get_tree().physics_frame
			if ray.is_colliding():
				if ray.get_collider().is_class("CharacterBody3D"):
					GDSync.call_func_all(fling_target._pull_and_throw,global_position,ray.get_collision_point(),26,4,self.get_path(),ray.get_collider().get_path())
				else:
					GDSync.call_func_all(fling_target._pull_and_throw,global_position,ray.get_collision_point(),16,4,self.get_path(),"")	
			else:
				GDSync.call_func_all(fling_target._pull_and_throw,global_position,to_global(ray.target_position),12,4,self.get_path(),"")	
			fling_target = null
			
func gravity_flip():
	if Input.is_action_just_pressed("grav"):
		print("grav 1")
		GDSync.emit_signal_remote_all(Network.unfreeze)
		if $gravity_area/CollisionShape3D.disabled == true:
			print("grav 2")
			GDSync.call_func_all(sync_grav_vis,true)
			await get_tree().physics_frame
			print($gravity_area.get_overlapping_bodies())
			var plr_array:Array=Network.plr_node_finder($gravity_area.get_overlapping_bodies())
			await get_tree().physics_frame
			print(plr_array)
			for plr:player in plr_array:
				if plr.gravity_state == 1:
					print(GDSync.get_gdsync_owner(plr))
					GDSync.call_func_on(GDSync.get_gdsync_owner(plr),plr.change_gravity_state,1)
					GDSync.call_func_on(GDSync.get_gdsync_owner(plr),GeneralScreen.chaos,true)
		else:
			GDSync.call_func_all(sync_grav_vis,false)
		
	if !$gravity_area/CollisionShape3D.disabled:
		var plr_array:Array=Network.plr_node_finder($gravity_area.get_overlapping_bodies())
		for plr:player in plr_array:
			if plr.gravity_state == 1:
				GDSync.call_func_on(GDSync.get_gdsync_owner(plr),plr.change_gravity_state,-1)
				GDSync.call_func_on(GDSync.get_gdsync_owner(plr),GeneralScreen.chaos,true)
					
func sync_grav_vis(on:bool):
	var shape:CollisionShape3D=grav_area
	if on:
		shape.disabled = false
		shape.visible = true
	else:
		shape.disabled = true
		shape.visible = false
		
	
func change_gravity_state(to:int):
	gravity_state = to
	GDSync.sync_var(self,"gravity_state")
	if gravity_state == 1:
		up_direction = Vector3.UP
		create_tween().tween_property(self,"global_rotation_degrees:z",0,1)
		#global_rotation_degrees.z = 0
	elif gravity_state == -1:
		up_direction = Vector3.DOWN
		create_tween().tween_property(self,"global_rotation_degrees:z",180,1)
		#global_rotation_degrees.z = 180


func _on_gravity_area_body_exited(body: Node3D) -> void:
	if Network.name_is_player(body.name.to_int()):
		var plr:player=body
		if plr.gravity_state == -1:
			GDSync.call_func_on(GDSync.get_gdsync_owner(plr),plr.change_gravity_state,1)
			GDSync.call_func_on(GDSync.get_gdsync_owner(plr),GeneralScreen.chaos,false)
	pass # Replace with function body.


func _on_gravity_area_body_entered(body: Node3D) -> void:
	if monster:
		if body.is_class("RigidBody3D"):
			var grappable:flingable_object=body
			grappable.freeze_timer.start()
			grappable.freeze = false
	pass # Replace with function body.
	
#endregion

#region DEV

func _init_dev():
	Console.add_command("set_health",set_health_dev,["string"],1,"set health : SYNCED")

func set_health_dev(hp:String):
	print("hp to " + hp)
	health = hp.to_int()
	GDSync.sync_var(self,"health",true)
	if plr_head:
		plr_head.update_health(hp.to_int())
	
#endregion

#region Escape
func can_escape() -> bool:
	return !monster and !dead and !trapped

func current_state_text() -> String:
	var base := "Alive"
	var color := Color.WHITE
	if dead:
		return "Dead"
	elif trapped:
		base = "Trapped"
		color = Color(0.8, 0.4, 1.0)
	elif downed and picked_up:
		base = "Carried"
		color = Color(1.0, 0.6, 0.2)
	elif downed:
		base = "Downed"
		color = Color(1.0, 0.3, 0.3)
	
	if escaped:
		return "Escaped" if base == "Alive" else base + " + Escaped"
	return base

func update_state_ui():
	if !is_instance_valid(plr_head) or monster:
		return
	var text := current_state_text()
	var color := Color.WHITE
	match text:
		"Escaped": color = Color(0.4, 1.0, 0.4)
		"Downed", "Downed + Escaped": color = Color(1.0, 0.3, 0.3)
		"Carried", "Carried + Escaped": color = Color(1.0, 0.6, 0.2)
		"Trapped": color = Color(0.8, 0.4, 1.0)
		"Dead": color = Color(0.6, 0.6, 0.6)
	plr_head.update_state(text, color)

# Runs on the owner's machine only
func escape_check():
	var inside := false
	if can_escape():
		for z in get_tree().get_nodes_in_group("escape_zone"):
			if (z as Area3D).overlaps_body(self):
				inside = true
				break
	if inside != _escape_sent:
		_escape_sent = inside
		GDSync.call_func_all(set_escaped, inside)

# Runs on every client
func set_escaped(value:bool) -> void:
	if value and (monster or dead):
		return
	if escaped == value:
		return
	escaped = value
	escaped_changed.emit(value)

# For the future match logic
func is_out_of_play() -> bool:
	return !monster and (escaped or downed or dead or trapped)
	
# Alive = none of the other states apply
func is_alive_state() -> bool:
	return !monster and !dead and !downed and !trapped and !escaped and !picked_up

func has_won() -> bool:
	return !monster and escaped and !dead
#endregion

#region Carrying
func find_grab_target() -> Node3D:
	var cam := first_person_camera
	var fwd := -cam.global_transform.basis.z
	var best:Node3D = null
	var best_dot := 0.5
	for n in get_tree().get_nodes_in_group("genetic_material"):
		var item = n
		if item.carrier_id != 0:
			continue
		var to:Vector3 = item.global_position - cam.global_position
		if to.length() > grab_reach:
			continue
		var d := fwd.dot(to.normalized())
		if d > best_dot:
			best_dot = d
			best = item
	return best

# Returns true while right-click is busy with the cube, so rescue and sockets skip this frame
func carry_check(delta:float) -> bool:
	if !Input.is_action_pressed("right_click"):
		rc_consumed = false
		grab_hold = 0.0
	if monster:
		return false
	
	if carried_item != null:
		if Input.is_action_just_pressed("right_click"):
			rc_consumed = true
			carried_item.request_drop()
		return true
	if rc_consumed:
		return true
	
	var item := find_grab_target()
	if grab_hold > 0.0:
		if item == null or !Input.is_action_pressed("right_click"):
			grab_hold = 0.0
			cancel_rescue() # also hides the ring
			return false
		grab_hold += delta
		_update_rescue_ui(grab_hold / grab_time)
		if grab_hold >= grab_time:
			grab_hold = 0.0
			rc_consumed = true
			cancel_rescue()
			item.request_grab()
		return true
	
	if item != null and Input.is_action_just_pressed("right_click"):
		grab_hold = delta
		return true
	return false
#endregion

#region Tight space
# Called by TightSpace volumes. A counter lets overlapping volumes work together.
# While a leap is active (leap_body) the vent rules are skipped, but collisions stay on.
func tight_space_enter() -> void:
	if !monster:
		return
	tight_count += 1
	if tight_count == 1 and !leap_body:
		_set_crouch(true)

func tight_space_exit() -> void:
	if !monster:
		return
	tight_count = maxi(tight_count - 1, 0)
	if tight_count == 0 and !leap_body:
		_set_crouch(false)

func _ensure_capsule() -> void:
	if _capsule != null:
		return
	for c in get_children():
		if c is CollisionShape3D and c.shape is CapsuleShape3D:
			_body_shape = c
			_capsule = c.shape.duplicate() # never edit a resource shared with other players
			c.shape = _capsule
			_stand_height = _capsule.height
			_stand_radius = _capsule.radius
			_shape_stand_y = c.position.y
			break
	if is_instance_valid(plr_head):
		_head_stand_y = plr_head.position.y
	if player_mesh != null:
		_mesh_stand_y = player_mesh.position.y
		_mesh_stand_scale_y = player_mesh.scale.y
		_mesh_stand_scale = player_mesh.scale

# One place that sizes the body: normal, crouched (vents) or leaping
func _refresh_body() -> void:
	_ensure_capsule()
	if _capsule == null:
		return
	var h_ratio := 1.0
	var r_ratio := 1.0
	if leap_body:
		h_ratio = leap_height_ratio
		r_ratio = leap_radius_ratio
	elif crouched:
		h_ratio = crouch_height_ratio
	
	var new_r := maxf(_stand_radius * r_ratio, 0.05)
	var new_h := maxf(_stand_height * h_ratio, new_r * 2.0 + 0.01)
	var drop := _stand_height - new_h
	_capsule.radius = new_r
	_capsule.height = new_h
	_body_shape.position.y = _shape_stand_y - drop / 2.0 # feet stay on the floor
	
	if _crouch_tween:
		_crouch_tween.kill()
	_crouch_tween = create_tween().set_parallel(true)
	if is_instance_valid(plr_head):
		_crouch_tween.tween_property(plr_head, "position:y", _head_stand_y - drop, 0.15)
	if player_mesh != null:
		var k := new_h / _stand_height
		_crouch_tween.tween_property(player_mesh, "scale", Vector3(_mesh_stand_scale.x * r_ratio, _mesh_stand_scale.y * k, _mesh_stand_scale.z * r_ratio), 0.15)
		_crouch_tween.tween_property(player_mesh, "position:y", _mesh_stand_y - drop / 2.0, 0.15)

func _set_crouch(on:bool) -> void:
	if on == crouched:
		return
	crouched = on
	_refresh_body()
	
	var ap := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation(crouch_anim):
		if on:
			ap.play(crouch_anim)
		else:
			ap.play_backwards(crouch_anim)

# A monster ability (the leap) shrinks the body. Always call it with on=false to restore.
func set_leap_body(on:bool, height_ratio:float = 1.0, radius_ratio:float = 1.0) -> void:
	leap_body = on
	leap_height_ratio = height_ratio
	leap_radius_ratio = radius_ratio
	if on:
		_refresh_body()
	else:
		# Back to normal: crouch if we are inside a vent right now
		var should_crouch := tight_count > 0
		if should_crouch != crouched:
			_set_crouch(should_crouch)
		else:
			_refresh_body()
#endregion

#region Traversal
func find_trav_target() -> Node:
	var best:Node = null
	var best_d := 160.0
	for n in get_tree().get_nodes_in_group("traversal_node"):
		if n.state != 0: # only active nodes
			continue
		if global_position.distance_to(n.global_position) > trav_range:
			continue
		if first_person_camera.is_position_behind(n.global_position):
			continue
		var d := first_person_camera.unproject_position(n.global_position).distance_to(cross_hair_regular_pos)
		if d < best_d:
			best_d = d
			best = n
	return best

func update_trav_lock():
	trav_target = null
	if monster or downed or trapped or carried_item != null or trav_node != null:
		return
	if socket_target != null or find_rescue_nest() != null:
		return # sockets and rescues keep priority
	trav_target = find_trav_target()
	if trav_target != null:
		crosshair.position = first_person_camera.unproject_position(trav_target.global_position)
		crosshair.play("interact")

# Returns true while right-click is busy with a node
func trav_check(delta:float) -> bool:
	if monster:
		return false
	if trav_node == null:
		if trav_target == null or !Input.is_action_just_pressed("right_click"):
			return false
		if is_instance_valid(held_socket) or rescue_target != null or carried_item != null:
			return false
		if find_grab_target() != null:
			return false
		trav_node = trav_target
		trav_time = 0.0
		trav_speed = maxf(Vector2(velocity.x, velocity.z).length(), 8.0)
		trav_node.request_use()
		return true
	
	var n := trav_node
	if !is_instance_valid(n):
		trav_release(false)
		return false
	trav_time += delta
	if !Input.is_action_pressed("right_click") or n.state == 2 \
			or global_position.distance_to(n.global_position) > trav_range + 10.0:
		trav_release(true)
		return false
	if trav_time > 0.8 and n.user_id != name.to_int():
		trav_release(false) # the host refused (cooldown, sabotage or someone else was first)
		return false
	
	var to:Vector3 = n.global_position - global_position
	var dist := to.length()
	if dist <= trav_release_distance:
		trav_release(true) # close enough: detach and launch with the momentum you built
		return false
	dash_left = 0.0
	trav_speed = move_toward(trav_speed, trav_pull_speed, trav_accel * delta)
	velocity = to.normalized() * trav_speed
	return true

func trav_release(launch:bool) -> void:
	trav_node = null
	if !launch:
		velocity *= 0.3
		return
	var f := -global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	var s := clampf(trav_speed, trav_launch_min, trav_launch_max)
	velocity = f * s + Vector3.UP * 3.0
	bhop = true # lets you chain a b-hop straight out of the launch
	floor_counter = 0
#endregion

#region Grab handles
func find_handle_target() -> GrabHandle:
	var best:GrabHandle = null
	var best_d := socket_lock_sensitivity
	for n in get_tree().get_nodes_in_group("grab_handle"):
		var h := n as GrabHandle
		if h == null:
			continue
		if !h.is_ready():
			continue
		if h.handle_type == GrabHandle.HandleType.RUSH and h.end_point == null:
			continue
		if global_position.distance_to(h.global_position) > h.interaction_range:
			continue
		if first_person_camera.is_position_behind(h.global_position):
			continue
		var d := first_person_camera.unproject_position(h.global_position).distance_to(cross_hair_regular_pos)
		if d < best_d:
			best_d = d
			best = h
	return best

func update_handle_lock():
	handle_target = null
	if monster or downed or trapped or carried_item != null or grab_handle != null:
		return
	if socket_target != null or trav_target != null or find_rescue_nest() != null:
		return # sockets, traversal nodes and rescues keep priority
	handle_target = find_handle_target()
	if handle_target != null:
		crosshair.position = first_person_camera.unproject_position(handle_target.global_position)
		crosshair.play("interact")

# movement() is skipped while attached, so keep its timers running
func handle_tick_timers(delta:float) -> void:
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	jump_lockout = maxf(jump_lockout - delta, 0.0)
	if plr_head:
		plr_head.update_dash(dash_cooldown, DASH_COOLDOWN)

# Returns true while right-click is busy with a handle
func handle_check(delta:float) -> bool:
	if monster:
		return false
	handle_cooldown_left = maxf(handle_cooldown_left - delta, 0.0)
	if grab_handle == null:
		if handle_target == null or !handle_target.is_ready() or !Input.is_action_just_pressed("right_click"):
			return false
		if is_instance_valid(held_socket) or rescue_target != null or carried_item != null or find_grab_target() != null:
			return false
		handle_attach(handle_target)
	if !is_instance_valid(grab_handle) or !Input.is_action_pressed("right_click"):
		handle_release()
		return false
	if grab_handle.handle_type == GrabHandle.HandleType.RUSH:
		if !_handle_rush_step(delta):
			return false
	else:
		var ok:bool = _handle_pull_step(delta) if handle_pulling else _handle_swing_step(delta)
		if !ok:
			return false
	return true

func handle_attach(h:GrabHandle) -> void:
	grab_handle = h
	dash_left = 0.0
	handle_t = 0.0
	handle_entry_vel = velocity
	handle_speed = clampf(Vector2(velocity.x, velocity.z).length(), 6.0, h.zipline_speed)
	handle_pulling = false
	if h.handle_type == GrabHandle.HandleType.AIR:
		if global_position.distance_to(h.global_position) > h.swing_radius + 0.2:
			handle_pulling = true # reel in first
			handle_speed = clampf(velocity.length(), 8.0, h.pull_speed)
		else:
			_swing_setup(h)

# Called when the swing actually begins (right away, or after the pull)
func _swing_setup(h:GrabHandle) -> void:
	var r0 := global_position - h.global_position
	handle_len = maxf(r0.length(), h.min_radius)
	
	# The swing starts on the side you came from
	var flat := Vector3(r0.x, 0, r0.z)
	if flat.length() > 0.3:
		handle_dir = flat.normalized()
	else:
		handle_dir = Vector3(transform.basis.z.x, 0, transform.basis.z.z).normalized()
	handle_phi = atan2(flat.length(), -r0.y * float(gravity_state))
	handle_expect = global_position
	
	# Keep the speed you came in with, along the direction of the swing
	var tangent:Vector3 = -handle_dir * cos(handle_phi) + Vector3.DOWN * float(gravity_state) * sin(handle_phi)
	var entry_speed:float = maxf(handle_entry_vel.dot(tangent), 0.0)
	handle_omega = entry_speed / handle_len
	handle_vmax = maxf(h.swing_speed, entry_speed)

func handle_release() -> void:
	if grab_handle == null:
		return
	if is_instance_valid(grab_handle):
		grab_handle.start_cooldown() # this handle is now gray for its cooldown time
	grab_handle = null
	handle_pulling = false
	bhop = true # keeps your momentum: no air braking after letting go
	floor_counter = 0
	
	# Reels you in toward the handle. Returns false when the grab is over.
func _handle_pull_step(delta:float) -> bool:
	var h := grab_handle
	var to:Vector3 = h.global_position - global_position
	var dist:float = to.length()
	handle_t += delta
	if handle_t > 1.5: # blocked by something on the way: give up
		handle_release()
		return false
	if dist <= h.swing_radius + 0.2:
		handle_pulling = false
		_swing_setup(h)
		return _handle_swing_step(delta) # the swing starts this same tick
	handle_speed = move_toward(handle_speed, h.pull_speed, h.pull_accel * delta)
	var step_speed:float = minf(handle_speed, (dist - h.swing_radius) / maxf(delta, 0.001))
	velocity = to.normalized() * step_speed
	return true

# Automatic arc from the side you came from to the far side. Returns false when the swing is over.
func _handle_swing_step(delta:float) -> bool:
	var h := grab_handle
	var pivot := h.global_position
	
	# Blocked by a wall or the floor? Let go instead of fighting it
	if global_position.distance_to(handle_expect) > 1.5:
		handle_release()
		return false
	
	handle_len = maxf(move_toward(handle_len, h.swing_radius, h.reel_speed * delta), h.min_radius)
	var rope := handle_len
	
	# The swing speeds up on its own, no input involved
	handle_omega = minf(handle_omega + (h.swing_acceleration / rope) * delta, handle_vmax / rope)
	handle_phi -= handle_omega * delta
	
	# Reached the far side: let go immediately, keeping the speed
	if handle_phi <= -deg_to_rad(h.release_angle):
		handle_release()
		return false
	
	# Point on the arc, and the velocity needed to reach it this tick (no teleporting)
	var target:Vector3 = pivot + handle_dir * (rope * sin(handle_phi)) + Vector3.DOWN * float(gravity_state) * (rope * cos(handle_phi))
	handle_expect = target
	velocity = ((target - global_position) / delta).limit_length(h.max_speed)
	return true

# Returns false when the ride is over (end reached)
func _handle_rush_step(delta:float) -> bool:
	var h := grab_handle
	var a := h.global_position
	var seg := h.path_end() - a
	var seg_len := seg.length()
	if seg_len < 0.1:
		handle_release()
		return false
	var path_dir := seg / seg_len
	var hand := global_position - h.hang_offset
	handle_t = maxf(handle_t, clampf((hand - a).dot(path_dir), 0.0, seg_len))
	if handle_t >= seg_len - 0.8:
		handle_release() # reached the end: detach, keeping the speed
		return false
	handle_speed = move_toward(handle_speed, h.zipline_speed, h.zipline_accel * delta)
	var target := a + path_dir * clampf(handle_t + 3.0, 0.0, seg_len) + h.hang_offset
	var to := target - global_position
	if to.length() > 0.05:
		velocity = to.normalized() * handle_speed
	else:
		velocity = path_dir * handle_speed
	return true
#endregion
