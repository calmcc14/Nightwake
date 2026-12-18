extends Node
## Short synthesizer voices are built once. No external audio banks.
const MUSIC_KEYS = ["kick", "bass", "bell", "hat", "pad", "snare", "pluck"]
const IMPORTANT_KEYS = ["alarm", "clear", "contract", "dodge", "hit", "revive", "warning", "chicken_scream", "chicken_finale"]

var clips = {}
var tape_clips: Dictionary = {}
var tape_enabled := true
var music_voices: Array[AudioStreamPlayer] = []
var effect_voices: Array[AudioStreamPlayer] = []
var music_cursor = 0
var effect_cursor = 0
var music_duck_db := 0.0
var duck_hold := 0.0

# Give urgent radio cues space over the score. This is a temporary mix offset,
# not a volume-setting change and does not restart notes or unmute music.
func set_music_duck(offset_db: float):
	music_duck_db=clampf(offset_db,-4.0,0.0)
	for voice in music_voices:
		if voice.playing:
			voice.volume_db=float(voice.get_meta("dry_db",voice.volume_db))+music_duck_db

func _process(delta: float):
	if duck_hold<=0 and music_duck_db==0.0: return
	var release_time := maxf(0.0,delta-duck_hold)
	duck_hold=maxf(0.0,duck_hold-delta)
	if release_time>0.0: set_music_duck(move_toward(music_duck_db,0.0,10.0*release_time))


func _ready():
	var noise=RandomNumberGenerator.new()
	noise.seed=410
	var tape_noise := RandomNumberGenerator.new()
	tape_noise.seed = 821
	var specs=[
		["laser",840,290,.10],["dash",160,840,.23],["hit",147,37,.31],["break",257,65,.17],
		["gem",740,1110,.07],["select",520,820,.14],["alarm",330,195,.42],
		["kick",92,34,.19],["bass",98,98,.33],["bell",392,392,.53],["hat",5400,3800,.085],
		["clear",520,1040,.52],["arc",1300,370,.11],["seeker",180,490,.22],
		["pulse",160,35,.26],["streak",660,1320,.32],["contract",523,523,.58],
		["pad",196,196,2.35],["revive",349,698,.46],["warning",412,330,.24],
		["chicken_scream",392,184,.68],["chicken_finale",360,118,1.24],
		["snare",195,115,.20],["pluck",392,392,.63],["dodge",680,1240,.24]
	]
	for spec in specs:
		var name_key = spec[0]
		var wave = AudioStreamWAV.new()
		wave.mix_rate = 22050
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		var data = PackedByteArray()
		var frames = int(wave.mix_rate*spec[3])
		data.resize(frames*2)
		var phase = 0.0
		var previous_noise := 0.0
		for n in frames:
			var t = float(n)/frames
			phase += TAU*lerpf(spec[1],spec[2],t)/wave.mix_rate
			var env = minf(t*35.0,1.0)*pow(1.0-t,2.4)
			var sample = (sin(phase)+0.22*sin(2*phase)+0.09*sin(5*phase))*env
			match name_key:
				"chicken_scream","chicken_finale":
					# An original two-part, formant-like crow. No sample, dialogue, or animal recording.
					var seconds: float = float(n)/wave.mix_rate
					var long_call: bool = name_key=="chicken_finale"
					var bend := 1.0+.26*sin(PI*t)+.032*sin(TAU*seconds*19.0)
					var fundamental := lerpf(spec[1],spec[2],t)*bend
					phase+=TAU*(fundamental-lerpf(spec[1],spec[2],t))/wave.mix_rate
					var syllable := 1.0-.76*exp(-pow((t-.22)*22.0,2.0))
					var envelope := smoothstep(0.0,.045,t)*(1.0-smoothstep(.57 if long_call else .51,1.0,t))*syllable
					sample=(.40*sin(phase)+.29*sin(phase*2.0+.56*sin(phase))+.12*sin(phase*4.0)+.045*noise.randf_range(-1.0,1.0))*envelope
				"hat": sample=(noise.randf_range(-.72,.72)+.25*sin(phase))*env
				"hit","break","dash": sample+=noise.randf_range(-.44,.44)*env*pow(1-t,2)
				"kick": sample=(1.15*sin(phase)+0.18*sin(phase*2.0)*exp(-t*14.0))*env
				"bass": sample=(0.83*sin(phase)+0.24*sin(phase*2.0)+0.15*sin(phase*3.0))*env
				"snare":
					var burst_noise := noise.randf_range(-1.0,1.0)
					sample=(0.70*(burst_noise-0.65*previous_noise)+0.38*sin(phase)*exp(-t*5.0))*env
					previous_noise=burst_noise
				"pluck":
					var attack := (0.31*sin(phase*2.0)+0.21*sin(phase*3.0))*exp(-t*7.0)
					sample=(0.72*sin(phase)+attack+0.09*sin(phase*2.007))*env
				"bell": sample=(sin(phase)+.26*sin(phase*2.01)+.14*sin(phase*3.99))*env
				"pad":
					var swell := smoothstep(0.0,0.11,t)*(1.0-smoothstep(0.56,1.0,t))
					sample=(0.48*sin(phase)+0.19*sin(phase*0.997)+0.19*sin(phase*1.003)+0.10*sin(phase*2.0))*swell
				"revive": sample=(.68*sin(phase)+.21*sin(phase*1.5)+.11*sin(phase*2))*env
				"dodge": sample=(.58*sin(phase)+.34*sin(phase*1.5))*env*(.72+.28*cos(TAU*t*2))
				"warning": sample=(sin(phase)+.18*sin(phase*3))*env*(.68+.32*cos(TAU*t*2))
				"contract":
					var third=minf(t*6,1)*minf((1-t)*4,1)
					var fifth=clampf(t*5-1,0,1)*(1-t)
					sample=sample*.54+.28*sin(phase*1.26)*third+.24*sin(phase*1.5)*fifth
			data.encode_s16(n*2,int(sample*14500))
		wave.data = data
		clips[name_key] = wave
		if name_key in MUSIC_KEYS:
			tape_clips[name_key] = tape_copy(wave, tape_noise, name_key in ["pad","bell","pluck"])
	make_voices(music_voices, 14)
	make_voices(effect_voices, 16)

func tape_copy(dry: AudioStreamWAV, noise: RandomNumberGenerator, wide_echo: bool) -> AudioStreamWAV:
	# Bake the tape pass into music samples so it follows the score's existing voice and mute controls.
	var source := dry.data
	var frames := int(source.size() / 2.0)
	var sample_rate := float(dry.mix_rate)
	var wow_phase := noise.randf_range(0.0, TAU)
	var flutter_phase := noise.randf_range(0.0, TAU)
	var first_delay := roundi(0.105 * sample_rate)
	var second_delay := roundi(0.178 * sample_rate) if wide_echo else first_delay
	var near_echo := 0.20 if wide_echo else 0.075
	var far_echo := 0.055 if wide_echo else 0.0
	var low_pass := 1.0 - exp(-TAU * 3650.0 / sample_rate)
	var recorded := PackedFloat32Array()
	recorded.resize(frames)
	var data := PackedByteArray()
	data.resize((frames + second_delay) * 4)
	var filtered := 0.0
	for n in frames:
		var time := n / sample_rate
		var wow := 0.0035 * (sin(wow_phase + TAU * 0.72 * time) - sin(wow_phase))
		var flutter := 0.00026 * (sin(flutter_phase + TAU * 5.8 * time) - sin(flutter_phase))
		var position := clampf(n + (wow + flutter) * sample_rate, 0.0, frames - 1.0)
		var left := mini(int(position), frames - 2)
		var sample := lerpf(source.decode_s16(left * 2), source.decode_s16((left + 1) * 2), position - left) / 32768.0
		filtered = lerpf(filtered, sample, low_pass)
		var envelope := clampf(minf(time, (frames - 1 - n) / sample_rate) * 90.0, 0.0, 1.0)
		recorded[n] = (tanh(filtered * 1.5) / 1.5 + noise.randf_range(-0.005, 0.005)) * envelope
	for n in frames + second_delay:
		var sample := recorded[n] if n < frames else 0.0
		var early := recorded[n - first_delay] if n >= first_delay and n - first_delay < frames else 0.0
		var late := recorded[n - second_delay] if n >= second_delay else 0.0
		data.encode_s16(n * 4, roundi((sample + near_echo * early + far_echo * late) * 32767.0))
		data.encode_s16(n * 4 + 2, roundi((sample + far_echo * early + near_echo * late) * 32767.0))
	var tape := AudioStreamWAV.new()
	tape.mix_rate = dry.mix_rate
	tape.format = dry.format
	tape.stereo = true
	tape.data = data
	return tape

func make_voices(pool: Array[AudioStreamPlayer], count: int):
	for i in count:
		var player=AudioStreamPlayer.new()
		add_child(player)
		pool.append(player)

func stop_music():
	for player in music_voices: player.stop()
	duck_hold=0.0
	music_duck_db=0.0

func stop_effects():
	for player in effect_voices: player.stop()

func cue(key, db=-9.0, pitch=1.0):
	if not clips.has(key): return
	var is_music: bool=key in MUSIC_KEYS
	var priority: bool=key in IMPORTANT_KEYS
	var pool: Array[AudioStreamPlayer]=music_voices if is_music else effect_voices
	var cursor: int=music_cursor if is_music else effect_cursor
	var index=cursor
	for step in pool.size():
		var candidate=(cursor+step)%pool.size()
		if not pool[candidate].playing:
			index=candidate
			break
		if pool[index].get_meta("priority",false): index=candidate
	var player=pool[index]
	if player.playing and player.get_meta("priority",false) and not priority: return
	if is_music: music_cursor=(index+1)%pool.size()
	else: effect_cursor=(index+1)%pool.size()
	player.set_meta("priority",priority)
	player.stream = tape_clips[key] if is_music and tape_enabled else clips[key]
	if is_music:
		player.set_meta("dry_db",float(db))
		player.volume_db = db+music_duck_db
	else:
		player.volume_db = db
		if key in ["alarm","warning","revive","hit","chicken_scream","chicken_finale"]:
			duck_hold=.24
			set_music_duck(-4.0)
	player.pitch_scale = pitch
	player.play()

