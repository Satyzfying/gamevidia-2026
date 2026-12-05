class_name PatternRecognizer
extends Resource

## PatternRecognizer.gd — classifies a freehand stroke as one of the four spells
## on the EventBus contract: horizontal, vertical, lightning, love.
##
## Pure geometry with no scene dependencies, so it can be exercised by feeding
## synthetic point arrays. Only shape matters — position, scale and drawing
## speed are normalised away.
##
## Three independent features separate the four shapes:
##   directness — chord / path length. ~1 for a straight line, ~0 for a loop.
##   total_turn — signed sum of the per-point turns. ~±TAU for a closed loop,
##                ~0 for a straight line, and ~0 for a zigzag because its turns
##                alternate sign and cancel.
##   reversals  — how often the turn direction flips. High for a zigzag, zero
##                for a line or a loop.
##
## Rule order matters: love is tested before lightning so the cusp of a heart,
## which reads as one reversal, is not demoted to lightning.

## Shortest stroke that can count as a pattern, in pixels.
@export var min_path_length: float = 40.0
## Points the stroke is resampled to before feature extraction.
@export_range(8, 128, 1) var resample_count: int = 32
## Turns smaller than this (radians) are treated as drawing noise.
@export_range(0.0, 1.5, 0.01) var turn_threshold: float = 0.30
## A heart needs a concave notch or cleft in addition to closing its loop.
@export_range(0.0, 1.5, 0.01) var love_min_notch_turn: float = 0.45
## A stroke must be at most this direct to be considered a closed loop.
@export_range(0.0, 1.0, 0.01) var love_max_directness: float = 0.55
## ...must wrap at least this far (radians) to be love...
@export_range(0.0, 7.0, 0.1) var love_min_total_turn: float = 3.5
## ...and must end near where it started, relative to its bounding box.
## A zigzag travels far from its origin, so this separates it from a loop far
## more reliably than total_turn, whose alternating turns do not fully cancel.
@export_range(0.0, 1.0, 0.01) var love_max_closure: float = 0.45
## Straight segments a lightning bolt is drawn with. The bolt must be exactly
## this many segments: fewer is a V or a straight line, more is a scribble.
@export_range(3, 9, 1) var lightning_strokes: int = 3
## Straight strokes must be at least this direct to be horizontal/vertical.
@export_range(0.0, 1.0, 0.01) var straight_min_directness: float = 0.70
## The dominant axis must exceed the other by this factor.
@export_range(0.0, 3.0, 0.01) var axis_dominance: float = 1.0


## Classifies [param points] as a spell type, or returns &"" if the stroke is
## too short or does not match any pattern.
func recognize(points: PackedVector2Array) -> StringName:
	var features: Dictionary = extract(points)
	if not bool(features["valid"]):
		return &""

	var directness: float = features["directness"]
	var total_turn: float = features["total_turn"]
	var notch_turn: float = features["notch_turn"]
	var closure: float = features["closure"]
	var delta: Vector2 = features["delta"]

	if (directness < love_max_directness and absf(total_turn) > love_min_total_turn
			and closure < love_max_closure and notch_turn >= love_min_notch_turn):
		return &"love"
	# A bolt of N segments has N-1 corners, and the merge above makes adjacent
	# corners alternate by construction, so a same-sign staircase cannot pass.
	if int(features["strokes"]) == lightning_strokes:
		return &"lightning"
	if directness >= straight_min_directness:
		if absf(delta.x) >= absf(delta.y) * axis_dominance:
			return &"horizontal"
		return &"vertical"
	return &""


## Extracts the shape features behind [method recognize]. Exposed for tuning and
## for the debug HUD. Keys:
##   valid       bool    — false when the stroke is too short to judge
##   path_length float   — total drawn length
##   chord       float   — straight-line distance from start to end
##   directness  float   — chord / path_length, clamped to 0..1
##   total_turn  float   — signed sum of turns, radians
##   reversals   int     — turn-direction flips above [member turn_threshold]
##   turn_count  int     — corners, merging consecutive same-sign turns
##   strokes     int     — straight segments implied by turn_count
##   notch_turn  float   ? strongest turn opposite the winding direction
##   closure     float   — end-to-start distance / bounding-box diagonal
##   resampled_count int — points used for feature extraction
##   bounds      Rect2   — axis-aligned bounds of the raw stroke
##   delta       Vector2 — end minus start
func extract(points: PackedVector2Array) -> Dictionary:
	var features: Dictionary = {
		"valid": false,
		"path_length": 0.0,
		"chord": 0.0,
		"directness": 0.0,
		"total_turn": 0.0,
		"reversals": 0,
		"turn_count": 0,
		"strokes": 1,
		"closure": 1.0,
		"notch_turn": 0.0,
		"resampled_count": 0,
		"bounds": Rect2(),
		"delta": Vector2.ZERO,
	}
	if points.size() < 2:
		return features

	var path_length: float = _path_length(points)
	if path_length < min_path_length:
		return features

	var resampled: PackedVector2Array = _resample(points, resample_count)
	var delta: Vector2 = resampled[resampled.size() - 1] - resampled[0]
	var turns: Array[float] = _turns(resampled)
	var bounds: Rect2 = _bounds(points)
	var bbox_diagonal: float = bounds.size.length()

	# A corner is not one resampled point: resampling smears each sharp bend
	# across several neighbouring points, all turning the same way. Consecutive
	# same-sign turns are therefore one corner, and a new sign starts the next.
	# Counting raw turns would report a 2-segment zigzag as 5 strokes.
	var total_turn: float = 0.0
	var reversals: int = 0
	var corner_count: int = 0
	var previous_sign: int = 0
	for turn: float in turns:
		total_turn += turn
		if absf(turn) < turn_threshold:
			continue
		var current_sign: int = 1 if turn > 0.0 else -1
		if current_sign != previous_sign:
			corner_count += 1
			if previous_sign != 0:
				reversals += 1
			previous_sign = current_sign

	features["valid"] = true
	features["path_length"] = path_length
	features["chord"] = delta.length()
	features["directness"] = clampf(delta.length() / path_length, 0.0, 1.0)
	features["total_turn"] = total_turn
	var winding: float = signf(total_turn)
	# The heart may start and end at its top notch, outside the interior turns.
	var first_segment: Vector2 = resampled[1] - resampled[0]
	var last_segment: Vector2 = resampled[-1] - resampled[-2]
	var notch_turn: float = maxf(0.0, -last_segment.angle_to(first_segment) * winding)
	for turn: float in turns:
		notch_turn = maxf(notch_turn, -turn * winding)
	features["notch_turn"] = notch_turn
	features["reversals"] = reversals
	features["turn_count"] = corner_count
	features["strokes"] = corner_count + 1
	features["closure"] = 0.0 if bbox_diagonal <= 0.0 else clampf(delta.length() / bbox_diagonal, 0.0, 1.0)
	features["resampled_count"] = resampled.size()
	features["bounds"] = _bounds(points)
	features["delta"] = delta
	return features


func _path_length(points: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total


## Axis-aligned bounds of the stroke.
func _bounds(points: PackedVector2Array) -> Rect2:
	var rect: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		rect = rect.expand(point)
	return rect


## Resamples the stroke to [param count] points spaced evenly along its arc, so
## features do not depend on how fast the player moved the mouse.
func _resample(points: PackedVector2Array, count: int) -> PackedVector2Array:
	if points.size() < 2 or count < 2:
		return points.duplicate()

	var total: float = _path_length(points)
	if total <= 0.0:
		return points.duplicate()

	var step: float = total / float(count - 1)
	var result: PackedVector2Array = PackedVector2Array()
	result.append(points[0])

	var travelled: float = 0.0
	var target: float = step
	for i: int in range(1, points.size()):
		var segment: Vector2 = points[i] - points[i - 1]
		var segment_length: float = segment.length()
		if segment_length <= 0.0:
			continue
		while travelled + segment_length >= target and result.size() < count:
			var t: float = (target - travelled) / segment_length
			result.append(points[i - 1] + segment * t)
			target += step
		travelled += segment_length

	while result.size() < count:
		result.append(points[points.size() - 1])
	return result


## Signed turn at each interior point of the resampled stroke.
func _turns(resampled: PackedVector2Array) -> Array[float]:
	var turns: Array[float] = []
	for i: int in range(1, resampled.size() - 1):
		var incoming: Vector2 = resampled[i] - resampled[i - 1]
		var outgoing: Vector2 = resampled[i + 1] - resampled[i]
		if incoming.length_squared() < 0.0001 or outgoing.length_squared() < 0.0001:
			continue
		turns.append(incoming.angle_to(outgoing))
	return turns
