#!/usr/bin/env python3
import re
import sys
from dataclasses import dataclass, replace
from html.parser import HTMLParser

VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr", "param"}
SKIP = {"script", "style", "svg", "button", "template", "head", "title", "iframe", "math", "object", "video", "audio", "canvas", "noscript", "select", "textarea", "input", "img", "rt", "rp", "map", "picture", "image"}
SPECIAL = {"#root", "html", "body", "address", "article", "aside", "blockquote", "caption", "dd", "details", "dir", "div", "dl", "dt", "fieldset", "figcaption", "figure", "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hgroup", "hr", "li", "main", "menu", "nav", "ol", "p", "pre", "section", "table", "tbody", "td", "tfoot", "th", "thead", "tr", "ul"}
P_CLOSERS = {"address", "article", "aside", "blockquote", "details", "dialog", "div", "dl", "fieldset", "figcaption", "figure", "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hgroup", "hr", "main", "menu", "nav", "ol", "p", "pre", "section", "table", "ul", "li", "dd", "dt"}
BLOCK = {"p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "pre", "ul", "ol", "menu", "li", "dl", "dt", "dd", "table", "blockquote", "figure", "figcaption", "hr", "header", "hgroup", "nav", "section", "details", "summary", "address", "main", "footer", "aside", "form", "fieldset", "legend", "article", "caption", "body", "html"}


class N:
    __slots__ = ("tag", "attrs", "children", "cls", "_block")

    def __init__(self, tag, attrs):
        self.tag = tag
        self.attrs = attrs
        self.children = []
        self.cls = set((attrs.get("class") or "").split())
        self._block = None


class Parser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = N("#root", {})
        self.stack = [self.root]

    def close(self, names, stops):
        for i in range(len(self.stack) - 1, 0, -1):
            t = self.stack[i].tag
            if t in names:
                del self.stack[i:]
                return
            if t in stops:
                return

    def implied(self, tag):
        if tag in P_CLOSERS:
            self.close({"p"}, {"td", "th", "table", "caption", "html", "button", "object", "#root"})
        if tag == "li":
            self.close({"li"}, SPECIAL - {"address", "div", "p", "li"})
        elif tag in ("dd", "dt"):
            self.close({"dd", "dt"}, SPECIAL - {"address", "div", "p", "dd", "dt"})
        elif tag == "tr":
            self.close({"tr"}, {"table", "tbody", "thead", "tfoot"})
        elif tag in ("td", "th"):
            self.close({"td", "th"}, {"tr", "table"})
        elif tag in ("tbody", "thead", "tfoot"):
            self.close({"tbody", "thead", "tfoot"}, {"table"})

    def handle_starttag(self, tag, attrs):
        self.implied(tag)
        n = N(tag, {k: (v or "") for k, v in attrs})
        self.stack[-1].children.append(n)
        if tag not in VOID:
            self.stack.append(n)

    def handle_startendtag(self, tag, attrs):
        self.implied(tag)
        self.stack[-1].children.append(N(tag, {k: (v or "") for k, v in attrs}))

    def handle_endtag(self, tag):
        for i in range(len(self.stack) - 1, 0, -1):
            if self.stack[i].tag == tag:
                del self.stack[i:]
                return

    def handle_data(self, d):
        self.stack[-1].children.append(d)


TEXT = 0x000000FF
LINK = 0x0000CCFF
LINK_UL = 0x0000004D
CODE = 0x666666FF
CODE_SPECIAL = 0xCE3C05FF
GREEN = 0x3C790AFF
WHITE = 0xFFFFFFFF
PRE_BG = 0xF5F2F0FF
HL = {"a": 0x990055, "b": 0x990055, "c": 0x708090, "d": 0x708090, "e": 0x0077AA, "f": 0x669900, "g": 0x222222, "k": 0x990055, "l": 0x000000, "m": 0x000000, "n": 0x0077AA, "o": 0x999999, "p": 0x999999, "s": 0xA67F59, "t": 0xA67F59, "u": 0xA67F59, "cp": 0x708090, "c1": 0x708090, "cs": 0x708090, "kc": 0x990055, "kn": 0x990055, "kp": 0x990055, "kr": 0x990055, "ld": 0x000000, "nc": 0x0077AA, "no": 0x0077AA, "nd": 0x0077AA, "ni": 0x0077AA, "ne": 0x0077AA, "nf": 0x0077AA, "nl": 0x0077AA, "nn": 0x0077AA, "py": 0x0077AA, "ow": 0x999999, "mb": 0x000000, "mf": 0x000000, "mh": 0x000000, "mi": 0x000000, "mo": 0x000000, "sb": 0xA67F59, "sc": 0xA67F59, "sd": 0xA67F59, "se": 0xA67F59, "sh": 0xA67F59, "si": 0xA67F59, "sx": 0xA67F59, "sr": 0xA67F59, "ss": 0xA67F59, "vc": 0x0077AA, "vg": 0x0077AA, "vi": 0x0077AA, "il": 0x000000}
DECOR = {
    "note": (0x008000FF, 0xDDFFDDFF, "Note", WHITE, 0x008000FF),
    "example": (0x222222FF, 0xF7F7F7FF, "Example", WHITE, 0x222222FF),
    "warning": (0xD50606FF, 0xFFFFCAFF, "\u26a0 Warning!", 0xFFFF00FF, 0xD50606FF),
    "domintro": (0x008000FF, 0xDDFFDDFF, "For web developers (non-normative)", WHITE, 0x008000FF),
}
NAV = {"": 0x3C790AFF, "misc": 0xFFA32DFF, "comms": 0x165FCCFF, "changes": 0x54B29AFF, "feedback": 0xFF3E3AFF}


@dataclass(frozen=True)
class St:
    size: float = 16
    lh: float = 23.2
    color: int = TEXT
    bg: int = 0
    ul: int = 0
    bold: bool = False
    italic: bool = False
    mono: bool = False


@dataclass(frozen=True)
class Ctx:
    st: St = St()
    pre: bool = False
    note: bool = False
    code: bool = False
    link: bool = False
    toc: bool = False
    dfn: bool = False
    bg: int = WHITE
    lists: int = 0


class Text:
    def __init__(self, runs, align="s", heading=0):
        self.runs = runs
        self.align = align
        self.heading = heading
        self.mt = 0
        self.mb = 0


class Box:
    def __init__(self, kind="c"):
        self.kind = kind
        self.children = []
        self.pad = [0, 0, 0, 0]
        self.fill = 0
        self.border = 0
        self.bw = 0
        self.radius = 0
        self.gap = 0
        self.row_gap = 0
        self.cols = 0
        self.span = 1
        self.align = "s"
        self.justify = "s"
        self.wrap = False
        self.width = "g"
        self.badge = None
        self.mt = 0
        self.mb = 0


class Space:
    def __init__(self, h):
        self.h = h
        self.mt = 0
        self.mb = 0


def has_block(n):
    if n._block is None:
        n._block = any(isinstance(c, N) and c.tag not in SKIP and (c.tag in BLOCK or has_block(c)) for c in n.children)
    return n._block


def skip(n):
    if n.tag in SKIP:
        return True
    if "mdn-anno" in n.cls or "self-link" in n.cls or "dfn-panel" in n.cls:
        return True
    return False


def inline_style(n, ctx):
    st = ctx.st
    t = n.tag
    if t == "a" and "href" in n.attrs:
        if ctx.pre:
            st = replace(st, ul=0)
        elif ctx.code or ctx.dfn and st.mono:
            st = replace(st, color=CODE_SPECIAL, ul=0)
        elif ctx.toc:
            st = replace(st, color=LINK, ul=0)
        else:
            st = replace(st, color=LINK, ul=LINK_UL)
        return st, replace(ctx, link=True)
    if t in ("code", "kbd", "samp", "tt"):
        if ctx.pre:
            return replace(st, mono=True), ctx
        color = CODE_SPECIAL if ctx.link or ctx.dfn else CODE
        return replace(st, mono=True, color=color, ul=0), replace(ctx, code=True)
    if t == "dfn":
        if ctx.toc:
            return st, ctx
        return replace(st, bold=True), replace(ctx, dfn=True)
    if t in ("var", "i", "em", "cite"):
        if ctx.pre and t == "em":
            return replace(st, bold=True), ctx
        return replace(st, italic=not ctx.note), ctx
    if t in ("b", "strong"):
        if ctx.pre:
            return replace(st, bg=0xDDFFDDFF, color=0x008000FF), ctx
        return replace(st, bold=True), ctx
    if t in ("sub", "sup", "small"):
        s = st.size * 0.83
        return replace(st, size=s), ctx
    if t == "mark":
        return replace(st, bg=0xFFFF00FF, color=TEXT), ctx
    if t == "c-":
        for k in n.attrs:
            if k in HL:
                return replace(st, color=(HL[k] << 8) | 0xFF), ctx
    return st, ctx


def collect_inline(n, ctx, runs):
    for c in n.children:
        if isinstance(c, str):
            runs.append([c, ctx.st])
            continue
        if skip(c):
            continue
        if c.tag == "br":
            runs.append(["\x00", ctx.st])
            continue
        st, cctx = inline_style(c, ctx)
        cctx = replace(cctx, st=st)
        if c.tag == "q":
            runs.append(["\u201c", st])
        collect_inline(c, cctx, runs)
        if c.tag == "q":
            runs.append(["\u201d", st])


def finish_runs(runs, pre):
    out = []
    if pre:
        if runs and runs[0][0].startswith("\n"):
            runs[0][0] = runs[0][0][1:]
        for t, st in runs:
            t = t.replace("\x00", "\n").replace("\r", "")
            if t:
                out.append([t, st])
        while out and out[-1][0].endswith("\n"):
            out[-1][0] = out[-1][0][:-1]
            if not out[-1][0]:
                out.pop()
    else:
        space = True
        for t, st in runs:
            t = re.sub(r"[ \t\n\r\f]+", " ", t)
            if space and t.startswith(" "):
                t = t[1:]
            t = t.replace(" \x00", "\x00").replace("\x00 ", "\x00")
            if not t:
                continue
            space = t.endswith(" ") or t.endswith("\x00")
            out.append([t, st])
        while out and out[-1][0].endswith(" "):
            out[-1][0] = out[-1][0][:-1]
            if not out[-1][0]:
                out.pop()
        for r in out:
            r[0] = r[0].replace("\x00", "\n")
    merged = []
    for t, st in out:
        if merged and merged[-1][1] == st:
            merged[-1][0] += t
        else:
            merged.append([t, st])
    return merged


def text_of(n, ctx, align="s", heading=0):
    runs = []
    collect_inline(n, ctx, runs)
    runs = finish_runs(runs, ctx.pre)
    if not runs:
        return None
    return Text(runs, align, heading)


def em(ctx, v):
    return ctx.st.size * v


def heading(n, ctx, level, prev):
    size = {1: 32, 2: 22.4, 3: 20, 4: 17.6, 5: 16, 6: 16}[level]
    if level == 1 and "allcaps" in n.cls:
        size = 56
    color = GREEN if level <= 3 else TEXT
    st = St(size=size, lh=round(size * 1.15, 2), color=color, bold=True, italic=level == 6)
    t = text_of(n, replace(ctx, st=st, toc=True), heading=level)
    if t is None:
        return None
    top = {1: 0, 2: 6, 3: 4.5, 4: 4.5, 5: 4.5, 6: 4.5}[level] * size
    if prev is not None and prev.tag in ("h1", "h2", "h3", "h4", "h5", "h6") and int(prev.tag[1]) == level - 1:
        top = 0.5 * size
    if level == 2 and ("no-toc" in n.cls or prev is not None and prev.tag == "hr"):
        top = 2 * size
    t.mt = top
    t.mb = size
    return t


def decorate(box, kind, ctx):
    fg, bg, label, bfg, bbg = DECOR[kind]
    box.fill = bg
    box.pad = [16, 16, 16, 16]
    box.mt = 32
    box.mb = 24
    box.badge = (label, bfg, bbg, -12.8, -12.8)
    st = replace(ctx.st, color=fg)
    note = False
    if kind == "note":
        st = replace(st, italic=True)
        note = True
    if kind == "warning":
        st = replace(st, italic=True, bold=True)
        note = True
    return replace(ctx, st=st, bg=bg, note=note)


def flow(n, ctx, box, prev_tag=None):
    pending = []
    prev = None

    def flush():
        if pending:
            runs = finish_runs(pending[:], ctx.pre)
            pending.clear()
            if runs:
                box.children.append(Text(runs))

    for c in n.children:
        if isinstance(c, str):
            pending.append([c, ctx.st])
            continue
        if skip(c):
            continue
        if c.tag in BLOCK or has_block(c):
            flush()
            b = block(c, ctx, prev)
            if b is not None:
                box.children.append(b)
            prev = c
            continue
        if c.tag == "br":
            pending.append(["\x00", ctx.st])
            continue
        st, cctx = inline_style(c, ctx)
        collect_inline(c, replace(cctx, st=st), pending)
    flush()
    return box


def container(n, ctx, prev=None, kind="c"):
    box = Box(kind)
    flow(n, ctx, box)
    return box


def list_box(n, ctx, prev):
    box = Box()
    ordered = n.tag == "ol"
    toc = "toc" in n.cls or ctx.toc
    brief = "brief" in n.cls
    nested = ctx.lists > 0
    box.mt = box.mb = 0 if nested else 16
    if brief:
        box.mt = box.mb = 16
    st = ctx.st
    if brief:
        st = replace(st, lh=round(st.size * 1.1, 2))
    cctx = replace(ctx, st=st, lists=ctx.lists + 1, toc=toc)
    spaced = prev is not None and prev.tag == "p"
    count = int(n.attrs.get("start", "1") or 1)
    depth = ctx.lists
    for c in n.children:
        if not isinstance(c, N) or skip(c) or c.tag != "li":
            continue
        content = Box()
        flow(c, cctx, content)
        if toc or "domTree" in n.cls:
            content.pad = [40, 0, 0, 0]
            item = content
        else:
            marker = f"{count}." if ordered else ["\u2022", "\u25e6", "\u25aa"][min(depth, 2)]
            item = Box("r")
            mk = Text([[marker, St(size=st.size, lh=st.lh, color=st.color)]], "e")
            mk_box = Box()
            mk_box.width = 40
            mk_box.pad = [0, 0, 8, 0]
            mk_box.align = "e"
            mk_box.children.append(mk)
            item.children.append(mk_box)
            item.children.append(content)
        count += 1
        if brief:
            item.mt = item.mb = 0
        elif toc:
            item.mt = [28, 6.4, 3.2, 1.6][min(depth, 3)] if depth < 4 else 0
            item.mb = [36, 9.6, 6.4, 3.2][min(depth, 3)] if depth < 4 else 0
            if "brief" in n.cls:
                item.mt = item.mb = 5.6
        elif spaced:
            item.mt = item.mb = 16
        box.children.append(item)
    if toc and n.tag == "ol" and "brief" in n.cls:
        for it in box.children:
            it.mt = it.mb = 5.6
    return box


def dl_box(n, ctx, prev):
    box = Box()
    cctx = replace(ctx, lists=ctx.lists + 1)
    if "domintro" in n.cls:
        cctx = decorate(box, "domintro", cctx)
    if "element" in n.cls:
        box.fill = 0xEEFFEEFF
        box.pad = [16, 0, 16, 4]
        box.mb = 16
        cctx = replace(cctx, bg=0xEEFFEEFF)
    if "switch" in n.cls:
        box.pad[0] += 24
    props = "props" in n.cls
    if props:
        box.kind = "g"
        box.cols = 2
        box.gap = 16
        box.row_gap = 4
        box.width = "f"
    last = None
    pending_dd = None
    for c in n.children:
        if not isinstance(c, N) or skip(c):
            continue
        if c.tag == "dt":
            st = replace(cctx.st, bold=True)
            if "domintro" in n.cls:
                st = replace(st, color=TEXT, italic=False)
            dctx = replace(cctx, st=st)
            item = container(c, dctx)
            if "switch" in n.cls:
                row = Box("r")
                mk = Box()
                mk.width = 24
                mk.children.append(Text([["\u21aa", St(size=st.size, lh=st.lh, color=st.color)]]))
                row.children.append(mk)
                row.children.append(item)
                item = row
            if not props:
                item.mt = 0 if last == "dt" else (4 if ctx.lists > 0 else 12)
                item.mb = 4 if ctx.lists == 0 else 0
            box.children.append(item)
            last = "dt"
        elif c.tag == "dd":
            item = container(c, cctx)
            if not props:
                item.pad[0] = 40
                for k in item.children[:1]:
                    k.mt = 0
                if "domintro" in n.cls:
                    for k in item.children:
                        if isinstance(k, Text):
                            k.mt = k.mb = 8
            box.children.append(item)
            last = "dd"
        else:
            b = block(c, cctx, None)
            if b is not None:
                box.children.append(b)
    return box


def table_box(n, ctx):
    rows = []

    def walk(m):
        for c in m.children:
            if not isinstance(c, N) or skip(c):
                continue
            if c.tag == "tr":
                rows.append((c, m.tag == "thead"))
            elif c.tag in ("thead", "tbody", "tfoot"):
                walk(c)

    walk(n)
    caption = None
    for c in n.children:
        if isinstance(c, N) and c.tag == "caption":
            caption = text_of(c, ctx, "c")
    grid = []
    occupied = {}
    ncols = 0
    for r, (tr, head) in enumerate(rows):
        cells = []
        col = 0
        for c in tr.children:
            if not isinstance(c, N) or c.tag not in ("td", "th"):
                continue
            while occupied.get((r, col)):
                cells.append(None)
                col += 1
            span = max(1, int(re.sub(r"\D", "", c.attrs.get("colspan", "1")) or 1))
            rs = max(1, int(re.sub(r"\D", "", c.attrs.get("rowspan", "1")) or 1))
            for k in range(1, rs):
                for s in range(span):
                    occupied[(r + k, col + s)] = True
            cells.append((c, span, head, "rare" in tr.cls))
            col += span
        while occupied.get((r, col)):
            cells.append(None)
            col += 1
        ncols = max(ncols, col)
        grid.append(cells)
    if ncols == 0:
        return None
    g = Box("g")
    g.cols = ncols
    g.fill = TEXT
    g.gap = 3
    g.row_gap = 1
    g.align = "x"
    g.width = "f"
    g.pad = [0, 0, 0, 3]
    for cells in grid:
        used = 0
        for cell in cells:
            if cell is None:
                b = Box()
                b.fill = ctx.bg
                g.children.append(b)
                used += 1
                continue
            c, span, head, rare = cell
            st = ctx.st
            if c.tag == "th":
                st = replace(st, bold=True)
            bg = 0xF7F7F7FF if rare else ctx.bg
            b = container(c, replace(ctx, st=st, bg=bg))
            if b.children:
                b.children[0].mt = 0
                b.children[-1].mb = 0
            b.fill = bg
            b.pad = [3.2, 3.2, 3.2, 3.2]
            b.span = span
            b.width = "f"
            g.children.append(b)
            used += span
        while used < ncols:
            b = Box()
            b.fill = ctx.bg
            g.children.append(b)
            used += 1
    outer = Box()
    outer.width = "f"
    outer.mt = outer.mb = 20
    if caption:
        outer.children.append(caption)
    outer.children.append(g)
    return outer


def pre_box(n, ctx):
    els = [c for c in n.children if isinstance(c, N)]
    texts = "".join(c for c in n.children if isinstance(c, str)).strip()
    pctx = replace(ctx, pre=True, st=replace(ctx.st, mono=True, italic=False, bold=False))
    outer = Box()
    outer.mt = outer.mb = 8
    outer.pad = [32, 0, 32, 0]
    inner = Box()
    src = n
    if len(els) == 1 and els[0].tag == "code" and not texts:
        code = els[0]
        src = code
        inner.pad = [16, 8, 16, 8]
        inner.radius = 4.8
        inner.fill = PRE_BG
        color = CODE
        if "idl" in code.cls or "css" in code.cls:
            inner.fill = 0xF7F7F7FF if "idl" in code.cls else 0xFFFFEEFF
            inner.border = TEXT
            inner.bw = 1
            color = TEXT
            inner.badge = ("IDL" if "idl" in code.cls else "CSS", TEXT, inner.fill, -46, -1)
        pctx = replace(pctx, st=replace(pctx.st, color=color))
    t = text_of(src, pctx)
    if t is None:
        return None
    inner.children.append(t)
    outer.children.append(inner)
    return outer


def nav_box(n, ctx):
    row = Box("r")
    row.wrap = True
    row.justify = "c"
    row.gap = 16
    row.row_gap = 8
    row.width = "g"
    row.mt = row.mb = 16
    for div in n.children:
        if not isinstance(div, N) or div.tag != "div":
            continue
        for a in div.children:
            if not isinstance(a, N) or a.tag != "a":
                continue
            kind = next((k for k in NAV if k and k in a.cls), "")
            color = NAV[kind]
            frame = Box()
            frame.fill = color
            frame.pad = [1, 1, 1, 1]
            frame.width = "f"
            frame.radius = 1
            mask = Box()
            mask.fill = blend(color, WHITE, 0.9)
            mask.pad = [16, 8, 16, 16]
            mask.width = "f"
            mask.align = "c"
            mask.gap = 8
            for part in a.children:
                for p in (part.children if isinstance(part, N) and part.tag == "span" else [part]):
                    if not isinstance(p, N):
                        continue
                    if p.tag == "strong":
                        st = St(size=16, lh=16, color=LINK, ul=LINK)
                    else:
                        st = St(size=12.8, lh=14, color=CODE, mono=True)
                    t = text_of(p, replace(ctx, st=st, toc=True), "c")
                    if t:
                        mask.children.append(t)
            frame.children.append(mask)
            row.children.append(frame)
    return row


def blend(a, b, t):
    ca = [(a >> s) & 0xFF for s in (24, 16, 8)]
    cb = [(b >> s) & 0xFF for s in (24, 16, 8)]
    c = [round(x * (1 - t) + y * t) for x, y in zip(ca, cb)]
    return (c[0] << 24) | (c[1] << 16) | (c[2] << 8) | 0xFF


def block(n, ctx, prev):
    t = n.tag
    if skip(n):
        return None
    if t in ("h1", "h2", "h3", "h4", "h5", "h6"):
        return heading(n, ctx, int(t[1]), prev)
    if t == "p":
        if "copyright" in n.cls:
            st = replace(ctx.st, size=9.6, lh=13.9, italic=True)
            x = text_of(n, replace(ctx, st=st), "c")
            return x
        kind = next((k for k in ("note", "example", "warning") if k in n.cls), None)
        if kind:
            box = Box()
            cctx = decorate(box, kind, ctx)
            x = text_of(n, cctx)
            if x is None:
                return None
            box.children.append(x)
            return box
        if "XXX" in n.cls or "critical" in n.cls:
            box = Box()
            box.fill = 0xFFFFCCFF if "critical" in n.cls else WHITE
            box.border = 0xD50606FF
            box.bw = 3 if "critical" in n.cls else 1
            box.pad = [16, 8, 16, 8]
            box.mt = box.mb = 24
            x = text_of(n, replace(ctx, st=replace(ctx.st, color=0xD50606FF if "XXX" in n.cls else TEXT)))
            if x is None:
                return None
            box.children.append(x)
            return box
        if has_block(n):
            box = container(n, ctx)
            box.mt = box.mb = 20
            return box
        x = text_of(n, ctx)
        if x is None:
            return None
        x.mt = x.mb = 20
        return x
    if t == "pre":
        return pre_box(n, ctx)
    if t in ("ul", "ol", "menu"):
        return list_box(n, ctx, prev)
    if t == "dl":
        return dl_box(n, ctx, prev)
    if t == "table":
        return table_box(n, ctx)
    if t == "hr":
        s = Space(0)
        s.mt = s.mb = 48
        return s
    if t == "nav" and any(isinstance(c, N) and c.tag == "div" for c in n.children):
        return nav_box(n, ctx)
    if t == "hgroup":
        box = Box()
        for c in n.children:
            if not isinstance(c, N):
                continue
            if c.tag == "h1":
                h = heading(c, ctx, 1, None)
                h.mt = h.mb = 0
                box.children.append(h)
            elif c.tag == "p":
                st = St(size=22.4, lh=25.8, color=GREEN, bold=True)
                x = text_of(c, replace(ctx, st=st))
                if x:
                    x.mb = 22.4
                    box.children.append(x)
        return box
    if t == "blockquote":
        box = container(n, replace(ctx, st=replace(ctx.st, italic=True)))
        box.pad[0] = 32
        return box
    if t == "figure":
        box = container(n, ctx)
        box.pad[0] = box.pad[2] = 40
        box.mt = box.mb = 16
        return box
    if t == "header":
        box = container(n, ctx)
        box.pad[1] = 16
        box.mb = 16
        return box
    if t == "div":
        kind = next((k for k in ("note", "example", "warning") if k in n.cls), None)
        if kind:
            box = Box()
            cctx = decorate(box, kind, ctx)
            flow(n, cctx, box)
            return box
        if "bookkeeping" in n.cls:
            box = container(n, replace(ctx, st=replace(ctx.st, size=12.8, lh=18.6)))
            box.mt = box.mb = 25.6
            return box
        return container(n, ctx)
    if t in ("li", "dd", "dt"):
        return container(n, ctx)
    if t == "caption":
        return text_of(n, ctx, "c")
    return container(n, ctx)


def sectionize(kids, level=2):
    out = []
    cur = None
    for k in kids:
        h = isinstance(k, Text) and 2 <= k.heading <= 6
        if h and k.heading <= level:
            cur = Box()
            cur.children.append(k)
            out.append(cur)
        elif cur is not None:
            cur.children.append(k)
        else:
            out.append(k)
    if level < 6:
        for b in out:
            if isinstance(b, Box) and b.children and isinstance(b.children[0], Text) and b.children[0].heading == level:
                b.children = b.children[:1] + sectionize(b.children[1:], level + 1)
    return out


def collapse(b):
    if not isinstance(b, Box):
        return
    for c in b.children:
        collapse(c)
    kids = b.children
    if not kids:
        return
    if b.pad[1] == 0 and b.bw == 0 and b.kind == "c":
        b.mt = max(b.mt, kids[0].mt)
        kids[0].mt = 0
    if b.pad[3] == 0 and b.bw == 0 and b.kind == "c":
        b.mb = max(b.mb, kids[-1].mb)
        kids[-1].mb = 0


def emit(b, out, styles, top=0.0, bottom=0.0):
    def color(c):
        return "0" if not c else f"{c:08x}"

    if isinstance(b, Space):
        return
    if isinstance(b, Text):
        out.append(f"T\t{b.align}\t{b.heading}\t{len(b.runs)}")
        for t, st in b.runs:
            sid = styles.setdefault(st, len(styles))
            out.append(f"R\t{sid}\t" + t.replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t"))
        return
    badge = b.badge or ("", 0, 0, 0, 0)
    width = b.width if isinstance(b.width, str) else f"{b.width:g}"
    pad = ",".join(f"{p:g}" for p in b.pad)
    label = badge[0].replace("\t", " ")
    out.append(f"C\t{b.kind}\t{b.cols}\t{b.span}\t{pad}\t{color(b.fill)}\t{color(b.border)}\t{b.bw:g}\t{b.radius:g}\t{b.gap:g}\t{b.row_gap:g}\t{b.align}\t{b.justify}\t{int(b.wrap)}\t{width}\t{color(badge[1])}\t{color(badge[2])}\t{badge[3]:g}\t{badge[4]:g}\t{label}")
    flow_kids = b.kind == "c"
    prev_mb = None
    for k in b.children:
        if flow_kids:
            gap = k.mt if prev_mb is None else max(prev_mb, k.mt)
            if gap > 0:
                out.append(f"S\t{gap:g}")
            prev_mb = k.mb
        emit(k, out, styles)
    if flow_kids and prev_mb:
        out.append(f"S\t{prev_mb:g}")
    out.append("E")


def main():
    src, dst = sys.argv[1], sys.argv[2]
    p = Parser()
    with open(src, encoding="utf-8") as f:
        p.feed(f.read())
    body = None
    stack = [p.root]
    while stack:
        n = stack.pop()
        if n.tag == "body":
            body = n
            break
        stack.extend(c for c in reversed(n.children) if isinstance(c, N))
    root = Box()
    flow(body or p.root, Ctx(), root)
    root.children = sectionize(root.children)
    collapse(root)
    root.mt = root.mb = 0
    styles = {}
    out = []
    emit(root, out, styles)
    head = []
    for st, sid in sorted(styles.items(), key=lambda kv: kv[1]):
        flags = ("b" if st.bold else "") + ("i" if st.italic else "") + ("m" if st.mono else "")
        head.append(f"Y\t{sid}\t{st.size:g}\t{st.lh:g}\t{st.color:08x}\t{st.bg:08x}\t{st.ul:08x}\t{flags or '-'}")
    with open(dst, "w", encoding="utf-8") as f:
        f.write("\n".join(head + out))
        f.write("\n")


if __name__ == "__main__":
    main()
