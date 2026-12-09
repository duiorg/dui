package a11y

import "core:fmt"
import "libs:dui"

Product :: struct {
	name:  string,
	price: int,
	color: dui.Color,
	fav:   bool,
}

State :: struct {
	products: [4]Product,
	cart:     int,
	total:    int,
	announce: bool,
}

banner :: proc(ui: ^dui.UI, app_state: ^State) {
	bar := dui.Box {
		dir = .Row,
		align = .Center,
		gap = 12,
		width = dui.grow(),
		padding = {24, 14, 24, 14},
		border = BORDER,
		border_sides = {bottom = 1},
		role = .Banner,
		label = "Lamp shop",
	}
	if dui.box(ui, bar) {
		dui.text(ui, "Lamp shop", {weight = .Bold, size = 18})
		dui.spacer(ui)
		dui.checkbox(ui, "Announce changes", &app_state.announce)
	}
}

card :: proc(ui: ^dui.UI, app_state: ^State, product: ^Product) {
	box := dui.Box {
		width        = dui.fixed(200),
		padding      = dui.all(12),
		gap          = 8,
		radius       = 12,
		border       = BORDER,
		border_width = 1,
		role         = .Group,
		role_name    = "product",
		label        = fmt.tprintf("%s, %d euros", product.name, product.price),
	}
	if dui.box(ui, box) {
		art := dui.Box {
			width    = dui.grow(),
			height   = dui.fixed(90),
			radius   = 8,
			gradient = dui.linear_gradient(135, product.color, dui.with_alpha(product.color, 90)),
			role     = .Image,
			label    = fmt.tprintf("Photo of the %s", product.name),
		}
		if dui.box(ui, art) {}
		dui.text(ui, product.name, {weight = .Medium})
		dui.text(ui, fmt.tprintf("%d €", product.price), {color = MUTED_FG, role_name = "price"})

		if dui.row(ui, {gap = 6, width = dui.grow()}) {
			if dui.button(ui, "Add to cart", {variant = .Primary, size = .Small, width = dui.grow()}).clicked {
				app_state.cart += 1
				app_state.total += product.price
				dui.toast(ui, fmt.tprintf("Added %s", product.name))
				if app_state.announce {
					dui.announce(ui, fmt.tprintf("%d in the cart.", app_state.cart))
				}
			}

			label := "Add to favourites"
			heart := HEART
			if product.fav {
				label = "Remove from favourites"
				heart = HEART_FULL
			}

			if dui.icon_button(ui, .None, label, {icon_svg = heart, size = .Icon, variant = .Outline, selected = product.fav}).clicked {
				product.fav = !product.fav
			}
		}
	}
}

HEART :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-7.5-4.6-9.5-9.3C1 8 3.4 4.5 7 4.5c2 0 3.6 1.1 5 3 1.4-1.9 3-3 5-3 3.6 0 6 3.5 4.5 7.2C19.5 16.4 12 21 12 21z" fill="none" stroke="currentColor" stroke-width="2"/></svg>`
HEART_FULL :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-7.5-4.6-9.5-9.3C1 8 3.4 4.5 7 4.5c2 0 3.6 1.1 5 3 1.4-1.9 3-3 5-3 3.6 0 6 3.5 4.5 7.2C19.5 16.4 12 21 12 21z" fill="currentColor"/></svg>`

status :: proc(ui: ^dui.UI, app_state: ^State) {
	message := "Your cart is empty"
	if app_state.cart != 0 {
		item_word := "items"
		if app_state.cart == 1 do item_word = "item"

		message = fmt.tprintf(
			"%d %s in the cart, %d € in total",
			app_state.cart,
			item_word,
			app_state.total,
		)
	}

	bar := dui.Box {
		dir = .Row,
		align = .Center,
		gap = 12,
		width = dui.grow(),
		padding = {24, 10, 24, 10},
		fill = MUTED,
		border = BORDER,
		border_sides = {top = 1},
		role = .Status,
		label = message,
	}
	if dui.box(ui, bar) {
		dui.text(ui, message)
		dui.spacer(ui)
		if dui.button(ui, "Empty cart", {size = .Small, disabled = app_state.cart == 0}).clicked {
			app_state.cart = 0
			app_state.total = 0
			if app_state.announce do dui.announce(ui, "Cart emptied")
		}
	}
}

app :: proc(ui: ^dui.UI, app_state: ^State) {
	if dui.column(ui, {width = dui.grow(), height = dui.grow()}) {
		banner(ui, app_state)

		if dui.scroll(ui, {width = dui.grow(), height = dui.grow()}) {
			if dui.column(
				ui,
				{padding = dui.all(24), gap = 12, width = dui.grow(), role = .Main},
			) {
				reader := "VoiceOver (⌘F5)"
				switch ui.host.platform {
				case .Windows:
					reader = "Narrator (Ctrl+Win+Enter)"
				case .Linux:
					reader = "Orca (Super+Alt+S)"
				case .Mac:
				}
				dui.muted(
					ui,
					fmt.tprintf(
						"Turn on %s and move through the page, or build with -define:DUI_TEST=true and run with --dui-do=snapshot to print the tree. The header is a banner, the bar at the bottom a status. Cards are groups with role_name = \"product\", and their buttons stay reachable inside the labelled group. Adding to the cart calls announce.",
						reader,
					),
				)
				dui.text(ui, "Lamps", {weight = .Bold, size = 16, role = .Heading})
				if dui.row(ui, {gap = 12, wrap = true, row_gap = 12, width = dui.grow()}) {
					for &product, i in app_state.products {
						dui.scope(ui, i)
						card(ui, app_state, &product)
					}
				}
			}
		}

		status(ui, app_state)
	}

	dui.toasts(ui)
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
	dui.run({title = "Accessibility", size = {960, 640}}, app, &state)
}

BORDER :: dui.Color{0xe4, 0xe4, 0xe7, 255}
MUTED :: dui.Color{0xf4, 0xf4, 0xf5, 255}
MUTED_FG :: dui.Color{0x71, 0x71, 0x7a, 255}
