extends RefCounted

# The weavers and the last observatory keep the same account of the trip.
const Chart := preload("res://scripts/effects/StarChart.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Grove := preload("res://scripts/patrol/FoxGrove.gd")
const Loom := preload("res://scripts/patrol/SpringSilk.gd")
const Deer := preload("res://scripts/patrol/DeerCrossing.gd")
const Lights := preload("res://scripts/patrol/LanternFlight.gd")
const Rapids := preload("res://scripts/patrol/Backwash.gd")
const FOX := 3


static func recalled(animal: int) -> bool:
	match animal:
		Chart.STAG:
			return GameManager.has_story_flag(Deer.FRIEND) or GameManager.has_story_flag(Lights.LAKE)
		Chart.FISH:
			return GameManager.has_story_flag(Rapids.AQUEDUCT) or GameManager.has_story_flag(Gifts.OUTLET)
		Chart.CRANE:
			for key in Loom.LOOMS:
				if GameManager.has_story_flag("freed_crane_" + key):
					return true
		FOX:
			for key in Grove.GROVES:
				if GameManager.has_story_flag(Grove.harvest(key)):
					return true
	return false
