extends RefCounted
## Recorded lines are filed under their own text, so that a line and its voice
## cannot drift apart: a changed sentence is silent until it is recorded again
## with tools/build_voices.py.
const FOLDER := "res://assets/audio/voix/"
const Mouths := preload("res://scripts/bouches.gd")
const FACES := &"visages"
const WITHIN := 9.0

## What is said aloud in a message: its quotations, or all of it without any.
static func spoken(message: String) -> String:
	var parts := PackedStringArray()
	for piece in message.split("«").slice(1):
		parts.append(piece.get_slice("»", 0).strip_edges())
	return " ".join(parts) if not parts.is_empty() else message.strip_edges()

static func path(message: String) -> String:
	return FOLDER + spoken(message).md5_text().left(12) + ".ogg"

static func of(message: String) -> AudioStream:
	return load(path(message)) if ResourceLoader.exists(path(message)) else null

## The nearest person who may be saying the line `player` starts moves their lips.
static func give_face(player: AudioStreamPlayer, message: String) -> void:
	face_of(player, path(message).get_file().get_basename())

static func face_of(player: AudioStreamPlayer, line: String) -> void:
	var known: String = Mouths.LINES.get(line, "")
	var eye := player.get_viewport().get_camera_3d()
	if known.is_empty() or eye == null:
		return
	var best: Node3D = null
	var reach := WITHIN
	for head: Node3D in player.get_tree().get_nodes_in_group(FACES):
		var far := head.global_position.distance_to(eye.global_position)
		if far < reach and head.is_visible_in_tree() and known.get_slice("|", 0) in ["?", head.identity]:
			best = head
			reach = far
	if best != null:
		best.say(player, known.get_slice("|", 1))
