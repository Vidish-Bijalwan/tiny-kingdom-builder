class_name BBActorHelpers
extends RefCounted
## Actor/scene helpers extracted from main.gd (structure round 3,
## Dec 2026): animation lookup/playback, model tinting, gear
## attachment slots + culling fixes, environment cull ranges,
## MultiMesh scatter nodes, portal tint, PvP cursor diamonds. Bodies
## are verbatim from main.gd; the player model arrives as an explicit
## parameter where main used to read it as member state. main.gd
## keeps same-name wrappers (_find_anim, _gear_slot, ...) so call
## sites and tests are untouched.
##
## Interface: static helpers only, no state of its own.
##   find_anim(node) / play_anim(anim, name, speed)
##   tint_model(node, tint)
##   gear_slot(player_model, bone_name) -> Node3D
##   is_code_gear(node, player_model) / fix_gear_culling(model)
##   env_cull(root, range_m) -> int
##   multimesh(parent, mesh, transforms, vis_range, cast_shadow,
##       chunk_aabb)
##   set_portal_visual(node, open)
##   make_cursor_diamond(parent, y) / set_diamond(diamond, name)

const NodeFactory = preload("res://scripts/systems/node_factory.gd")
const Pvp = preload("res://scripts/pvp_duels.gd")


static func find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := find_anim(child)
		if found:
			return found
	return null


static func play_anim(anim: AnimationPlayer, anim_name: String,
		speed := 1.0) -> void:
	if anim and anim.has_animation(anim_name) and anim.current_animation != anim_name:
		anim.speed_scale = speed
		anim.play(anim_name, 0.15)
	elif anim:
		anim.speed_scale = speed


static func tint_model(node: Node, tint: Color) -> void:
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		for surf in mi.mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(surf)
			if mat == null:
				mat = mi.mesh.surface_get_material(surf)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() \
					as StandardMaterial3D
				dup.albedo_color = tint
				dup.roughness = 0.92
				mi.set_surface_override_material(surf, dup)


static func gear_slot(player_model: Node3D, bone_name: String) -> Node3D:
	if not player_model:
		return null
	var attach_name := "GearSlot_" + bone_name.replace(".", "_")
	var existing := player_model.find_child(attach_name, true, false)
	if existing:
		return existing
	var direct := player_model.find_child(bone_name, true, false)
	if direct and direct is Node3D and not (direct is MeshInstance3D):
		return direct
	var skeletons := player_model.find_children("*", "Skeleton3D", true, false)
	for sk in skeletons:
		var skeleton := sk as Skeleton3D
		if skeleton.find_bone(bone_name) >= 0:
			var attach := BoneAttachment3D.new()
			attach.name = attach_name
			attach.bone_name = bone_name
			skeleton.add_child(attach)
			return attach
	return null


static func is_code_gear(node: Node, player_model: Node3D) -> bool:
	var cur: Node = node
	while cur and cur != player_model:
		if String(cur.name) in ["CodeWeapon", "CodeOffhand", "CodeShield",
				"CodeHelmet", "PauldronL", "PauldronR", "RoninHair"]:
			return true
		cur = cur.get_parent()
	return false


static func fix_gear_culling(model: Node) -> void:
	if not model:
		return
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		mi.extra_cull_margin = 2.5
		if mi.skin:
			mi.custom_aabb = AABB(Vector3(-2.5, -1.0, -2.5),
				Vector3(5.0, 5.5, 5.0))


static func env_cull(root: Node, range_m: float) -> int:
	if root == null:
		return 0
	var n := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is GeometryInstance3D:
			var gi := node as GeometryInstance3D
			gi.visibility_range_end = range_m
			gi.visibility_range_end_margin = 14.0
			n += 1
	return n


static func multimesh(parent: Node, mesh: Mesh, transforms: Array,
		vis_range: float = 0.0, cast_shadow: bool = true,
		chunk_aabb: bool = false) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	# B3 culling: explicit chunk AABB (frustum), visibility range
	# (distance), shadow opt-out for small/far scatter.
	if chunk_aabb:
		mmi.custom_aabb = AABB(Vector3(-22, -12, -22), Vector3(44, 34, 44))
	if vis_range > 0.0:
		mmi.visibility_range_end = vis_range
		mmi.visibility_range_end_margin = 10.0
	if not cast_shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


static func set_portal_visual(node: MeshInstance3D, open: bool) -> void:
	if node and node.mesh and node.material_override:
		(node.material_override as StandardMaterial3D).albedo_color = \
			Color(0.35, 0.85, 1.0, 0.55) if open else Color(0.5, 0.18, 0.16, 0.4)


static func make_cursor_diamond(parent: Node, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.11
	mesh.height = 0.36
	# 4 radial segments + 2 rings = octahedron: pointed top/bottom,
	# straight edges — a real ◆ silhouette. (8 seg/4 rings scaled was
	# a smooth oval "green blob" over the head, dusk shot 20 Dec.)
	mesh.radial_segments = 4
	mesh.rings = 2
	mi.mesh = mesh
	mi.rotation.y = PI / 4.0  # flat face toward camera at spawn yaw
	mi.position = Vector3(0, y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	mi.material_override = NodeFactory.emissive(Pvp.cursor_color("green"), 1.15)
	mi.set_meta("cursor", "green")
	mi.set_meta("wv_no_batch", true)  # dynamic colour; never merge/free
	parent.add_child(mi)
	return mi


static func set_diamond(diamond, cursor_name: String) -> void:
	if not diamond or not is_instance_valid(diamond):
		return
	if str(diamond.get_meta("cursor", "")) == cursor_name:
		return
	diamond.set_meta("cursor", cursor_name)
	diamond.material_override = NodeFactory.emissive(
		Pvp.cursor_color(cursor_name), 1.15)
