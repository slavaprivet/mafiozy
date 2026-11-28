extends Node3D
## SHIP61 agent D — one ship cannonball.
##
## A KINEMATIC projectile, deliberately not a RigidBody3D: the flight is integrated by
## hand at a fixed 1/60 s substep and every segment is swept with a physics ray, so a
## 62 m/s ball cannot tunnel through a thin wall between two physics ticks.  The pool is
## owned by `ship_cannons.gd`; this script only knows how to fly, what it struck and how
## to hand the strike to the castle / boat / powder barrel / water.
##
## SHIP63 agent F: the ball now finds ANY ancestor of the struck collider that exposes
## `apply_hit` (ShipBoat) and damages it.  The firing ship itself is still immune for the
## first OWN_GRACE_S seconds; every other boat is a valid target and reports
## `target_type="other_ship"`.  A collider carrying the `ship_powder_barrel` meta hands
## the strike to its cargo (`explode_from_hit`) and the ball is spent on the spot.
##
## Public API (contract):
##   launch(from, direction, speed, owner_boat, castle, basin[, shot_id])
##   advance(delta) -> Dictionary   (last impact, or {} while still flying)
##   deactivate()
##
## No `class_name` on purpose: the project loads scripts through preload().

const GRAVITY := 15.0
const LIFE_S := 4.8
## Hard ceiling: even a lucky high arc must splash down before the castle when
## the ship is beached on the shore.
const MAX_RANGE := 90.0
const BALL_RADIUS := 0.14
## A ray between two centres can slip past a thin wall when the ball's own radius is
## ignored.  The sweep is extended by the radius, exactly like the catapult stone.
const SWEEP_PAD := 0.22

## Payload promised by SHIP61_CONTRACT.md, section D.
## SHIP63 balance: one iron ball is a light, local breach; the catapult stone stays the
## wall-breaker.  Radius 0.85 / power 32 measured 3..8 bricks per shot on the castle
## curtain (the castle itself floors any radius below 1.0 m, so going under ~0.8 only
## moves the support cascade).  The radius still reaches door boards, gate planks and
## furniture, which are thin wooden targets struck dead on.
const CASTLE_RADIUS := 1.45
const CASTLE_POWER := 95.0
## The small, fast ship ball opens a surface patch, not a mine crater.  The castle
## clamps every blast radius to >= 1.0 m, so the ONLY way to make a ship ball weaker
## than the SHIP62 8..18-brick hit is to lift the burst centre further off the face:
## the outer masonry layer ends 0.55 m past the curtain plane, so event z = half + 0.55
## + offset.  At offset 0.9 the 1.0 m sphere reaches only ~0.44 m sideways into that
## face (3..8 bricks instead of 8..18).  Thin wooden targets (gate leaves, furniture)
## are still hit dead on with offset 0.
const CASTLE_SURFACE_OFFSET := 0.22
## How far the support cascade above a ship-ball hole is allowed to spread, as a
## fraction of the blast radius.  The castle reads this optional event field; a ship
## ball must not collapse a whole 6 x 6 m panel (that stays the catapult's job).
const CASTLE_SUPPORT_RADIUS := 0.62
const CASTLE_WOOD_OFFSET := 0.0
const SHIP_DAMAGE := 55.0
const SHIP_IMPULSE := 8.0
const OWN_GRACE_S := 0.25

var active := false
var velocity := Vector3.ZERO
var age := 0.0
var launch_from := Vector3.ZERO
var shot_id := 0
## DSH_NET: снаряд-дубль, рождённый из чужого сетевого события. Летит и даёт
## эффекты, но НЕ наносит урон: урон и разрушение уже посчитал владелец выстрела.
var net_proxy := false
var owner_boat: Node3D = null
var castle: Node3D = null
var basin: Node = null
var last_impact: Dictionary = {}

var _own_rids: Array[RID] = []
var _mesh: MeshInstance3D = null
var _spin_axis := Vector3.RIGHT
var _spin_rate := 7.0

## The iron of a real ball is never uniform: a mottled procedural map makes the spin
## readable without adding a second draw call for a seam ring.
static var _iron_material: StandardMaterial3D = null
static var _iron_texture: ImageTexture = null


func _ready() -> void:
	_ensure_mesh()
	visible = false


## Called by ShipCannons when the ball leaves the muzzle.  `event_index` is the running
## shot number used in the castle event id ("ship-cannon:<n>").
func launch(from: Vector3, direction: Vector3, speed: float, boat: Node3D,
		castle_node: Node3D, basin_node: Node, event_index: int = 0,
		proxy: bool = false) -> void:
	_ensure_mesh()
	net_proxy = proxy
	global_position = from
	launch_from = from
	var dir: Vector3 = direction
	if dir.length_squared() < 1.0e-8:
		dir = Vector3.FORWARD
	velocity = dir.normalized() * maxf(1.0, speed)
	age = 0.0
	shot_id = event_index
	owner_boat = boat if is_instance_valid(boat) else null
	castle = castle_node if is_instance_valid(castle_node) else null
	basin = basin_node if is_instance_valid(basin_node) else null
	last_impact = {}
	_collect_own_rids()
	# The ball rolls over its own flight axis; the axis is perpendicular to the bore so
	# the mottled surface clearly turns during the flight.
	_spin_axis = velocity.normalized().cross(Vector3.UP)
	if _spin_axis.length_squared() < 1.0e-5:
		_spin_axis = velocity.normalized().cross(Vector3.RIGHT)
	_spin_axis = _spin_axis.normalized() if _spin_axis.length_squared() > 1.0e-8 else Vector3.RIGHT
	_spin_rate = randf_range(5.5, 9.5)
	active = true
	visible = true


func deactivate() -> void:
	active = false
	velocity = Vector3.ZERO
	visible = false


## Advance by an arbitrary frame delta, internally split into 1/60 s sweeps.
## Returns the impact dictionary on the tick that ended the flight, otherwise {}.
func advance(delta: float) -> Dictionary:
	if not active:
		return {}
	var remaining: float = maxf(0.0, delta)
	# A huge frame spike must not teleport the ball through the world.
	var guard := 0
	while remaining > 1.0e-6 and active and guard < 24:
		guard += 1
		var step: float = minf(remaining, 1.0 / 60.0)
		remaining -= step
		var result: Dictionary = _step(step)
		if not result.is_empty():
			return result
	return {}


func _step(step: float) -> Dictionary:
	age += step
	var previous: Vector3 = global_position
	# Semi-implicit Euler: gravity first, then the swept segment.
	velocity += Vector3.DOWN * GRAVITY * step
	var next: Vector3 = previous + velocity * step
	# Water is not a physics body in this project.  Catch the surface crossing before
	# the ray query, otherwise a ball would fly through the sea and only stop on the
	# heightfield seven metres below.
	var water := _water_crossing(previous, next)
	if not water.is_empty():
		return water
	var space: PhysicsDirectSpaceState3D = null
	if is_inside_tree():
		space = get_world_3d().direct_space_state
	if space != null:
		var exclude: Array[RID] = []
		# The first quarter second may still overlap the firing ship; the ball must not
		# explode against its own gunwale.
		if age < OWN_GRACE_S:
			exclude = _own_rids
		var motion: Vector3 = next - previous
		var dir: Vector3 = motion.normalized() if motion.length_squared() > 1.0e-9 else velocity.normalized()
		var query := PhysicsRayQueryParameters3D.create(previous,
			next + dir * SWEEP_PAD, 1, exclude)
		query.hit_from_inside = true
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var result: Dictionary = _react(hit)
			if bool(result.get("ignored", false)):
				# Own ship during the grace window: keep flying.
				global_position = next
				return {}
			return result
	global_position = next
	if is_instance_valid(_mesh):
		_mesh.rotate(_spin_axis, _spin_rate * step)
	if age >= LIFE_S or next.y < -80.0 or next.distance_to(launch_from) > MAX_RANGE:
		deactivate()
		var expired := {"type": "expire", "position": next,
			"direction": velocity.normalized(), "event_id": "ship-cannon:%d" % shot_id}
		last_impact = expired
		return expired
	return {}


func _react(hit: Dictionary) -> Dictionary:
	var point: Vector3 = hit.get("position", global_position)
	var collider: Variant = hit.get("collider")
	var direction: Vector3 = velocity.normalized()
	global_position = point
	# DSH_NET: дубль чужого выстрела доходит до поверхности и рисует эффект, но
	# ничего не ломает: пробоину, урон и разрушение уже применил владелец выстрела.
	if net_proxy:
		if _is_water_point(point):
			return _finish_water(point, direction)
		if _is_castle(point, collider):
			return _finish({"type": "castle", "position": point, "direction": direction,
				"detached": 0, "net_proxy": true,
				"event_id": "ship-cannon:%d" % shot_id})
		if is_instance_valid(_hit_owner(collider)):
			return _finish({"type": "ship", "position": point, "direction": direction,
				"target_type": "net_proxy", "net_proxy": true,
				"event_id": "ship-cannon:%d" % shot_id})
		return _finish({"type": "land", "position": point, "direction": direction,
			"normal": hit.get("normal", Vector3.UP), "net_proxy": true,
			"event_id": "ship-cannon:%d" % shot_id})
	# 0. a powder barrel: the prop carries the `ship_powder_barrel` meta (agent P).  The
	#    cargo that owns it is asked to blow up and the ball is spent there, before the
	#    hull under the barrel is considered: a barrel must explode, not leak.
	if _is_powder_barrel(collider):
		return _react_powder(point, direction, collider)
	# A player hut can stand outside every castle footprint. Hand the exact swept
	# impact to its structural blast API before classifying the contact as dry land.
	for hut: Node in get_tree().get_nodes_in_group("player_wood_hut_destructible"):
		if not is_instance_valid(hut) or not hut.has_method("apply_explosion"): continue
		var hut_result: Variant = hut.call("apply_explosion", {
			"position": point, "radius": CASTLE_RADIUS, "power": CASTLE_POWER,
			"support_radius": CASTLE_SUPPORT_RADIUS, "direction": direction,
			"event_id": "ship-cannon-hut:%d" % shot_id,
		})
		if hut_result is Dictionary and bool(hut_result.get("ok", false)):
			return _finish({"type":"hut","position":point,"direction":direction,
				"collider":_collider_name(collider),"result":hut_result,
				"detached":int(hut_result.get("detached",0)),
				"event_id":"ship-cannon-hut:%d" % shot_id})
	# 1. any boat: the nearest ancestor of the collider that exposes `apply_hit`.
	#    The firing ship itself is ignored for the first OWN_GRACE_S seconds; another
	#    ShipBoat is always a valid target (agent T's second ship).
	var hit_owner: Node = _hit_owner(collider)
	if is_instance_valid(hit_owner):
		var own: bool = hit_owner == owner_boat or _is_under(hit_owner, owner_boat)
		if own and age < OWN_GRACE_S:
			return {"ignored": true}
		var ship_result: Dictionary = {"ok": false}
		if hit_owner.has_method("apply_hit"):
			ship_result = hit_owner.call("apply_hit", point, SHIP_DAMAGE,
				direction * SHIP_IMPULSE, "cannonball")
		return _finish({"type": "ship", "position": point, "direction": direction,
			"target_type": "own_ship" if own else "other_ship", "own": own,
			"collider": _collider_name(collider), "result": ship_result,
			"zone": str(ship_result.get("zone", "")),
			"hole": bool(ship_result.get("hole", false)),
			"event_id": "ship-cannon:%d" % shot_id})
	# 2. the castle: either a collider that belongs to it or a point inside its footprint
	if _is_castle(point, collider):
		var normal: Vector3 = hit.get("normal", -direction)
		if normal.length_squared() < 1.0e-6:
			normal = -direction
		var offset: float = CASTLE_WOOD_OFFSET if _is_wooden_target(collider) \
			else CASTLE_SURFACE_OFFSET
		var blast_point: Vector3 = _castle_blast_point(point, normal, offset)
		var event := {
			"position": blast_point,
			"radius": CASTLE_RADIUS,
			"power": CASTLE_POWER,
			"support_radius": CASTLE_SUPPORT_RADIUS,
			"direction": direction,
			"event_id": "ship-cannon:%d" % shot_id,
		}
		var castle_result: Dictionary = {"ok": false}
		if castle.has_method("apply_explosion"):
			castle_result = castle.call("apply_explosion", event)
		var detached: int = int(castle_result.get("detached", 0))
		return _finish({"type": "castle", "position": point, "direction": direction,
			"collider": _collider_name(collider), "event": event, "result": castle_result,
			"detached": detached, "event_id": "ship-cannon:%d" % shot_id})
	# 3. water (a bank / quay collider under the surface still counts as a splash)
	if _is_water_point(point):
		return _finish_water(point, direction)
	# 4. dry land / masonry that is not the castle
	return _finish({"type": "land", "position": point, "direction": direction,
		"normal": hit.get("normal", Vector3.UP), "collider": _collider_name(collider),
		"event_id": "ship-cannon:%d" % shot_id})


func _finish_water(point: Vector3, direction: Vector3) -> Dictionary:
	if is_instance_valid(basin) and basin.has_method("add_ripple"):
		basin.call("add_ripple", point, 1.4)
	return _finish({"type": "water", "position": point, "direction": direction,
		"normal": Vector3.UP, "event_id": "ship-cannon:%d" % shot_id})


func _finish(result: Dictionary) -> Dictionary:
	result["flight_time"] = age
	result["speed"] = velocity.length()
	last_impact = result
	deactivate()
	return result


# ---------------------------------------------------------------- powder barrels
## A barrel is a physical prop with the `ship_powder_barrel` meta (see agent P's
## ship_powder_cargo.gd).  Walking up the few parents makes it work whether the prop
## itself, or a wrapper Area3D, carries the meta.
func _is_powder_barrel(collider: Variant) -> bool:
	if not (collider is Node):
		return false
	var walk: Node = collider as Node
	var guard := 0
	while walk != null and guard < 8:
		if walk.has_meta("ship_powder_barrel") and bool(walk.get_meta("ship_powder_barrel")):
			return true
		walk = walk.get_parent()
		guard += 1
	return false


## The cargo that owns the barrel: the nearest ancestor (or an explicit
## `ship_powder_owner` meta) with `explode_from_hit`.  Barrels are re-parented to the
## boat / pier when loaded, so when no ancestor answers, the scene is searched once for
## the cargo node.  A barrel hit happens at most a few times per battle, so this scan is
## not on the frame path.
func _powder_owner(collider: Variant) -> Node:
	if not (collider is Node):
		return null
	var walk: Node = collider as Node
	var guard := 0
	while walk != null and guard < 12:
		if walk.has_method("explode_from_hit"):
			return walk
		for key: String in ["ship_powder_owner", "powder_owner"]:
			if not walk.has_meta(key):
				continue
			var explicit: Variant = walk.get_meta(key)
			if explicit is Node and is_instance_valid(explicit) \
					and (explicit as Node).has_method("explode_from_hit"):
				return explicit as Node
		walk = walk.get_parent()
		guard += 1
	var scopes: Array[Node] = []
	if is_inside_tree() and is_instance_valid(get_tree().current_scene):
		scopes.append(get_tree().current_scene)
	var parent := get_parent()
	if is_instance_valid(parent) and not scopes.has(parent):
		scopes.append(parent)
	for scope: Node in scopes:
		for found: Node in scope.find_children("*", "", true, false):
			if found.has_method("explode_from_hit"):
				return found
	return null


func _react_powder(point: Vector3, direction: Vector3, collider: Variant) -> Dictionary:
	var cargo: Node = _powder_owner(collider)
	var result: Dictionary = {"ok": false, "reason": "no_powder_owner"}
	if is_instance_valid(cargo):
		var value: Variant = cargo.call("explode_from_hit", point, direction)
		if value is Dictionary:
			result = value
		else:
			result = {"ok": value != null}
	else:
		# Defensive fallback: a barrel without its cargo still hurts the hull under it.
		var owner_node: Node = _hit_owner(collider)
		if is_instance_valid(owner_node) and owner_node.has_method("apply_hit"):
			result = owner_node.call("apply_hit", point, SHIP_DAMAGE,
				direction * SHIP_IMPULSE, "powder")
	return _finish({"type": "powder", "position": point, "direction": direction,
		"target_type": "powder_barrel", "collider": _collider_name(collider),
		"owner": cargo.name if is_instance_valid(cargo) else "", "result": result,
		"event_id": "ship-cannon:%d" % shot_id})


# ---------------------------------------------------------------- ships
## Nearest node at/above the collider that can take a hit (ShipBoat.apply_hit).
func _hit_owner(collider: Variant) -> Node:
	if not (collider is Node):
		return null
	var walk: Node = collider as Node
	var guard := 0
	while walk != null and guard < 64:
		if walk.has_method("apply_hit"):
			return walk
		walk = walk.get_parent()
		guard += 1
	return null


# ---------------------------------------------------------------- water helpers
func _water_level() -> float:
	if is_instance_valid(basin) and basin.has_method("water_level"):
		return float(basin.call("water_level"))
	return -0.55


func _depth_at(point: Vector3) -> float:
	if is_instance_valid(basin) and basin.has_method("depth_at"):
		return float(basin.call("depth_at", point.x, point.z))
	return 0.0


func _water_crossing(previous: Vector3, next: Vector3) -> Dictionary:
	if not is_instance_valid(basin) or not basin.has_method("depth_at"):
		return {}
	if _depth_at(next) <= 0.05:
		return {}
	var level: float = _water_level()
	if is_instance_valid(basin) and basin.has_method("water_height_at"):
		level = float(basin.call("water_height_at", next.x, next.z))
	if previous.y > level and next.y <= level:
		var denominator: float = maxf(1.0e-6, previous.y - next.y)
		var t: float = clampf((previous.y - level) / denominator, 0.0, 1.0)
		var point: Vector3 = previous.lerp(next, t)
		point.y = level
		return _finish_water(point, velocity.normalized())
	if next.y <= level:
		return _finish_water(previous, velocity.normalized())
	return {}


func _is_water_point(point: Vector3) -> bool:
	if not is_instance_valid(basin) or not basin.has_method("depth_at"):
		return false
	return _depth_at(point) > 0.05 and point.y <= _water_level() + 0.45


# ---------------------------------------------------------------- castle helpers
## The burst is centred a little outside the face.  A ball that strikes a projecting
## buttress first is measured from the PROJECTION, which would push the burst another
## metre away from the wall and barely scratch it; clamp such strikes back to the curtain
## face before applying the offset.  Interior furniture and gate leaves use offset 0.
func _castle_blast_point(point: Vector3, normal: Vector3, offset: float) -> Vector3:
	var direction: Vector3 = normal
	if direction.length_squared() < 1.0e-6:
		direction = Vector3.UP
	direction = direction.normalized()
	if offset <= 0.001 or not is_instance_valid(castle) \
			or not castle.has_method("wall_half"):
		return point + direction * offset
	var half: float = float(castle.call("wall_half"))
	var local: Vector3 = castle.to_local(point)
	var normal_local: Vector3 = castle.global_basis.inverse() * direction
	var plane: float = half + 0.55
	var along_x: bool = absf(normal_local.x) >= absf(normal_local.z)
	var sign_value: float = signf(normal_local.x if along_x else normal_local.z)
	var axis: float = local.x if along_x else local.z
	var depth: float = (axis - sign_value * plane) * sign_value
	if depth >= -0.6 and depth <= 1.8:
		if along_x:
			local.x = sign_value * plane
		else:
			local.z = sign_value * plane
		point = castle.to_global(local)
	return point + direction * offset


func _is_wooden_target(collider: Variant) -> bool:
	if not (collider is Node):
		return false
	var node := collider as Node
	return bool(node.get_meta("castle_gate", false)) \
		or bool(node.get_meta("castle_furnishing", false)) \
		or str(node.get_meta("surface", "")) == "wood"


func _is_castle(point: Vector3, collider: Variant) -> bool:
	if not is_instance_valid(castle):
		return false
	if _is_under(collider, castle):
		return true
	if castle.has_method("wall_half"):
		var half: float = float(castle.call("wall_half"))
		var local_point: Vector3 = castle.to_local(point)
		if absf(local_point.x) <= half + 8.0 and absf(local_point.z) <= half + 8.0 \
				and local_point.y > -2.0 and local_point.y < 45.0:
			return true
	return false


func _collider_name(collider: Variant) -> String:
	if collider is Node:
		return String((collider as Node).name)
	return ""


func _is_under(node: Variant, root: Node) -> bool:
	if not is_instance_valid(root) or not (node is Node):
		return false
	var walk: Node = node
	var guard := 0
	while walk != null and guard < 64:
		if walk == root:
			return true
		walk = walk.get_parent()
		guard += 1
	return false


# ---------------------------------------------------------------- presentation
func _ensure_mesh() -> void:
	if is_instance_valid(_mesh):
		return
	_mesh = MeshInstance3D.new()
	_mesh.name = "Ball"
	var sphere := SphereMesh.new()
	sphere.radius = BALL_RADIUS
	sphere.height = BALL_RADIUS * 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	_mesh.mesh = sphere
	_mesh.material_override = _shared_iron()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


## One material and one 32x32 mottled map for the whole pool: the ball turns in flight
## and the blotches travel across it, but there is no extra draw call and no asset file.
static func _shared_iron() -> StandardMaterial3D:
	if _iron_material != null:
		return _iron_material
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = 620031
	var blobs: Array[Vector3] = []
	for i: int in 14:
		blobs.append(Vector3(seed_rng.randf_range(0.0, 32.0), seed_rng.randf_range(0.0, 32.0),
			seed_rng.randf_range(0.07, 0.20)))
	for y: int in 32:
		for x: int in 32:
			var grain: float = seed_rng.randf_range(0.86, 1.06)
			for blob: Vector3 in blobs:
				var d: float = Vector2(float(x) - blob.x, float(y) - blob.y).length()
				grain *= 1.0 - float(blob.z) * exp(-d * d / 18.0)
			var tone: float = clampf(grain, 0.55, 1.12)
			image.set_pixel(x, y, Color(0.14 * tone, 0.15 * tone, 0.17 * tone, 1.0))
	_iron_texture = ImageTexture.create_from_image(image)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.85, 0.87, 0.92)
	iron.albedo_texture = _iron_texture
	iron.metallic = 0.85
	iron.roughness = 0.3
	_iron_material = iron
	return iron


func _collect_own_rids() -> void:
	_own_rids.clear()
	if not is_instance_valid(owner_boat):
		return
	var body := owner_boat as CollisionObject3D
	if body != null:
		_own_rids.append(body.get_rid())
	for found: Node in owner_boat.find_children("*", "CollisionObject3D", true, false):
		var collision_object := found as CollisionObject3D
		if collision_object == null:
			continue
		var rid: RID = collision_object.get_rid()
		if not _own_rids.has(rid):
			_own_rids.append(rid)
