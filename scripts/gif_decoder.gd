class_name GifDecoder
extends RefCounted
## فك ترميز GIF متحرك داخل التطبيق (بدون مكتبات). النتيجة: {frames: Array[Image], delays: Array[float]}
## تُصغَّر الإطارات إلى max_side لتخفيف الذاكرة والمعالجة على الأجهزة الضعيفة.

static func decode(b: PackedByteArray, max_side := 256, max_frames := 40) -> Dictionary:
	var res := {"frames": [], "delays": []}
	if b.size() < 14 or b.slice(0, 3).get_string_from_ascii() != "GIF":
		return res
	var W := b.decode_u16(6)
	var H := b.decode_u16(8)
	if W == 0 or H == 0 or W * H > 4000000:
		return res
	var pk := b[10]
	var pos := 13
	var gct := PackedByteArray()
	if pk & 0x80:
		var n := 3 * (1 << ((pk & 7) + 1))
		gct = b.slice(pos, pos + n)
		pos += n
	var canvas := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var delay := 0.1
	var trans := -1
	var disposal := 0
	var prev: Image = null
	var last_rect := Rect2i()
	var scale_k := minf(1.0, float(max_side) / float(maxi(W, H)))
	while pos < b.size() and res.frames.size() < max_frames:
		var blk := b[pos]
		pos += 1
		if blk == 0x3B:
			break
		if blk == 0x21:
			var label := b[pos]
			pos += 1
			if label == 0xF9 and pos + 5 < b.size():
				var gp := b[pos + 1]
				disposal = (gp >> 2) & 7
				delay = maxf(0.04, b.decode_u16(pos + 2) / 100.0)
				trans = b[pos + 4] if (gp & 1) else -1
			# تخطي الكتل الفرعية
			while pos < b.size():
				var sz := b[pos]
				pos += 1
				if sz == 0:
					break
				pos += sz
			continue
		if blk != 0x2C:
			break
		var ix := b.decode_u16(pos)
		var iy := b.decode_u16(pos + 2)
		var iw := b.decode_u16(pos + 4)
		var ih := b.decode_u16(pos + 6)
		var ip := b[pos + 8]
		pos += 9
		var pal := gct
		if ip & 0x80:
			var n2 := 3 * (1 << ((ip & 7) + 1))
			pal = b.slice(pos, pos + n2)
			pos += n2
		var interlaced := (ip & 0x40) != 0
		var minc := b[pos]
		pos += 1
		var data := PackedByteArray()
		while pos < b.size():
			var sz2 := b[pos]
			pos += 1
			if sz2 == 0:
				break
			data.append_array(b.slice(pos, pos + sz2))
			pos += sz2
		var idx := _lzw(data, minc, iw * ih)
		if disposal == 3:
			prev = canvas.duplicate()
		# رسم الإطار في اللوحة
		var rgba := PackedByteArray()
		rgba.resize(iw * ih * 4)
		var rows: Array = _row_order(ih, interlaced)
		for sy in ih:
			var dy: int = rows[sy]
			for x in iw:
				var ci := idx[sy * iw + x]
				var o := (dy * iw + x) * 4
				if ci == trans or ci * 3 + 2 >= pal.size():
					rgba[o + 3] = 0
				else:
					rgba[o] = pal[ci * 3]
					rgba[o + 1] = pal[ci * 3 + 1]
					rgba[o + 2] = pal[ci * 3 + 2]
					rgba[o + 3] = 255
		var fimg := Image.create_from_data(iw, ih, false, Image.FORMAT_RGBA8, rgba)
		canvas.blend_rect(fimg, Rect2i(0, 0, iw, ih), Vector2i(ix, iy))
		var out: Image = canvas.duplicate()
		if scale_k < 1.0:
			out.resize(maxi(1, int(W * scale_k)), maxi(1, int(H * scale_k)), Image.INTERPOLATE_BILINEAR)
		res.frames.append(out)
		res.delays.append(delay)
		# التخلص من الإطار قبل التالي
		if disposal == 2:
			canvas.fill_rect(Rect2i(ix, iy, iw, ih), Color(0, 0, 0, 0))
		elif disposal == 3 and prev != null:
			canvas = prev
		disposal = 0
		trans = -1
		last_rect = Rect2i(ix, iy, iw, ih)
	return res

static func _row_order(h: int, interlaced: bool) -> Array:
	var order: Array = []
	order.resize(h)
	if not interlaced:
		for i in h:
			order[i] = i
		return order
	var k := 0
	var starts: Array = [0, 4, 2, 1]
	var steps: Array = [8, 8, 4, 2]
	for pass_i in 4:
		var y: int = starts[pass_i]
		var step: int = steps[pass_i]
		while y < h:
			order[k] = y
			k += 1
			y += step
	return order

static func _lzw(data: PackedByteArray, min_size: int, npix: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(npix)
	var clear := 1 << min_size
	var eoi := clear + 1
	var nxt := eoi + 1
	var size := min_size + 1
	var prefix := PackedInt32Array()
	prefix.resize(4096)
	var suffix := PackedByteArray()
	suffix.resize(4096)
	for i in clear:
		suffix[i] = i
	var stack := PackedByteArray()
	stack.resize(4097)
	var datum := 0
	var bits := 0
	var pos := 0
	var old := -1
	var first := 0
	var count := 0
	while count < npix:
		while bits < size:
			if pos >= data.size():
				return out
			datum |= data[pos] << bits
			pos += 1
			bits += 8
		var code := datum & ((1 << size) - 1)
		datum >>= size
		bits -= size
		if code == clear:
			size = min_size + 1
			nxt = eoi + 1
			old = -1
			continue
		if code == eoi:
			break
		if old == -1:
			out[count] = suffix[code]
			count += 1
			old = code
			first = code
			continue
		var incode := code
		var sp := 0
		if code >= nxt:
			stack[sp] = first
			sp += 1
			code = old
		while code >= clear:
			stack[sp] = suffix[code]
			sp += 1
			code = prefix[code]
		first = suffix[code]
		stack[sp] = first
		sp += 1
		if nxt < 4096:
			prefix[nxt] = old
			suffix[nxt] = first
			nxt += 1
			if nxt == (1 << size) and size < 12:
				size += 1
		old = incode
		while sp > 0 and count < npix:
			sp -= 1
			out[count] = stack[sp]
			count += 1
	return out
