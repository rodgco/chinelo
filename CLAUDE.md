# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```
mix test                          # all of it, no terminal needed
mix test test/chinelo/render_test.exs
mix test test/chinelo/render_test.exs:42
mix run examples/greet.exs        # needs a real terminal; takes over the screen
```

There is no lint step and no dependencies to fetch.

## Design constraints

These come from the README and are the whole point of the project. They are much
stricter than normal Elixir library defaults, so check a change against them before
writing it.

**Zero dependencies, permanently.** The `deps` list stays empty and `extra_applications`
stays empty. The drawing surface is ANSI escape codes and `stty`, both of which are
already on every machine. Reaching for a hex package is the wrong answer even when it is
the convenient one.

**The vocabulary is capped, not seeded.** `stack`, `flow`, `para`, `title`, `button`,
`edit_line`, `alert`, plus `value/1`, is the intended *final* API surface. A new verb makes
the README's vocabulary table longer, which is the explicit test for rejecting a feature.
`list_box`, `check`, and an `every` timer verb are the only candidates. Menus, tabs, canvas
drawing, animation, tables, theming, mouse support, and any layout system beyond stack/flow
are ruled out.

**Terminal, not a window.** `:wx` was tried and abandoned — see the README's "Why not `:wx`"
section. The short version: asdf/mise build Erlang without wx, which is how most Elixir
developers install it, and a first-run failure of `{:load_driver, 'No driver found'}` defeats
the premise. Do not reintroduce a wx backend.

## Architecture

The pipeline is: your block → AST walk → tree → prepared tree → styled lines → escape codes.

| Module | Job |
| --- | --- |
| `Chinelo` | The `app/2` macro. Imports `alert/1` and `value/1` into the block. |
| `Chinelo.DSL` | Compile-time AST walk. Verbs become tuples; button bodies become closures. |
| `Chinelo.Tree` | Numbers focusable widgets, lifts handler closures out into a map. |
| `Chinelo.Render` | Pure. Tree + state → `%Block{}` of styled lines. No IO. |
| `Chinelo.Terminal` | The only module that touches the outside world. |
| `Chinelo.Runtime` | Draw, read a key, dispatch, repeat. |
| `Chinelo.State` | Field contents and focus, in the process dictionary. |
| `Chinelo.Actions` | `alert/1` and `value/1`. |

Four decisions are load-bearing:

**Rendering is pure, and lines are spans not strings.** A line is a list of `{style, text}`
pairs; escape codes are applied only in `Chinelo.Terminal`. Escape codes have length but
occupy no columns, so a string carrying its own colour breaks every padding calculation
downstream. This is also what makes the layout engine testable with no terminal — which
matters, because CI and most sandboxes have no controlling terminal at all.

**No funs reach the renderer.** `Chinelo.Tree.prepare/1` replaces each button closure with
an integer id and returns a separate `widgets` map. Keep the tree plain data.

**One process, handlers inline.** Button blocks run in the loop that called `Chinelo.app/2`.
That is what makes `value/1` work without plumbing, and it is why state lives in the process
dictionary rather than in an Agent — a closure the user wrote cannot be handed a state
variable. A slow handler blocks redraw; that trade is documented in the README and is
deliberate.

**Raw mode is a global change that must be undone.** `Chinelo.Terminal.open/0` and `close/0`
are balanced in an `after` block in `Chinelo.Runtime.run/2`. A crash that skips `close/0`
leaves the user's shell with no echo. `stty` is pointed at `/dev/tty` explicitly because
`:os.cmd/1` does not pass standard input to the shell it spawns.

## Testing

The whole suite runs without a controlling terminal, which matters because CI and most
sandboxes do not have one. Even `Chinelo.Terminal` is covered: `ExUnit.CaptureIO.capture_io/2`
supplies a fake stdin, so key decoding and drawing are tested directly. The exceptions are
`open/0` and `close/0`, which are left untested on purpose — they run `stty` against the real
controlling terminal, and a test that leaves the developer's shell without echo is worse than
an untested one.

`test/test_helper.exs`
defines `Chinelo.Case` with a `build/1` macro that compiles a quoted block exactly as
`Chinelo.app/2` does, and `draw/2` which renders to plain strings.

`Chinelo.Runtime.handle_key/2` is public specifically so interaction rules can be tested
directly. Every file in `examples/` is compiled and rendered by `examples_test.exs`.

Note that `:io.columns/0` returns `{:error, :enotsup}` when a script runs under `-noshell`,
which is why `Chinelo.Terminal.size/0` falls back through `stty size`, then `$COLUMNS`, then
80x24.
