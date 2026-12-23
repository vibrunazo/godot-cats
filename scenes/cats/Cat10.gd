@icon("res://assets/cat10.png")
extends Cat

class_name Cat10

## Lucky Cat (Gato da Sorte): does not attack. Mice that die inside her range circle pay extra coins, and
## Piggy Bank adds a steady income. With several Lucky Cats around a mouse only the best bonus counts.
## While she is frightened she earns nothing. `cooldown` is the time between two payments of the income.

const COIN_TEX: Texture2D = preload("res://assets/coin_gold.png")
## Coins that pop up at once at most, however many she earned.
const MAX_POPS: int = 3
## Forgives float error when small bonuses add up to a whole coin.
const COIN_TOLERANCE: float = 0.001
const PAW_REST: float = -PI / 2.0
const PAW_SWING: float = 0.3

## Percentage added to the coins of each mouse that dies in her range.
@export var bonus: float = 25.0
## Coins she earns every `cooldown` seconds. Zero until Piggy Bank is bought.
@export var income: int = 0

## Coins she brought in since she was built.
var earned: float = 0.0
## Part of a coin earned since the last whole one popped up.
var _purse: float = 0.0
var _income_timer: float = 0.0
var _wave_time: float = 0.0


## Shows what she earns, since she deals no damage herself.
func get_stats_text() -> String:
	return tr('cat_stats_lucky') % [int(bonus), income, snappedf(get_cooldown(), 0.01), int(earned + COIN_TOLERANCE), aggro_range / 200.0]


## Returns the share of extra coins a mouse that dies at `point` pays thanks to her.
func get_coin_bonus(point: Vector2) -> float:
	if is_building() or is_scared() or global_position.distance_to(point) > aggro_range:
		return 0.0
	return bonus / 100.0


## Mice only matter to her once they are dead, so she picks no target.
func search_new_target() -> void:
	_prune_aggro_list()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_building() or is_scared():
		return
	_wave_time += delta
	$Turret/SpriteRoot/SpawnPosition.rotation = PAW_REST + sin(_wave_time * 4.0) * PAW_SWING
	if income <= 0:
		return
	_income_timer += delta
	if _income_timer >= get_cooldown():
		_income_timer = 0.0
		earn(income)


## Adds coins to the level and pops up one for each whole coin they complete.
func earn(amount: float) -> void:
	map_ref.add_coins(amount)
	earned += amount
	_purse += amount
	var whole: int = int(_purse + COIN_TOLERANCE)
	if whole <= 0:
		return
	_purse -= whole
	for i: int in range(mini(whole, MAX_POPS)):
		_pop_coin(i)
	$AudioShoot.pitch_scale = randf_range(0.95, 1.1)
	$AudioShoot.play()
	update_tooltip()


## Lets a coin hop up from her head, `index` spreading out coins earned together.
func _pop_coin(index: int) -> void:
	var coin: Sprite2D = Sprite2D.new()
	coin.texture = COIN_TEX
	coin.z_index = 12
	coin.scale = Vector2(0.45, 0.45)
	add_child(coin)
	var from: Vector2 = Vector2((index % 2 * 2 - 1) * ceilf(index / 2.0) * 26.0, -44.0)
	var hop: Tween = coin.create_tween()
	hop.tween_property(coin, "position", from + Vector2(0.0, -46.0), 0.45).from(from).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	hop.tween_property(coin, "modulate:a", 0.0, 0.3)
	hop.tween_callback(coin.queue_free)


## Gold Coin upgrade: mice pay `value` percent more on top.
func up_bonus(value: float = 20.0) -> void:
	bonus += value


## Piggy Bank and Savings upgrades: `value` more coins with each payment.
func up_income(value: int = 1) -> void:
	income += value
