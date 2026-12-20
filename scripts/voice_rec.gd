class_name VoiceRec
extends Node
## تسجيل رسالة صوتية: ميكروفون 8kHz أحادي بصيغة WAV (16 بت)

const RATE := 22050
var max_seconds := 120

var recording := false
var auto_result := {}
var elapsed := 0.0
var capture: AudioEffectCapture
var player: AudioStreamPlayer
var pcm := PackedByteArray()
var sum := 0.0
var cnt := 0
var ds := 0.0
var step := 6.0

func start() -> bool:
	var cm = get_tree().get_first_node_in_group("call_manager")
	if cm != null and not await cm._ensure_mic():
		return false
	var idx := AudioServer.get_bus_index("RecMic")
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "RecMic")
		capture = AudioEffectCapture.new()
		capture.buffer_length = 0.5
		AudioServer.add_bus_effect(idx, capture)
		var amp := AudioEffectAmplify.new()
		amp.volume_db = -80.0
		AudioServer.add_bus_effect(idx, amp)
	else:
		capture = AudioServer.get_bus_effect(idx, 0)
	capture.clear_buffer()
	player = AudioStreamPlayer.new()
	player.stream = AudioStreamMicrophone.new()
	player.bus = "RecMic"
	add_child(player)
	player.play()
	step = AudioServer.get_mix_rate() / float(RATE)
	pcm = PackedByteArray()
	sum = 0.0
	cnt = 0
	ds = 0.0
	elapsed = 0.0
	recording = true
	return true

func _process(delta: float) -> void:
	if not recording:
		return
	elapsed += delta
	var n := capture.get_frames_available()
	if n > 0:
		for f in capture.get_buffer(n):
			sum += (f.x + f.y) * 0.5
			cnt += 1
			ds += 1.0
			if ds >= step:
				ds -= step
				var v := clampi(int(sum / float(cnt) * 32767.0), -32768, 32767)
				sum = 0.0
				cnt = 0
				pcm.append(v & 0xFF)
				pcm.append((v >> 8) & 0xFF)
	if elapsed >= max_seconds:
		auto_result = stop()

## يوقف التسجيل. يرجع {wav, seconds} أو {} إن كان قصيراً جداً
func stop() -> Dictionary:
	if not recording:
		return {}
	recording = false
	if is_instance_valid(player):
		player.queue_free()
	var secs := int(round(float(pcm.size()) / 2.0 / RATE))
	if secs < 1:
		return {}
	return {"wav": make_wav(pcm), "seconds": secs}

static func make_wav(data: PackedByteArray) -> PackedByteArray:
	var h := PackedByteArray()
	h.resize(44)
	h.encode_u32(0, 0x46464952)       # RIFF
	h.encode_u32(4, 36 + data.size())
	h.encode_u32(8, 0x45564157)       # WAVE
	h.encode_u32(12, 0x20746d66)      # fmt
	h.encode_u32(16, 16)
	h.encode_u16(20, 1)
	h.encode_u16(22, 1)
	h.encode_u32(24, RATE)
	h.encode_u32(28, RATE * 2)
	h.encode_u16(32, 2)
	h.encode_u16(34, 16)
	h.encode_u32(36, 0x61746164)      # data
	h.encode_u32(40, data.size())
	h.append_array(data)
	return h

static func to_stream(wav: PackedByteArray) -> AudioStreamWAV:
	if wav.size() <= 44:
		return null
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = maxi(wav.decode_u32(24), 4000)
	s.data = wav.slice(44)
	return s
