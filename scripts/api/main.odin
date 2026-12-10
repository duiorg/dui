// Prints the public API of Odin packages, one sorted line per declaration or member:
//
//	odin run scripts/api -- dui > api/darwin.api
//
// Arguments starting with - go to `odin doc`, e.g. -target:linux_amd64.
// `where` clauses are missing: the compiler leaves them out of its docs.
package api

import "core:fmt"
import doc "core:odin/doc-format"
import "core:os"
import "core:slice"
import "core:strings"

Printer :: struct {
	header:   ^doc.Header,
	files:    []doc.File,
	pkgs:     []doc.Pkg,
	entities: []doc.Entity,
	types:    []doc.Type,
	lines:    [dynamic]string,
	// Types of this package to list: the exported ones, and any other that one of those mentions.
	queue:    [dynamic]doc.Entity_Index,
	queued:   map[doc.Entity_Index]string,
	pkg:      string,
}

main :: proc() {
	flags, dirs: [dynamic]string
	for arg in os.args[1:] {
		append(strings.has_prefix(arg, "-") ? &flags : &dirs, arg)
	}
	if len(dirs) == 0 {
		fail("usage: api [odin doc flags] <package dir>...")
	}

	tmp, err := os.make_directory_temp("", "api-*", context.allocator)
	if err != nil do fail("temp dir: %v", err)

	lines: [dynamic]string
	for dir in dirs {
		append(&lines, ..package_lines(dir, flags[:], tmp))
	}
	os.remove_all(tmp)

	slice.sort(lines[:])
	for line in slice.unique(lines[:]) {
		fmt.println(line)
	}
}

fail :: proc(format: string, args: ..any) -> ! {
	fmt.eprintfln(format, ..args)
	os.exit(1)
}

package_lines :: proc(dir: string, flags: []string, tmp: string) -> []string {
	out := fmt.aprintf("%s/pkg.odin-doc", tmp)
	command: [dynamic]string
	append(&command, "odin", "doc", dir, "-doc-format", fmt.aprintf("-out:%s", out))
	append(&command, ..flags)

	state, stdout, stderr, err := os.process_exec({command = command[:]}, context.allocator)
	if err != nil do fail("odin doc: %v", err)
	if !state.success do fail("%s%s", string(stdout), string(stderr))

	data, read_err := os.read_entire_file(out, context.allocator)
	if read_err != nil do fail("%s: %v", out, read_err)
	header, doc_err := doc.read_from_bytes(data)
	if doc_err != .None do fail("%s: %v", out, doc_err)

	p := Printer {
		header = header,
	}
	p.files = doc.from_array(&header.base, header.files)
	p.pkgs = doc.from_array(&header.base, header.pkgs)
	p.entities = doc.from_array(&header.base, header.entities)
	p.types = doc.from_array(&header.base, header.types)

	for pkg in p.pkgs {
		if .Init not_in pkg.flags do continue
		p.pkg = str(&p, pkg.name)
		for entry in doc.from_array(&header.base, pkg.entries) {
			e := p.entities[entry.entity]
			if .Private in e.flags || .Builtin_Pkg_Builtin in e.flags do continue
			name := str(&p, entry.name)
			if e.kind == .Type_Name {
				queue_type(&p, entry.entity, name)
			} else {
				declaration(&p, e, fmt.aprintf("%s.%s", p.pkg, name))
			}
		}
	}

	for i := 0; i < len(p.queue); i += 1 {
		index := p.queue[i]
		type_declaration(&p, index, fmt.aprintf("%s.%s", p.pkg, p.queued[index]))
	}
	return p.lines[:]
}

str :: proc(p: ^Printer, s: doc.String) -> string {
	return doc.from_string(&p.header.base, s)
}

queue_type :: proc(p: ^Printer, index: doc.Entity_Index, name: string) {
	if index in p.queued do return
	p.queued[index] = name
	append(&p.queue, index)
}

line :: proc(p: ^Printer, format: string, args: ..any) {
	s := fmt.aprintf(format, ..args)
	// Multi-line default values would break the one-line format.
	if strings.contains_rune(s, '\n') {
		s = strings.join(strings.fields(s), " ")
	}
	append(&p.lines, s)
}

declaration :: proc(p: ^Printer, e: doc.Entity, name: string) {
	#partial switch e.kind {
	case .Constant:
		// Values are left out: tuning a constant is not a break.
		line(p, "%s :: const %s", name, type_string(p, e.type))
	case .Variable:
		line(p, "%s: %s", name, type_string(p, e.type))
	case .Procedure:
		line(p, "%s :: %s%s", name, type_string(p, e.type), attributes(p, e))
	case .Proc_Group:
		for member in doc.from_array(&p.header.base, e.grouped_entities) {
			line(p, "%s :: proc group with %s", name, str(p, p.entities[member].name))
		}
	case .Import_Name, .Library_Name:
	case:
		fail("%s: unhandled entity kind %v", name, e.kind)
	}
}

// The attributes that change what callers may or must do.
attributes :: proc(p: ^Printer, e: doc.Entity) -> string {
	b: strings.Builder
	for a in doc.from_array(&p.header.base, e.attributes) {
		name := str(p, a.name)
		if name != "require_results" && !strings.has_prefix(name, "deferred") do continue
		value := str(p, a.value)
		fmt.sbprintf(&b, " @(%s%s%s)", name, value == "" ? "" : "=", value)
	}
	return strings.to_string(b)
}

type_entities :: proc(p: ^Printer, t: doc.Type) -> []doc.Entity_Index {
	return doc.from_array(&p.header.base, t.entities)
}

type_types :: proc(p: ^Printer, t: doc.Type) -> []doc.Type_Index {
	return doc.from_array(&p.header.base, t.types)
}

package_of :: proc(p: ^Printer, e: doc.Entity) -> string {
	if e.pos.file == 0 do return ""
	return str(p, p.pkgs[p.files[e.pos.file].pkg].name)
}

type_declaration :: proc(p: ^Printer, index: doc.Entity_Index, name: string) {
	e := p.entities[index]
	t := p.types[e.type]
	declares := t.kind == .Named && slice.contains(type_entities(p, t), index)
	if !declares || .Type_Alias in e.flags {
		line(p, "%s :: %s", name, type_string(p, e.type))
		return
	}

	base_index := type_types(p, t)[0]
	base := p.types[base_index]
	#partial switch base.kind {
	case .Struct:
		line(p, "%s :: %s", name, struct_head(p, base))
		for field in type_entities(p, base) {
			line(p, "%s.%s", name, field_string(p, p.entities[field]))
		}
	case .Bit_Field:
		line(p, "%s :: bit_field %s", name, type_string(p, type_types(p, base)[0]))
		// Order and width are the layout.
		for field, i in type_entities(p, base) {
			f := p.entities[field]
			line(
				p,
				"%s.%s | %d bits at %d",
				name,
				field_string(p, f),
				-i32(f.field_group_index),
				i,
			)
		}
	case .Enum:
		backing := type_types(p, base)
		if len(backing) > 0 {
			line(p, "%s :: enum %s", name, type_string(p, backing[0]))
		} else {
			line(p, "%s :: enum", name)
		}
		for member in enum_members(p, base) {
			line(p, "%s.%s", name, member)
		}
	case .Union:
		line(p, "%s :: %s", name, union_head(p, base))
		for variant in type_types(p, base) {
			line(p, "%s | %s", name, type_string(p, variant))
		}
	case:
		line(p, "%s :: distinct %s", name, type_string(p, base_index))
	}
}

struct_head :: proc(p: ^Printer, t: doc.Type) -> string {
	b: strings.Builder
	strings.write_string(&b, "struct")
	if t.polymorphic_params != 0 {
		fmt.sbprintf(&b, "(%s)", params_string(p, t.polymorphic_params))
	}
	flags := transmute(doc.Type_Flags_Struct)t.flags
	if .Packed in flags do strings.write_string(&b, " #packed")
	if .Raw_Union in flags do strings.write_string(&b, " #raw_union")
	if .All_Or_None in flags do strings.write_string(&b, " #all_or_none")
	if align := str(p, t.custom_align); align != "" {
		fmt.sbprintf(&b, " #align(%s)", align)
	}
	return strings.to_string(b)
}

union_head :: proc(p: ^Printer, t: doc.Type) -> string {
	b: strings.Builder
	strings.write_string(&b, "union")
	if t.polymorphic_params != 0 {
		fmt.sbprintf(&b, "(%s)", params_string(p, t.polymorphic_params))
	}
	flags := transmute(doc.Type_Flags_Union)t.flags
	if .No_Nil in flags do strings.write_string(&b, " #no_nil")
	if align := str(p, t.custom_align); align != "" {
		fmt.sbprintf(&b, " #align(%s)", align)
	}
	return strings.to_string(b)
}

field_string :: proc(p: ^Printer, e: doc.Entity) -> string {
	return fmt.aprintf(
		"%s%s: %s",
		.Param_Using in e.flags ? "using " : "",
		str(p, e.name),
		type_string(p, e.type),
	)
}

// Parameters keep their names, order and defaults: callers depend on all three.
params_string :: proc(p: ^Printer, index: doc.Type_Index) -> string {
	if index == 0 do return ""
	parts: [dynamic]string
	for param in type_entities(p, p.types[index]) {
		e := p.entities[param]
		b: strings.Builder
		for flag in ([]struct {
				flag: doc.Entity_Flag,
				text: string,
			}{{.Param_Using, "using "}, {.Param_Const, "#const "}, {.Param_Auto_Cast, "#auto_cast "}, {.Param_Any_Int, "#any_int "}, {.Param_By_Ptr, "#by_ptr "}, {.Param_No_Alias, "#no_alias "}, {.Param_No_Broadcast, "#no_broadcast "}, {.Param_CVararg, "#c_vararg "}}) {
			if flag.flag in e.flags do strings.write_string(&b, flag.text)
		}
		name := str(p, e.name)
		type := type_string(p, e.type)
		if .Param_Ellipsis in e.flags {
			type = fmt.aprintf("..%s", strings.trim_prefix(type, "[]"))
		}
		value := str(p, e.init_string)
		#partial switch e.kind {
		case .Type_Name:
			fmt.sbprintf(&b, "$%s: typeid", name)
			if p.types[e.type].kind == .Generic && len(type_types(p, p.types[e.type])) > 0 {
				fmt.sbprintf(&b, "/%s", type_string(p, type_types(p, p.types[e.type])[0]))
			}
		case .Constant:
			fmt.sbprintf(&b, "$%s: %s", name, type)
		case:
			fmt.sbprintf(&b, "%s: %s", name, type)
		}
		if value != "" do fmt.sbprintf(&b, " = %s", value)
		append(&parts, strings.to_string(b))
	}
	return strings.join(parts[:], ", ")
}

named_string :: proc(p: ^Printer, t: doc.Type) -> string {
	name := str(p, t.name)
	entities := type_entities(p, t)
	if len(entities) == 0 do return name
	pkg := package_of(p, p.entities[entities[0]])
	if pkg == "" do return name
	if pkg == p.pkg && !strings.contains_rune(name, '(') {
		queue_type(p, entities[0], name)
	}
	return fmt.aprintf("%s.%s", pkg, name)
}

type_string :: proc(p: ^Printer, index: doc.Type_Index) -> string {
	if index == 0 do return ""
	t := p.types[index]
	types := type_types(p, t)
	elem :: proc(p: ^Printer, types: []doc.Type_Index, i := 0) -> string {
		return type_string(p, types[i])
	}

	switch t.kind {
	case .Basic:
		return str(p, t.name)
	case .Named:
		return named_string(p, t)
	case .Generic:
		name := fmt.aprintf("$%s", str(p, t.name))
		if len(types) > 0 do return fmt.aprintf("%s/%s", name, elem(p, types))
		return name
	case .Pointer:
		if len(types) == 0 do return "rawptr"
		return fmt.aprintf("^%s", elem(p, types))
	case .Multi_Pointer:
		return fmt.aprintf("[^]%s", elem(p, types))
	case .Soa_Pointer:
		return fmt.aprintf("#soa^%s", elem(p, types))
	case .Slice:
		return fmt.aprintf("[]%s", elem(p, types))
	case .Dynamic_Array:
		return fmt.aprintf("[dynamic]%s", elem(p, types))
	case .Fixed_Capacity_Dynamic_Array:
		return fmt.aprintf("[dynamic; %s]%s", count(p, t, types), elem(p, types))
	case .Array:
		return fmt.aprintf("[%s]%s", count(p, t, types), elem(p, types))
	case .Enumerated_Array:
		return fmt.aprintf("[%s]%s", elem(p, types), elem(p, types, 1))
	case .Map:
		return fmt.aprintf("map[%s]%s", elem(p, types), elem(p, types, 1))
	case .Simd_Vector:
		return fmt.aprintf("#simd[%d]%s", t.elem_counts[0], elem(p, types))
	case .Matrix:
		return fmt.aprintf("matrix[%d, %d]%s", t.elem_counts[0], t.elem_counts[1], elem(p, types))
	case .SOA_Struct_Fixed:
		return fmt.aprintf("#soa[%d]%s", t.elem_counts[0], elem(p, types))
	case .SOA_Struct_Slice:
		return fmt.aprintf("#soa[]%s", elem(p, types))
	case .SOA_Struct_Dynamic:
		return fmt.aprintf("#soa[dynamic]%s", elem(p, types))
	case .SOA_Struct_Fixed_Capacity_Dynamic:
		return fmt.aprintf("#soa[dynamic; %d]%s", t.elem_counts[0], elem(p, types))
	case .Bit_Set:
		flags := transmute(doc.Type_Flags_Bit_Set)t.flags
		b: strings.Builder
		strings.write_string(&b, "bit_set[")
		if p.types[types[0]].kind == .Basic {
			// A range of integers or runes, given as its first and last value.
			fmt.sbprintf(&b, "%s %d..=%d", elem(p, types), t.elem_counts[0], t.elem_counts[1])
		} else {
			strings.write_string(&b, elem(p, types))
		}
		if .Underlying_Type in flags {
			fmt.sbprintf(&b, "; %s", elem(p, types, len(types) - 1))
		}
		strings.write_string(&b, "]")
		return strings.to_string(b)
	case .Proc:
		b: strings.Builder
		strings.write_string(&b, "proc")
		if convention := str(p, t.calling_convention); convention != "" && convention != "odin" {
			fmt.sbprintf(&b, " \"%s\" ", convention)
		}
		fmt.sbprintf(&b, "(%s)", params_string(p, types[0]))
		flags := transmute(doc.Type_Flags_Proc)t.flags
		if .Diverging in flags do strings.write_string(&b, " -> !")
		if types[1] != 0 {
			// Result names are left out: callers cannot depend on them.
			results: [dynamic]string
			for result in type_entities(p, p.types[types[1]]) {
				append(&results, type_string(p, p.entities[result].type))
			}
			joined := strings.join(results[:], ", ")
			if len(results) > 1 do joined = fmt.aprintf("(%s)", joined)
			fmt.sbprintf(&b, " -> %s", joined)
		}
		if .Optional_Ok in flags do strings.write_string(&b, " #optional_ok")
		return strings.to_string(b)
	case .Parameters:
		return fmt.aprintf("(%s)", params_string(p, index))
	case .Struct:
		return fmt.aprintf("%s {{%s}}", struct_head(p, t), members(p, t))
	case .Enum:
		return fmt.aprintf("enum {{%s}}", members(p, t))
	case .Union:
		variants: [dynamic]string
		for variant in types {
			append(&variants, type_string(p, variant))
		}
		return fmt.aprintf("%s {{%s}}", union_head(p, t), strings.join(variants[:], ", "))
	case .Bit_Field:
		return fmt.aprintf("bit_field %s {{%s}}", elem(p, types), members(p, t))
	case .Invalid, .Relative_Pointer, .Relative_Multi_Pointer:
	}
	fail("unhandled type kind %v", t.kind)
}

// An array's length, or the name of the constant parameter that sets it.
count :: proc(p: ^Printer, t: doc.Type, types: []doc.Type_Index) -> string {
	if len(types) > 1 do return type_string(p, types[1])
	return fmt.aprint(t.elem_counts[0])
}

// `Name = value` for each member. A member without a value counts on from the last one
// that has one, so moving it shows.
enum_members :: proc(p: ^Printer, t: doc.Type) -> []string {
	parts: [dynamic]string
	base := ""
	n := 0
	for member in type_entities(p, t) {
		e := p.entities[member]
		value := str(p, e.init_string)
		if value != "" {
			base, n = value, 0
		} else if base != "" {
			value = fmt.aprintf("%s + %d", base, n)
		} else {
			value = fmt.aprint(n)
		}
		append(&parts, fmt.aprintf("%s = %s", str(p, e.name), value))
		n += 1
	}
	return parts[:]
}

// The members of an unnamed struct, enum or bit field, in order.
members :: proc(p: ^Printer, t: doc.Type) -> string {
	if t.kind == .Enum do return strings.join(enum_members(p, t), ", ")
	parts: [dynamic]string
	for member in type_entities(p, t) {
		append(&parts, field_string(p, p.entities[member]))
	}
	return strings.join(parts[:], ", ")
}
