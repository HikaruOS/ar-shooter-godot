class_name Game
extends Node3D

## Бой: камера телефона фоном, 3D-оружие в руках, до четырёх игроков.

signal exit_requested

const SPEED := 3.4
const JOY_RADIUS := 130.0
const SPAWNS: Array = [Vector3(0, 0, -5), Vector3(5, 0, 0), Vector3(0, 0, 5), Vector3(-5, 0, 0)]
const BOT_ID := 99

var net: Net
var training := false
var my_id := 1

var weapon_index := 0
var ammo := 12
var hp := 100
var alive := true
var kills := 0
var deaths := 0

var cam: Camera3D
var player_root: Node3D
var weapon_pivot: Node3D
var weapon_model: Node3D
var camera_bg: TextureRect
var no_cam_label: Label
var feed_tries := 0

var players := {}
var joy_active := false
var joy_index := -1
var joy_center := Vector2.ZERO
var joy_vec := Vector2.ZERO
var look_index := -1
var look_last := Vector2.ZERO

var yaw := 0.0
var pitch := 0.0
var recoil := 0.0
var reloading := false
var reload_t := 0.0
var last_shot := -10.0
var firing := false
var bob := 0.0
var hurt_flash := 0.0

var hp_bar: ProgressBar
var ammo_label: Label
var weapon_label: Label
var score_label: Label
var feed_label: Label
var reload_bar: ProgressBar
var joy_base: ColorRect
var joy_knob: ColorRect
var feed_root: Control
var bot: Node3D

func _ready() -> void:
	_setup_world()
	_setup_camera_feed()
	_setup_hud()
	_setup_weapon(weapon_index)
	if net != null:
		net.event.connect(_on_net)
		net.status.connect(_on_status)
	if training:
		_spawn_bot()
	set_process(true)

func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.8)
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -35, 0)
	light.light_energy = 1.2
	add_child(light)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, 140, 0)
	fill.light_energy = 0.5
	fill.light_color = Color(1.0, 0.4, 0.75)
	add_child(fill)

	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.12, 0.17)
	mat.metallic = 0.1
	mat.roughness = 0.8
	floor_mesh.material_override = mat
	floor_mesh.position = Vector3(0, -1.7, 0)
	add_child(floor_mesh)

	player_root = Node3D.new()
	player_root.name = "Player"
	var spawn: Vector3 = SPAWNS[(my_id - 1) % SPAWNS.size()]
	player_root.position = spawn
	add_child(player_root)

	cam = Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	cam.fov = 78.0
	cam.current = true
	player_root.add_child(cam)

	weapon_pivot = Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	cam.add_child(weapon_pivot)

func _setup_camera_feed() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -2
	add_child(layer)
	camera_bg = TextureRect.new()
	camera_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	camera_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	camera_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	camera_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(camera_bg)
	_try_camera_feed()

func _try_camera_feed() -> void:
	if CameraServer.get_feed_count() > 0:
		var feed := CameraServer.get_feed(0)
		feed.feed_is_active = true
		var tex := CameraTexture.new()
		tex.camera_feed_id = feed.get_id()
		tex.which_feed = 0
		camera_bg.texture = tex
		camera_bg.visible = true
		if no_cam_label != null:
			no_cam_label.queue_free()
			no_cam_label = null
		return
	camera_bg.visible = false
	if no_cam_label == null:
		no_cam_label = Label.new()
		no_cam_label.text = "КАМЕРА НЕДОСТУПНА\nарена показана без фона"
		no_cam_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		no_cam_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		no_cam_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		no_cam_label.add_theme_color_override("font_color", Color(0.0, 0.9, 1.0, 0.7))
		no_cam_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		camera_bg.get_parent().add_child(no_cam_label)
	feed_tries += 1
	if feed_tries < 20:
		await get_tree().create_timer(1.0).timeout
		_try_camera_feed()

func _setup_weapon(index: int) -> void:
	if weapon_model != null:
		weapon_model.queue_free()
		weapon_model = null
	var w := Weapons.get_weapon(index)
	var scene: PackedScene = load(w["model"])
	if scene == null:
		return
	weapon_model = scene.instantiate()
	var s: float = w["scale"]
	weapon_model.scale = Vector3(s, s, s)
	weapon_model.rotation_degrees = Vector3(0, 90, -6)
	weapon_model.position = Vector3(0.26, -0.20, -0.52)
	weapon_pivot.add_child(weapon_model)
	ammo = int(w["mag"])
	reloading = false
	reload_t = 0.0
	if weapon_label != null:
		weapon_label.text = w["name"]
		weapon_label.add_theme_color_override("font_color", w["color"])

func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	feed_root = root

	hp_bar = ProgressBar.new()
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.show_percentage = false
	hp_bar.position = Vector2(28, 24)
	hp_bar.size = Vector2(320, 22)
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.add_theme_stylebox_override("fill", _bar_style(Color(0.0, 0.9, 1.0)))
	hp_bar.add_theme_stylebox_override("background", _bar_style(Color(0, 0, 0, 0.45)))
	root.add_child(hp_bar)

	score_label = Label.new()
	score_label.position = Vector2(28, 52)
	score_label.add_theme_font_size_override("font_size", 20)
	score_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	score_label.text = "УБИЙСТВ 0   СМЕРТЕЙ 0"
	root.add_child(score_label)

	weapon_label = Label.new()
	weapon_label.add_theme_font_size_override("font_size", 26)
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon_label.position = Vector2(-330, -230)
	weapon_label.size = Vector2(300, 40)
	root.add_child(weapon_label)

	ammo_label = Label.new()
	ammo_label.add_theme_font_size_override("font_size", 44)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_label.position = Vector2(-330, -190)
	ammo_label.size = Vector2(300, 60)
	ammo_label.add_theme_color_override("font_color", Color(0.9, 0.98, 1.0))
	root.add_child(ammo_label)

	reload_bar = ProgressBar.new()
	reload_bar.max_value = 100
	reload_bar.value = 0
	reload_bar.show_percentage = false
	reload_bar.set_anchors_preset(Control.PRESET_CENTER)
	reload_bar.position = Vector2(-140, 90)
	reload_bar.size = Vector2(280, 12)
	reload_bar.visible = false
	reload_bar.add_theme_stylebox_override("fill", _bar_style(Color(1.0, 0.18, 0.58)))
	reload_bar.add_theme_stylebox_override("background", _bar_style(Color(0, 0, 0, 0.5)))
	root.add_child(reload_bar)

	feed_label = Label.new()
	feed_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	feed_label.position = Vector2(-300, 20)
	feed_label.size = Vector2(600, 30)
	feed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feed_label.add_theme_font_size_override("font_size", 18)
	feed_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.7))
	root.add_child(feed_label)

	var fire := Button.new()
	fire.text = "ОГОНЬ"
	fire.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fire.position = Vector2(-190, -190)
	fire.size = Vector2(160, 160)
	fire.add_theme_font_size_override("font_size", 22)
	fire.add_theme_color_override("font_color", Color(1, 1, 1))
	fire.add_theme_stylebox_override("normal", _circle_style(Color(1.0, 0.18, 0.58, 0.22)))
	fire.add_theme_stylebox_override("hover", _circle_style(Color(1.0, 0.18, 0.58, 0.32)))
	fire.add_theme_stylebox_override("pressed", _circle_style(Color(1.0, 0.18, 0.58, 0.5)))
	fire.button_down.connect(func() -> void: firing = true)
	fire.button_up.connect(func() -> void: firing = false)
	root.add_child(fire)

	var reload := Button.new()
	reload.text = "ПЕРЕЗ."
	reload.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	reload.position = Vector2(-330, -120)
	reload.size = Vector2(120, 76)
	reload.add_theme_font_size_override("font_size", 16)
	reload.add_theme_color_override("font_color", Color(0.0, 0.9, 1.0))
	reload.add_theme_stylebox_override("normal", _circle_style(Color(0.0, 0.9, 1.0, 0.14)))
	reload.add_theme_stylebox_override("pressed", _circle_style(Color(0.0, 0.9, 1.0, 0.32)))
	reload.pressed.connect(_start_reload)
	root.add_child(reload)

	var switch_w := Button.new()
	switch_w.text = "СМЕНА"
	switch_w.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	switch_w.position = Vector2(-150, 20)
	switch_w.size = Vector2(120, 54)
	switch_w.add_theme_font_size_override("font_size", 16)
	switch_w.add_theme_color_override("font_color", Color(0.0, 0.9, 1.0))
	switch_w.add_theme_stylebox_override("normal", _circle_style(Color(0.0, 0.9, 1.0, 0.14)))
	switch_w.pressed.connect(_next_weapon)
	root.add_child(switch_w)

	var exit := Button.new()
	exit.text = "ВЫЙТИ"
	exit.position = Vector2(360, 20)
	exit.size = Vector2(110, 46)
	exit.add_theme_font_size_override("font_size", 14)
	exit.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	exit.add_theme_stylebox_override("normal", _circle_style(Color(1, 1, 1, 0.08)))
	exit.pressed.connect(func() -> void: exit_requested.emit())
	root.add_child(exit)

	joy_base = ColorRect.new()
	joy_base.color = Color(0.0, 0.9, 1.0, 0.12)
	joy_base.size = Vector2(JOY_RADIUS * 2, JOY_RADIUS * 2)
	joy_base.visible = false
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_base)

	joy_knob = ColorRect.new()
	joy_knob.color = Color(0.0, 0.9, 1.0, 0.45)
	joy_knob.size = Vector2(74, 74)
	joy_knob.visible = false
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_knob)

	_update_hud()

func _bar_style(color: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = color
	st.set_corner_radius_all(6)
	return st

func _circle_style(color: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = color
	st.border_color = Color(color.r, color.g, color.b, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(60)
	return st

func _process(delta: float) -> void:
	if net != null and net.my_id > 0 and net.mode == "lan_client":
		my_id = net.my_id
	_apply_gyro(delta)
	cam.rotation.x = pitch
	player_root.rotation.y = yaw
	_move(delta)
	_animate_weapon(delta)
	_update_reload(delta)
	if firing:
		_shoot()
	if net != null and net.is_active() and int(Time.get_ticks_msec() / 100) != _last_state_tick:
		_send_state()
	hurt_flash = max(0.0, hurt_flash - delta * 2.0)
	if feed_root != null and hurt_flash > 0.01:
		feed_root.modulate = Color(1.0, 1.0 - hurt_flash * 0.5, 1.0 - hurt_flash * 0.5)
	elif feed_root != null:
		feed_root.modulate = Color.WHITE

var _last_state_tick := -1

func _apply_gyro(delta: float) -> void:
	var g := Input.get_gyroscope()
	if g.length() < 0.08:
		return
	yaw -= g.y * delta * 1.1
	pitch = clamp(pitch - g.x * delta * 1.1, -1.15, 1.15)

func _move(delta: float) -> void:
	if joy_vec.length() < 0.12:
		return
	var dir := Vector3(joy_vec.x, 0, -joy_vec.y)
	dir = Basis(Vector3.UP, yaw) * dir
	player_root.position += dir.normalized() * SPEED * delta * min(1.0, joy_vec.length())
	bob += delta * 9.0

func _animate_weapon(delta: float) -> void:
	if weapon_model == null:
		return
	recoil = max(0.0, recoil - delta * 5.5)
	var sway_x: float = sin(bob) * 0.012
	var sway_y: float = absf(cos(bob)) * 0.010
	var idle: float = sin(Time.get_ticks_msec() / 1000.0 * 1.4) * 0.004
	var dip := 0.0
	if reloading:
		dip = sin(clamp(reload_t / max(0.01, float(Weapons.get_weapon(weapon_index)["reload"])), 0.0, 1.0) * PI) * 0.22
	weapon_model.position = Vector3(0.26 + sway_x, -0.20 + sway_y - dip + idle + recoil * 0.035, -0.52 + recoil * 0.06)
	weapon_model.rotation_degrees = Vector3(-recoil * 7.0 - dip * 60.0, 90, -6)

func _start_reload() -> void:
	var w := Weapons.get_weapon(weapon_index)
	if reloading or ammo >= int(w["mag"]):
		return
	reloading = true
	reload_t = 0.0
	reload_bar.visible = true

func _update_reload(delta: float) -> void:
	if not reloading:
		return
	var w := Weapons.get_weapon(weapon_index)
	reload_t += delta
	var total := float(w["reload"])
	reload_bar.value = clamp(reload_t / total * 100.0, 0.0, 100.0)
	if reload_t >= total:
		reloading = false
		ammo = int(w["mag"])
		reload_bar.visible = false
	_update_hud()

func _shoot() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var w := Weapons.get_weapon(weapon_index)
	if reloading:
		return
	if ammo <= 0:
		_start_reload()
		return
	if now - last_shot < float(w["interval"]):
		return
	ammo -= 1
	last_shot = now
	recoil = 1.0
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 150.0)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		_update_hud()
		return
	var collider: Object = hit.get("collider")
	if collider != null and collider.has_meta("player_id"):
		var target := int(collider.get_meta("player_id"))
		if target != my_id:
			_register_hit(target, int(w["damage"]))
	_update_hud()

func _register_hit(target: int, damage: int) -> void:
	if target == BOT_ID and training:
		_damage_bot(damage)
		return
	if net != null and net.is_active():
		net.send({"t": "shoot", "to": target, "dmg": damage})

func _send_state() -> void:
	_last_state_tick = int(Time.get_ticks_msec() / 100)
	net.send({
		"t": "st",
		"id": my_id,
		"x": player_root.position.x,
		"z": player_root.position.z,
		"hp": hp
	})

func _on_net(data: Dictionary) -> void:
	var kind := String(data.get("t", ""))
	var sender := int(data.get("from", 0))
	match kind:
		"st":
			var id := int(data.get("id", sender))
			if id == my_id or id <= 0:
				return
			_upsert_remote(id, float(data.get("x", 0.0)), float(data.get("z", 0.0)), int(data.get("hp", 100)))
		"shoot":
			if int(data.get("to", -1)) == my_id:
				_take_damage(int(data.get("dmg", 0)), sender)
				if net != null and net.is_active():
					net.send({"t": "hp", "id": my_id, "hp": hp})
		"hp":
			var id := int(data.get("id", -1))
			if id != my_id:
				_upsert_remote(id, null, null, int(data.get("hp", 100)))
		"leave":
			_remove_remote(int(data.get("id", -1)))

func _take_damage(damage: int, by: int) -> void:
	if not alive or damage <= 0:
		return
	hp = max(0, hp - damage)
	hurt_flash = 1.0
	_update_hud()
	if hp == 0:
		alive = false
		deaths += 1
		_feed("Тебя вальнул игрок " + str(by))
		await get_tree().create_timer(2.5).timeout
		_respawn()

func _respawn() -> void:
	hp = 100
	alive = true
	var spawn: Vector3 = SPAWNS[(my_id - 1) % SPAWNS.size()]
	player_root.position = spawn
	_update_hud()

func _upsert_remote(id: int, x: Variant, z: Variant, remote_hp: int) -> void:
	if not players.has(id):
		players[id] = _make_remote(id)
	var node: Node3D = players[id]
	if x != null and z != null:
		node.position = Vector3(float(x), 0.0, float(z))
	node.visible = remote_hp > 0
	var tag: Label3D = node.get_node_or_null("Tag")
	if tag != null:
		tag.text = "ИГРОК %d  %d" % [id, remote_hp]

func _make_remote(id: int) -> Node3D:
	var root := Node3D.new()
	root.name = "P" + str(id)
	var body := StaticBody3D.new()
	body.set_meta("player_id", id)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.85, 0)
	body.add_child(shape)
	root.add_child(body)
	var mesh := MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.38
	cap_mesh.height = 1.7
	mesh.mesh = cap_mesh
	mesh.position = Vector3(0, 0.85, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.85, 0.6, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = mat
	root.add_child(mesh)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.position = Vector3(0, 2.05, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.modulate = Color(0.0, 0.9, 1.0)
	tag.text = "ИГРОК " + str(id)
	root.add_child(tag)
	add_child(root)
	return root

func _remove_remote(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)

func _spawn_bot() -> void:
	bot = _make_remote(BOT_ID)
	bot.position = Vector3(2, 0, 2)

func _damage_bot(damage: int) -> void:
	if bot == null:
		return
	bot_hp = max(0, bot_hp - damage)
	var tag: Label3D = bot.get_node_or_null("Tag")
	if tag != null:
		tag.text = "ТРЕНАЖЁР %d" % bot_hp
	bot_flash = 0.2
	if bot_hp == 0:
		kills += 1
		_feed("Тренажёр уничтожен")
		bot_hp = 100
		bot.position = Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		_update_hud()

var bot_hp := 100
var bot_flash := 0.0

func _next_weapon() -> void:
	weapon_index = (weapon_index + 1) % Weapons.count()
	_setup_weapon(weapon_index)
	_update_hud()

func _on_status(text: String) -> void:
	_feed(text)

func _feed(text: String) -> void:
	if feed_label == null:
		return
	feed_label.text = text
	await get_tree().create_timer(2.5).timeout
	if feed_label != null:
		feed_label.text = ""

func _update_hud() -> void:
	if hp_bar == null:
		return
	hp_bar.value = hp
	ammo_label.text = "%d / %d" % [ammo, int(Weapons.get_weapon(weapon_index)["mag"])]
	score_label.text = "УБИЙСТВ %d   СМЕРТЕЙ %d" % [kills, deaths]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if pos.x < get_viewport().get_visible_rect().size.x * 0.45 and not joy_active:
				joy_active = true
				joy_index = event.index
				joy_center = pos
				joy_vec = Vector2.ZERO
				_show_joy(pos, true)
			elif look_index < 0:
				look_index = event.index
				look_last = pos
		else:
			if event.index == joy_index:
				joy_active = false
				joy_index = -1
				joy_vec = Vector2.ZERO
				_show_joy(Vector2.ZERO, false)
			if event.index == look_index:
				look_index = -1
	elif event is InputEventScreenDrag:
		if event.index == joy_index:
			joy_vec = (event.position - joy_center) / JOY_RADIUS
			if joy_vec.length() > 1.0:
				joy_vec = joy_vec.normalized()
			_show_joy(joy_center, true)
			_show_knob(event.position)
		elif event.index == look_index:
			var d: Vector2 = event.position - look_last
			look_last = event.position
			yaw -= d.x * 0.0032
			pitch = clamp(pitch - d.y * 0.0032, -1.15, 1.15)

func _show_joy(center: Vector2, on: bool) -> void:
	if joy_base == null:
		return
	joy_base.visible = on
	joy_knob.visible = on
	if on:
		joy_base.position = center - Vector2(JOY_RADIUS, JOY_RADIUS)
		_show_knob(center)

func _show_knob(pos: Vector2) -> void:
	if joy_knob == null:
		return
	var offset := (pos - joy_center).limit_length(JOY_RADIUS)
	joy_knob.position = joy_center + offset - Vector2(37, 37)
