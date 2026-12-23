class_name GifEncoder
extends RefCounted
## مُرمِّز GIF متحرك (لوحة ألوان 256 بقطع وسطي + LZW). frames: Array[Image] بنفس الحجم تقريباً.

static func encode(frames: Array, delay_cs := 20, loop := true, max_side := 256) -> PackedByteArray:
	var imgs: Array = []
	var w := 0
	var h := 0
	for im in frames:
		var c: Image = im.duplicate()
		if c.is_compressed():
			c.decompress()
		if w == 0:
			var k := minf(1.0, float(max_side) / float(maxi(c.get_width(), c.get_height())))
			w = maxi(2, int(c.get_width() * k)) & ~1
			h = maxi(2, int(c.get_height() * k)) & ~1
		c.convert(Image.FORMAT_RGB8)
		if c.get_width() != w or c.get_height() != h:
			c.resize(w, h, Image.INTERPOLATE_BILINEAR)
		imgs.append(c)
	if imgs.is_empty():
		return PackedByteArray()
	var pal := _palette(imgs)   # {rgb: PackedByteArray(768), map: Dictionary key15 -> idx}
	var out := PackedByteArray()
	out.append_array("GIF89a".to_ascii_buffer())
	_u16(out, w)
	_u16(out, h)
	out.append(0xF7)
	out.append(0)
	out.append(0)
	out.append_array(pal.rgb)
	if loop:
		out.append_array(PackedByteArray([0x21, 0xFF, 0x0B]))
		out.append_array("NETSCAPE2.0".to_ascii_buffer())
		out.append_array(PackedByteArray([0x03, 0x01, 0x00, 0x00, 0x00]))
	var map: Dictionary = pal.map
	for im in imgs:
		var d: PackedByteArray = im.get_data()
		var idx := PackedByteArray()
		idx.resize(w * h)
		var p := 0
		for i in w * h:
			idx[i] = map[((d[p] >> 3) << 10) | ((d[p + 1] >> 3) << 5) | (d[p + 2] >> 3)]
			p += 3
		out.append_array(PackedByteArray([0x21, 0xF9, 0x04, 0x04]))
		_u16(out, delay_cs)
		out.append(0)
		out.append(0)
		out.append(0x2C)
		_u16(out, 0)
		_u16(out, 0)
		_u16(out, w)
		_u16(out, h)
		out.append(0)
		out.append(8)
		var lz := _lzw(idx)
		var pos := 0
		while pos < lz.size():
			var n := mini(255, lz.size() - pos)
			out.append(n)
			out.append_array(lz.slice(pos, pos + n))
			pos += n
		out.append(0)
	out.append(0x3B)
	return out

static func _u16(b: PackedByteArray, v: int) -> void:
	b.append(v & 0xFF)
	b.append((v >> 8) & 0xFF)

static func _palette(imgs: Array) -> Dictionary:
	var cnt := {}
	var sr := {}
	var sg := {}
	var sb := {}
	for im in imgs:
		var d: PackedByteArray = im.get_data()
		var p := 0
		var n := d.size()
		while p + 2 < n:
			var k := ((d[p] >> 3) << 10) | ((d[p + 1] >> 3) << 5) | (d[p + 2] >> 3)
			cnt[k] = cnt.get(k, 0) + 1
			sr[k] = sr.get(k, 0) + d[p]
			sg[k] = sg.get(k, 0) + d[p + 1]
			sb[k] = sb.get(k, 0) + d[p + 2]
			p += 3
	# قطع وسطي
	var boxes: Array = [cnt.keys()]
	while boxes.size() < 256:
		var bi := -1
		var best := 1
		for i in boxes.size():
			var bx: Array = boxes[i]
			if bx.size() > best:
				best = bx.size()
				bi = i
		if bi < 0:
			break
		var box: Array = boxes[bi]
		var mn := [31, 31, 31]
		var mx := [0, 0, 0]
		for k in box:
			var c3 := [(k >> 10) & 31, (k >> 5) & 31, k & 31]
			for j in 3:
				mn[j] = mini(mn[j], c3[j])
				mx[j] = maxi(mx[j], c3[j])
		var ch := 0
		var rg := mx[0] - mn[0]
		if mx[1] - mn[1] > rg:
			ch = 1
			rg = mx[1] - mn[1]
		if mx[2] - mn[2] > rg:
			ch = 2
		var sh := [10, 5, 0][ch]
		box.sort_custom(func(a, b): return ((a >> sh) & 31) < ((b >> sh) & 31))
		var tot := 0
		for k in box:
			tot += cnt[k]
		var acc := 0
		var cut := box.size() / 2
		for i in box.size():
			acc += cnt[box[i]]
			if acc * 2 >= tot:
				cut = clampi(i + 1, 1, box.size() - 1)
				break
		boxes[bi] = box.slice(0, cut)
		boxes.append(box.slice(cut))
	var rgb := PackedByteArray()
	rgb.resize(768)
	var map := {}
	for i in boxes.size():
		var r := 0
		var g := 0
		var b := 0
		var t := 0
		for k in boxes[i]:
			var c: int = cnt[k]
			r += sr[k]
			g += sg[k]
			b += sb[k]
			t += c
			map[k] = i
		if t > 0:
			rgb[i * 3] = r / t
			rgb[i * 3 + 1] = g / t
			rgb[i * 3 + 2] = b / t
	return {"rgb": rgb, "map": map}

class Wr extends RefCounted:
	var out := PackedByteArray()
	var bits := 0
	var nb := 0
	var size := 9
	var nxt := 258
	func emit(code: int, grow: bool) -> void:
		bits |= code << nb
		nb += size
		while nb >= 8:
			out.append(bits & 0xFF)
			bits >>= 8
			nb -= 8
		if grow and nxt > (1 << size) - 1 and size < 12:
			size += 1

static func _lzw(idx: PackedByteArray) -> PackedByteArray:
	var w := Wr.new()
	var table := {}
	w.emit(256, false)
	var prefix := int(idx[0])
	for i in range(1, idx.size()):
		var c := int(idx[i])
		var key := prefix * 256 + c
		if table.has(key):
			prefix = table[key]
		else:
			w.emit(prefix, true)
			if w.nxt < 4096:
				table[key] = w.nxt
				w.nxt += 1
			else:
				w.emit(256, false)
				table.clear()
				w.nxt = 258
				w.size = 9
			prefix = c
	w.emit(prefix, true)
	w.emit(257, false)
	if w.nb > 0:
		w.out.append(w.bits & 0xFF)
	return w.out
