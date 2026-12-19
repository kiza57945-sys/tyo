class_name StickerMaker
extends RefCounted
## يحوّل أي صورة إلى ملصق: قص مربع + زوايا مستديرة + إطار أبيض + خلفية شفافة

const INNER := 480
const BORDER := 24

static func stickerize(src: Image) -> Image:
	var img: Image = src.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	var s := mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - s) / 2, (img.get_height() - s) / 2, s, s))
	img.resize(INNER, INNER, Image.INTERPOLATE_BILINEAR)
	var total := INNER + BORDER * 2
	var out := Image.create(total, total, false, Image.FORMAT_RGBA8)
	var r_out := 110
	var r_in := 86
	for y in total:
		var inset := _inset(y, total, r_out)
		out.fill_rect(Rect2i(inset, y, total - inset * 2, 1), Color.WHITE)
	for y in INNER:
		var inset := _inset(y, INNER, r_in)
		out.blit_rect(img, Rect2i(inset, y, INNER - inset * 2, 1), Vector2i(BORDER + inset, BORDER + y))
	return out

static func _inset(y: int, h: int, r: int) -> int:
	var d := mini(y, h - 1 - y)
	if d >= r:
		return 0
	var dy := float(r - d)
	return int(round(float(r) - sqrt(maxf(0.0, float(r * r) - dy * dy))))
