extends TextureRect
## Snapshot of the actual interlocutor's visual subtree, not another NPC.
## Uses the same one-shot SubViewport pattern as chest60's real item thumbnails.

var source_id := 0
var _viewport: SubViewport
var _stage: Node3D
var _copy: Node3D


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	custom_minimum_size = Vector2(80, 80)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(actor: Node3D) -> bool:
	if not is_instance_valid(actor): return false
	var source := actor.get("_medieval_visual") as Node3D
	if not is_instance_valid(source): source = actor.get("_body_pivot") as Node3D
	if not is_instance_valid(source): return false
	source_id = source.get_instance_id()
	if not is_instance_valid(_viewport):
		_viewport = SubViewport.new()
		_viewport.size = Vector2i(192, 192)
		_viewport.transparent_bg = true
		_viewport.own_world_3d = true
		_viewport.msaa_3d = Viewport.MSAA_2X
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_viewport)
		texture = _viewport.get_texture()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(_stage):
		_stage.visible = false
		_stage.queue_free()
	_stage = Node3D.new()
	_stage.name = "PortraitStage"
	_viewport.add_child(_stage)
	# No scripts, groups, signals or instantiated actor scene: visuals only.
	_copy = source.duplicate(0) as Node3D
	if _copy == null: return false
	_copy.name = "ActualInterlocutorVisual"
	_copy.transform = Transform3D.IDENTITY
	for child: Node in _copy.find_children("*", "", true, false):
		if child is AnimationPlayer:
			(child as AnimationPlayer).autoplay = ""
			(child as AnimationPlayer).stop()
		if child is AnimationTree: (child as AnimationTree).active = false
	_copy.process_mode = Node.PROCESS_MODE_DISABLED
	_stage.add_child(_copy)
	var found := false
	var bounds := AABB()
	for child: Node in _copy.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if not mesh.visible or mesh.mesh == null: continue
		var part_bounds: AABB = (_stage.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(part_bounds) if found else part_bounds
		found = true
	if not found: return false
	var focus := Vector3(bounds.get_center().x, bounds.position.y + bounds.size.y * 0.81, 0.0)
	for child: Node in _copy.find_children("*", "Skeleton3D", true, false):
		var skeleton := child as Skeleton3D
		skeleton.force_update_all_bone_transforms()
		var head := skeleton.find_bone("head")
		if head >= 0:
			focus = _stage.to_local((skeleton.global_transform * skeleton.get_bone_global_pose(head)).origin)
			focus.y += bounds.size.y * 0.07
			break
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(0.7, bounds.size.y * 0.50)
	camera.near = 0.01
	camera.far = 20.0
	camera.position = focus + Vector3(0.30, 0.03, 2.5)
	_stage.add_child(camera)
	camera.look_at(focus)
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.55, -0.5, 0.0)
	light.light_energy = 1.4
	_stage.add_child(light)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("eee6d6")
	environment.ambient_light_energy = 0.8
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_stage.add_child(world_environment)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true


func diagnostics() -> Dictionary:
	var scripts := 0
	var meshes := 0
	if is_instance_valid(_copy):
		for node: Node in [_copy] + _copy.find_children("*", "", true, false):
			if node.get_script() != null: scripts += 1
			if node is MeshInstance3D: meshes += 1
	return {"source_visual_instance": source_id, "visual_meshes": meshes,
		"copied_scripts": scripts, "update_mode": _viewport.render_target_update_mode if is_instance_valid(_viewport) else -1}
