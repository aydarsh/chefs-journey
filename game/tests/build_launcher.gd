extends SceneTree

# The tile samples and the two small openings belong to the approved 1254 px artwork.
const SOURCE_SIZE := 1254
const LAYER := 432 # 108 dp
const ART := 264 # 66 dp
const INSET := (LAYER - ART) / 2
enum { UNKNOWN, METAL, WALL }

func _init() -> void:
	var source := ProjectSettings.globalize_path("res://../design/launcher/ladles.png")
	var art := Image.load_from_file(source)
	if art == null or art.get_size() != Vector2i(SOURCE_SIZE,SOURCE_SIZE):
		push_error("Expected the approved 1254 px ladles.png")
		quit(1)
		return
	art.convert(Image.FORMAT_RGBA8)
	var main := art.duplicate() as Image
	main.resize(192,192,Image.INTERPOLATE_LANCZOS)
	var bg := tiles(art)
	var fg := copper(art)
	var mono := Image.create_empty(LAYER,LAYER,false,Image.FORMAT_RGBA8)
	for y in LAYER:
		for x in LAYER:
			var c := fg.get_pixel(x,y)
			if c.a > 0:
				mono.set_pixel(x,y,Color(1,1,1,c.a))
				# Undo premultiplication for the straight-alpha launcher PNG.
				fg.set_pixel(x,y,Color(c.r/c.a,c.g/c.a,c.b/c.a,c.a))
	var layers := {"main":main,"background":bg,"foreground":fg,"monochrome":mono}
	for layer in layers:
		var result: Error = layers[layer].save_png("res://assets/launcher/"+layer+".png")
		if result != OK:
			push_error("Could not save "+layer+": "+error_string(result))
			quit(1)
			return
	quit()

# Join the left and right ends of two unshadowed tiles in the same row.
# Repeat entire courses with staggered grout, including the overscan.
func tiles(art: Image) -> Image:
	var tile := Image.create_empty(390,188,false,Image.FORMAT_RGBA8)
	tile.blit_rect(art,Rect2i(46,430,195,188),Vector2i.ZERO)
	tile.blit_rect(art,Rect2i(1019,430,195,188),Vector2i(195,0))
	tile.resize(82,40,Image.INTERPOLATE_LANCZOS)
	var bg := Image.create_empty(LAYER,LAYER,false,Image.FORMAT_RGBA8)
	var rect := Rect2i(Vector2i.ZERO,tile.get_size())
	var start := 11
	for y in range(14 - tile.get_height(),LAYER,tile.get_height()):
		start = (start + tile.get_width()/2) % tile.get_width()
		for x in range(start - tile.get_width(),LAYER,tile.get_width()):
			bg.blit_rect(tile,rect,Vector2i(x,y))
	return bg

# White reflections and white grout can both fail a copper colour test.
# Remove only the connected wall and the two real gaps under the hooks.
func clear_wall(data: PackedByteArray, seed: Vector2i) -> void:
	var start := seed.y*SOURCE_SIZE + seed.x
	var stack := PackedInt32Array([start])
	data[start] = WALL
	var offsets: Array[int] = [-1,1,-SOURCE_SIZE,SOURCE_SIZE]
	while not stack.is_empty():
		var p := stack[-1]
		stack.resize(stack.size()-1)
		for delta in offsets:
			var n := p + delta
			if n < 0 or n >= data.size() or data[n] != UNKNOWN:
				continue
			if abs(n%SOURCE_SIZE - p%SOURCE_SIZE) > 1:
				continue
			data[n] = WALL
			stack.append(n)

func copper(art: Image) -> Image:
	var bytes := art.get_data()
	var mask := PackedByteArray()
	mask.resize(SOURCE_SIZE*SOURCE_SIZE)
	for i in mask.size():
		if bytes[i*4] > bytes[i*4+1]+4:
			mask[i] = METAL
	for seed in [Vector2i.ZERO,Vector2i(475,366),Vector2i(780,366)]:
		clear_wall(mask,seed)
	for i in mask.size():
		if mask[i] == WALL:
			bytes[i*4+3] = 0
	var metal := Image.create_from_data(SOURCE_SIZE,SOURCE_SIZE,false,Image.FORMAT_RGBA8,bytes)
	# Filter only the copper colours into translucent edges, never green tile.
	metal.premultiply_alpha()
	metal.generate_mipmaps()
	metal.resize(ART,ART,Image.INTERPOLATE_TRILINEAR)
	metal.clear_mipmaps()
	var fg := Image.create_empty(LAYER,LAYER,false,Image.FORMAT_RGBA8)
	fg.blit_rect(metal,Rect2i(0,0,ART,ART),Vector2i(INSET,INSET))
	return fg
