class_name BBGearFactory
extends RefCounted
## Code-built gear meshes extracted from main.gd (structure round 3,
## Dec 2026): fallback weapons/shields/helmets for registry rows with
## no .glb. Bodies are verbatim from main.gd; the only changes are
## explicit parameters for what used to be member state -- the material
## cache Dictionary and the glow-materials Array (both owned by main,
## passed in so cached materials and the glow pulse keep their
## lifetime/identity). Lane W2 builders (weapons_armour.gd) still win
## when they know the code; static parts still merge via perf_core.
## main.gd keeps same-name wrappers (_code_weapon, ...) so call sites
## and tests are untouched.
##
## Interface: static builders only, no state of its own.
##   code_weapon(code, cache, glow_mats) -> Node3D
##   code_shield(code, cache) -> Node3D
##   code_helmet(code, cache) -> Node3D

const WeaponsArmour = preload("res://scripts/weapons_armour.gd")
const NodeFactory = preload("res://scripts/systems/node_factory.gd")
const Perf = preload("res://scripts/perf_core.gd")


static func code_weapon(code: String, cache: Dictionary,
		glow_mats: Array) -> Node3D:
	var w2_weapon := WeaponsArmour.build_weapon(code)  # Lane W2
	if w2_weapon:
		return w2_weapon
	var root := Node3D.new()
	root.rotation.y = PI  # match KayKit sword orientation in handslot.r
	var steel := Color(0.78, 0.82, 0.88)
	var gold_col := Color(0.85, 0.62, 0.22)
	var dark := Color(0.14, 0.12, 0.14)
	match code:
		"ember_katana":
			# Glowing red-orange blade, black/red handle, gold_col fittings.
			var blade := NodeFactory.box(cache, root, Vector3(0, 0.92, 0), Vector3(0.055, 1.18, 0.13), Color.WHITE)
			var bm := NodeFactory.emissive(Color(1.0, 0.32, 0.1), 2.4)
			blade.material_override = bm
			glow_mats.append(bm)
			var tip := NodeFactory.box(cache, root, Vector3(0, 1.56, 0.02), Vector3(0.05, 0.16, 0.11), Color.WHITE)
			tip.material_override = bm
			tip.rotation.x = 0.35
			NodeFactory.box(cache, root, Vector3(0, 0.3, 0), Vector3(0.2, 0.06, 0.2), gold_col)
			NodeFactory.box(cache, root, Vector3(0, 0.13, 0), Vector3(0.09, 0.3, 0.09), dark)
			for i in 3:
				NodeFactory.box(cache, root, Vector3(0, 0.05 + i * 0.1, 0.05), Vector3(0.1, 0.05, 0.02),
					Color(0.8, 0.16, 0.18))
		"ornate_greatsword":
			var blade := NodeFactory.box(cache, root, Vector3(0, 1.05, 0), Vector3(0.07, 1.45, 0.2), Color.WHITE)
			var bm := NodeFactory.emissive(Color(0.9, 0.95, 1.0), 1.7)
			blade.material_override = bm
			glow_mats.append(bm)
			for side in [-1.0, 1.0]:
				var wing := NodeFactory.box(cache, root, Vector3(side * 0.24, 0.36, 0),
					Vector3(0.42, 0.09, 0.12), gold_col)
				wing.rotation.z = side * 0.45
			var gem := NodeFactory.sphere(cache, root, Vector3(0, 0.34, 0.1), 0.09, Color.WHITE)
			gem.material_override = NodeFactory.emissive(Color(0.25, 0.55, 1.0), 2.2)
			NodeFactory.box(cache, root, Vector3(0, 0.14, 0), Vector3(0.1, 0.34, 0.1), Color(0.3, 0.2, 0.12))
			NodeFactory.sphere(cache, root, Vector3(0, -0.06, 0), 0.09, gold_col)
		"rune_shortsword":
			var blade := NodeFactory.box(cache, root, Vector3(0, 0.78, 0), Vector3(0.06, 0.92, 0.17), Color.WHITE)
			var bm := NodeFactory.emissive(Color(0.2, 0.85, 0.8), 1.5)
			blade.material_override = bm
			glow_mats.append(bm)
			for i in 3:
				var rune := NodeFactory.box(cache, root, Vector3(0, 0.55 + i * 0.26, 0.09),
					Vector3(0.05, 0.12, 0.02), Color.WHITE)
				rune.material_override = NodeFactory.emissive(Color(0.7, 1.0, 0.95), 2.6)
				rune.rotation.z = 0.5 if i % 2 == 0 else -0.5
			NodeFactory.box(cache, root, Vector3(0, 0.3, 0), Vector3(0.34, 0.07, 0.12), gold_col)
			NodeFactory.box(cache, root, Vector3(0, 0.13, 0), Vector3(0.09, 0.28, 0.09), Color(0.35, 0.22, 0.12))
			var pommel := NodeFactory.sphere(cache, root, Vector3(0, -0.05, 0), 0.08, Color.WHITE)
			pommel.material_override = NodeFactory.emissive(Color(0.2, 0.9, 0.85), 2.0)
		"battle_axe":
			NodeFactory.box(cache, root, Vector3(0, 0.55, 0), Vector3(0.09, 1.25, 0.09), Color(0.4, 0.27, 0.15))
			for i in 3:
				NodeFactory.box(cache, root, Vector3(0, 0.08 + i * 0.13, 0), Vector3(0.12, 0.07, 0.12),
					Color(0.25, 0.16, 0.1))
			var head := NodeFactory.box(cache, root, Vector3(0, 1.08, 0.18), Vector3(0.07, 0.48, 0.36), steel)
			head.rotation.x = 0.18
			var edge := NodeFactory.box(cache, root, Vector3(0, 1.08, 0.38), Vector3(0.05, 0.54, 0.08),
				Color(0.9, 0.93, 0.97))
			edge.rotation.x = 0.18
			NodeFactory.box(cache, root, Vector3(0, 1.08, -0.2), Vector3(0.07, 0.34, 0.22), steel)
			var rune := NodeFactory.box(cache, root, Vector3(0.05, 1.08, 0.26), Vector3(0.02, 0.3, 0.08),
				Color.WHITE)
			rune.material_override = NodeFactory.emissive(Color(0.55, 0.85, 1.0), 1.8)
		"rune_dagger":
			var blade := NodeFactory.box(cache, root, Vector3(0, 0.62, 0), Vector3(0.05, 0.62, 0.13), Color(0.16, 0.15, 0.2))
			blade.rotation.x = 0.16
			var rune := NodeFactory.box(cache, root, Vector3(0, 0.62, 0.075), Vector3(0.03, 0.42, 0.02), Color.WHITE)
			rune.material_override = NodeFactory.emissive(Color(1.0, 0.25, 0.2), 2.4)
			glow_mats.append(rune.material_override)
			NodeFactory.box(cache, root, Vector3(0, 0.28, 0), Vector3(0.3, 0.06, 0.1), gold_col)
			NodeFactory.box(cache, root, Vector3(0, 0.13, 0), Vector3(0.08, 0.26, 0.08), dark)
		"amethyst_axe":
			NodeFactory.box(cache, root, Vector3(0, 0.6, 0), Vector3(0.09, 1.4, 0.09), Color(0.3, 0.2, 0.14))
			var head := NodeFactory.box(cache, root, Vector3(0, 1.18, 0.22), Vector3(0.09, 0.56, 0.44), Color.WHITE)
			var hm := NodeFactory.emissive(Color(0.62, 0.35, 0.95), 1.5)
			head.material_override = hm
			glow_mats.append(hm)
			NodeFactory.box(cache, root, Vector3(0, 1.18, -0.22), Vector3(0.09, 0.46, 0.34), Color.WHITE).material_override = hm
			NodeFactory.sphere(cache, root, Vector3(0, 1.18, 0), 0.13, gold_col)
		"dark_rune_sword":
			NodeFactory.box(cache, root, Vector3(0, 0.95, 0), Vector3(0.06, 1.3, 0.17), Color(0.13, 0.13, 0.18))
			for i in 4:
				var rune := NodeFactory.box(cache, root, Vector3(0, 0.55 + i * 0.3, 0.095),
					Vector3(0.045, 0.15, 0.02), Color.WHITE)
				rune.material_override = NodeFactory.emissive(Color(0.35, 0.7, 1.0), 2.6)
				rune.rotation.z = 0.45 if i % 2 == 0 else -0.45
				if i == 0:
					glow_mats.append(rune.material_override)
			NodeFactory.box(cache, root, Vector3(0, 0.28, 0), Vector3(0.4, 0.07, 0.12), Color(0.25, 0.25, 0.32))
			NodeFactory.box(cache, root, Vector3(0, 0.12, 0), Vector3(0.09, 0.3, 0.09), dark)
		"ember_lance":
			NodeFactory.box(cache, root, Vector3(0, 0.85, 0), Vector3(0.08, 2.1, 0.08), Color(0.16, 0.12, 0.14))
			var _blade := NodeFactory.box(cache, root, Vector3(0, 2.05, 0), Vector3(0.06, 0.75, 0.22), Color(0.2, 0.16, 0.2))
			var core := NodeFactory.sphere(cache, root, Vector3(0, 1.72, 0), 0.14, Color.WHITE)
			core.material_override = NodeFactory.emissive(Color(1.0, 0.35, 0.12), 2.8)
			glow_mats.append(core.material_override)
			for side in [-1.0, 1.0]:
				var fin := NodeFactory.box(cache, root, Vector3(0, 1.8, side * 0.2), Vector3(0.05, 0.5, 0.2),
					Color(0.7, 0.18, 0.16))
				fin.rotation.x = side * 0.5
		"leaf_spear":
			NodeFactory.box(cache, root, Vector3(0, 0.85, 0), Vector3(0.07, 2.0, 0.07), Color(0.42, 0.3, 0.17))
			var blade := NodeFactory.box(cache, root, Vector3(0, 2.1, 0), Vector3(0.05, 0.7, 0.2), steel)
			blade.rotation.x = 0.1
			var gem := NodeFactory.sphere(cache, root, Vector3(0, 1.78, 0), 0.1, Color.WHITE)
			gem.material_override = NodeFactory.emissive(Color(0.45, 0.95, 0.5), 2.0)
			glow_mats.append(gem.material_override)
		"tide_repulsor", "umbral_sword", "night_sky", "crystal_sword":
			var blade_color: Color = {"tide_repulsor": Color(0.35, 0.9, 0.88),
				"umbral_sword": Color(0.1, 0.1, 0.14),
				"night_sky": Color(0.45, 0.3, 0.85),
				"crystal_sword": Color(0.75, 0.95, 1.0)}[code]
			var blade := NodeFactory.box(cache, root, Vector3(0, 0.98, 0), Vector3(0.06, 1.35, 0.19), Color.WHITE)
			var bm := NodeFactory.emissive(blade_color, 1.15 if code == "umbral_sword" else 1.9)
			blade.material_override = bm
			glow_mats.append(bm)
			var tip := NodeFactory.box(cache, root, Vector3(0, 1.72, 0), Vector3(0.05, 0.18, 0.15), Color.WHITE)
			tip.material_override = bm
			tip.rotation.x = 0.3
			NodeFactory.box(cache, root, Vector3(0, 0.3, 0), Vector3(0.42, 0.08, 0.13), gold_col)
			NodeFactory.box(cache, root, Vector3(0, 0.13, 0), Vector3(0.09, 0.3, 0.09), dark)
			var gem := NodeFactory.sphere(cache, root, Vector3(0, 0.3, 0.09), 0.07, Color.WHITE)
			gem.material_override = NodeFactory.emissive(blade_color.lightened(0.3), 2.4)
		"war_hammer":
			NodeFactory.box(cache, root, Vector3(0, 0.62, 0), Vector3(0.09, 1.45, 0.09), Color(0.4, 0.27, 0.15))
			NodeFactory.box(cache, root, Vector3(0, 1.32, 0), Vector3(0.3, 0.38, 0.56), steel)
			for side in [-1.0, 1.0]:
				NodeFactory.box(cache, root, Vector3(0, 1.32, side * 0.4), Vector3(0.38, 0.46, 0.1), gold_col)
			var rune := NodeFactory.sphere(cache, root, Vector3(0.19, 1.32, 0), 0.09, Color.WHITE)
			rune.material_override = NodeFactory.emissive(Color(1.0, 0.6, 0.25), 2.0)
			glow_mats.append(rune.material_override)
		"ornate_bow":
			for i in 7:
				var t := (float(i) / 6.0 - 0.5) * 2.0
				var seg := NodeFactory.box(cache, root, Vector3(0, 0.75 + t * 0.78, -absf(t) * 0.34 + 0.1),
					Vector3(0.06, 0.3, 0.09), Color(0.85, 0.78, 0.62))
				seg.rotation.x = t * 0.55
			NodeFactory.box(cache, root, Vector3(0, 0.75, -0.22), Vector3(0.025, 1.62, 0.025),
				Color(0.92, 0.9, 0.85))
			var gem := NodeFactory.sphere(cache, root, Vector3(0, 0.75, 0.14), 0.09, Color.WHITE)
			gem.material_override = NodeFactory.emissive(Color(0.4, 0.9, 0.95), 2.2)
			glow_mats.append(gem.material_override)
	Perf.merge_static_children(root)  # perf: static parts -> 1-3 draws
	return root


static func code_shield(code: String, cache: Dictionary) -> Node3D:
	var w2_shield := WeaponsArmour.build_shield(code)  # Lane W2
	if w2_shield:
		return w2_shield
	var root := Node3D.new()
	match code:
		"heater_shield":
			# Warm wood centre, teal riveted border (tapered heater shape).
			NodeFactory.box(cache, root, Vector3(0, 0.08, 0), Vector3(0.78, 0.72, 0.09), Color(0.55, 0.38, 0.22))
			var taper := NodeFactory.box(cache, root, Vector3(0, -0.42, 0), Vector3(0.52, 0.42, 0.09),
				Color(0.55, 0.38, 0.22))
			taper.rotation.z = 0.0
			var tip := NodeFactory.box(cache, root, Vector3(0, -0.68, 0), Vector3(0.3, 0.3, 0.09),
				Color(0.55, 0.38, 0.22))
			tip.rotation.z = PI / 4.0
			var teal := Color(0.12, 0.55, 0.58)
			NodeFactory.box(cache, root, Vector3(0, 0.46, 0.03), Vector3(0.86, 0.13, 0.1), teal)
			NodeFactory.box(cache, root, Vector3(-0.4, 0.05, 0.03), Vector3(0.13, 0.85, 0.1), teal)
			NodeFactory.box(cache, root, Vector3(0.4, 0.05, 0.03), Vector3(0.13, 0.85, 0.1), teal)
			for rx in [-0.4, -0.2, 0.0, 0.2, 0.4]:
				NodeFactory.sphere(cache, root, Vector3(rx, 0.46, 0.1), 0.035, Color(0.85, 0.8, 0.6))
			for ry in [-0.25, 0.05, 0.35]:
				NodeFactory.sphere(cache, root, Vector3(-0.4, ry, 0.1), 0.035, Color(0.85, 0.8, 0.6))
				NodeFactory.sphere(cache, root, Vector3(0.4, ry, 0.1), 0.035, Color(0.85, 0.8, 0.6))
			NodeFactory.box(cache, root, Vector3(0, 0.05, 0.07), Vector3(0.16, 0.6, 0.05), teal)
		"viking_shield":
			var disc := MeshInstance3D.new()
			var dm := CylinderMesh.new()
			dm.top_radius = 0.52
			dm.bottom_radius = 0.52
			dm.height = 0.09
			dm.radial_segments = 24
			dm.material = NodeFactory.mat(cache, Color(0.52, 0.36, 0.2))
			disc.mesh = dm
			disc.rotation.x = PI / 2.0
			root.add_child(disc)
			for i in 4:
				NodeFactory.box(cache, root, Vector3(-0.36 + i * 0.24, 0, 0.055), Vector3(0.03, 0.95, 0.02),
					Color(0.38, 0.25, 0.14))
			var rim := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 0.47
			rm.outer_radius = 0.56
			rm.rings = 28
			rm.ring_segments = 8
			rm.material = NodeFactory.mat(cache, Color(0.62, 0.66, 0.72))
			rim.mesh = rm
			rim.rotation.x = PI / 2.0  # B1: rim faces +Z like the disc
			root.add_child(rim)
			var boss := NodeFactory.sphere(cache, root, Vector3(0, 0, 0.1), 0.17, Color(0.7, 0.74, 0.8))
			boss.scale = Vector3(1, 1, 0.65)
	root.scale = Vector3.ONE * 0.78
	Perf.merge_static_children(root)  # perf: static parts -> 1-2 draws
	return root


static func code_helmet(code: String, cache: Dictionary) -> Node3D:
	var root := Node3D.new()
	var steel := Color(0.72, 0.76, 0.82)
	var gold_col := Color(0.85, 0.62, 0.22)
	match code:
		"great_helm":
			var helm := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.55
			hm.bottom_radius = 0.6
			hm.height = 0.95
			hm.radial_segments = 14
			hm.material = NodeFactory.mat(cache, steel)
			helm.mesh = hm
			helm.position.y = 0.42
			root.add_child(helm)
			NodeFactory.box(cache, root, Vector3(0, 0.52, 0.58), Vector3(0.7, 0.09, 0.05), Color(0.05, 0.05, 0.07))
			NodeFactory.box(cache, root, Vector3(0, 0.28, 0.6), Vector3(0.09, 0.5, 0.05), Color(0.05, 0.05, 0.07))
			var band := MeshInstance3D.new()
			var bm2 := TorusMesh.new()
			bm2.inner_radius = 0.54
			bm2.outer_radius = 0.63
			bm2.rings = 18
			bm2.ring_segments = 6
			bm2.material = NodeFactory.mat(cache, gold_col)
			band.mesh = bm2
			band.position.y = 0.82  # B1: torus ring is XZ; PI/2 stood it vertical
			root.add_child(band)
			NodeFactory.box(cache, root, Vector3(0, 0.95, 0), Vector3(0.12, 0.16, 0.9), gold_col)
		"hood":
			var hood := NodeFactory.sphere(cache, root, Vector3(0, 0.5, -0.28), 0.62, Color(0.24, 0.32, 0.28))
			hood.scale = Vector3(1.0, 1.12, 1.05)
			var peak := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.02
			pm.bottom_radius = 0.42
			pm.height = 0.8
			pm.radial_segments = 10
			pm.material = NodeFactory.mat(cache, Color(0.24, 0.32, 0.28))
			peak.mesh = pm
			peak.position = Vector3(0, 0.85, -0.35)
			peak.rotation.x = 0.65
			root.add_child(peak)
		"circlet":
			var band := MeshInstance3D.new()
			var bm2 := TorusMesh.new()
			bm2.inner_radius = 0.5
			bm2.outer_radius = 0.58
			bm2.rings = 20
			bm2.ring_segments = 6
			bm2.material = NodeFactory.mat(cache, gold_col)
			band.mesh = bm2
			band.rotation.x = -0.18  # B1: slight tilt only, ring stays horizontal
			band.position.y = 0.68
			root.add_child(band)
			var gem := NodeFactory.sphere(cache, root, Vector3(0, 0.6, 0.56), 0.11, Color.WHITE)
			gem.material_override = NodeFactory.emissive(Color(0.9, 0.25, 0.35), 2.0)
		"horned_helm":
			var helm := NodeFactory.sphere(cache, root, Vector3(0, 0.58, -0.05), 0.6, steel)
			helm.scale = Vector3(1, 0.82, 1)
			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hm := CylinderMesh.new()
				hm.top_radius = 0.015
				hm.bottom_radius = 0.09
				hm.height = 0.85
				hm.radial_segments = 8
				hm.material = NodeFactory.mat(cache, Color(0.88, 0.82, 0.7))
				horn.mesh = hm
				horn.position = Vector3(side * 0.68, 0.72, 0)
				horn.rotation.z = side * -1.15
				root.add_child(horn)
			NodeFactory.box(cache, root, Vector3(0, 0.4, 0.58), Vector3(0.12, 0.5, 0.05), steel)
		"wizard_hat":
			var brim := MeshInstance3D.new()
			var bm3 := CylinderMesh.new()
			bm3.top_radius = 0.78
			bm3.bottom_radius = 0.84
			bm3.height = 0.07
			bm3.radial_segments = 18
			bm3.material = NodeFactory.mat(cache, Color(0.42, 0.3, 0.18))
			brim.mesh = bm3
			brim.position.y = 0.72
			root.add_child(brim)
			var cone := MeshInstance3D.new()
			var cm2 := CylinderMesh.new()
			cm2.top_radius = 0.03
			cm2.bottom_radius = 0.52
			cm2.height = 1.25
			cm2.radial_segments = 14
			cm2.material = NodeFactory.mat(cache, Color(0.47, 0.34, 0.2))
			cone.mesh = cm2
			cone.position = Vector3(0.05, 1.3, -0.05)
			cone.rotation.z = -0.16
			root.add_child(cone)
			var band2 := MeshInstance3D.new()
			var tm2 := TorusMesh.new()
			tm2.inner_radius = 0.48
			tm2.outer_radius = 0.57
			tm2.rings = 18
			tm2.ring_segments = 6
			tm2.material = NodeFactory.mat(cache, Color(0.25, 0.16, 0.1))
			band2.mesh = tm2  # B1: horizontal hat band, no PI/2
			band2.position.y = 0.82
			root.add_child(band2)
	root.scale = Vector3.ONE * 0.55  # was ~1.2m wide on 1.8m hero
	Perf.merge_static_children(root)  # perf: static parts -> 1-2 draws
	return root
