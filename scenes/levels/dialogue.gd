class_name Dialogue
extends Resource
## A dialogue as data (issue #176): who speaks and what they say, two lists side by side,
## as a wave's kinds and counts are. One file each in data/dialogues/; a writer changes the
## text there, or in Godot's inspector, without touching code.

## Who wrote these lines and where they stand (a draft, the team's text). Never shown.
@export_multiline var note: String = ""
@export var speakers: Array[CharacterData] = []
@export var lines: PackedStringArray = PackedStringArray()


func size() -> int:
	return mini(speakers.size(), lines.size())


func speaker_at(i: int) -> CharacterData:
	return speakers[i] if i >= 0 and i < size() else null


func line_at(i: int) -> String:
	return lines[i] if i >= 0 and i < size() else ""
