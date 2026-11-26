package a11y

import "core:fmt"
import "libs:doui"

Product :: struct {
	name:  string,
	price: int,
	color: doui.Color,
	fav:   bool,
}

State :: struct {
	products: [4]Product,
	cart:     int,
	total:    int,
	announce: bool,
}

banner :: proc(ui: ^doui.Context, s: ^State) {
	bar := doui.Box {
		dir = .Row,
		align = .Center,
		gap = 12,
		width = doui.grow(),
		padding = {24, 14, 24, 14},
		border = BORDER,
		border_sides = {bottom = 1},
		role = .Banner,
		label = "Lamp shop",
	}
	if doui.box(ui, bar) {
		doui.text(ui, "Lamp shop", {weight = .Bold, size = 18})
		doui.spacer(ui)
		doui.checkbox(ui, "Announce changes", &s.announce)
	}
}

card :: proc(ui: ^doui.Context, s: ^State, product: ^Product) {
	box := doui.Box {
		width        = doui.fixed(200),
		padding      = doui.all(12),
		gap          = 8,
		radius       = 12,
		border       = BORDER,
		border_width = 1,
		role         = .Group,
		role_name    = "product",
		label        = fmt.tprintf("%s, %d euros", product.name, product.price),
	}
	if doui.box(ui, box) {
		art := doui.Box {
			width    = doui.grow(),
			height   = doui.fixed(90),
			radius   = 8,
			gradient = doui.linear_gradient(135, product.color, doui.with_alpha(product.color, 90)),
			role     = .Image,
			label    = fmt.tprintf("Photo of the %s", product.name),
		}
		if doui.box(ui, art) {}
		doui.text(ui, product.name, {weight = .Medium})
		doui.text(ui, fmt.tprintf("%d €", product.price), {color = MUTED_FG, role_name = "price"})
		if doui.row(ui, {gap = 6, width = doui.grow()}) {
			if doui.button(ui, "Add to cart", {variant = .Primary, size = .Small, width = doui.grow()}).clicked {
				s.cart += 1
				s.total += product.price
				if s.announce {
					doui.announce(ui, fmt.tprintf("Added %s. %d in the cart.", product.name, s.cart))
				}
			}
			label := product.fav ? "Remove from favourites" : "Add to favourites"
			if doui.icon_button(ui, .None, label, {icon_svg = product.fav ? HEART_FULL : HEART, size = .Icon, variant = .Outline, selected = product.fav}).clicked {
				product.fav = !product.fav
			}
		}
	}
}

HEART :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-7.5-4.6-9.5-9.3C1 8 3.4 4.5 7 4.5c2 0 3.6 1.1 5 3 1.4-1.9 3-3 5-3 3.6 0 6 3.5 4.5 7.2C19.5 16.4 12 21 12 21z" fill="none" stroke="currentColor" stroke-width="2"/></svg>`
HEART_FULL :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-7.5-4.6-9.5-9.3C1 8 3.4 4.5 7 4.5c2 0 3.6 1.1 5 3 1.4-1.9 3-3 5-3 3.6 0 6 3.5 4.5 7.2C19.5 16.4 12 21 12 21z" fill="currentColor"/></svg>`

status :: proc(ui: ^doui.Context, s: ^State) {
	message :=
		s.cart == 0 ? "Your cart is empty" : fmt.tprintf("%d %s in the cart, %d € in total", s.cart, s.cart == 1 ? "item" : "items", s.total)
	bar := doui.Box {
		dir = .Row,
		align = .Center,
		gap = 12,
		width = doui.grow(),
		padding = {24, 10, 24, 10},
		fill = MUTED,
		border = BORDER,
		border_sides = {top = 1},
		role = .Status,
		label = message,
	}
	if doui.box(ui, bar) {
		doui.text(ui, message)
		doui.spacer(ui)
		if doui.button(ui, "Empty cart", {size = .Small, disabled = s.cart == 0}).clicked {
			s.cart = 0
			s.total = 0
			if s.announce {
				doui.announce(ui, "Cart emptied")
			}
		}
	}
}

app :: proc(ui: ^doui.Context, s: ^State) {
	if doui.column(ui, {width = doui.grow(), height = doui.grow()}) {
		banner(ui, s)
		if doui.scroll(ui, {width = doui.grow(), height = doui.grow()}) {
			if doui.column(ui, {padding = doui.all(24), gap = 12, width = doui.grow()}) {
				doui.muted(
					ui,
					"Turn on VoiceOver (⌘F5) and move through the page, or run with DOUI_DO=snapshot to print the tree. The header is a banner, the bar at the bottom a status. Cards are groups with role_name = \"product\", and their buttons stay reachable inside the labelled group. Adding to the cart calls announce.",
				)
				doui.text(ui, "Lamps", {weight = .Bold, size = 16, role = .Heading})
				if doui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = doui.grow()}) {
					for &product, i in s.products {
						doui.scope(ui, i)
						card(ui, s, &product)
					}
				}
			}
		}
		status(ui, s)
	}
}

main :: proc() {
	state := State {
		announce = true,
		products = {
			{name = "Desk lamp", price = 49, color = {0xf5, 0x9e, 0x0b, 255}},
			{name = "Floor lamp", price = 129, color = {0x0e, 0xa5, 0xe9, 255}},
			{name = "Bedside lamp", price = 39, color = {0xec, 0x48, 0x99, 255}},
			{name = "Pendant", price = 89, color = {0x22, 0xc5, 0x5e, 255}},
		},
	}
	doui.run({title = "Accessibility", size = {960, 640}}, app, &state)
}

BORDER :: doui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: doui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: doui.Color{0x71, 0x71, 0x7a, 255}
