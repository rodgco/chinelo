defmodule Chinelo do
  @moduledoc """
  GUIs you can slip on.

      Chinelo.app title: "hello" do
        stack margin: 1 do
          para "Chunky bacon?"

          button "Yes" do
            alert "CHUNKY BACON!"
          end
        end
      end

  That is a whole program. Run it with `elixir hello.exs` and it takes over the
  terminal until you press Ctrl-C.

  The vocabulary is `stack`, `flow`, `para`, `title`, `button` and `edit_line`,
  plus `alert/1` and `value/1` inside a button block. That list is the intended
  final size, not a starting point.
  """

  @doc """
  Builds a Chinelo program and runs it.

  Blocks until the user quits with Ctrl-C. Options:

    * `:title` — sets the terminal window title.

  Everything inside the block is a Chinelo verb; ordinary Elixir belongs inside
  a `button` block, where it closes over the surrounding scope as usual.
  """
  defmacro app(opts \\ [], do: block) do
    tree = Chinelo.DSL.build(block)

    quote do
      Chinelo.Runtime.run(
        (
          import Chinelo.Actions, only: [alert: 1, value: 1], warn: false
          unquote(tree)
        ),
        unquote(opts)
      )
    end
  end
end
