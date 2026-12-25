extends RefCounted
## Recorded lines are filed under their own text, so that a line and its voice
## cannot drift apart: a changed sentence is silent until it is recorded again
## with tools/build_voices.py.
const FOLDER := "res://assets/audio/voix/"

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
