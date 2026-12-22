class_name GifView
extends TextureRect
## يعرض GIF متحركاً. يحمّل مرة واحدة ويحفظه على القرص، فيعمل لاحقاً دون إنترنت.

var frames: Array = []
var delays: Array = []
var _t := 0.0
var _i := 0

func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(230, 230)
	set_process(false)

func load_path(path: String) -> void:
	var r: Dictionary = await Api.fetch_gif(path)
	if not is_instance_valid(self) or r.is_empty():
		return
	frames = r.frames
	delays = r.delays
	if frames.is_empty():
		return
	texture = frames[0]
	var s: Vector2 = Vector2(frames[0].get_size())
	var k := minf(300.0 / s.x, 300.0 / s.y)
	custom_minimum_size = s * minf(k, 1.6)
	set_process(frames.size() > 1)

## تشغيل GIF من بايتات محلية (فك الترميز في خيط منفصل)
func load_bytes(bytes: PackedByteArray, max_side := 256) -> void:
	var out := [{}]
	var th := Thread.new()
	th.start(func(): out[0] = GifDecoder.decode(bytes, max_side, 40))
	while th.is_alive():
		await get_tree().process_frame
		if not is_instance_valid(self):
			th.wait_to_finish()
			return
	th.wait_to_finish()
	var d: Dictionary = out[0]
	if d.is_empty() or d.frames.is_empty():
		return
	frames = []
	for im in d.frames:
		frames.append(ImageTexture.create_from_image(im))
	delays = d.delays
	_i = 0
	texture = frames[0]
	custom_minimum_size = Vector2(220, 220)
	set_process(frames.size() > 1)

func _process(d: float) -> void:
	_t += d
	var dl: float = delays[_i]
	if _t >= dl:
		_t = 0.0
		_i = (_i + 1) % frames.size()
		texture = frames[_i]
