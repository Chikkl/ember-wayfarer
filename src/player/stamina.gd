class_name Stamina
extends RefCounted
## Stamina, fatigue and exhaustion of the player.
## Rules: docs/systems/movement-stamina.md. Values: data/player.json.

## Current stamina.
var value: float
## Slow debt that lowers the available maximum.
var fatigue := 0.0
## Seconds of exhaustion left; work is blocked while it is above zero.
var exhaust_time_left := 0.0
## V6-only work-cost discount. Never present in legacy or standalone Stamina.
var rested_seconds := 0.0
var _rested_qualifying := 0.0
var _rested_config: Dictionary = {}

var _max: float
var _regen: float
var _regen_delay: float
var _fatigue_rate: float
var _fatigue_cost_mult: float
var _fatigue_floor: float
var _exhaust_duration: float
var _exhaust_speed_mult: float
var _since_spend: float


func _init(params: Dictionary) -> void:
	_max = float(params.stamina_max)
	_regen = float(params.stamina_regen)
	_regen_delay = float(params.stamina_regen_delay)
	_fatigue_rate = float(params.fatigue_rate)
	_fatigue_cost_mult = maxf(1.0, float(params.fatigue_cost_mult))
	_fatigue_floor = float(params.fatigue_floor)
	_exhaust_duration = float(params.exhaust_duration)
	_exhaust_speed_mult = float(params.exhaust_speed_mult)
	if _fatigue_floor > _max:
		push_error("fatigue_floor %s is above stamina_max %s" % [_fatigue_floor, _max])
		_fatigue_floor = _max
	value = _max
	_since_spend = _regen_delay


## Opt in only from the V6 Main scene. Reject invalid/missing values and
## leave this instance disabled rather than creating a permanent bonus.
func configure_rested(params: Dictionary) -> bool:
	_rested_config.clear()
	rested_seconds = 0.0
	_rested_qualifying = 0.0
	var config = params.get("rested", {})
	if not config is Dictionary:
		return false
	for key in [
		"min_comfort",
		"qualify_seconds",
		"max_fatigue",
		"min_stamina_ratio",
		"base_seconds",
		"seconds_per_comfort",
		"max_seconds",
		"work_cost_mult"
	]:
		var value_at = config.get(key)
		if not (value_at is float or value_at is int) or not is_finite(float(value_at)):
			return false
	if (
		float(config.min_comfort) < 2.0
		or float(config.min_comfort) != floorf(float(config.min_comfort))
		or float(config.qualify_seconds) <= 0.0
		or float(config.max_fatigue) < 0.0
		or float(config.min_stamina_ratio) <= 0.0
		or float(config.min_stamina_ratio) > 1.0
		or float(config.base_seconds) <= 0.0
		or float(config.seconds_per_comfort) < 0.0
		or float(config.max_seconds) < float(config.base_seconds)
		or float(config.work_cost_mult) <= 0.0
		or float(config.work_cost_mult) > 1.0
	):
		return false
	_rested_config = config.duplicate()
	return true


func rested_enabled() -> bool:
	return not _rested_config.is_empty()


func is_rested() -> bool:
	return rested_enabled() and rested_seconds > 0.0


func rested_work_discount() -> float:
	return 1.0 - float(_rested_config.work_cost_mult) if rested_enabled() else 0.0


## Base maximum without fatigue.
func base_max() -> float:
	return _max


## Maximum the bar can refill to: the base maximum minus fatigue, not below the floor.
func available_max() -> float:
	return maxf(_max - fatigue, _fatigue_floor)


## Fatigue stops growing once the available maximum reaches the floor.
func max_fatigue() -> float:
	return _max - _fatigue_floor


func is_exhausted() -> bool:
	return exhaust_time_left > 0.0


## Work can start with any non-zero stamina, even if it costs more.
func can_work() -> bool:
	return value > 0.0 and not is_exhausted()


## Work becomes more expensive as fatigue grows, with a data-driven cap.
func work_cost(base_cost: float) -> float:
	var cost := base_cost
	if max_fatigue() > 0.0:
		var share := clampf(fatigue / max_fatigue(), 0.0, 1.0)
		cost *= lerpf(1.0, _fatigue_cost_mult, share)
	return cost * float(_rested_config.work_cost_mult) if is_rested() else cost


## Spends stamina on one work action. Returns false if work is not possible.
## A cost above the remaining stamina empties the bar and starts exhaustion.
## A free action (cost 0, like a pickup) always succeeds and changes nothing.
func spend(cost: float) -> bool:
	if cost <= 0.0:
		return true
	if not can_work():
		return false
	var spent := minf(work_cost(cost), value)
	value -= spent
	fatigue = minf(fatigue + spent * _fatigue_rate, max_fatigue())
	value = minf(value, available_max())
	_since_spend = 0.0
	if value <= 0.0:
		value = 0.0
		exhaust_time_left = _exhaust_duration
	return true


## Advances time. [param rest_rate] is fatigue removed per second while resting,
## zero when the player is not resting. [param regen_mult] scales stamina regen,
## comfort raises it while resting.
func update(delta: float, rest_rate := 0.0, regen_mult := 1.0, rested_comfort := 0) -> void:
	if exhaust_time_left > 0.0:
		exhaust_time_left = maxf(exhaust_time_left - delta, 0.0)
		# If regen_delay is tuned longer than exhaustion, regen starts as soon as
		# exhaustion ends, so the player never stands at zero without being exhausted.
		if exhaust_time_left == 0.0 and value <= 0.0:
			_since_spend = maxf(_since_spend, _regen_delay)
	_since_spend += delta
	if rest_rate > 0.0:
		fatigue = maxf(fatigue - rest_rate * delta, 0.0)
	var regen_time := minf(delta, _since_spend - _regen_delay)
	if regen_time > 0.0:
		value = minf(value + _regen * regen_mult * regen_time, available_max())
	_advance_rested(delta, rested_comfort)


## Caller supplies comfort only during uninterrupted actual R rest, not while
## crafting. Count recovery time before the bar reaches the grant threshold.
func _advance_rested(delta: float, comfort: int) -> void:
	if not rested_enabled() or delta <= 0.0:
		return
	rested_seconds = maxf(0.0, rested_seconds - delta)
	if comfort < int(_rested_config.min_comfort):
		_rested_qualifying = 0.0
		return
	var threshold := float(_rested_config.qualify_seconds)
	_rested_qualifying = minf(threshold, _rested_qualifying + delta)
	if _rested_qualifying + 0.0000001 < threshold:
		return
	if (
		is_exhausted()
		or fatigue > float(_rested_config.max_fatigue)
		or value < available_max() * float(_rested_config.min_stamina_ratio)
	):
		return
	var duration := minf(
		float(_rested_config.max_seconds),
		float(_rested_config.base_seconds) + float(_rested_config.seconds_per_comfort) * comfort
	)
	rested_seconds = maxf(rested_seconds, duration)


## Walking speed multiplier from exhaustion.
func speed_mult() -> float:
	return _exhaust_speed_mult if is_exhausted() else 1.0
