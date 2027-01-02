class_name CaptureTakes
extends RefCounted
## Takes for capture mode: what the player does in front of the camera.
## A take may give items before the first frame ("items") and move the player
## ("start", tiles from the campfire). Step kinds: see CaptureDirector.
## Guide: docs/captures.md, "Режим съёмки".

const ALL := {
	# Asset-only comparison: identical V4 world, inventory, and inputs before/after.
	"item-icons":
	{
		"world_version": 4,
		"world_seed": 99,
		"items":
		{
			"stick": 4,
			"stone": 3,
			"leaves": 2,
			"log": 1,
			"chopper": 1,
			"shaped_stick": 2,
			"stone_axe": 1,
			"plait": 2,
		},
		"steps":
		[
			{"do": "wait", "time": 2.5},
			{"do": "press", "action": "inventory"},
			{"do": "wait", "time": 2.0},
			{"do": "press", "action": "inventory"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 3.0},
			{"do": "press", "action": "craft"},
			{"do": "slot_right_click", "grid": "inventory", "index": 1},
			{"do": "wait", "time": 2.0},
		],
	},
	# Explicit v2 seed. To compare v1, overlay this take in the old checkout;
	# the same camp-relative walk works without any new input action.
	"worldgen-coordinates":
	{
		"world_version": 2,
		"world_seed": 29,
		"steps":
		[
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [-6, -5]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [-10, 0]},
			{"do": "walk_to", "at": [-6, 8]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [0, 10]},
			{"do": "walk_to", "at": [5, 6]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [4, -7]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [1, 1]},
			{"do": "wait", "time": 2.0},
		],
	},
	# Same exact camp-relative walk and seed, macro-scale profile.
	"worldgen-biome-scale":
	{
		"world_version": 3,
		"world_seed": 29,
		"steps":
		[
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [-6, -5]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [-10, 0]},
			{"do": "walk_to", "at": [-6, 8]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [0, 10]},
			{"do": "walk_to", "at": [5, 6]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [4, -7]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [1, 1]},
			{"do": "wait", "time": 2.0},
		],
	},
	# A long real walk across the large biome. Seed 99 has no river and a
	# meadow route north of camp that remains dominant for over 30 seconds.
	"worldgen-large-biomes":
	{
		"world_version": 4,
		"world_seed": 99,
		"trace_biomes": true,
		"steps":
		[
			{"do": "wait", "time": 1.0},
			{"do": "walk_to", "at": [1.125, -60]},
			{"do": "walk_to", "at": [1.125, -125]},
			{"do": "wait", "time": 1.5},
		],
	},
	"world-variety":
	{
		"steps":
		[
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [-5.5, -4]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [-4, 1]},
			{"do": "walk_to", "at": [-4, 8]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [0, 7]},
			{"do": "walk_to", "at": [6.1, 9]},
			{"do": "walk_to", "at": [11.4, 9]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [13, 6]},
			{"do": "wait", "time": 2.0},
		],
	},
	"first-trail-long":
	{
		"steps":
		[
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [6.1, 1]},
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [6.1, 9]},
			{"do": "walk_to", "at": [11.4, 9]},
			{"do": "walk_to", "at": [11.4, 1]},
			{"do": "walk_to", "at": [14, 1]},
			{"do": "wait", "time": 3.0},
		],
	},
	"first-trail-bridge":
	{
		"xp": 81,
		"items": {"log": 2, "stick": 4, "plait": 2},
		"steps":
		[
			{"do": "wait", "time": 1.0},
			{"do": "walk_to", "at": [6.1, 1]},
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 1.5},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 0.6},
			{"do": "click_tree_node", "node": "carpentry"},
			{"do": "wait", "time": 0.6},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 1.5},
			{"do": "click_recipe", "recipe": "trail_bridge"},
			{"do": "place", "at": [7, 0]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [14, 1]},
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [6.1, 1]},
			{"do": "wait", "time": 2.0},
		],
	},
	"help-layout":
	{
		"steps":
		[
			{"do": "wait", "time": 1.0},
			{"do": "press", "action": "help"},
			{"do": "wait", "time": 2.5},
			{"do": "press", "action": "ui_page_down"},
			{"do": "wait", "time": 2.5},
			{"do": "press", "action": "ui_page_down"},
			{"do": "wait", "time": 2.5},
			{"do": "press", "action": "ui_page_up"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "help"},
			{"do": "wait", "time": 1.0},
		],
	},
	# Playtest 5, seed 7: an isolated tree near (-4.97, 6.34) tiles.
	# The hero walks beside, behind, waits, then walks out on the opposite side.
	"occlusion-route":
	{
		"start": Vector2(-3.7, 6.8),
		"steps":
		[
			{"do": "zoom", "zoom": 2.5},
			{"do": "wait", "time": 1.0},
			{"do": "walk_to", "at": [-3.7, 5.7]},
			{"do": "walk_to", "at": [-4.97, 5.7]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [-6.3, 5.7]},
			{"do": "walk_to", "at": [-6.3, 6.8]},
			{"do": "wait", "time": 1.5},
		],
	},
	# Playtest 5: place and assemble the same lean-to as camp-build, then
	# cross its walkable upper part, stopping with the hero behind its roof.
	"occlusion-roof":
	{
		"xp": 566,
		"items": {"log": 7, "stick": 26, "plait": 11, "leaves": 40},
		"steps":
		[
			{"do": "wait", "time": 1.0},
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "shelter"},
			{"do": "wait", "time": 0.7},
			{"do": "press", "action": "tree"},
			{"do": "walk_to", "at": [-1, -1]},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "lean_to"},
			{"do": "place", "at": [-4, -3]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "zoom", "zoom": 2.5},
			{"do": "walk_to", "at": [-1.4, -2.5]},
			{"do": "wait", "time": 0.7},
			{"do": "walk_to", "at": [-3, -2.5]},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [-4.6, -2.5]},
			{"do": "wait", "time": 1.5},
		],
	},
	# Reel "who I am and what the game is": the walk to the fire, gathering,
	# two trees, the bundle on the back and the way back to the fire.
	"reel-intro":
	{
		"items": {"stone_axe": 1},
		# The player walks in to the fire from the right.
		"start": Vector2(4.5, 1.0),
		"steps":
		[
			{"do": "wait", "time": 0.5},
			{"do": "walk_to", "target": "fire"},
			{"do": "wait", "time": 3.0},
			{"do": "walk_to", "target": "ground_stick"},
			{"do": "work"},
			{"do": "walk_to", "target": "ground_stone"},
			{"do": "work"},
			{"do": "walk_to", "target": "tree"},
			{"do": "work"},
			{"do": "collect"},
			{"do": "walk_to", "target": "tree"},
			{"do": "work"},
			{"do": "collect"},
			{"do": "zoom", "zoom": 3.0},
			{"do": "wait", "time": 2.0},
			{"do": "zoom", "zoom": 1.5},
			{"do": "walk_to", "target": "fire"},
			{"do": "zoom", "zoom": 3.0},
			{"do": "wait", "time": 3.0},
		],
	},
	# The chopper fells a tree with light quick strikes and leaves a stump
	# it cannot uproot.
	"chopper-tree":
	{
		"items": {"chopper": 1},
		"steps":
		[
			{"do": "walk_to", "target": "tree"},
			{"do": "zoom", "zoom": 2.5},
			{"do": "work"},
			{"do": "collect"},
			{"do": "wait", "time": 1.5},
		],
	},
	# The recipe tree on the first level: open the screen, take the first node.
	"tree-first-node":
	{
		"xp": 30,
		"steps":
		[
			{"do": "wait", "time": 1.0},
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 2.0},
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 1.0},
		],
	},
	# The first axe from scratch: stones into a chopper, a shaped stick, a plait,
	# a tree felled with the chopper for the first level, the first node, the axe.
	"first-axe":
	{
		"steps":
		[
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "target": "ground_stone"},
			{"do": "work"},
			{"do": "walk_to", "target": "ground_stone"},
			{"do": "work"},
			{"do": "click_recipe", "recipe": "chopper"},
			{"do": "wait", "time": 2.4},
			{"do": "walk_to", "target": "ground_stick"},
			{"do": "work"},
			{"do": "click_recipe", "recipe": "shaped_stick"},
			{"do": "wait", "time": 2.4},
			{"do": "walk_to", "target": "bush"},
			{"do": "work"},
			{"do": "click_recipe", "recipe": "plait"},
			{"do": "wait", "time": 1.4},
			{"do": "walk_to", "target": "tree"},
			{"do": "work"},
			{"do": "collect"},
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 2.0},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "stone_axe"},
			{"do": "wait", "time": 2.4},
			{"do": "walk_to", "target": "tree"},
			{"do": "work"},
			{"do": "collect"},
			{"do": "wait", "time": 1.5},
		],
	},
	# The camp of step 1: all nodes open, then a bedroll, a seat, a lean-to,
	# a basket and the hut built around the fire. Materials come before the
	# first frame; positions are top left tiles from the fire.
	"camp-build":
	{
		"xp": 566,
		"items": {"log": 7, "stick": 26, "plait": 11, "leaves": 40},
		"steps":
		[
			{"do": "wait", "time": 1.0},
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "weaving"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "carpentry"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "shelter"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "hut"},
			{"do": "wait", "time": 2.0},
			{"do": "press", "action": "tree"},
			{"do": "walk_to", "at": [-2, 0]},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "bedroll"},
			{"do": "place", "at": [-4, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "wait", "time": 1.0},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [1, 0]},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "log_seat"},
			{"do": "place", "at": [2, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [-1, -1]},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "lean_to"},
			{"do": "place", "at": [-4, -3]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [2, -1]},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "basket"},
			{"do": "place", "at": [3, -2]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "walk_to", "at": [0.5, -1]},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "hut"},
			{"do": "place", "at": [-1, -5]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "zoom", "zoom": 1.2},
			{"do": "wait", "time": 2.0},
			{"do": "hover_comfort"},
			{"do": "wait", "time": 3.5},
		],
	},
	# Taking a building down: a log seat is built, B opens the mode for taking
	# down, holding E takes the seat down and gives the log back.
	"camp-dismantle":
	{
		"xp": 81,
		"items": {"log": 1},
		"steps":
		[
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "carpentry"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "log_seat"},
			{"do": "place", "at": [2, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 2.0},
			{"do": "press", "action": "build"},
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "target": "building"},
			{"do": "take_down"},
			{"do": "wait", "time": 2.0},
			{"do": "press", "action": "build"},
			{"do": "wait", "time": 1.0},
		],
	},
	# The basket: built, opened with E, a stack dragged in, a stack moved with
	# Shift, a stack dragged back, stones dragged out onto the ground, then
	# the player walks away and the basket closes.
	"camp-basket":
	{
		"xp": 30,
		"items": {"stick": 10, "plait": 2, "leaves": 12, "stone": 3},
		"steps":
		[
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "weaving"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "basket"},
			{"do": "place", "at": [2, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "interact"},
			{"do": "wait", "time": 2.0},
			{"do": "drag", "from": "inventory", "index": 2, "to": "basket", "to_index": 0},
			{"do": "wait", "time": 1.5},
			{"do": "shift_click", "grid": "inventory", "index": 0},
			{"do": "wait", "time": 1.5},
			{"do": "drag", "from": "basket", "index": 0, "to": "inventory", "to_index": 5},
			{"do": "wait", "time": 1.5},
			{"do": "drag", "from": "inventory", "index": 3, "to": "ground"},
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [-1, 0]},
			{"do": "wait", "time": 1.5},
		],
	},
	# Playtest 1/18: build/open a basket as in camp-basket. Split remaining leaves
	# (6), add one with the wheel, move them to the basket, drop a single leaf,
	# and then put the whole basket stack on the ground via Shift+right.
	"split-transfer":
	{
		"xp": 30,
		"items": {"stick": 10, "plait": 2, "leaves": 12, "stone": 3},
		"steps":
		[
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "weaving"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "basket"},
			{"do": "place", "at": [2, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "interact"},
			{"do": "wait", "time": 2.0},
			{
				"do": "drag",
				"from": "inventory",
				"index": 2,
				"to": "basket",
				"to_index": 0,
				"ctrl": true,
				"wheel": 1,
			},
			{"do": "wait", "time": 1.5},
			{"do": "slot_right_click", "grid": "inventory", "index": 2},
			{"do": "wait", "time": 1.5},
			{"do": "slot_right_click", "grid": "basket", "index": 0, "shift": true},
			{"do": "wait", "time": 2.0},
		],
	},
	# Playtest 19: same tree with the quick chopper, the quick axe, then no quick tool.
	"hotbar-tools":
	{
		"items": {"chopper": 1, "stone_axe": 1},
		"steps":
		[
			{"do": "wait", "time": 0.6},
			{"do": "press", "action": "inventory"},
			{"do": "wait", "time": 0.7},
			{"do": "drag", "from": "inventory", "index": 1, "to": "inventory", "to_index": 8},
			{"do": "wait", "time": 0.8},
			{"do": "press", "action": "inventory"},
			{"do": "walk_to", "target": "tree"},
			{"do": "work", "time": 0.9},
			{"do": "wait", "time": 0.7},
			{"do": "press", "action": "inventory"},
			{"do": "wait", "time": 0.5},
			{"do": "drag", "from": "inventory", "index": 8, "to": "inventory", "to_index": 1},
			{"do": "wait", "time": 0.6},
			{"do": "press", "action": "inventory"},
			{"do": "work", "time": 0.9},
			{"do": "wait", "time": 0.7},
			{"do": "press", "action": "inventory"},
			{"do": "wait", "time": 0.5},
			{"do": "drag", "from": "inventory", "index": 1, "to": "inventory", "to_index": 8},
			{"do": "drag", "from": "inventory", "index": 0, "to": "inventory", "to_index": 9},
			{"do": "wait", "time": 0.7},
			{"do": "press", "action": "inventory"},
			{"do": "work", "time": 0.6},
			{"do": "wait", "time": 0.8},
		],
	},
	# Playtest 19: split to backpack, close I, use backpack materials to make a
	# basket, E opens both rows, Shift transfer, then I closes both.
	"hotbar-inventory":
	{
		"xp": 30,
		"items": {"stick": 10, "plait": 2, "leaves": 12, "stone": 3},
		"steps":
		[
			{"do": "press", "action": "inventory"},
			{"do": "wait", "time": 1.0},
			{
				"do": "drag",
				"from": "inventory",
				"index": 0,
				"to": "inventory",
				"to_index": 8,
				"ctrl": true,
				"wheel": 1,
			},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "inventory"},
			{"do": "wait", "time": 0.8},
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "weaving"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "basket"},
			{"do": "place", "at": [2, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "interact"},
			{"do": "wait", "time": 2.0},
			{"do": "shift_click", "grid": "inventory", "index": 2},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "inventory"},
			{"do": "wait", "time": 1.5},
		],
	},
	# Reel close-up of the stamina meter: work until exhaustion near the camp,
	# then sit by the fire while the meter fills.
	"reel-ring":
	{
		"items": {"stone_axe": 1},
		"steps":
		[
			{"do": "walk_to", "target": "tree"},
			{"do": "work", "until": "exhausted"},
			{"do": "walk_to", "target": "fire"},
			{"do": "rest"},
			{"do": "zoom", "zoom": 3.0},
			{"do": "wait", "time": 4.0},
		],
	},
	# Playtest note 14, a basket on a stick: aims the basket at the stick nearest
	# to the start, then two tiles below it, builds it and holds E at the stick.
	# Before the fix the basket stands on the stick and E opens it; after it the
	# first preview is red and E picks the stick up.
	"basket-on-stick":
	{
		"xp": 30,
		"items": {"stick": 6, "plait": 2, "leaves": 6},
		"steps":
		[
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "weaving"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "basket"},
			{"do": "place", "on": "ground_stick", "time": 2.0},
			{"do": "place", "on": "ground_stick", "shift": [0, 2]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.0},
			{"do": "walk_to", "target": "ground_stick"},
			{"do": "work", "time": 2.5},
			{"do": "wait", "time": 2.0},
		],
	},
	# Playtest note 9, seats corner to corner: builds two seats and walks through
	# the gap between their corners and back. Before the fix a seat blocks its
	# whole tile and the player goes around; after it the player walks through.
	"seats-diagonal":
	{
		"xp": 81,
		"items": {"log": 2},
		"steps":
		[
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "carpentry"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "log_seat"},
			{"do": "place", "at": [2, 2]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "log_seat"},
			{"do": "place", "at": [3, 3]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "walk_to", "at": [2.5, 3.6]},
			{"do": "wait", "time": 1.0},
			{"do": "walk_to", "at": [3.5, 2.4]},
			{"do": "wait", "time": 1.0},
			{"do": "walk_to", "at": [2.5, 3.6]},
			{"do": "wait", "time": 1.5},
		],
	},
	# Playtest note 13, a throw into a building: walks up to a basket from below,
	# drags the stones out onto the ground, steps away and comes back. Before the
	# fix the pile falls into the basket, out of sight, and is pulled out of it;
	# after it the pile lies in front of the basket.
	"drop-at-basket":
	{
		"xp": 30,
		"items": {"stick": 6, "plait": 2, "leaves": 6, "stone": 3},
		"steps":
		[
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "weaving"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "basket"},
			{"do": "place", "at": [2, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "walk_to", "at": [2.5, 3.5]},
			{"do": "walk_to", "at": [2.5, 2.25]},
			{"do": "wait", "time": 1.0},
			{"do": "drag", "from": "inventory", "index": 3, "to": "ground"},
			{"do": "wait", "time": 1.0},
			{"do": "walk_to", "at": [2.5, 4.5]},
			{"do": "wait", "time": 2.0},
			{"do": "walk_to", "at": [2.5, 2.5]},
			{"do": "wait", "time": 2.0},
		],
	},
	# Playtest note 11, the building notes in the craft menu: opens every node,
	# builds a log seat and opens the menu. Before the fix the seat says "+0,
	# already have better"; after it every building shows its comfort and group.
	"craft-comfort-notes":
	{
		"xp": 566,
		"items": {"log": 1},
		"steps":
		[
			{"do": "press", "action": "tree"},
			{"do": "wait", "time": 2.0},
			{"do": "click_tree_node", "node": "stonework"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "weaving"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "carpentry"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "shelter"},
			{"do": "wait", "time": 0.7},
			{"do": "click_tree_node", "node": "hut"},
			{"do": "wait", "time": 1.5},
			{"do": "press", "action": "tree"},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 2.0},
			{"do": "click_recipe", "recipe": "log_seat"},
			{"do": "place", "at": [2, 1]},
			{"do": "walk_to", "target": "blueprint"},
			{"do": "build"},
			{"do": "wait", "time": 1.0},
			{"do": "press", "action": "craft"},
			{"do": "wait", "time": 4.0},
		],
	},
}
