class_name FMStoryScript
extends RefCounted

## Reads what the story's script does between two pieces of dialogue: who
## comes and goes, the fades and the pauses. Only the disc's own bytes are
## used; dialogue is found by its file offset, as everywhere in the port.
const BASE := 0x1a0800
const FIRST := 0x1a1ae0
const LAST := 0x1b0400
const FACES := 0x41
static var _before := {}


## The way from one text to the next.
class Way extends RefCounted:
	var commands: Array[PackedInt32Array] = []
	## File offset of the text that follows, or -1 where the scene ends.
	var next := -1
	## The script waited for a press before it went on.
	var waited := false
	var found := false


static func _word(code: PackedByteArray, at: int) -> int:
	return BASE+code.decode_u16(at)


static func _is_text(c: int) -> bool:
	return c<0xf0 or c==0xfc or c==0xfe


static func _size(code: PackedByteArray, at: int, answers := 2) -> int:
	match code[at]:
		0xf5,0xf6,0xfc,0xfd: return 3
		0xf7:
			if code[at+1]==5:
				return 7 if code[at+3]&0x80 else 4
			return {0x0b:8,0x0f:4,0x10:4}.get(code[at+1],2)
		0xf8:
			if code[at+1]==0x10:
				return 6 if code[at+3]&0x80 else 4
			return {0x0d:8,0x0e:4}.get(code[at+1],3)
		0xf9: return 5 if code[at+2]==0 else 3
		0xfb: return 2 if code[at+1]!=0x80 else 2+2*answers
	return 1


## From the text at `text` to the one at `want`, or to any if that is -1.
## `answer` picks the branch of a question.
static func between(code: PackedByteArray, text: int, want := -1, answer := 0) -> Way:
	var way := Way.new()
	if text<FIRST or text>=LAST or code.size()<LAST:
		return way
	var at := text
	while _is_text(code[at]):
		at += 3 if code[at]==0xfc else 1
	_walk(code,at,want,answer,way,0)
	return way


static func _walk(code: PackedByteArray, start: int, want: int, answer: int, way: Way, depth: int) -> bool:
	var at := start
	for guard in 200:
		if at<FIRST or at>=LAST:
			return false
		var c := code[at]
		if _is_text(c):
			way.next = at
			way.found = want<0 or at==want
			return way.found
		match c:
			0xfd:
				way.commands.append(PackedInt32Array([0xfd]))
				at = _word(code,at+1)
				continue
			0xfa:
				way.waited = true
				at += 1
				continue
			0xff:
				way.found = want<0
				return way.found
			0xfb:
				if code[at+1]!=0x80:
					at += 2
					continue
				at = _word(code,at+2+2*answer)
				continue
			0xf8:
				# A duel or the end of this part of the story.
				if code[at+1] in [0x0d,0x16]:
					way.found = want<0
					return way.found
			0xf9:
				if code[at+2]==0:
					# Depends on what happened before. Take the way that
					# leads to the text the campaign goes on with.
					if depth>6:
						return false
					var count := way.commands.size()
					if _walk(code,at+5,want,answer,way,depth+1):
						return true
					way.commands.resize(count)
					way.next = -1
					at = _word(code,at+3)
					continue
		var size := _size(code,at)
		var command := PackedInt32Array()
		for i in size:
			command.append(code[at+i])
		way.commands.append(command)
		at += size
	return false


## What the script does before the text at `text` when a scene opens with it.
static func opening(code: PackedByteArray, text: int) -> Array[PackedInt32Array]:
	if _before.is_empty() and code.size()>=LAST:
		var list: Array[PackedInt32Array] = []
		var answers := 2
		var at := FIRST
		var printed := false
		while at<LAST:
			var c := code[at]
			if _is_text(c):
				if not printed:
					_before[at] = list
					list = []
				printed = true
				at += 3 if c==0xfc else 1
				continue
			printed = false
			if c==0xfb and code[at+1]!=0x80:
				answers = code[at+1]
			var size := _size(code,at,answers)
			if c in [0xff,0xfd] or (c==0xfb and code[at+1]==0x80) or (c==0xf8 and code[at+1] in [0x0d,0x16]):
				list = []
			elif not c in [0xfa,0xfb]:
				var command := PackedInt32Array()
				for i in size:
					command.append(code[at+i])
				list.append(command)
			at += size
	var none: Array[PackedInt32Array] = []
	return _before.get(text,none)
