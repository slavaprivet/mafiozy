class_name WalkPreviewPlayer
extends CharacterBody3D
## Local migration preview only: no health, inventory, ownership or persistence.

@export_file("*.glb", "*.tscn") var hero_scene_path: String = "res://assets/hero.glb"
@export var model_target_height: float = 1.9
## Imported glTF characters face +Z; the movement heading uses Godot's -Z.
@export var visual_yaw_degrees: float = 180.0
@export var walk_speed: float = 4.0
@export var run_speed: float = 6.8
@export var acceleration: float = 18.0
@export var jump_speed: float = 5.2
@export var mouse_sensitivity: float = 0.003
@export var camera_distance: float = 5.119570294468082 # Walk world initial orbit: Vector3(3,1.1,4).length().
## DSH_NET: тело чужого игрока. Камера не становится текущей, Input не читается,
## позиция и heading приходят из сети, а поза считается из присланной скорости —
## поэтому чужая ходьба выглядит так же, как своя, без синхронизации костей.
@export var net_avatar: bool = false
var _net_target := Vector3.ZERO
var _net_yaw: float = 0.0
var _net_aim: float = 0.0
var _net_velocity := Vector3.ZERO
var _net_grounded: bool = true
var _net_have_state: bool = false

const ACTION_LEFT: StringName = &"preview_move_left"
const ACTION_RIGHT: StringName = &"preview_move_right"
const ACTION_FORWARD: StringName = &"preview_move_forward"
const ACTION_BACK: StringName = &"preview_move_back"
const ACTION_RUN: StringName = &"preview_run"
const ACTION_JUMP: StringName = &"preview_jump"
const ACTION_CAPTURE: StringName = &"preview_capture_mouse"
const LocomotionPose = preload("res://scripts/preview_locomotion.gd")
const AirbornePose = preload("res://scripts/preview_airborne.gd")
const DivePose = preload("res://scripts/preview_dive.gd")
const DropkickMotion = preload("res://scripts/combat/player_dropkick_motion.gd")
const ContactImpulse = preload("res://scripts/combat/player_contact_impulse.gd")
const InjuryLocomotion32 = preload("res://scripts/character/injury_locomotion32.gd")
const SOURCE_JUMP_RADIUS := 0.36

var _visual: Node3D
var _yaw_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _camera_visual_hidden := false
var _gravity: float = 9.8
var _heading: float = 0.0
var _camera_yaw: float = 0.0
var _camera_pitch: float = -0.24
var _right_mouse_down: bool = false
var _free_mouse_look: bool = false
## DSH_SWORD_PROTO: while the prototype sword is steered (LMB held) the same
## mouse motion must not also turn the camera.
var _sword_lock: bool = false
## DSH_SWORD_PROTO: the prototype sword host registers itself here; while it is
## steering the blade it owns the mouse and the view stays put.
var _sword_host: Node = null
## The held bow owns render-facing; locomotion still owns translation and gait.
var _bow_host: Node = null
var _model_loaded: bool = false
var _model_error: String = ""
var _source_height: float = 0.0
var _model_scale: float = 1.0
var _mesh_count: int = 0
var _animation_names: PackedStringArray = PackedStringArray()
var _vertex_color_surfaces: int = 0
var _material_names: PackedStringArray = PackedStringArray()
var _locomotion: LocomotionPose
var _airborne: AirbornePose
var _pose_skeleton: Skeleton3D
var _pose_motion: Node3D
var _pose_authority: StringName = &"on_foot"
var _pose_epoch: int = 0
var _pose_revision: int = 0
## DSH_HORSE: while a mount owns the body the player KEEPS pose authority "on_foot",
## so every weapon path (melee hosts, bow, firearm presentation) stays live, but this
## controller no longer moves, jumps or applies gravity. The mount supplies the base
## seated pose and the weapon decorators are applied on top of it exactly as on foot.
var _mount_mode := false
var _vehicle_hold := false
## At a helm/gun station the body is held but must not play the vehicle walk:
## the wheel/gun takes the input, the man stands still.
var _station_hold := false
var _swimming := false
var _swim_level := 0.0
var _swim_phase := 0.0
var _mount_pose: RefCounted = null
var _mount_pace := 0.0
var _mount_phase := 0.0
var _mount_airborne := false
const MELEE_POSE_RECEIPT := &"melee_skin_pose"
var _pose_affine_active := false
var _pose_affine_globals: Array[Transform3D] = []
var _dive: RefCounted
var _jump: Dictionary = {}
var _contact_dropkick: RefCounted = DropkickMotion.new()
var _dropkick_vertical_velocity := 0.0
var _contact_impulse: RefCounted = ContactImpulse.new()
var _jump_pose: Dictionary = {}
var _jump_surface_guard: Callable
var _jump_event_consumed: bool = false
var _jump_key_down: bool = false
var _jump_actual_velocity := Vector3.ZERO
var _jump_permission_shape: CapsuleShape3D
var _jump_query: PhysicsShapeQueryParameters3D
var _jump_floor_ray: PhysicsRayQueryParameters3D
var _jump_ceiling_ray: PhysicsRayQueryParameters3D
var _jump_physics_visible: bool = true
var _source_falling: bool = false
var _hit_pose_decorator: Callable
var _throw_pose_decorator: Callable
var _melee_practice: Node
var _ship_climb_state: Dictionary = {}
var _ship_climb_provider: RefCounted
var _weapon_host: Node
var _corpse_contact_sampler: RefCounted
var _ground_move_frame: int = -1
var _ground_move_serial: int = 0
var _ground_move_pose_epoch: int = -1
var _ground_move_start := Vector3.ZERO
var _ground_move_end := Vector3.ZERO
var _ground_move_pressure: Dictionary = {}
var _final_dead_block_contract: Dictionary = {}
var _final_dead_pressure_enabled := false
var _injury32: RefCounted = InjuryLocomotion32.new()


## Only the actual completed normal movement path can publish this receipt.
## get_position_delta() alone can still describe an older physics frame.
func completed_ground_move_receipt() -> Dictionary:
	if not Engine.is_in_physics_frame() or _ground_move_frame != Engine.get_physics_frames() or _ground_move_pose_epoch != _pose_epoch or _pose_authority != &"on_foot": return {}
	return {"frame":_ground_move_frame, "serial":_ground_move_serial, "pose_epoch":_ground_move_pose_epoch, "start":_ground_move_start, "end":_ground_move_end}


## Optional public NPC contact owner; no queries when unbound.
func set_final_dead_contact_owner(ready_hook: Callable, admit_hook: Callable) -> bool:
	if _final_dead_pressure_enabled: return false
	_corpse_contact_sampler = null
	if not ready_hook.is_valid() or not admit_hook.is_valid(): return false
	var sampler: RefCounted = load("res://scripts/player_corpse_contact.gd").new()
	if not sampler.configure(ready_hook, admit_hook): return false
	_corpse_contact_sampler = sampler
	return true


## Startup negotiation is read-only for physics filters. Support probes keep
## their original world mask; activation happens after the owner is registered.
func prepare_final_dead_block_contract(contract: Dictionary) -> bool:
	if _final_dead_pressure_enabled or not _final_dead_block_contract.is_empty() or _ground_move_serial != 0: return false
	if _pose_authority != &"on_foot" or collision_layer != 2 or collision_mask != 1 or not _jump.is_empty(): return false
	if not _valid_final_dead_block_contract(contract): return false
	_final_dead_block_contract = contract.duplicate(true)
	return true


func _valid_final_dead_block_contract(contract: Dictionary) -> bool:
	var expected := {"ok":true, "schema":"npc_final_dead_contact/v2", "blocking_bit":1024, "part_layer":1280, "part_mask":257, "player_layer":2, "world_support_mask":1, "movement_mask":1025, "engine_hash":"ed1daf0bf001b61586d9930840f2f1394092c079", "physics_backend":"GodotPhysics3D"}
	for key: String in expected:
		if not contract.has(key) or typeof(contract[key]) != typeof(expected[key]) or contract[key] != expected[key]: return false
	if str(Engine.get_version_info().get("hash", "")) != expected.engine_hash: return false
	return str(ProjectSettings.get_setting("physics/3d/physics_engine", "DEFAULT")) in ["DEFAULT", "GodotPhysics3D"]


## The NPC port reads this itself during configure; it does not trust a caller's
## request to assert that root negotiated or activated a different movement mask.
func final_dead_block_contract_receipt() -> Dictionary:
	if _final_dead_block_contract.is_empty(): return {}
	return {"contract":_final_dead_block_contract.duplicate(true), "active":_final_dead_pressure_enabled, "actor_instance_id":get_instance_id(), "actor_rid":get_rid(), "actor_layer":collision_layer, "actor_mask":collision_mask}


func set_final_dead_pressure_owner(ready_hook: Callable, admit_hook: Callable, contract: Dictionary) -> bool:
	# No late retry under a seat/physical authority, no partial mask commit, and
	# no runtime v2-to-v1 fallback that could leave another owner's saved mask stale.
	if _final_dead_pressure_enabled or _final_dead_block_contract.is_empty() or not _valid_final_dead_block_contract(contract): return false
	for key: String in ["schema", "blocking_bit", "part_layer", "part_mask", "player_layer", "world_support_mask", "movement_mask", "engine_hash", "physics_backend"]:
		if contract[key] != _final_dead_block_contract[key]: return false
	if _pose_authority != &"on_foot" or not _jump.is_empty() or _source_falling or collision_layer != 2 or collision_mask != 1: return false
	if _jump_query == null or _jump_floor_ray == null or _jump_ceiling_ray == null: return false
	if _jump_query.collision_mask != 1 or _jump_floor_ray.collision_mask != 1 or _jump_ceiling_ray.collision_mask != 1: return false
	var sampler: RefCounted = load("res://scripts/player_corpse_contact_v2.gd").new()
	if not sampler.configure(ready_hook, admit_hook, contract): return false
	# Transport/physical support queries were already built from world1. Their
	# movement masks are saved at authority entry and now capture1025 normally.
	collision_mask = int(contract.movement_mask)
	platform_floor_layers = platform_floor_layers & int(contract.world_support_mask)
	platform_wall_layers = 0
	_corpse_contact_sampler = sampler
	_final_dead_pressure_enabled = true
	_ground_move_pressure.clear()
	return true


func _ground_pressure_controls_allowed() -> bool:
	if not _free_mouse_look or _pose_authority != &"on_foot" or not _jump.is_empty() or _text_control_focused(): return false
	if is_instance_valid(_weapon_host) and _weapon_host.controls_blocked(): return false
	if DisplayServer.get_name() != "headless":
		var window := get_window()
		if not is_instance_valid(window) or not window.visible or window.mode == Window.MODE_MINIMIZED or not window.has_focus() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return false
	return true


func _capture_ground_pressure(direction: Vector3, delta: float, controls_allowed: bool) -> void:
	if not _final_dead_pressure_enabled or not Engine.is_in_physics_frame(): return
	if not direction.is_finite() or not velocity.is_finite() or not is_finite(delta) or delta <= 0.0 or delta > 0.1: return
	var capsule: CollisionShape3D = get_node_or_null("PlayerCapsule")
	if not is_instance_valid(capsule) or capsule.disabled or not capsule.shape is CapsuleShape3D: return
	_ground_move_pressure = {"schema":"player_completed_ground_pressure/v2", "captured_frame":Engine.get_physics_frames(), "captured_epoch":_pose_epoch, "expected_serial":_ground_move_serial + 1,
		"pre_velocity":velocity, "input_direction":direction, "grounded_before":is_on_floor(), "controls_allowed":controls_allowed and _ground_pressure_controls_allowed(), "delta":delta,
		"actor_instance_id":get_instance_id(), "actor_rid":get_rid(), "world_rid":get_world_3d().space, "capsule_instance_id":capsule.get_instance_id(), "capsule_shape_id":capsule.shape.get_instance_id(),
		"capsule_transform":capsule.global_transform, "capsule_local_transform":capsule.transform, "capsule_height":capsule.shape.height, "capsule_radius":capsule.shape.radius, "actor_layer":collision_layer, "actor_mask":collision_mask}


func _seal_ground_pressure() -> void:
	if _ground_move_pressure.is_empty(): return
	var capsule: CollisionShape3D = get_node_or_null("PlayerCapsule")
	if not is_instance_valid(capsule): _ground_move_pressure.clear(); return
	_ground_move_pressure["capsule_end_transform"] = capsule.global_transform
	_ground_move_pressure["native_position_delta"] = get_position_delta()
	_ground_move_pressure["native_last_motion"] = get_last_motion()
	_ground_move_pressure["native_real_velocity"] = get_real_velocity()
	_ground_move_pressure["native_slide_count"] = get_slide_collision_count()


## Read-only evidence from the single completed ordinary move. V1 receipt and
## serial are unchanged. No evidence survives tick/authority/capsule replacement.
func completed_ground_pressure_receipt() -> Dictionary:
	var move := completed_ground_move_receipt()
	if not _final_dead_pressure_enabled or move.is_empty() or _ground_move_pressure.is_empty() or not _ground_pressure_controls_allowed(): return {}
	var saved := _ground_move_pressure
	if not saved.has("capsule_end_transform") or move.frame != saved.captured_frame or move.pose_epoch != saved.captured_epoch or move.serial != saved.expected_serial or move.end != global_position: return {}
	if collision_layer != 2 or collision_mask != 1025 or saved.actor_layer != collision_layer or saved.actor_mask != collision_mask or saved.world_rid != get_world_3d().space: return {}
	var capsule: CollisionShape3D = get_node_or_null("PlayerCapsule")
	if not is_instance_valid(capsule) or capsule.is_queued_for_deletion() or capsule.disabled or not capsule.shape is CapsuleShape3D: return {}
	if capsule.get_instance_id() != saved.capsule_instance_id or capsule.shape.get_instance_id() != saved.capsule_shape_id or capsule.transform != saved.capsule_local_transform or capsule.global_transform != saved.capsule_end_transform: return {}
	if capsule.shape.height != saved.capsule_height or capsule.shape.radius != saved.capsule_radius: return {}
	var expected_capsule: Transform3D = saved.capsule_transform
	expected_capsule.origin += move.end - move.start
	if not capsule.global_transform.is_equal_approx(expected_capsule): return {}
	if get_position_delta() != saved.native_position_delta or get_last_motion() != saved.native_last_motion or get_real_velocity() != saved.native_real_velocity or get_slide_collision_count() != saved.native_slide_count: return {}
	if not get_position_delta().is_equal_approx(move.end - move.start): return {}
	var current_axes := Input.get_vector(ACTION_LEFT, ACTION_RIGHT, ACTION_FORWARD, ACTION_BACK)
	if Basis(Vector3.UP, _camera_yaw) * Vector3(current_axes.x, 0.0, current_axes.y) != saved.input_direction: return {}
	move.merge(saved, false)
	return move


func completed_ground_slide_contact(slide_index: int, contact_index: int) -> Dictionary:
	var move := completed_ground_pressure_receipt()
	if move.is_empty() or slide_index < 0 or slide_index >= get_slide_collision_count(): return {}
	var hit := get_slide_collision(slide_index)
	if hit == null or contact_index < 0 or contact_index >= hit.get_collision_count(): return {}
	var capsule: CollisionShape3D = get_node_or_null("PlayerCapsule")
	if hit.get_local_shape(contact_index) != capsule: return {}
	var collider := hit.get_collider(contact_index) as CollisionObject3D
	if not is_instance_valid(collider) or collider.is_queued_for_deletion() or collider.get_world_3d() != get_world_3d(): return {}
	if collider.get_instance_id() != hit.get_collider_id(contact_index) or collider.get_rid() != hit.get_collider_rid(contact_index): return {}
	var point := hit.get_position(contact_index)
	var normal := hit.get_normal(contact_index)
	var body_velocity := hit.get_collider_velocity(contact_index)
	var depth := hit.get_depth()
	if not point.is_finite() or not normal.is_finite() or not body_velocity.is_finite() or not is_finite(depth) or depth < 0.0: return {}
	return {"frame":move.frame, "serial":move.serial, "pose_epoch":move.pose_epoch, "slide_index":slide_index, "contact_index":contact_index,
		"capsule_instance_id":capsule.get_instance_id(), "capsule_shape_id":capsule.shape.get_instance_id(), "collider_instance_id":hit.get_collider_id(contact_index),
		"collider_rid":hit.get_collider_rid(contact_index), "shape_index":hit.get_collider_shape_index(contact_index), "point":point, "normal":normal, "body_velocity":body_velocity, "depth":depth}


func _ready() -> void:
	name = "PreviewPlayer"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_ensure_input_actions()
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(46.0)
	floor_stop_on_slope = true
	up_direction = Vector3.UP
	collision_layer = 2
	collision_mask = 1
	_build_collision()
	_build_visual()
	_build_camera()
	_jump_permission_shape = CapsuleShape3D.new()
	_jump_permission_shape.radius = SOURCE_JUMP_RADIUS
	_jump_permission_shape.height = model_target_height
	_jump_query = PhysicsShapeQueryParameters3D.new()
	_jump_query.shape = _jump_permission_shape
	_jump_query.collision_mask = collision_mask
	_jump_query.exclude = [get_rid()]
	_jump_query.margin = 0.001
	_jump_floor_ray = PhysicsRayQueryParameters3D.new()
	_jump_floor_ray.collision_mask = collision_mask
	_jump_floor_ray.exclude = [get_rid()]
	_jump_ceiling_ray = PhysicsRayQueryParameters3D.new()
	_jump_ceiling_ray.collision_mask = collision_mask
	_jump_ceiling_ray.exclude = [get_rid()]
	# DSH_NET: аватар не должен ни перехватывать мышь, ни требовать фокуса окна.
	set_process_unhandled_input(not net_avatar)
	if net_avatar:
		set_process(false)
	set_mouse_captured(false)


func _build_collision() -> void:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.height = model_target_height
	shape.radius = 0.30
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = "PlayerCapsule"
	collider.shape = shape
	collider.position.y = model_target_height * 0.5
	add_child(collider)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "VisualHeading"
	_visual.rotation.y = deg_to_rad(visual_yaw_degrees)
	add_child(_visual)
	if not ResourceLoader.exists(hero_scene_path):
		_model_error = "Hero asset unavailable: " + hero_scene_path
		_build_missing_asset_marker()
		return
	var resource: Resource = load(hero_scene_path)
	var hero_scene: PackedScene = resource as PackedScene
	if hero_scene == null:
		_model_error = "Hero asset is not an imported PackedScene"
		_build_missing_asset_marker()
		return
	var hero_node: Node = hero_scene.instantiate()
	var hero: Node3D = hero_node as Node3D
	if hero == null:
		hero_node.free()
		_model_error = "Hero scene has no Node3D root"
		_build_missing_asset_marker()
		return
	var normalized: Node3D = Node3D.new()
	normalized.name = "UniformModelScale"
	var visual_motion: Node3D = Node3D.new()
	visual_motion.name = "LocomotionOffset"
	_visual.add_child(visual_motion)
	visual_motion.add_child(normalized)
	normalized.add_child(hero)
	# Merge actual imported mesh bounds in one coordinate space before scaling.
	var bounds: AABB = AABB()
	var have_bounds: bool = false
	var meshes: Array[Node] = hero.find_children("*", "MeshInstance3D", true, false)
	if hero is MeshInstance3D:
		meshes.push_front(hero)
	for node: Node in meshes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var to_model: Transform3D = normalized.global_transform.affine_inverse() * mesh_instance.global_transform
		var mesh_bounds: AABB = to_model * mesh_instance.get_aabb()
		bounds = bounds.merge(mesh_bounds) if have_bounds else mesh_bounds
		have_bounds = true
		_mesh_count += 1
	if not have_bounds or bounds.size.y <= 0.001 or not bounds.size.is_finite():
		normalized.queue_free()
		_model_error = "Hero asset has invalid mesh bounds"
		_build_missing_asset_marker()
		return
	_source_height = bounds.size.y
	_model_scale = model_target_height / _source_height
	normalized.scale = Vector3.ONE * _model_scale
	var center: Vector3 = bounds.get_center()
	normalized.position = Vector3(-center.x, -bounds.position.y, -center.z) * _model_scale
	_model_loaded = true
	_restore_authored_vertex_colors(meshes)
	# Embedded clips stay disabled; the canonical procedural gait owns this rig.
	var animation_players: Array[Node] = hero.find_children("*", "AnimationPlayer", true, false)
	for node: Node in animation_players:
		var animation_player: AnimationPlayer = node as AnimationPlayer
		for animation_name: String in animation_player.get_animation_list():
			if animation_name != "RESET" and not _animation_names.has(animation_name):
				_animation_names.append(animation_name)
		animation_player.stop()
	_locomotion = LocomotionPose.new()
	if not _locomotion.bind(hero, visual_motion):
		push_warning(str(_locomotion.get_status().get("error", "Locomotion bind failed")))
		return
	_pose_skeleton = hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_pose_motion = visual_motion
	_airborne = AirbornePose.new()
	if not _airborne.bind(hero, visual_motion):
		push_warning(str(_airborne.get_status().get("error", "Airborne bind failed")))
	_dive = DivePose.new()
	if not _dive.bind(hero, visual_motion):
		push_warning("Canonical source dive bind failed")
		_dive = null


func _restore_authored_vertex_colors(meshes: Array[Node]) -> void:
	# This GLB stores its actual palette in linear COLOR_0, not flat material
	# albedo. Godot's imported materials currently leave vertex albedo disabled.
	# Override instances with copies so imported/shared resources stay immutable.
	var copies: Dictionary = {}
	for node: Node in meshes:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface: int in range(instance.mesh.get_surface_count()):
			var original: BaseMaterial3D = instance.get_active_material(surface) as BaseMaterial3D
			if original == null or original.resource_name not in ["FABRIC", "HAIR", "SKIN", "TRIM"]:
				continue
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if colors.is_empty() or colors.size() != vertices.size():
				push_warning("Canonical hero surface lacks COLOR_0: " + str(instance.name))
				continue
			var material_id: int = original.get_instance_id()
			var restored: BaseMaterial3D = copies.get(material_id) as BaseMaterial3D
			if restored == null:
				restored = original.duplicate() as BaseMaterial3D
				restored.vertex_color_use_as_albedo = true
				restored.vertex_color_is_srgb = false
				copies[material_id] = restored
				_material_names.append(original.resource_name)
			instance.set_surface_override_material(surface, restored)
			_vertex_color_surfaces += 1


func _build_missing_asset_marker() -> void:
	# Explicit magenta diagnostic, never a silent replacement for the real hero.
	var marker: MeshInstance3D = MeshInstance3D.new()
	marker.name = "MISSING_HERO_ASSET"
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = 0.30
	mesh.height = model_target_height
	marker.mesh = mesh
	marker.position.y = model_target_height * 0.5
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.0, 0.65)
	marker.material_override = material
	_visual.add_child(marker)
	push_warning(_model_error)


func _build_camera() -> void:
	_yaw_pivot = Node3D.new()
	_yaw_pivot.name = "CameraYaw"
	_yaw_pivot.position.y = model_target_height * 0.79
	add_child(_yaw_pivot)
	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "CameraSpringArm"
	_spring_arm.spring_length = camera_distance
	# DSH_CASTLE: a narrow gate passage needs a bigger margin, or the arm grazes the door
	# and the camera ends up on the wrong side of it.
	_spring_arm.margin = 0.30
	# SHIP92: never collapse into the character's head when a wall is close.
	# The third-person arm ignores level collision; it may clip a wall but keeps
	# the requested over-the-shoulder view even in a small room.
	_spring_arm.collision_mask = 0
	# A sphere also protects near-plane corners at oblique walls.
	var camera_shape: SphereShape3D = SphereShape3D.new()
	camera_shape.radius = 0.24
	_spring_arm.shape = camera_shape
	_yaw_pivot.add_child(_spring_arm)
	_spring_arm.add_excluded_object(get_rid())
	_camera = Camera3D.new()
	_camera.name = "PlayerCamera"
	_camera.fov = 65.0
	_camera.near = 0.08
	_camera.far = 1600.0
	_spring_arm.add_child(_camera)
	# DSH_NET: у чужого игрока камера существует, но никогда не становится текущей.
	if not net_avatar:
		_camera.make_current()
	_update_camera_rotation()


# The registered sword host owns the live actor limb state and is replaced on respawn.
func _leg_support_scale50() -> float:
	if is_instance_valid(_sword_host) and _sword_host.has_method("player_leg_speed_scale50"):
		return float(_sword_host.player_leg_speed_scale50())
	return 1.0


## ---------------------------------------------------------------- mounted body
## The mount host calls these three functions. Mounted play deliberately keeps the
## ordinary "on_foot" authority: that is the single condition every weapon owner
## already checks, so melee, the shield, the bow and the firearm presentation behave
## exactly as they do on foot. Only translation and the base pose change.
func begin_mounted(pose_provider: RefCounted) -> bool:
	if _mount_mode or pose_provider == null or _pose_authority != &"on_foot":
		return false
	_mount_mode = true
	_mount_pose = pose_provider
	_jump.clear()
	_jump_pose.clear()
	_source_falling = false
	_contact_dropkick.cancel("mounted")
	_contact_impulse.clear()
	_jump_event_consumed = true
	_jump_key_down = false
	if _dive != null: _dive.reset()
	if _airborne != null: _airborne.reset()
	if _locomotion != null: _locomotion.reset_state()
	velocity = Vector3.ZERO
	_mount_pace = 0.0
	_mount_phase = 0.0
	_mount_airborne = false
	return true

func end_mounted() -> void:
	if not _mount_mode:
		return
	_mount_mode = false
	_mount_pose = null
	_jump_event_consumed = false
	_jump_key_down = false
	if _locomotion != null: _locomotion.reset_state()
	velocity = Vector3.ZERO

func set_mount_state(pace: float, phase: float, airborne: bool) -> void:
	if not _mount_mode:
		return
	_mount_pace = clampf(pace, 0.0, 1.0) if is_finite(pace) else 0.0
	_mount_phase = phase if is_finite(phase) else 0.0
	_mount_airborne = airborne

func is_mounted_player() -> bool:
	return _mount_mode

## The balloon owns translation, but unlike the horse it keeps the ordinary
## on-foot locomotion running so the character still idles, breathes and plays
## weapon poses while the basket moves him around.
var _vehicle_walk_phase := 0.0
var _vehicle_walk_base_y := 0.0
var _vehicle_walk_base_set := false
var _vehicle_walk_bones: Array[int] = []
var _vehicle_walk_rest: Array[Quaternion] = []

func _setup_vehicle_walk() -> void:
	if not _vehicle_walk_bones.is_empty():
		return
	if not is_instance_valid(_pose_skeleton):
		return
	for bone_name: String in ["thigh_l", "thigh_r", "shin_l", "shin_r", "upperarm_l", "upperarm_r"]:
		var bone: int = _pose_skeleton.find_bone(bone_name)
		_vehicle_walk_bones.append(bone)
		_vehicle_walk_rest.append(_pose_skeleton.get_bone_pose_rotation(bone) if bone >= 0 else Quaternion())

## Procedural walk in the basket: the balloon owns translation, so the on-foot
## locomotion is airborne and would otherwise stand still. This swings the legs
## and counter-swings the arms from the actual WASD input.
func _apply_vehicle_walk(delta: float, move: Vector2) -> void:
	_setup_vehicle_walk()
	if _vehicle_walk_bones.is_empty():
		return
	if not _vehicle_walk_base_set:
		_vehicle_walk_base_set = true
		var visual: Node3D = get("_visual") as Node3D
		if is_instance_valid(visual):
			_vehicle_walk_base_y = visual.position.y
	if move.length() < 0.05:
		# Stop the vehicle walk in an idle pose.  Previously the bones kept the
		# last swing angle, so a passenger on a moving ship looked as if he were
		# walking forever.
		for index: int in _vehicle_walk_bones.size():
			var bone: int = _vehicle_walk_bones[index]
			if bone >= 0 and index < _vehicle_walk_rest.size():
				_pose_skeleton.set_bone_pose_rotation(bone, _vehicle_walk_rest[index])
		_vehicle_walk_phase = 0.0
		var rest_visual: Node3D = get("_visual") as Node3D
		if is_instance_valid(rest_visual):
			rest_visual.position.y = lerpf(rest_visual.position.y, _vehicle_walk_base_y, minf(1.0, delta * 8.0))
		return
	_vehicle_walk_phase += delta * (6.5 + move.length() * 2.0)
	var swing := sin(_vehicle_walk_phase) * 0.55
	var visual_walk: Node3D = get("_visual") as Node3D
	if is_instance_valid(visual_walk):
		visual_walk.position.y = _vehicle_walk_base_y + absf(sin(_vehicle_walk_phase)) * 0.045
	var angles: Array[float] = [swing, -swing, -maxf(0.0, -swing) * 0.7, -maxf(0.0, swing) * 0.7, -swing * 0.8, swing * 0.8]
	for index: int in _vehicle_walk_bones.size():
		var bone: int = _vehicle_walk_bones[index]
		if bone < 0:
			continue
		_pose_skeleton.set_bone_pose_rotation(bone, _vehicle_walk_rest[index] * Quaternion(Vector3.RIGHT, angles[index]))

func ensure_on_foot() -> void:
	# Recovery from a stale vehicle/station hold (e.g. after leaving a gun or a
	# balloon).  Mounted and swimming states are real and keep their own pose.
	if _mount_mode or _swimming:
		return
	_vehicle_hold = false
	_station_hold = false
	if collision_layer == 0:
		collision_layer = 1
	if collision_mask == 0:
		collision_mask = 1
	set_preview_pose_authority(&"on_foot", true)
	if _visual != null:
		_visual.visible = true


func set_vehicle_hold(hold: bool) -> void:
	if _vehicle_hold == hold:
		return
	_vehicle_hold = hold
	if hold:
		_jump.clear()
		_jump_pose.clear()
		_contact_dropkick.cancel("vehicle")
		_contact_impulse.clear()
		_jump_event_consumed = true
		_jump_key_down = false
		velocity = Vector3.ZERO
	else:
		_jump_event_consumed = false


## The ship calls this while the player is manning the wheel or a gun.  The
## vehicle walk is suppressed; the pose stays a calm standing idle.
func set_station_hold(hold: bool) -> void:
	_station_hold = hold
	if hold:
		velocity = Vector3.ZERO

## Same decorator chain as _update_owned_pose, only the base pose is the saddle pose.
func _update_mounted_pose(delta: float) -> void:
	if _mount_pose == null or not is_instance_valid(_pose_skeleton) or not is_instance_valid(_pose_motion):
		return
	var selected: Dictionary = _mount_pose.sample(delta, _mount_pace, _mount_airborne, _mount_phase)
	if not bool(selected.get("valid", false)):
		return
	if is_instance_valid(_weapon_host):
		selected = _weapon_host.decorate(selected)
	selected = _decorate_hit_pose(delta, selected)
	if is_instance_valid(_weapon_host):
		selected = _weapon_host.finish_pose(selected)
	_apply_selected_pose(selected)

func _process(_delta: float) -> void:
	_update_camera_occlusion()


## In a low deckhouse the spring arm collapses to the head, filling the screen
## with the character's hat.  Hide the body while the camera is that close;
## the cabin itself stays visible.
func _update_camera_occlusion() -> void:
	if not is_instance_valid(_visual) or not is_instance_valid(_spring_arm) or not is_instance_valid(_camera):
		return
	if not _camera.current:
		# The gun camera (or another external camera) owns the view; the host
		# controls the body visibility there.
		return
	var close := false
	# SHIP93: never hide the body in third person.  `get_hit_length()` is 0 with
	# the arm's collision disabled, which made the character invisible on deck.
	_camera_visual_hidden = close
	_visual.visible = true


func set_swimming(active: bool, level: float = 0.0) -> void:
	if _swimming == active:
		if active:
			_swim_level = level
		# Dry notifications arrive every ship frame. They must not rewrite the
		# locomotion bones or restart the animation lifetime.
		return
	_swimming = active
	_swim_level = level
	if active:
		# Reuse the existing authority boundary: it suspends weapon IK/input
		# while the swimmer owns the skeleton and hides carried melee models.
		set_preview_pose_authority(&"swimming")
		_swim_phase = 0.0
		return
	# A later death/vehicle owner must not be overwritten by shore cleanup.
	if _pose_authority == &"swimming":
		_reset_swim_pose()
		set_preview_pose_authority(&"on_foot")


func _reset_swim_pose() -> void:
	if is_instance_valid(_pose_skeleton):
		for index: int in _vehicle_walk_bones.size():
			var bone: int = _vehicle_walk_bones[index]
			if bone >= 0 and index < _vehicle_walk_rest.size():
				_pose_skeleton.set_bone_pose_rotation(bone, _vehicle_walk_rest[index])
	var visual: Node3D = get("_visual") as Node3D
	if is_instance_valid(visual):
		visual.rotation.x = 0.0


## The Walk rig has no dedicated swim clip, so the same skeleton is driven
## procedurally: a breaststroke for the arms and a slow kick for the legs.
func _swim_process(delta: float) -> void:
	var move := Input.get_vector(&"preview_move_left", &"preview_move_right",
		&"preview_move_forward", &"preview_move_back")
	var basis := Basis(Vector3.UP, _camera_yaw)
	# Camera forward is -Z; the old code added +Z, so W swam backwards.
	var direction := (basis.x * move.x + basis.z * move.y)
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		direction = direction.normalized()
	velocity = direction * 2.25
	if direction.length_squared() > 0.0001:
		_heading = atan2(-direction.x, -direction.z)
	# Collision-aware swim: the old direct global_position step let the player
	# pass through the hull, the shore and walls.
	_move_with_embedded29()
	global_position.y = move_toward(global_position.y, _swim_level, delta * 3.0)
	_swim_phase += delta * (4.0 + move.length() * 2.0)
	_apply_swim_pose(delta)
	var visual := get("_visual") as Node3D
	if is_instance_valid(visual):
		visual.rotation.y = _heading + deg_to_rad(visual_yaw_degrees)
		visual.rotation.x = lerpf(visual.rotation.x, 0.92, minf(1.0, delta * 6.0))


func _apply_swim_pose(_delta: float) -> void:
	_setup_vehicle_walk()
	if _vehicle_walk_bones.is_empty() or not is_instance_valid(_pose_skeleton):
		return
	var swing := sin(_swim_phase)
	var angles: Array[float] = [swing * 0.85, -swing * 0.85, swing * 0.62, -swing * 0.62,
		cos(_swim_phase) * 1.35, -cos(_swim_phase) * 1.35]
	for index: int in _vehicle_walk_bones.size():
		var bone: int = _vehicle_walk_bones[index]
		if bone < 0:
			continue
		_pose_skeleton.set_bone_pose_rotation(bone,
			_vehicle_walk_rest[index] * Quaternion(Vector3.RIGHT, angles[index]))


func _physics_process(delta: float) -> void:
	# DSH_NET: тело под управлением сети не считает локальную физику — его ведёт
	# `NetWorldSync`. Одиночная игра (net_avatar == false) идёт прежним путём.
	if net_avatar:
		_net_step(delta)
		return
	_ground_move_frame = -1
	_ground_move_pressure.clear()
	_jump_pose = {}
	_injury32.refresh(self)
	if is_instance_valid(_weapon_host): _weapon_host.advance(delta)
	# Posture writes the base capsule each tick. Injury support must own the
	# shape used by this same physical sweep, as well as the final posed shape.
	_injury32.sync_collision(self)
	if is_instance_valid(_melee_practice): _melee_practice.advance(delta)
	if _swimming:
		_swim_process(delta)
		return
	if _vehicle_hold:
		# External owner (the balloon) moves this body; keep the on-foot pose and
		# weapon presentation alive instead of freezing the character.
		var move := Vector2.ZERO
		if not _station_hold:
			move = Input.get_vector(&"preview_move_left", &"preview_move_right",
				&"preview_move_forward", &"preview_move_back")
			velocity = Vector3(move.x, 0.0, -move.y) * 1.45
		else:
			velocity = Vector3.ZERO
		_heading = _camera_yaw
		var visual_now: Node3D = get("_visual") as Node3D
		if is_instance_valid(visual_now):
			visual_now.rotation.y = _heading + deg_to_rad(visual_yaw_degrees)
		_contact_impulse.clear()
		_contact_dropkick.cancel("vehicle")
		_jump.clear()
		_jump_pose.clear()
		_jump_event_consumed = true
		_update_owned_pose(delta)
		if not _station_hold:
			_apply_vehicle_walk(delta, move)
		velocity = Vector3.ZERO
		return
	if _mount_mode:
		_contact_impulse.clear()
		_contact_dropkick.cancel("mounted")
		_jump_event_consumed = false
		_update_mounted_pose(delta)
		return # The horse owns translation; weapons still decorate the seated pose.
	if _pose_authority != &"on_foot":
		_contact_impulse.clear()
		_contact_dropkick.cancel("external_movement_owner")
		_jump_event_consumed = false
		return # External owner owns movement as well as the final pose.
	if not _ship_climb_state.is_empty():
		if Engine.get_physics_frames() - int(_ship_climb_state.get("frame", -10)) > 2:
			set_ship_climb_pose({})
		else:
			velocity = Vector3.ZERO
			_update_owned_pose(delta)
			return
	var leg_support50 := _leg_support_scale50()
	if leg_support50 < 1.0 and (not _jump.is_empty() or _contact_dropkick.active):
		# Retire the authored flight, retaining its last swept velocity for gravity.
		# A sever never moves the body or creates a fresh upward impulse.
		var falling_velocity50 := velocity
		if _contact_dropkick.active: _cancel_contact_dropkick("leg_support_lost")
		_jump.clear()
		_jump_pose.clear()
		_source_falling = not is_on_floor()
		velocity = falling_velocity50
		if _dive != null: _dive.reset()
	if _contact_dropkick.active:
		_contact_impulse.clear()
		_advance_contact_dropkick(delta)
		_update_owned_pose(delta)
		return
	if _free_mouse_look and not _jump_event_consumed and not _text_control_focused() and not (is_instance_valid(_weapon_host) and _weapon_host.controls_blocked()) and Input.is_action_just_pressed(ACTION_JUMP):
		_request_preview_jump(float(Time.get_ticks_msec()))
	_jump_event_consumed = false
	if not _jump.is_empty():
		_contact_impulse.clear()
		_advance_preview_jump(delta)
		_update_owned_pose(delta)
		return
	if _source_falling and (not _jump_frame_visible() or not is_finite(delta) or delta <= 0.0 or delta > 1.0):
		_update_owned_pose(0.0)
		return
	var source_fall_next_velocity := velocity.y
	if not is_on_floor():
		if _source_falling:
			var fall_dt := minf(delta, 0.1)
			source_fall_next_velocity = velocity.y - 18.0 * fall_dt
			velocity.y = (velocity.y * fall_dt - 9.0 * fall_dt * fall_dt) / _body_motion_delta()
		else:
			velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
		_source_falling = false
	var typing: bool = _station_hold or not _free_mouse_look or _text_control_focused() or (is_instance_valid(_weapon_host) and _weapon_host.controls_blocked())
	var axes: Vector2 = Vector2.ZERO
	if not typing:
		axes = Input.get_vector(ACTION_LEFT, ACTION_RIGHT, ACTION_FORWARD, ACTION_BACK)
	var direction: Vector3 = Basis(Vector3.UP, _camera_yaw) * Vector3(axes.x, 0.0, axes.y)
	var speed: float = run_speed if Input.is_action_pressed(ACTION_RUN) else walk_speed
	if is_instance_valid(_weapon_host): speed=_weapon_host.movement_speed(speed)
	var armor_owner := get_parent().get_node_or_null("CastleArmorEquipment") if is_instance_valid(get_parent()) else null
	if armor_owner != null: speed *= armor_owner.speed_multiplier()
	speed *= leg_support50
	speed *= _injury32.speed_scale()
	speed *= _injury32.drive(self,direction,delta)
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	var bow_facing: bool = is_instance_valid(_bow_host) and _bow_host.owns_player_facing()
	if direction.length_squared() > 0.001 and not bow_facing and not _sword_steering() and not (is_instance_valid(_melee_practice) and _melee_practice.steering()) and not _embedded_active29():
		var target_heading: float = atan2(-direction.x, -direction.z)
		_heading = lerp_angle(_heading, target_heading, minf(1.0, delta * 12.0))
		_visual.rotation.y = _heading + deg_to_rad(visual_yaw_degrees)
	# The recoil contributes to this SAME ordinary body sweep. Keep its requested
	# velocity separate from locomotion so it cannot compound next frame.
	if typing or not is_on_floor(): _contact_impulse.clear()
	var contact_push: Vector3 = _contact_impulse.sample_velocity(delta,_pose_epoch)
	var drive_velocity := velocity
	velocity += contact_push
	if _final_dead_pressure_enabled: _capture_ground_pressure(direction, delta, not typing)
	var corpse_contact_start: Dictionary = _corpse_contact_sampler.begin(self) if _corpse_contact_sampler != null and not typing else {}
	_ground_move_start = global_position
	_move_with_embedded29()
	_push_melee_corpse33(drive_velocity + contact_push, delta)
	if not contact_push.is_zero_approx():
		# Preserve native wall response in the locomotion component too. Vertical
		# velocity and actual displacement remain the solver's completed result.
		for collision_index: int in mini(get_slide_collision_count(),max_slides):
			var collision: KinematicCollision3D = get_slide_collision(collision_index)
			for contact_index: int in mini(collision.get_collision_count(),8):
				var normal: Vector3 = collision.get_normal(contact_index)
				if normal.y<.7: drive_velocity=drive_velocity.slide(normal)
		velocity.x=drive_velocity.x;velocity.z=drive_velocity.z
	_ground_move_frame = Engine.get_physics_frames()
	_ground_move_serial += 1
	_ground_move_pose_epoch = _pose_epoch
	_ground_move_end = global_position
	if _final_dead_pressure_enabled: _seal_ground_pressure()
	if _corpse_contact_sampler != null: _corpse_contact_sampler.finish(self, corpse_contact_start, delta)
	if _source_falling:
		if is_on_floor():
			_source_falling = false
			velocity.y = 0.0
		else:
			velocity.y = source_fall_next_velocity
	_update_owned_pose(delta)


## CharacterBody sweeps stop at rigid corpses but do not transfer momentum.
## Use only contacts returned by this sweep, once per body, along its surface.
func _push_melee_corpse33(requested_velocity: Vector3, delta: float) -> void:
	if not requested_velocity.is_finite() or delta <= 0.0: return
	var pushed: Dictionary = {}
	for slide_index: int in get_slide_collision_count():
		var collision := get_slide_collision(slide_index)
		for contact_index: int in collision.get_collision_count():
			var corpse := collision.get_collider(contact_index) as RigidBody3D
			if not is_instance_valid(corpse) or corpse.freeze or not corpse.get_meta("melee_corpse33", false): continue
			if pushed.has(corpse.get_instance_id()): continue
			var normal := collision.get_normal(contact_index)
			if absf(normal.y) > 0.7: continue
			var push := Vector3(-normal.x, 0.0, -normal.z).normalized()
			var body_speed := corpse.linear_velocity.dot(push)
			var closing := maxf(0.0, requested_velocity.dot(push) - body_speed)
			closing = minf(closing, maxf(0.0, 1.5 - body_speed))
			if closing < 0.001: continue
			# Finite 80 kg player / corpse reduced mass, bounded acceleration.
			var reduced_mass := 80.0 * corpse.mass / (80.0 + corpse.mass)
			var impulse := minf(closing * reduced_mass, corpse.mass * 12.0 * delta)
			corpse.apply_impulse(push * impulse, collision.get_position(contact_index) - corpse.global_position)
			pushed[corpse.get_instance_id()] = true

## Only the validated local player-health owner calls this after consuming its
## contact proof. No position change occurs here; next ground sweep applies it.
func apply_contact_melee_impulse(direction: Vector3,strength_ns: float=30.0) -> bool:
	if _pose_authority!=&"on_foot" or not is_on_floor() or not _jump.is_empty() or _contact_dropkick.active or _source_falling:return false
	if not _free_mouse_look or _text_control_focused() or not is_inside_tree() or is_queued_for_deletion():return false
	if is_instance_valid(_weapon_host) and _weapon_host.controls_blocked():return false
	return _contact_impulse.add(direction,strength_ns,_pose_epoch)

func contact_dropkick_active() -> bool:
	return _contact_dropkick.active

func contact_dropkick_sequence() -> int:
	return _contact_dropkick.sequence if _contact_dropkick.active else -1

## Called only after source input accepted this exact current dropkick. Space
## still belongs to the normal jump; this hook takes it over after airborne LMB.
func _request_contact_dropkick(start: Dictionary) -> bool:
	if _leg_support_scale50() < 1.0: return false
	if not is_instance_valid(_melee_practice) or _contact_dropkick.active or _jump.is_empty() or _jump.get("mode") != "normal": return false
	if _pose_authority != &"on_foot" or not _free_mouse_look or _text_control_focused() or not _jump_frame_visible() or is_on_floor(): return false
	if is_instance_valid(_weapon_host) and (_weapon_host.armed() or _weapon_host.controls_blocked()): return false
	var source_start: Variant = _melee_practice._state.get("start")
	if not source_start is Dictionary or source_start != start or start.get("type") != "dropkick": return false
	var support: Dictionary = _jump_surfaces(global_position,global_position.y)
	if not is_finite(float(support.floor)): return false
	var height: float = global_position.y-float(support.floor)
	if not _contact_dropkick.begin(start,Time.get_ticks_usec()/1000.0,_pose_epoch,_model_scale,float(support.floor),height): return false
	_jump.clear(); _jump_pose.clear(); _source_falling = false
	_dropkick_vertical_velocity = 0.0
	_heading = float(start.yaw)-PI
	_visual.rotation.y = float(start.yaw)-global_rotation.y
	if _airborne != null: _airborne.reset()
	if _dive != null: _dive.reset()
	return true

func _cancel_contact_dropkick(reason: String, cancel_animation: bool = true) -> void:
	_contact_dropkick.cancel(reason)
	_source_falling = not is_on_floor()
	velocity = Vector3(0.0,minf(0.0,_dropkick_vertical_velocity),0.0)
	if cancel_animation and is_instance_valid(_melee_practice): _melee_practice.cancel(reason)

func _advance_contact_dropkick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or delta > .05 or not _jump_frame_visible() or not _free_mouse_look or _text_control_focused():
		_cancel_contact_dropkick("dropkick_frame_or_controls"); return
	if is_instance_valid(_weapon_host) and (_weapon_host.armed() or _weapon_host.controls_blocked()):
		_cancel_contact_dropkick("dropkick_weapon_state"); return
	# Any cancel by the existing source owner also retires root movement.
	var accepted: Variant = _melee_practice._state.get("start") if is_instance_valid(_melee_practice) else null
	if not accepted is Dictionary or accepted.get("seq") != _contact_dropkick.sequence:
		var ended: Dictionary = _contact_dropkick.propose(Time.get_ticks_usec()/1000.0,_pose_epoch)
		_cancel_contact_dropkick("dropkick_completed" if ended.get("valid",false) and ended.get("animation_done",false) else "dropkick_source_ended",false)
		return
	var next: Dictionary = _contact_dropkick.propose(Time.get_ticks_usec()/1000.0,_pose_epoch)
	if not next.get("valid",false): _cancel_contact_dropkick("dropkick_clock_or_epoch"); return
	var before := global_position
	var requested: Vector3 = next.direction * float(next.travel)
	# Reuse the current jump's radius-.36 capsule, world mask and source floor
	# guard. No direct body position writes and no additional physics owner.
	if not requested.is_zero_approx() and not _jump_horizontal_allowed(before,requested):
		_contact_dropkick.stop_horizontal()
		requested = Vector3.ZERO
	var displacement_y: float
	if _contact_dropkick.landed:
		displacement_y = -.005
		_dropkick_vertical_velocity = 0.0
	elif next.gravity_fall:
		displacement_y = _dropkick_vertical_velocity*delta-9.0*delta*delta
		_dropkick_vertical_velocity -= 18.0*delta
	else:
		displacement_y = float(next.desired_y)-before.y
		_dropkick_vertical_velocity = displacement_y/delta
	var old_snap := floor_snap_length
	floor_snap_length = 0.0
	velocity = Vector3(requested.x,displacement_y,requested.z)/_body_motion_delta()
	_move_with_embedded29()
	floor_snap_length = old_snap
	var actual := global_position-before
	_jump_actual_velocity = actual/delta
	velocity = _jump_actual_velocity
	if is_on_ceiling():
		_cancel_contact_dropkick("dropkick_native_ceiling"); return
	if Vector2(actual.x-requested.x,actual.z-requested.z).length() > .005:
		_contact_dropkick.stop_horizontal()
	if is_on_floor():
		_contact_dropkick.confirm_landing()
		_dropkick_vertical_velocity = 0.0
		if float(next.age) < .38:
			_cancel_contact_dropkick("dropkick_early_physical_landing"); return
	if float(next.age) >= DropkickMotion.DURATION:
		_cancel_contact_dropkick("dropkick_completed",false)

func set_preview_jump_surface_guard(guard: Callable) -> void:
	_jump_surface_guard = guard


func _body_motion_delta() -> float:
	# CharacterBody3D.move_and_slide uses this same engine context delta, not
	# our source substep. Normal runtime calls are inside the physics frame.
	return maxf(get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time(), 0.000001)


func _jump_direction() -> Vector2:
	var axes := Input.get_vector(ACTION_LEFT, ACTION_RIGHT, ACTION_FORWARD, ACTION_BACK)
	var world := Basis(Vector3.UP, _camera_yaw) * Vector3(axes.x, 0.0, axes.y)
	return Vector2(world.x, world.z).normalized()


func _request_preview_jump(now_ms: float) -> bool:
	if _mount_mode:
		return false # Space belongs to the horse while riding.
	if _contact_dropkick.active: return false
	if is_instance_valid(_weapon_host) and _weapon_host.controls_blocked(): return false
	if not _free_mouse_look or _pose_authority != &"on_foot" or _text_control_focused() or not _jump_physics_visible or _dive == null or not is_finite(now_ms):
		return false
	if _leg_support_scale50() < 1.0:
		return _injury32.request_jump(self) if _jump_surface_allowed(global_position) else false
	var direction := _jump_direction()
	if not _jump.is_empty():
		if direction.is_zero_approx():
			direction = _jump.direction
		if direction.is_zero_approx():
			direction = Vector2(-sin(_camera_yaw), -cos(_camera_yaw))
		var next: Dictionary = DivePose.cinematic_upgrade(_jump, direction, now_ms, global_position.y - float(_jump.base_y))
		var changed: bool = _jump.mode != next.mode
		_jump = next
		return changed
	if not is_on_floor() or not _jump_surface_allowed(global_position):
		return false
	var support: Dictionary = _jump_surfaces(global_position, global_position.y)
	var base_y: float = support.floor if is_finite(support.floor) else global_position.y
	_jump = {"elapsed": 0.0, "startedAt": now_ms, "mode": "normal", "direction": direction,
		"progress": 0.0, "diveBlend": 0.0, "base_y": base_y, "falling": false,
		"fall_velocity": 0.0, "ceilingHit": false, "blocked": false, "done": false, "grounded": true}
	_source_falling = false
	_airborne.reset()
	_dive.reset()
	_locomotion.reset_state()
	_heading = _camera_yaw
	_visual.rotation.y = _camera_yaw + PI - global_rotation.y
	return true


func _jump_surface_allowed(at: Vector3) -> bool:
	return bool(_jump_surface_guard.call(at, SOURCE_JUMP_RADIUS)) if _jump_surface_guard.is_valid() else true


func _jump_horizontal_allowed(from: Vector3, motion: Vector3) -> bool:
	if not _jump_surface_allowed(from + motion):
		return false
	_jump_query.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * (model_target_height * 0.5 + 0.002))
	_jump_query.motion = motion
	var fractions := get_world_3d().direct_space_state.cast_motion(_jump_query)
	if fractions.size() != 2 or fractions[0] < 0.99999:
		return false
	# A cast may round a barely overlapping endpoint to safe=1; its next cast
	# then ignores that initially overlapping wall. Admit only a clear endpoint.
	_jump_query.transform.origin += motion
	_jump_query.motion = Vector3.ZERO
	return get_world_3d().direct_space_state.intersect_shape(_jump_query, 1).is_empty()


func _permitted_jump_horizontal(requested: Vector3, foot_y: float) -> Vector3:
	# Source's <=.12m walk samples and X/Z slide order, with an additional exact
	# radius.36 capsule sweep so a thin solid wall cannot be skipped by a sample.
	var count := maxi(1, ceili(requested.length() / 0.12))
	var step := requested / float(count)
	var accepted := Vector3.ZERO
	var start := Vector3(global_position.x, foot_y, global_position.z)
	for i in range(count):
		var here := start + accepted
		if _jump_horizontal_allowed(here, step):
			accepted += step
		elif not is_zero_approx(step.x) and _jump_horizontal_allowed(here, Vector3(step.x, 0, 0)):
			accepted.x += step.x
		elif not is_zero_approx(step.z) and _jump_horizontal_allowed(here, Vector3(0, 0, step.z)):
			accepted.z += step.z
	if accepted.distance_to(requested) > 0.00001:
		_jump.blocked = true
	return accepted


func _jump_surfaces(at: Vector3, probe_y: float) -> Dictionary:
	_jump_floor_ray.from = Vector3(at.x, probe_y + 0.02, at.z)
	_jump_floor_ray.to = Vector3(at.x, probe_y - 2000.0, at.z)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(_jump_floor_ray)
	_jump_ceiling_ray.from = Vector3(at.x, global_position.y + 0.04, at.z)
	_jump_ceiling_ray.to = Vector3(at.x, global_position.y + 2000.0, at.z)
	var ceiling_hit := get_world_3d().direct_space_state.intersect_ray(_jump_ceiling_ray)
	return {"floor": floor_hit.position.y if not floor_hit.is_empty() else -INF,
		"ceiling": ceiling_hit.position.y if not ceiling_hit.is_empty() else INF}


func _jump_frame_visible() -> bool:
	return _jump_physics_visible and (DisplayServer.get_name() == "headless" or (get_window().visible and get_window().mode != Window.MODE_MINIMIZED))


func _advance_preview_jump(delta: float) -> void:
	var visible := _jump_frame_visible()
	var steps: PackedFloat64Array = DivePose.frame_steps(delta, visible)
	var frame_start := global_position
	var consumed := 0.0
	var engine_step := _body_motion_delta()
	var old_snap := floor_snap_length
	floor_snap_length = 0.0
	for dt: float in steps:
		if _jump.is_empty():
			break
		var cinematic: bool = _jump.get("profile", "") == DivePose.CINEMATIC_PROFILE
		var flight: float = DivePose.CINEMATIC_FLIGHT if cinematic else DivePose.FLIGHT
		var next: Dictionary = DivePose.cinematic_proposal(_jump, dt)
		if not next.get("valid", false):
			_jump.clear()
			break
		var desired_y: float = float(_jump.base_y) + (0.0 if cinematic and float(_jump.contact_elapsed) >= 0.0 else float(next.arc_y))
		var direction: Vector2 = _jump.direction
		var horizontal := _permitted_jump_horizontal(Vector3(direction.x, 0, direction.y) * float(next.travel), maxf(global_position.y, desired_y))
		var before := global_position
		var surfaces := _jump_surfaces(before + horizontal, maxf(before.y, desired_y))
		var floor_y: float = surfaces.floor
		var ceiling_foot: float = float(surfaces.ceiling) - model_target_height - 0.04
		# Actual source resolveJumpSurface order: detect ceiling/edge, then
		# integrate its gravity18 fall in THIS substep, not one frame later.
		# Source's 2cm floor tolerance cannot complete cinematic recovery: on a
		# slightly lower floor it leaves the body hovering at the launch height.
		# After the arc, absent actual contact always continues swept gravity.
		var needs_floor_contact: bool = cinematic and not is_on_floor()
		if not bool(_jump.falling) and (desired_y > ceiling_foot or (float(next.elapsed) >= flight and (desired_y > floor_y + 0.02 or needs_floor_contact))):
			_jump.falling = true
			_jump.ceilingHit = desired_y > ceiling_foot
			_jump.fall_y = minf(before.y, minf(desired_y, ceiling_foot))
			_jump.fall_velocity = 0.0 if _jump.ceilingHit else minf(0.0, (desired_y - before.y) / maxf(0.001, dt))
		if bool(_jump.falling):
			_jump.fall_y += float(_jump.fall_velocity) * dt - 9.0 * dt * dt
			_jump.fall_velocity -= 18.0 * dt
			desired_y = _jump.fall_y
			if desired_y <= floor_y:
				_jump.falling = false
				_jump.base_y = floor_y
				if not cinematic:
					next.elapsed = maxf(float(next.elapsed), DivePose.FLIGHT)
					next.progress = float(next.elapsed) / (DivePose.FLIGHT + DivePose.RECOVERY)
				desired_y = floor_y
		desired_y = maxf(floor_y, minf(desired_y, maxf(floor_y, ceiling_foot)))
		if float(next.elapsed) >= flight and absf(desired_y - before.y) < 0.005 and is_on_floor():
			desired_y -= 0.005 # Real contact probe; collider, not a timer, holds feet.
		velocity = Vector3(horizontal.x, desired_y - before.y, horizontal.z) / engine_step
		_move_with_embedded29() # Every physical displacement is swept, never teleported.
		var actual := (global_position - before) / dt
		_jump.elapsed = next.elapsed
		_jump.progress = next.progress
		_jump.diveBlend = next.diveBlend
		_jump.grounded = is_on_floor()
		if is_on_ceiling() and desired_y > before.y:
			_jump.ceilingHit = true
			_jump.falling = true
			_jump.fall_velocity = minf(0.0, actual.y)
			_jump.fall_y = global_position.y - 9.0 * dt * dt
			_jump.fall_velocity -= 18.0 * dt
			velocity = Vector3(0, float(_jump.fall_y) - global_position.y, 0) / engine_step
			_move_with_embedded29() # Conservative shape-edge ceiling missed by centre ray.
		if is_on_floor() and bool(_jump.falling):
			_jump.falling = false
			if not cinematic:
				_jump.elapsed = maxf(float(_jump.elapsed), DivePose.FLIGHT)
				_jump.progress = float(_jump.elapsed) / (DivePose.FLIGHT + DivePose.RECOVERY)
			_jump.base_y = global_position.y
		if cinematic:
			# Recovery is armed by swept physical contact, never by flight time.
			if is_on_floor() and (float(next.elapsed) >= flight or bool(_jump.ceilingHit) or before.y > global_position.y + 0.00001):
				if float(_jump.contact_elapsed) < 0.0:
					_jump.contact_elapsed = _jump.elapsed
					_jump.base_y = global_position.y
				_jump.falling = false
			if float(_jump.contact_elapsed) >= 0.0:
				_jump.progress = lerpf(0.72, 1.0, clampf((float(_jump.elapsed) - float(_jump.contact_elapsed)) / DivePose.RECOVERY, 0.0, 1.0))
			_jump.done = float(_jump.contact_elapsed) >= 0.0 and float(_jump.elapsed) - float(_jump.contact_elapsed) >= DivePose.RECOVERY
		else:
			_jump.done = float(_jump.elapsed) >= DivePose.FLIGHT + DivePose.RECOVERY
		consumed += dt
		_jump_pose = _jump.duplicate()
		if _jump.done:
			_source_falling = bool(_jump.falling)
			velocity = Vector3(0.0, float(_jump.fall_velocity) if bool(_jump.falling) else 0.0, 0.0)
			_jump.clear()
			break
	floor_snap_length = old_snap
	if consumed > 0.0:
		_jump_actual_velocity = (global_position - frame_start) / consumed
	if not _jump.is_empty():
		velocity = _jump_actual_velocity
		if _jump_pose.is_empty():
			_jump_pose = _jump.duplicate()


func set_preview_pose_authority(owner: StringName, new_lifetime: bool = false) -> void:
	# Ownership handoff cancels source flight as well as its visual lifetime.
	# Explicit new lifetimes cover respawn/teleport even when owner is unchanged.
	if owner == _pose_authority and not new_lifetime:
		return
	set_ship_climb_pose({}, false)
	_contact_impulse.clear()
	_contact_dropkick.cancel("pose_authority")
	if is_instance_valid(_weapon_host):
		_weapon_host.cancel_inputs()
		_weapon_host.invalidate_pose()
	_clear_affine_pose()
	if is_instance_valid(_melee_practice): _melee_practice.cancel("pose_authority")
	_invalidate_pose_receipt()
	_pose_authority = owner
	if owner!=&"on_foot" and is_instance_valid(_weapon_host) and _weapon_host.aim_camera!=null: _weapon_host.aim_camera.reset(true)
	_pose_epoch += 1
	_ground_move_frame = -1
	_ground_move_pressure.clear()
	_jump.clear()
	_jump_pose.clear()
	_jump_event_consumed = false
	_source_falling = false
	velocity = Vector3.ZERO
	if _dive != null:
		_dive.reset()
	if is_instance_valid(_pose_motion):
		_pose_motion.quaternion = Quaternion.IDENTITY
	if _airborne != null:
		_airborne.reset()
	if _locomotion != null:
		_locomotion.reset_state()


func _update_owned_pose(delta: float) -> void:
	if _pose_authority != &"on_foot" or _locomotion == null or not is_instance_valid(_pose_skeleton):
		return
	var expected_epoch := _pose_epoch
	if not _ship_climb_state.is_empty():
		if _ship_climb_provider == null: _ship_climb_provider = preload("res://scripts/ship/ship_climb_pose.gd").new()
		var climb: Dictionary = _ship_climb_provider.sample(self, _ship_climb_state)
		if climb.get("valid", false):
			_apply_selected_pose(climb, expected_epoch)
			set_meta("ship_climb_receipt", climb.get("ship_climb", {}))
			return
	if not _jump_pose.is_empty() and _dive != null:
		var direction: Vector2 = _jump_pose.direction
		var aim_yaw := _camera_yaw + PI
		var travel_yaw := atan2(direction.x, direction.y) if not direction.is_zero_approx() else aim_yaw
		var source: Dictionary = _dive.sample(float(_jump_pose.progress), float(_jump_pose.diveBlend), _visual.global_rotation.y,
			aim_yaw, _camera_pitch, travel_yaw, _pose_authority, _pose_epoch)
		if bool(source.get("valid", false)) and bool(source.get("active", false)):
			set_posture_eye_height(1.64)
			source=_injury32.decorate(self,source)
			if is_instance_valid(_weapon_host): source=_weapon_host.decorate(source)
			source=_decorate_hit_pose(delta,source)
			if is_instance_valid(_weapon_host): source=_weapon_host.finish_pose(source)
			_apply_selected_pose(source, expected_epoch)
			return
	var actual_velocity: Vector3 = _net_velocity if net_avatar else get_real_velocity()
	var grounded: bool = _net_grounded if net_avatar else is_on_floor()
	var selected: Dictionary = _locomotion.sample(delta, actual_velocity, grounded)
	if not bool(selected.get("valid", false)):
		return
	if _airborne != null:
		var air: Dictionary = _airborne.sample(delta, grounded, actual_velocity.y,
			selected["poses"], selected["visual_offset"], _pose_authority, _pose_epoch)
		if bool(air.get("valid", false)):
			selected = air
	if _ship_climb_provider != null: selected = _ship_climb_provider.blend_release(selected, delta)
	selected=_injury32.decorate(self,selected)
	if is_instance_valid(_weapon_host):
		selected = _weapon_host.decorate(selected)
	if is_instance_valid(_melee_practice) and (not is_instance_valid(_weapon_host) or not _weapon_host.armed()): selected = _melee_practice.decorate(selected,delta)
	selected=_decorate_hit_pose(delta, selected)
	if is_instance_valid(_weapon_host): selected=_weapon_host.finish_pose(selected)
	if _throw_pose_decorator.is_valid() and _pose_authority==&"on_foot":
		var throw_pose: Variant=_throw_pose_decorator.call(delta,selected)
		if throw_pose is Dictionary and throw_pose.get("valid",false): selected=throw_pose
	_apply_selected_pose(selected, expected_epoch)


func set_hit_pose_decorator(decorator: Callable) -> bool:
	# One optional presentation consumer, before the existing sole bone writer.
	if decorator.is_valid() and _hit_pose_decorator.is_valid() and decorator != _hit_pose_decorator:
		return false
	_hit_pose_decorator = decorator
	return true

func set_throw_pose_decorator(decorator: Callable) -> bool:
	if decorator.is_valid() and _throw_pose_decorator.is_valid() and decorator!=_throw_pose_decorator:
		return false
	_throw_pose_decorator=decorator
	return true


func _decorate_hit_pose(delta: float, selected: Dictionary) -> Dictionary:
	if not _hit_pose_decorator.is_valid(): return selected
	var decorated: Variant = _hit_pose_decorator.call(delta, selected)
	return decorated if decorated is Dictionary and decorated.get("valid", false) else selected


func _apply_selected_pose(selected: Dictionary, expected_epoch: int = -1) -> bool:
	# The sole runtime writer applies one selected pose after actual physics.
	if not Thread.is_main_thread(): return false
	if expected_epoch >= 0 and (expected_epoch != _pose_epoch or _pose_authority != &"on_foot"): return false
	_invalidate_pose_receipt()
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_pose_skeleton) or not is_instance_valid(_pose_motion): return false
	var ancestor: Node = self
	while ancestor != null:
		if ancestor.is_queued_for_deletion(): return false
		ancestor = ancestor.get_parent()
	if not is_ancestor_of(_pose_motion) or not _pose_motion.is_ancestor_of(_pose_skeleton): return false
	if _pose_skeleton.is_queued_for_deletion() or _pose_motion.is_queued_for_deletion() or not selected.get("valid", false) or not selected.get("poses") is Array: return false
	if selected.poses.size() != _pose_skeleton.get_bone_count(): return false
	var offset: Variant = selected.get("visual_offset")
	var rotation: Variant = selected.get("visual_rotation", Quaternion.IDENTITY)
	if not offset is Vector3 or not offset.is_finite() or not rotation is Quaternion or not rotation.is_finite() or not rotation.is_normalized(): return false
	for frame: Variant in selected.poses:
		if not frame is Transform3D or not frame.is_finite(): return false
	var poses: Array[Transform3D] = []
	poses.assign(selected["poses"])
	var affine := selected.has("ship_climb") or selected.has("melee") or selected.has("weapon") or selected.has("weapon_posture")
	if not affine: _clear_affine_pose()
	for bone: int in range(poses.size()):
		_pose_skeleton.set_bone_pose(bone, poses[bone])
	# Authored melee IK contains inverse-parent shear. Skeleton3D's local setter
	# decomposes that matrix into rotation/scale, moving a kick's skin by >5 cm.
	# Keep complete hierarchy products in the engine's final pose override.
	if affine:
		_pose_affine_globals.resize(poses.size())
		for bone: int in range(poses.size()):
			var parent := _pose_skeleton.get_bone_parent(bone)
			_pose_affine_globals[bone] = poses[bone] if parent < 0 else _pose_affine_globals[parent] * poses[bone]
			_pose_skeleton.set_bone_global_pose_override(bone, _pose_affine_globals[bone], 1.0, true)
		_pose_affine_active = true
	_pose_motion.position = selected["visual_offset"]
	_pose_motion.quaternion = selected.get("visual_rotation", Quaternion.IDENTITY)
	_injury32.sync_collision(self)
	_pose_revision += 1
	# A receipt describes the completed displayed pose, never a proposed pose.
	# External vehicle/physical writers need their own publication integration.
	if _pose_authority == &"on_foot":
		var actor_id: Variant = get_meta("actor_id", "")
		var life: Variant = get_meta("life_generation", 0)
		if actor_id is String and not actor_id.is_empty() and life is int and life > 0:
			var receipt := {"actor_id":actor_id,"life_generation":life,"pose_epoch":_pose_epoch,"pose_revision":_pose_revision,"pose_owner":String(_pose_authority)}
			receipt.make_read_only()
			set_meta(MELEE_POSE_RECEIPT, receipt)
	if is_instance_valid(_weapon_host): _weapon_host.after_pose_applied(selected)
	return true


func _invalidate_pose_receipt() -> void:
	if has_meta(MELEE_POSE_RECEIPT): remove_meta(MELEE_POSE_RECEIPT)


func _clear_affine_pose() -> void:
	_invalidate_pose_receipt()
	if _pose_affine_active and is_instance_valid(_pose_skeleton):
		_pose_skeleton.clear_bones_global_pose_override()
	_pose_affine_active = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if is_instance_valid(_weapon_host) and _weapon_host.input_event(event):
			get_viewport().set_input_as_handled()
			return
		if key.pressed and not key.echo and (key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE):
			set_mouse_captured(false)
			get_viewport().set_input_as_handled()
			return
		if not _free_mouse_look:
			# Jump is a keyboard action and must work even before the first click
			# captures the cursor.
			if key.pressed and not key.echo and not _text_control_focused() \
					and key.is_action_pressed(ACTION_JUMP):
				if not _jump_key_down:
					_jump_key_down = true
					_jump_event_consumed = true
					_request_preview_jump(float(Time.get_ticks_msec()))
					get_viewport().set_input_as_handled()
			return
		if key.is_action_released(ACTION_JUMP):
			_jump_key_down = false
		if key.pressed and not key.echo:
			if not _text_control_focused() and key.is_action_pressed(ACTION_JUMP):
				if _jump_key_down:
					return
				_jump_key_down = true
				_jump_event_consumed = true
				_request_preview_jump(float(Time.get_ticks_msec()))
				get_viewport().set_input_as_handled()
				return
			if not _text_control_focused() and key.is_action_pressed(ACTION_CAPTURE):
				set_mouse_captured(not _free_mouse_look)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if _text_control_focused():
			return
		if button.button_index == MOUSE_BUTTON_LEFT and button.pressed and not _free_mouse_look:
			set_mouse_captured(true)
			# The click that captures the cursor also swings the weapon instead
			# of being swallowed by the capture.
			if is_instance_valid(_weapon_host):
				_weapon_host.input_event(event)
			get_viewport().set_input_as_handled()
			return
		if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] \
				and not _text_control_focused() \
				and (not is_instance_valid(_weapon_host) or not _weapon_host.controls_blocked()):
			# Placement owns the wheel before the camera does. Both systems receive
			# _input independently, so handling it only inside ConstructionPlan was
			# too late: this earlier branch zoomed the spring arm as well.
			if is_instance_valid(_weapon_host) and _weapon_host.input_event(event):
				get_viewport().set_input_as_handled()
				return
			# Wheel zoom is available both while the mouse is captured and while
			# it is merely visible, so releasing the cursor cannot disable it.
			var steps := button.factor if button.factor > 0.0 else 1.0
			var direction := -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			camera_distance = clampf(camera_distance * exp(direction * steps * 0.12), 3.0, 16.0)
			if is_instance_valid(_spring_arm):
				_spring_arm.spring_length = camera_distance
			get_viewport().set_input_as_handled()
			return
		if not _free_mouse_look: return
		if is_instance_valid(_weapon_host) and _weapon_host.input_event(event):
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(_melee_practice) and _melee_practice.input_event(event):
			get_viewport().set_input_as_handled()
			return
		if button.button_index == MOUSE_BUTTON_RIGHT:
			_right_mouse_down = button.pressed
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if is_instance_valid(_weapon_host) and _weapon_host.controls_blocked(): return
		if _free_mouse_look and not _text_control_focused():
			# Held melee owns angular input; translation and camera follow remain live.
			if _sword_steering(): return
			if is_instance_valid(_melee_practice) and (not is_instance_valid(_weapon_host) or not _weapon_host.armed()):
				if _melee_practice.input_event(event) and _melee_practice.steering():
					get_viewport().set_input_as_handled()
					return
			_camera_yaw -= motion.relative.x * mouse_sensitivity
			var pitch_limits: Vector2=_weapon_host.aim_camera.pitch_limits() if is_instance_valid(_weapon_host) and _weapon_host.aim_camera!=null else Vector2(-1.05,.45)
			_camera_pitch = clampf(_camera_pitch - motion.relative.y * mouse_sensitivity, pitch_limits.x, pitch_limits.y)
			_update_camera_rotation()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		set_mouse_captured(false)
		_jump_key_down = false
		# Source blur releases controls; only hidden/minimized presentation freezes
		# its trajectory clock. An unfocused but visible window keeps simulating.
		for action: StringName in [ACTION_LEFT, ACTION_RIGHT, ACTION_FORWARD, ACTION_BACK, ACTION_RUN, ACTION_JUMP]:
			Input.action_release(action)
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_jump_physics_visible = true


func _exit_tree() -> void:
	_invalidate_pose_receipt()
	set_mouse_captured(false)


func _update_camera_rotation() -> void:
	if is_instance_valid(_yaw_pivot) and is_instance_valid(_spring_arm):
		# Camera horizon is independent of the vehicle's roll and pitch.
		_yaw_pivot.global_basis = Basis(Vector3.UP, _camera_yaw)
		_spring_arm.rotation.x = _camera_pitch


func _text_control_focused() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused is LineEdit or focused is TextEdit

## DSH_SWORD_PROTO: while the prototype sword is being steered it owns the mouse,
## so the view cannot drift no matter how the input events are routed.
func _sword_steering() -> bool:
	var host: Variant = get("_sword_host")
	if host == null or not is_instance_valid(host): return false
	return host.has_method("is_steering") and host.is_steering()


func set_mouse_captured(captured: bool) -> void:
	if not captured and is_instance_valid(_melee_practice): _melee_practice.cancel("mouse_released")
	_right_mouse_down = false
	_free_mouse_look = captured
	if not captured and is_instance_valid(_weapon_host): _weapon_host.release_controls()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	if not captured:
		_jump_key_down = false
		_jump_event_consumed = false
		for action: StringName in [ACTION_LEFT, ACTION_RIGHT, ACTION_FORWARD, ACTION_BACK, ACTION_RUN, ACTION_JUMP]:
			if InputMap.has_action(action): Input.action_release(action)


func get_preview_camera() -> Camera3D:
	return _camera


func set_posture_eye_height(height: float) -> void:
	if not is_finite(height) or height<.4 or height>1.9 or not is_instance_valid(_yaw_pivot): return
	var next_y: float=model_target_height*.79+height-1.64
	if not is_equal_approx(_yaw_pivot.position.y,next_y): _yaw_pivot.position.y=next_y


func get_preview_status() -> Dictionary:
	var locomotion_status: Dictionary = _locomotion.get_status() if _locomotion != null else {}
	return {
		"model_loaded": _model_loaded,
		"model_error": _model_error,
		"source_mesh_count": _mesh_count,
		"source_height_m": _source_height,
		"uniform_scale": _model_scale,
		"height_m": model_target_height,
		"animations_found": _animation_names.duplicate(),
		"animation_status": ("Canonical locomotion and ground melee practice; combat targets not connected" if is_instance_valid(_melee_practice) else ("Canonical idle/walk/run/jump/landing; combat animation not migrated" if _airborne != null and bool(_airborne.get_status().get("ready", false)) else "Canonical idle/walk/run; jump and combat animation not migrated")) if bool(locomotion_status.get("ready", false)) else "Static pose; locomotion binding failed",
		"locomotion": locomotion_status,
		"airborne": _airborne.get_status() if _airborne != null else {},
		"pose_authority": _pose_authority,
		"pose_epoch": _pose_epoch,
		"pose_revision": _pose_revision,
		"vertex_color_surfaces": _vertex_color_surfaces,
		"material_names": _material_names.duplicate(),
		"grounded": is_on_floor(),
		"speed_mps": Vector2(velocity.x, velocity.z).length(),
		"mouse_captured": Input.mouse_mode == Input.MOUSE_MODE_CAPTURED,
		"free_mouse_look": _free_mouse_look,
		"camera_distance_m": camera_distance,
		"source_jump": _jump.duplicate(),
		"source_jump_pose": _jump_pose.duplicate(),
		"source_dive_ready": _dive != null and bool(_dive.get_status().get("ready", false)),
		"source_falling": _source_falling,
		"jump_surface_guard_bound": _jump_surface_guard.is_valid(),
	}


## ---------------------------------------------------------------- DSH_NET аватар
## Единственная точка входа для сети: `NetWorldSync` зовёт её на каждом снапшоте.
## Принимает позицию, направление тела и взгляда, скорость и признак опоры.
func net_apply_state(position: Vector3, yaw: float, aim: float, velocity: Vector3,
		grounded: bool) -> void:
	if not net_avatar or not position.is_finite():
		return
	_net_target = position
	if is_finite(yaw):
		_net_yaw = yaw
	if is_finite(aim):
		_net_aim = aim
	_net_velocity = velocity if velocity.is_finite() else Vector3.ZERO
	_net_grounded = grounded
	if not _net_have_state:
		_net_have_state = true
		global_position = position
		_heading = _net_yaw
		_camera_yaw = _net_aim
		_apply_net_facing()


func net_state_received() -> bool:
	return _net_have_state


## Плавное догоняние последнего снапшота на 20 Гц до 60 Гц физики.
## Дальний скачок (респавн, телепорт хоста) применяется мгновенно, чтобы тело
## не проезжало сквозь полкарты.
func _net_step(delta: float) -> void:
	if not _net_have_state:
		return
	var offset := _net_target - global_position
	offset.y = clampf(offset.y, -3.0, 3.0)
	if offset.length() > 12.0:
		global_position = _net_target
	elif offset.length_squared() > 0.000001:
		var alpha: float = 1.0 - exp(-maxf(delta, 0.0) * 22.0)
		global_position += offset * alpha
	_apply_net_facing()
	# Поза процедурная: она строится из присланной скорости и признака опоры,
	# поэтому чужая походка совпадает с собственной без обмена костями.
	_update_owned_pose(delta)


func _apply_net_facing() -> void:
	_heading = _net_yaw
	_camera_yaw = _net_aim
	if is_instance_valid(_visual):
		_visual.rotation.y = _net_yaw + deg_to_rad(visual_yaw_degrees)


func _ensure_input_actions() -> void:
	_ensure_keys(ACTION_LEFT, [KEY_A, KEY_LEFT])
	_ensure_keys(ACTION_RIGHT, [KEY_D, KEY_RIGHT])
	_ensure_keys(ACTION_FORWARD, [KEY_W, KEY_UP])
	_ensure_keys(ACTION_BACK, [KEY_S, KEY_DOWN])
	_ensure_keys(ACTION_RUN, [KEY_SHIFT])
	_ensure_keys(ACTION_JUMP, [KEY_SPACE])
	_ensure_keys(ACTION_CAPTURE, [KEY_TAB])


func _ensure_keys(action: StringName, key_codes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for code: int in key_codes:
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = code as Key
		InputMap.action_add_event(action, key)

func set_ship_climb_pose(state: Dictionary, restore: bool = true) -> void:
	var was_active := not _ship_climb_state.is_empty()
	var active := bool(state.get("active", false)) and _pose_authority == &"on_foot"
	if active and is_instance_valid(_weapon_host): active = not bool(_weapon_host.scene.get("preview_dead")) and not bool(_weapon_host.scene.get("preview_physics_fault"))
	if active and not was_active:
		if is_instance_valid(_weapon_host) and not _weapon_host.begin_ship_climb(): return
		_jump.clear()
		_jump_pose.clear()
		_contact_impulse.clear()
		_contact_dropkick.cancel("ship_climb")
	_ship_climb_state = state.duplicate() if active else {}
	if not active and was_active:
		if is_instance_valid(_weapon_host): _weapon_host.end_ship_climb(restore)
		if _ship_climb_provider != null:
			if restore: _ship_climb_provider.start_release()
			else: _ship_climb_provider.release_time = 0.0
		if has_meta("ship_climb_receipt"): remove_meta("ship_climb_receipt")
	if active: _update_owned_pose(0.0)

func ship_climb_hands_available() -> bool:
	if not is_instance_valid(_weapon_host): return true
	if bool(_weapon_host.get("_catapult_stone_carry")): return false
	var world: Node = _weapon_host.scene
	var barrels: Variant = world.get("preview_power_barrels")
	if is_instance_valid(barrels) and bool(barrels.get("carrying")): return false
	return true

## A live puncture owns only motion perpendicular to its shaft. The ordinary
## native body sweep still owns collision, floor response and displacement.
func _embedded_active29() -> bool:
	var constraint:RefCounted=get_meta("embedded_weapon29") if has_meta("embedded_weapon29") else null
	var host:Node=get("_sword_host")
	return constraint!=null and is_instance_valid(host) and constraint.active(host)

func _move_with_embedded29() -> bool:
	var constraint:RefCounted=get_meta("embedded_weapon29") if has_meta("embedded_weapon29") else null
	if constraint!=null: velocity=constraint.constrain_velocity(velocity,_body_motion_delta())
	var contact_host:Node=get("_sword_host")
	if is_instance_valid(contact_host) and contact_host.has_method("constrain_contact_walk29"):
		velocity=contact_host.constrain_contact_walk29(velocity,_body_motion_delta())
	return move_and_slide()
