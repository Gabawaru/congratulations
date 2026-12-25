extends RefCounted
# Plays the small games of the story as someone would: a little late, never exactly in time, sometimes wrong.
# See test_histoire_games.gd.

const Games := preload("res://scripts/histoire/games.gd")
const STEP := 1.0 / 60.0

var g: Control
var rng := RandomNumberGenerator.new()
var skill := 1.0  # 1: used to games; 2: twice as late and as wrong
var _score := -1.0
var _wait := 0.0
var _side := 0
var _delayed: Array = []  # what they see, some time ago
var _due := {}


func _init(games: Control, seed_of := 1, clumsy := 1.0) -> void:
	g = games
	rng.seed = seed_of
	skill = clumsy
	g.over.connect(func(score: float) -> void: _score = score)


# The score of one game, played to its end. idle: nobody touches anything.
func play(what: String, level: int, easier := 1.0, idle := false) -> float:
	_score = -1.0
	_wait = 0.6
	_due = {}
	_delayed = []
	g.begin(what, level, "", easier)
	for n in 60 * 240:
		if _score >= 0.0:
			break
		if not idle and g._done < 0.0 and g.playing():
			_hands()
		g._process(STEP)
	return _score


func _hold(way: int, on: bool) -> void:
	if on != g._held.has(way):
		g._press_or_release(way, on)


func _hands() -> void:
	_wait -= STEP
	match g.kind:
		"bar":  # aims at the middle of the zone, 35 ms more or less
			var middle: float = g._zone.x + g._zone.y / 2.0
			if not _due.has(g._zone.x):
				_due = {g._zone.x: rng.randfn(0.0, 0.035 * skill)}
				_wait = 0.25 * skill
			var there: float = g._at + g._way * g._speed * _due.values()[0]
			if _wait <= 0.0 and absf(there - middle) < g._speed * STEP * 0.75:
				g.press(Games.MAIN)
		"order":
			if _wait <= 0.0:
				_wait = maxf(0.16, rng.randfn(0.36, 0.06)) * (0.8 + 0.2 * skill)
				g.press(g._list[g._k] if rng.randf() > 0.02 * skill else rng.randi() % 4)
		"memory":
			if g._k < 0:
				_wait = 0.5
			elif _wait <= 0.0:
				_wait = 0.42
				g.press(g._list[g._k] if rng.randf() > (0.01 + 0.008 * maxf(0.0, g._list.size() - 5)) * skill else rng.randi() % 4)
		"song":
			for n: Array in g._notes:
				if n[3] == 0 and n[0] - g.time < 0.3:
					if not _due.has(n[0]):
						_due[n[0]] = n[0] + rng.randfn(0.01, 0.045 * skill) + (9.0 if rng.randf() < 0.04 * skill else 0.0)
					if g.time >= _due[n[0]]:
						_due[n[0]] = INF
						g.press(n[1])
		"still":
			_delayed.append(g._at + g._speed_x * 0.35)
			if _delayed.size() > int(11 * skill):
				var seen: float = _delayed.pop_front()
				_hold(Games.LEFT, seen > 0.1)
				_hold(Games.RIGHT, seen < -0.1)
		"fish":
			if g._phase == 1:
				if not _due.has("bite"):
					_due = {"bite": rng.randf_range(0.28, 0.5) * (0.6 + 0.4 * skill)}
				_due.bite -= STEP
				if _due.bite <= 0.0:
					_due = {}
					_hold(Games.MAIN, true)
			elif g._phase == 2:
				_delayed.append(g._tension)
				if _delayed.size() > int(9 * skill):
					var seen: float = _delayed.pop_front()
					if seen > 0.7:
						_hold(Games.MAIN, false)
					elif seen < 0.45:
						_hold(Games.MAIN, true)
			else:
				_hold(Games.MAIN, false)
		"lift":
			if _wait <= 0.0:
				_wait = maxf(0.05, rng.randfn(0.15, 0.03)) * (0.7 + 0.3 * skill)
				_side = 1 - _side
				g.press([Games.LEFT, Games.RIGHT][_side])
		"shoot":
			var low: Array = []
			for th: Array in g._things:
				if low.is_empty() or th[0].y > low[0].y:
					low = th
			var to: float = low[0].x if not low.is_empty() else 0.5
			_hold(Games.LEFT, to < g._at - 0.025)
			_hold(Games.RIGHT, to > g._at + 0.025)
