# Chinelo

**GUIs you can slip on.**

Chinelo is a tiny GUI toolkit for Elixir that draws in your terminal. It has no
dependencies — not one — and it needs nothing installed that you do not already
have, because a terminal that understands escape codes is the one piece of
graphical equipment every developer already owns.

It is a chinelo in the tradition of [_why's Shoes](https://github.com/shoes/shoes):
what a flip-flop is to a boot.

```elixir
Chinelo.app title: "hello" do
  stack margin: 1 do
    para "Chunky bacon?"

    button "Yes" do
      alert "CHUNKY BACON!"
    end
  end
end
```

That's the whole program. There is no build step, no asset pipeline, no browser,
no `npm`, and no config file. You run it and it takes over the screen.

## Why this exists

In 2003, _why the lucky stiff wrote an essay called *The Little Coder's Predicament*.
The argument was roughly this: a kid in 1984 could switch on a computer and make it
do something within about ten seconds, and somewhere along the way we took that away
and replaced it with a toolchain.

Elixir has this problem badly. It is a beautiful language that is very hard to point
at a screen. Your options are a browser, a game engine, or hand-to-hand combat with
`:wx`.

Chinelo is the fourth option. It is deliberately small and it will stay that way.

### Why not `:wx`

`:wx` is the obvious answer and it was the first thing tried. It is the only way to
make a real window from stock Erlang, and on paper it costs nothing, because it ships
with OTP.

It does not ship with every OTP. `asdf` and `mise` build Erlang from source, and that
build quietly omits `wx` unless the wxWidgets development headers happened to be
installed first. Homebrew and the Linux distributions get it right; the version
managers that most Elixir developers actually use do not. The failure arrives as
`{:load_driver, 'No driver found'}`, which is not a sentence anyone should have to
read on the way to their first window.

A toolkit whose pitch is *nothing between you and the screen* cannot open with
"first, rebuild your Erlang". The terminal is always there and always works.

## Install

Requires Elixir 1.15+. That is the entire list.

```elixir
def deps do
  [{:chinelo, "~> 0.1"}]
end
```

## The whole vocabulary

Chinelo has two layout verbs and a handful of things to put inside them. This is not a
starting point — it is the intended final size.

### Layout

| Verb | What it does |
| --- | --- |
| `stack` | Piles its contents downward |
| `flow` | Lines its contents up left to right |

Both take `margin:`, `width:`, and `height:`, all measured in character cells. A
`margin: 1` is one blank column each side and one blank row above and below.

### Widgets

| Verb | What it does |
| --- | --- |
| `para "text"` | A line of text |
| `title "text"` | A bolder line of text |
| `button "label" do ... end` | A button. The block runs when it is pressed |
| `edit_line` | A one-line text box |
| `alert "text"` | A message that waits for Enter |

### Keys

| Key | What it does |
| --- | --- |
| `Tab` / `↓` | Move to the next button or text box |
| `Shift-Tab` / `↑` | Move to the previous one |
| `Enter` / `Space` | Press the focused button |
| `Backspace` | Delete a character in the focused text box |
| `Ctrl-C` | Leave |

### Reading things back

`edit_line` and friends can be named, and named widgets can be asked what they
currently say:

```elixir
Chinelo.app do
  stack margin: 1 do
    edit_line :name
    button "greet" do
      alert "hello, " <> value(:name)
    end
  end
end
```

## How it works

`Chinelo.app/2` is a macro that walks your block and builds a widget tree, so
`stack do ... end` is a real nested scope and not a callback pyramid. Your button
blocks are left as ordinary Elixir and become closures, which is why they can see
the variables around them.

Drawing is a pure function. A tree plus the current state produces a list of styled
lines, with no terminal involved — so the layout engine is tested by comparing
strings rather than by squinting at a screen. Escape codes are added at the very
last moment, by the one module that talks to the outside world, because a string
carrying its own colour is a string that lies about how wide it is.

The whole program runs in one process: the one that called `Chinelo.app/2`. Draw,
wait for a key, do something about it, draw again. Your button blocks run inline in
that loop, which is what lets `value(:name)` work with no plumbing. The trade is
that a handler which takes a second is a second in which nothing redraws — for the
size of program this is for, that is a better deal than a handler running somewhere
your variables are not.

## Status

Early. Written for Why Day 2026, in two evenings, which should tell you roughly what
to expect. It draws screens and the screens work.

The text box appends and backspaces; there is no cursor to move around inside it
yet. The terminal is measured once at startup, so resizing mid-program is not
picked up. Anything drawn past the edge of the screen is cut off rather than
wrapped.

Things it does not do and may never do: menus, tabs, canvas drawing, animation,
tables, theming, layout constraints of any kind beyond stack and flow, mouse
support.

Things it might do: `list_box`, `check`, and an `every` timer verb.

## Contributing

Bug reports and small patches welcome. Feature requests will be weighed against the
size of the vocabulary table above — if it makes that table longer, the answer is
probably no, and that's not a judgement on the idea.

```
mix test
mix run examples/greet.exs
```

## Why Day

_why the lucky stiff deleted his entire body of work on 19 August 2009. The Ruby
community mirrored it within hours, and the date became an informal holiday for
shipping something odd and small and finished.

> when you don't create things, you become defined by your tastes rather than
> ability. your tastes only narrow & exclude people. so create.

## License

MIT.
