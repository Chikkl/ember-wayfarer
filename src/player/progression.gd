class_name Progression
extends RefCounted
## Experience, level and development points. Experience comes for results:
## dropped resources and crafted items, never for a single strike.
## V5: repeat rewards decrease independently by mastery category.
## Rules: docs/systems/tech-tree.md, "Опыт и уровень". Values: data/progression.json.

signal leveled_up(level: int)

var level := 1
## Experience gathered towards the next level.
var xp := 0
## Unspent development points.
var points := 0

## Main opts in only for V5; historical takes and isolated tests remain legacy.
var mastery_enabled := false

var _base: float
var _growth: float
var _points_per_level: int
var _mastery: Dictionary
var _mastery_counts: Dictionary = {}
var _mastery_seen: Dictionary = {}
var _minimum_fraction: float
var _half_life_events: float


func _init(params: Dictionary) -> void:
	_base = float(params.xp_base)
	_growth = float(params.xp_growth)
	_points_per_level = int(params.points_per_level)
	_mastery = params.get("mastery", {})
	_minimum_fraction = clampf(float(_mastery.get("minimum_fraction", 0.2)), 0.0, 1.0)
	_half_life_events = maxf(0.001, float(_mastery.get("half_life_events", 8.0)))


## Experience for [param loot] ({item_id: count}) by the xp column of [param items].
static func loot_xp(loot: Dictionary, items: Dictionary) -> int:
	var total := 0
	for item_id: String in loot:
		total += int(items[item_id].xp) * int(loot[item_id])
	return total


## Only declared useful actions have mastery; unknown actions keep legacy rules.
func mastery_category(kind: String, action: String) -> String:
	var mapping: Dictionary = _mastery.get(kind, {})
	return str(mapping.get(action, "")) if mastery_enabled else ""


func mastery_count(category: String) -> int:
	return int(_mastery_counts.get(category, 0))


## Non-mutating quote: first result of each action keeps its base reward even if
## similar actions already trained the category. Rounded repeats stay positive.
func mastery_quote(kind: String, action: String, base: int) -> int:
	if base <= 0:
		return 0
	var category := mastery_category(kind, action)
	var key := "%s:%s" % [kind, action]
	if category.is_empty() or not _mastery_seen.has(key):
		return base
	var m := float(mastery_count(category))
	var factor := _minimum_fraction + (1.0 - _minimum_fraction) / (1.0 + m / _half_life_events)
	return maxi(1, roundi(float(base) * factor))


## Call exactly once at the successful-result hook, never at attempts/previews
## or when picking up loot. The caller still adds XP and emits UI feedback.
func record_mastery(kind: String, action: String, base: int) -> int:
	var reward := mastery_quote(kind, action, base)
	var category := mastery_category(kind, action)
	if reward > 0 and not category.is_empty():
		_mastery_counts[category] = mastery_count(category) + 1
		_mastery_seen["%s:%s" % [kind, action]] = true
	return reward


## Experience needed to go from [param from_level] to the next level.
func threshold(from_level: int) -> int:
	return roundi(_base * pow(_growth, from_level - 1))


## Takes [param cost] points. False if there are not enough.
func spend_points(cost: int) -> bool:
	if cost > points:
		return false
	points -= cost
	return true


## Adds experience. Extra experience carries over to the next level,
## every new level gives its points, several levels at once go one by one.
func add_xp(amount: int) -> void:
	xp += amount
	while xp >= threshold(level):
		xp -= threshold(level)
		level += 1
		points += _points_per_level
		leveled_up.emit(level)
