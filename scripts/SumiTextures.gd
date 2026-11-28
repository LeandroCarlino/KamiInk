class_name SumiTextures
extends RefCounted

static var _cache: Dictionary = {}


static func get_bridge_wood_texture() -> ImageTexture:
	if _cache.has("bridge_wood"):
		return _cache["bridge_wood"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 101
	noise.frequency = 0.035

	var grain := FastNoiseLite.new()
	grain.seed = 202
	grain.frequency = 0.18

	for y in range(size):
		var plank_y := y % 32
		var plank_idx := y / 32
		var seam := plank_y == 0 or plank_y == 1
		for x in range(size):
			var n := noise.get_noise_2d(float(x) * 0.35, float(y) * 2.2)
			var g := grain.get_noise_2d(float(x) * 0.2 + float(plank_idx) * 37.0, float(y) * 3.8)
			var base := Color(0.84, 0.79, 0.71)
			var shade := (n * 0.08 + g * 0.06)
			var col := Color(
				clampf(base.r + shade, 0.0, 1.0),
				clampf(base.g + shade * 0.95, 0.0, 1.0),
				clampf(base.b + shade * 0.88, 0.0, 1.0),
				1.0
			)
			# Plank cross joint
			var joint_x := (x + plank_idx * 97) % 128
			if seam or joint_x < 2:
				col = col.lerp(Color(0.11, 0.11, 0.12, 1.0), 0.78)
			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_cache["bridge_wood"] = tex
	return tex


static func get_flagstone_texture() -> ImageTexture:
	if _cache.has("flagstone"):
		return _cache["flagstone"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)

	var cell_noise := FastNoiseLite.new()
	cell_noise.seed = 303
	cell_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell_noise.frequency = 0.032
	cell_noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	cell_noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB

	var wash := FastNoiseLite.new()
	wash.seed = 404
	wash.frequency = 0.045

	for y in range(size):
		for x in range(size):
			var edge := cell_noise.get_noise_2d(float(x), float(y))
			var w := wash.get_noise_2d(float(x), float(y))
			var stone := Color(0.86 + w * 0.07, 0.82 + w * 0.06, 0.75 + w * 0.05, 1.0)
			if edge < -0.78:
				stone = stone.lerp(Color(0.12, 0.12, 0.14, 1.0), 0.68)
			img.set_pixel(x, y, stone)

	var tex := ImageTexture.create_from_image(img)
	_cache["flagstone"] = tex
	return tex


static func get_bamboo_ground_texture() -> ImageTexture:
	if _cache.has("bamboo_ground"):
		return _cache["bamboo_ground"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var wash := FastNoiseLite.new()
	wash.seed = 505
	wash.frequency = 0.032

	for y in range(size):
		for x in range(size):
			var w := wash.get_noise_2d(float(x), float(y))
			var v := 0.84 + w * 0.12
			img.set_pixel(x, y, Color(v, v * 0.96, v * 0.89, 1.0))

	# Paint delicate ink bamboo leaf silhouettes
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in range(42):
		var cx := rng.randf_range(8.0, 248.0)
		var cy := rng.randf_range(8.0, 248.0)
		var ang := rng.randf_range(0.0, TAU)
		var len_px := rng.randf_range(10.0, 22.0)
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		for s in range(-12, 13):
			var u := float(s) / 12.0
			var width := (1.0 - u * u) * 2.4
			for t in range(-3, 4):
				if absf(float(t)) <= width:
					var px := posmod(int(cx + dir.x * u * len_px * 0.5 + perp.x * float(t)), size)
					var py := posmod(int(cy + dir.y * u * len_px * 0.5 + perp.y * float(t)), size)
					var cur := img.get_pixel(px, py)
					img.set_pixel(px, py, cur.lerp(Color(0.18, 0.18, 0.20, 1.0), 0.52))

	var tex := ImageTexture.create_from_image(img)
	_cache["bamboo_ground"] = tex
	return tex


static func get_sanctuary_enso_texture() -> ImageTexture:
	if _cache.has("sanctuary_enso"):
		return _cache["sanctuary_enso"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var wash := FastNoiseLite.new()
	wash.seed = 808
	wash.frequency = 0.04

	var center := Vector2(128.0, 128.0)
	for y in range(size):
		for x in range(size):
			var p := Vector2(float(x), float(y)) - center
			var r := p.length()
			var ang := atan2(p.y, p.x)
			var w := wash.get_noise_2d(float(x), float(y))
			var col := Color(0.89 + w * 0.06, 0.85 + w * 0.05, 0.78 + w * 0.05, 1.0)

			# Giant hand-painted Zen Enso ring with brush gap & bristle texture
			var ring_r := 82.0 + sin(ang * 3.0) * 2.5 + w * 4.5
			var ring_w := 11.0 + cos(ang * 2.0) * 3.0
			var dist_ring := absf(r - ring_r)
			var gap_mask := smoothstep(-2.85, -2.15, ang)
			if dist_ring < ring_w and gap_mask > 0.05:
				var edge_fade := 1.0 - smoothstep(ring_w * 0.45, ring_w, dist_ring)
				var bristle := clampf(0.75 + w * 0.65, 0.2, 1.0)
				col = col.lerp(Color(0.08, 0.08, 0.09, 1.0), edge_fade * gap_mask * bristle)

			# Subtle crimson seal stamp in corner of circle
			if absf(float(x) - 178.0) < 9.0 and absf(float(y) - 176.0) < 9.0:
				col = col.lerp(Color(0.85, 0.09, 0.17, 1.0), 0.78)

			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_cache["sanctuary_enso"] = tex
	return tex


static func get_sakura_petal_texture() -> ImageTexture:
	if _cache.has("sakura_petal"):
		return _cache["sakura_petal"]
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var u := (float(x) / float(size - 1)) * 2.0 - 1.0
			var v := (float(y) / float(size - 1)) * 2.0 - 1.0
			# Teardrop petal with classic sakura notch at top (v < 0)
			var width_at_v := 0.74 * sqrt(clampf(1.0 - v * v, 0.0, 1.0)) * (0.65 + 0.35 * (1.0 - v) * 0.5)
			var notch := 0.0
			if v < -0.35:
				notch = smoothstep(0.24, 0.0, absf(u)) * 0.42
			var d := absf(u) / maxf(width_at_v, 0.05) + notch
			var alpha := 1.0 - smoothstep(0.76, 0.98, d)
			if v < -0.92 or v > 0.94:
				alpha = 0.0
			var col := Color(0.87, 0.10, 0.19, alpha)
			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_cache["sakura_petal"] = tex
	return tex


static func get_ink_drop_texture() -> ImageTexture:
	if _cache.has("ink_drop"):
		return _cache["ink_drop"]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 909
	noise.frequency = 0.065

	for y in range(size):
		for x in range(size):
			var u := (float(x) / float(size - 1)) * 2.0 - 1.0
			var v := (float(y) / float(size - 1)) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var n := noise.get_noise_2d(float(x), float(y)) * 0.38
			var alpha := 1.0 - smoothstep(0.45 + n, 0.76 + n, r)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))

	var tex := ImageTexture.create_from_image(img)
	_cache["ink_drop"] = tex
	return tex


static func get_contact_shadow_texture() -> ImageTexture:
	if _cache.has("contact_shadow"):
		return _cache["contact_shadow"]
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var u := (float(x) / float(size - 1)) * 2.0 - 1.0
			var v := (float(y) / float(size - 1)) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var alpha := pow(clampf(1.0 - r, 0.0, 1.0), 1.8) * 0.58
			img.set_pixel(x, y, Color(0.06, 0.06, 0.07, alpha))

	var tex := ImageTexture.create_from_image(img)
	_cache["contact_shadow"] = tex
	return tex


static func get_mist_cloud_texture() -> ImageTexture:
	if _cache.has("mist_cloud"):
		return _cache["mist_cloud"]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 616
	noise.frequency = 0.035

	for y in range(size):
		for x in range(size):
			var u := (float(x) / float(size - 1)) * 2.0 - 1.0
			var v := (float(y) / float(size - 1)) * 2.0 - 1.0
			var r := sqrt(u * u * 0.65 + v * v * 1.25)
			var w := 0.72 + noise.get_noise_2d(float(x), float(y)) * 0.42
			var alpha := pow(clampf(1.0 - r, 0.0, 1.0), 1.6) * w * 0.42
			img.set_pixel(x, y, Color(0.95, 0.93, 0.89, clampf(alpha, 0.0, 0.55)))

	var tex := ImageTexture.create_from_image(img)
	_cache["mist_cloud"] = tex
	return tex
