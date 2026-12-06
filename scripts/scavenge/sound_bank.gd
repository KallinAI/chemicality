extends Resource
## The original Scavenge synthesizer is in tools/scavenge_art/bake_sounds.gd.
@export var clips: Dictionary[String, AudioStreamWAV] = {}
@export var playback_rng_state: int
