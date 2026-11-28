#+build js
package dui

@(private)
Doc_State :: struct {
	path:   string,
	edited: bool,
	used:   bool,
}

@(private)
shell_doc_destroy :: proc(ui: ^Context) {}
