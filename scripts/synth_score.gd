extends RefCounted

const STEPS_PER_BAR := 8
const BAR_COUNT := 8
const LOOP_LENGTH := STEPS_PER_BAR * BAR_COUNT
# Semitones from G, followed by the chord's third.
const CHORDS := [[0, 3], [-4, 4], [3, 4], [-2, 4], [0, 3], [-4, 4], [5, 3], [-5, 4]]
const MELODY := [
	[-1, 7, -1, 3, -1, 12, -1, 7],
	[-1, 4, -1, 7, -1, 12, -1, 7],
	[-1, 4, -1, 2, -1, 0, -1, 7],
	[-1, 7, -1, 4, -1, 2, -1, 4],
	[-1, 12, -1, 7, -1, 3, -1, 7],
	[-1, 7, -1, 12, -1, 14, -1, 7],
	[-1, 7, -1, 3, -1, 0, -1, 3],
	[-1, 4, -1, 7, -1, 4, -1, 12],
]

static func pitch(semitones: int) -> float:
	return pow(2.0, semitones / 12.0)

static func play_ambient(audio: Node, beat: int) -> void:
	var bar := beat >> 3
	var step := beat % STEPS_PER_BAR
	var chord: Array = CHORDS[bar]
	var root: int = chord[0]
	if step == 0:
		play_chord(audio, chord, -29.0)
	if step == 4:
		audio.cue("pad", -32.0, pitch(root + 7))
		audio.cue("pad", -34.0, pitch(root + 12))
	if step in [1, 5]:
		audio.cue("bell", -27.0, pitch(root + MELODY[bar][step]))
	if step in [3, 7]:
		audio.cue("pluck", -28.0, pitch(root + MELODY[bar][step] - 12))

static func play_results(audio: Node, beat: int, won: bool) -> void:
	var bar := beat >> 3
	var step := beat % STEPS_PER_BAR
	var chord: Array = CHORDS[bar]
	var root: int = chord[0]
	if step == 0:
		play_chord(audio, chord, -28.0 if won else -31.0)
	if step == 4:
		audio.cue("pad", -30.0, pitch(root + (12 if won else -12)))
	if won and step % 2 == 1:
		audio.cue("bell", -26.0, pitch(root + MELODY[bar][step] + 12))
	if not won and step in [3, 7]:
		audio.cue("pluck", -29.0, pitch(root + MELODY[bar][step] - 12))

static func play_flight(audio: Node, beat: int, intensity: int, boss: bool) -> void:
	var bar := beat >> 3
	var step := beat % STEPS_PER_BAR
	var chord: Array = CHORDS[bar]
	var root: int = chord[0]
	if step == 0:
		play_chord(audio, chord, -30.0 if boss else -33.0)
	if step in [0, 4] or (boss and step == 6):
		audio.cue("kick", -20.0)
	if step in [2, 6]:
		audio.cue("snare", -25.0 if boss else -28.0)
	if step % 2 == 1 or (intensity >= 2 and step in [2, 6]):
		audio.cue("hat", -31.0 if step in [3, 7] else -35.0)
	if step in [0, 3, 6]:
		audio.cue("bass", -21.0 if step == 0 else -25.0, pitch(root + (7 if step == 6 else 0)))
	if step % 2 == 1:
		audio.cue("bell", -26.0 if boss else -29.0, pitch(root + MELODY[bar][step]))
	if (intensity >= 1 or boss) and step in [2, 4, 6]:
		var arpeggio: Array = [chord[1], 7, 12]
		audio.cue("pluck", -29.0 + intensity, pitch(root + arpeggio[(step >> 1) - 1]))
	if (intensity >= 3 or boss) and step in [5, 7]:
		audio.cue("bass", -28.0, pitch(root + (12 if step == 5 else 7)))

static func play_chord(audio: Node, chord: Array, db: float) -> void:
	var root: int = chord[0]
	audio.cue("pad", db, pitch(root))
	audio.cue("pad", db - 3.0, pitch(root + chord[1]))
	audio.cue("pad", db - 2.0, pitch(root + 7))

# Original three-act score for the secret encounter. Early pecks and rests turn
# into an ascending night-flight ostinato; difficulty changes density, not gain.
static func chicken_interval(phase: int) -> float:
	return lerpf(.285,.192,clampf((phase-1)/11.0,0,1))

static func play_chicken(audio: Node, beat: int, phase: int) -> void:
	var step := posmod(beat,8)
	var bar := posmod(beat >> 3,8)
	if phase<=0:
		if step in [0,3]: audio.cue("pluck",-29.0,pitch(7 if step==0 else 2))
		return
	if phase>=13:
		if step==0: play_chord(audio,[-5,3],-32)
		return
	if phase<=4:
		# Staccato call/answer with a rest before the last peck.
		var roots := [0,5,2,-2]
		var root: int=roots[bar%4]
		if step in [0,4]: audio.cue("bass",-24.0,pitch(root+(7 if step==4 else 0)))
		if step in [1,2,5] or (phase>=3 and step==7):
			var pecks := [0,7,4,0,0,12,0,5]
			audio.cue("pluck",-27.0,pitch(root+pecks[step]))
		if phase>=2 and step==6: audio.cue("snare",-30)
		return
	var root: int=[0,-2,3,-5,0,5,3,-2][bar]
	var last_act := phase>=9
	if step==0: play_chord(audio,[root,3],-32.0)
	if step in [0,4] or (last_act and step==7): audio.cue("kick",-22)
	if step in [2,6]: audio.cue("snare",-27)
	if step in [0,3,6] or (last_act and step==4):
		audio.cue("bass",-24.0,pitch(root+(7 if step==6 else 0)))
	if step%2==1 or (phase>=11 and step in [2,6]):
		var fanfare := [0,7,3,10,12,14,15,12]
		audio.cue("pluck",-27.0,pitch(root+fanfare[step]))
	if last_act:
		if step in [1,5]: audio.cue("bell",-29.0,pitch(root+int([12,15][step>>2])))
		if step%2==0: audio.cue("hat",-34)
