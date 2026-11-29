extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene: Node3D=(load("res://scenes/castle.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 160: await physics_frame
	var player: CharacterBody3D=scene.get("_player")
	var weapons: Node=scene.get("preview_weapons")
	weapons.equip("building_plan")
	var camera:=Camera3D.new(); scene.add_child(camera)
	camera.global_position=player.global_position+Vector3(2.2,1.75,2.6)
	camera.look_at(player.global_position+Vector3(0,1.12,0.36))
	camera.fov=46.0; camera.current=true
	for i in 20: await process_frame
	var path:=ProjectSettings.globalize_path("user://plan_grip_visual.png")
	var result:=root.get_texture().get_image().save_png(path)
	print("PLAN_GRIP_VISUAL ",path," result=",result," samples=",weapons.construction_plan._grip_pose_samples)
	quit(0 if result==OK else 1)
