## Sound: guns (yours close, others by distance and direction), reloads, hits, and the night's
## ambience, from the same recordings as the web game (assets/sfx). A small pool of players, so a
## firefight never allocates.
extends Node

## [file, pitch, volume] per weapon (VESPER … WHISPER), like the web's audio.ts
const GUNS := [["shot_9mm", 1.0, 0.42], ["shot_9mm", 1.12, 0.36], ["shot_20g", 1.0, 0.5], ["shot_308", 1.14, 0.42], ["shot_308", 0.94, 0.52], ["shot_308", 1.04, 0.48], ["shot_308", 1.22, 0.38], ["dry_fire", 0.7, 0.5]]
const HITS := ["hit_bass1", "hit_bass2", "hit_bass3", "hit_mid1", "hit_mid2", "hit_mid3", "hit_high1", "hit_high2"]

var streams := {}
var pool: Array[AudioStreamPlayer] = []
var amb: Array[AudioStreamPlayer] = []
var volume := 0.8

func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)

func _s(name: String) -> AudioStream:
	if not streams.has(name):
		streams[name] = load("res://assets/sfx/%s.mp3" % name)
	return streams[name]

func play(name: String, vol := 1.0, pitch := 1.0, pan := 0.0) -> void:
	var p: AudioStreamPlayer = null
	for q in pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = pool[0]
	p.stream = _s(name)
	p.volume_db = linear_to_db(maxf(0.0001, vol * volume))
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()

## the announcer: ElevenLabs lines in the story narrator's voice (assets/voice), one at a time
var voice: AudioStreamPlayer
func say(name: String) -> void:
	if voice == null:
		voice = AudioStreamPlayer.new()
		add_child(voice)
	voice.stream = load("res://assets/voice/%s.mp3" % name)
	voice.volume_db = linear_to_db(maxf(0.0001, volume))
	voice.play()

## a gun going off `dist` tiles away (0 = yours): far shots are quieter and lower
func shot(weapon: int, dist := 0.0) -> void:
	var g: Array = GUNS[clampi(weapon, 0, 7)]
	var k := 1.0 / (1.0 + dist * 0.12)
	play(g[0], float(g[2]) * 2.0 * k, float(g[1]) * (1.0 - minf(dist, 30.0) * 0.006))
	if dist == 0.0 and weapon == 4:
		get_tree().create_timer(0.5).timeout.connect(func(): play("rack", 0.5, 0.8))
	elif dist == 0.0 and weapon == 2:
		get_tree().create_timer(0.3).timeout.connect(func(): play("rack", 0.55, 0.62))

func reload(weapon: int) -> void:
	if weapon == 2:
		for i in 3:
			get_tree().create_timer(0.3 + i * 0.35).timeout.connect(func(): play("shell_load", 0.5))
	else:
		play("mag_out", 0.6)
		get_tree().create_timer(0.7).timeout.connect(func(): play("mag_in", 0.7))
		get_tree().create_timer(1.1).timeout.connect(func(): play("rack", 0.5))

func hit() -> void:
	play(HITS.pick_random(), 0.55)

func ambience(on: bool) -> void:
	for p in amb:
		p.queue_free()
	amb.clear()
	if not on:
		return
	for a in [["amb_passage", 0.5], ["amb_hell", 0.28]]:
		var p := AudioStreamPlayer.new()
		var s: AudioStream = _s(a[0]).duplicate()
		if s is AudioStreamMP3:
			s.loop = true
		p.stream = s
		p.volume_db = linear_to_db(maxf(0.0001, float(a[1]) * volume * Settings.amb_vol))
		add_child(p)
		p.play()
		amb.append(p)
