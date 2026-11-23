# 7GUIs

The seven [7GUIs](https://7guis.github.io/7guis/tasks/) tasks in doui, one file each. `main.odin` puts them behind a sidebar.

```sh
mise run 7guis        # native
mise run web:7guis    # browser, on port 8080
```

## Lines of code

Code lines per task, counted with `scc` (no blank lines or comments). Shared scaffolding is left out for everyone: the doui sidebar and entry points are 89 lines.

| Task        | doui | Java Swing | React + MobX | Svelte | Slint | iced |
| ----------- | ---: | ---------: | -----------: | -----: | ----: | ---: |
| Counter     |   12 |         38 |           11 |      5 |    15 |   41 |
| Temperature |   33 |         78 |           97 |     19 |    30 |   77 |
| Flight      |   56 |        139 |           91 |     46 |    72 |  198 |
| Timer       |   26 |         88 |           96 |     29 |    46 |   97 |
| CRUD        |   67 |        213 |          105 |     70 |   145 |  157 |
| Circles     |   97 |        233 |          384 |     97 |   210 |  211 |
| Cells       |  295 |        468 |          477 |      - |   279 |    - |
| Total       |  586 |       1257 |         1261 |    266 |   797 |  781 |

Sources: [Java Swing](https://github.com/eugenkiss/7guis-Java7-Swing) and [React + MobX](https://github.com/eugenkiss/7guis-React-TypeScript-MobX) by the 7GUIs author, [Svelte](https://github.com/sveltejs/svelte/tree/v3.59.2/site/content/examples/20-7guis), [Slint](https://github.com/slint-ui/slint/tree/master/examples/7guis), [iced](https://github.com/dcampbell24/iced_7guis). Svelte and iced have no Cells. Without Cells, doui is 291 lines against Svelte's 266.

Counts depend on each author's style and on how much each version does. doui is counted after `odinfmt`, which puts each struct field on its own line. Its Cells parses `+ - * /`, parentheses and `sum`, `avg`, `min`, `max`, `prod` over ranges, and recalculates every cell after an edit.
