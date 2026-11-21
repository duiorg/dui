package doui

import "core:strings"
import "core:unicode"
import "core:unicode/utf8"

next_grapheme :: proc(s: string, i: int) -> int {
	if i >= len(s) do return len(s)
	if s[i] == '\n' do return i + 1
	it := utf8.decode_grapheme_iterator_make(s[i:])
	text, _, ok := utf8.decode_grapheme_iterate(&it)
	if !ok || len(text) == 0 do return min(len(s), i + 1)
	n := i + len(text)
	for k in i ..< n {
		if s[k] == '\n' do return max(k, i + 1)
	}
	return n
}

prev_grapheme :: proc(s: string, i: int) -> int {
	if i <= 0 do return 0
	if s[i - 1] == '\n' do return i - 1
	start := i - 1
	for start > 0 && s[start - 1] != '\n' do start -= 1
	last := start
	j := start
	for j < i {
		n := next_grapheme(s, j)
		if n >= i do break
		last = n
		j = n
	}
	return last
}

Char_Class :: enum u8 {
	Space,
	Word,
	Punct,
}

class_of :: proc(r: rune) -> Char_Class {
	if r == ' ' || r == '\t' || r == '\n' || unicode.is_space(r) do return .Space
	if unicode.is_letter(r) || unicode.is_digit(r) || r == '_' || r == '\'' do return .Word
	return .Punct
}

@(private)
rune_at :: proc(s: string, i: int) -> (rune, int) {
	if i >= len(s) do return 0, 0
	return utf8.decode_rune_in_string(s[i:])
}

@(private)
rune_before :: proc(s: string, i: int) -> (rune, int) {
	if i <= 0 do return 0, 0
	return utf8.decode_last_rune_in_string(s[:i])
}

word_right :: proc(s: string, i: int) -> int {
	j := i
	for j < len(s) {
		r, n := rune_at(s, j)
		if class_of(r) == .Word do break
		j += n
	}
	for j < len(s) {
		r, n := rune_at(s, j)
		if class_of(r) != .Word do break
		j += n
	}
	return j
}

word_left :: proc(s: string, i: int) -> int {
	j := i
	for j > 0 {
		r, n := rune_before(s, j)
		if class_of(r) == .Word do break
		j -= n
	}
	for j > 0 {
		r, n := rune_before(s, j)
		if class_of(r) != .Word do break
		j -= n
	}
	return j
}

word_at :: proc(s: string, i: int) -> (int, int) {
	if len(s) == 0 do return 0, 0
	at := min(i, len(s))
	r, _ := rune_at(s, at)
	if at >= len(s) || r == '\n' {
		if at > 0 {
			pr, pn := rune_before(s, at)
			if pr == '\n' do return at, at
			at -= pn
			r, _ = rune_at(s, at)
		} else {
			return 0, 0
		}
	}
	c := class_of(r)
	a := at
	for a > 0 {
		pr, pn := rune_before(s, a)
		if pr == '\n' || class_of(pr) != c do break
		a -= pn
	}
	b := at
	for b < len(s) {
		nr, nn := rune_at(s, b)
		if nr == '\n' || class_of(nr) != c do break
		b += nn
	}
	return a, b
}

para_start :: proc(s: string, i: int) -> int {
	j := min(i, len(s))
	for j > 0 && s[j - 1] != '\n' do j -= 1
	return j
}

para_end :: proc(s: string, i: int) -> int {
	j := max(0, i)
	for j < len(s) && s[j] != '\n' do j += 1
	return j
}

visual_line_bounds :: proc(tl: ^Text_Layout, head: int) -> (int, int) {
	li := line_of(tl, head)
	l := tl.lines[li]
	end := l.end
	if l.soft && end > l.start && is_break_space(tl.text[end - 1]) do end -= 1
	return l.start, end
}

MASK_CHAR :: "•"

mask_text :: proc(ui: ^Context, s: string) -> string {
	b := strings.builder_make(ui.temp)
	for i := 0; i < len(s); i = next_grapheme(s, i) do strings.write_string(&b, MASK_CHAR)
	return strings.to_string(b)
}

mask_offset :: proc(s: string, i: int) -> int {
	n := 0
	for j := 0; j < i && j < len(s); j = next_grapheme(s, j) do n += 1
	return n * len(MASK_CHAR)
}

unmask_offset :: proc(s: string, m: int) -> int {
	j := 0
	for _ in 0 ..< m / len(MASK_CHAR) {
		if j >= len(s) do break
		j = next_grapheme(s, j)
	}
	return j
}

buf_replace :: proc(buf: ^[dynamic]u8, lo, hi: int, ins: string) {
	old := len(buf)
	d := len(ins) - (hi - lo)
	if d > 0 {
		resize(buf, old + d)
		copy(buf[hi + d:], buf[hi:old])
	} else if d < 0 {
		copy(buf[hi + d:], buf[hi:old])
		resize(buf, old + d)
	}
	copy(buf[lo:], ins)
}
