extends Node
## Short synthesizer voices are built once. No external audio banks.
const MUSIC_KEYS = ["kick", "bass", "bell", "hat", "pad"]
const IMPORTANT_KEYS = ["alarm", "clear", "contract", "hit", "revive", "warning"]

var clips = {}
var music_voices: Array[AudioStreamPlayer] = []
var effect_voices: Array[AudioStreamPlayer] = []
var music_cursor = 0
var effect_cursor = 0

func _ready():
	var noise=RandomNumberGenerator.new()
	noise.seed=410
	var specs=[
		["laser",840,290,.10],["dash",160,840,.23],["hit",147,37,.31],["break",257,65,.17],
		["gem",740,1110,.07],["select",520,820,.14],["alarm",330,195,.42],
		["kick",92,34,.19],["bass",98,98,.33],["bell",392,392,.53],["hat",5400,3800,.085],
		["clear",520,1040,.52],["arc",1300,370,.11],["seeker",180,490,.22],
		["pulse",160,35,.26],["streak",660,1320,.32],["contract",523,523,.58],
		["pad",196,196,.94],["revive",349,698,.46],["warning",412,330,.24]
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
		for n in frames:
			var t = float(n)/frames
			phase += TAU*lerpf(spec[1],spec[2],t)/wave.mix_rate
			var env = minf(t*35.0,1.0)*pow(1.0-t,2.4)
			var sample = (sin(phase)+0.22*sin(2*phase)+0.09*sin(5*phase))*env
			match name_key:
				"hat": sample=(noise.randf_range(-.72,.72)+.25*sin(phase))*env
				"hit","break","dash": sample+=noise.randf_range(-.44,.44)*env*pow(1-t,2)
				"bell": sample=(sin(phase)+.26*sin(phase*2.01)+.14*sin(phase*3.99))*env
				"pad":
					var swell=sin(PI*t)*sin(PI*t)
					sample=(.58*sin(phase)+.22*sin(phase*1.5)+.11*sin(phase*2.008))*swell
				"revive": sample=(.68*sin(phase)+.21*sin(phase*1.5)+.11*sin(phase*2))*env
				"warning": sample=(sin(phase)+.18*sin(phase*3))*env*(.68+.32*cos(TAU*t*2))
				"contract":
					var third=minf(t*6,1)*minf((1-t)*4,1)
					var fifth=clampf(t*5-1,0,1)*(1-t)
					sample=sample*.54+.28*sin(phase*1.26)*third+.24*sin(phase*1.5)*fifth
			data.encode_s16(n*2,int(sample*14500))
		wave.data = data
		clips[name_key] = wave
	make_voices(music_voices, 8)
	make_voices(effect_voices, 16)

func make_voices(pool: Array[AudioStreamPlayer], count: int):
	for i in count:
		var player=AudioStreamPlayer.new()
		add_child(player)
		pool.append(player)

func stop_music():
	for player in music_voices: player.stop()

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
	player.stream = clips[key]
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()

