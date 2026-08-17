ExUnit.start()

defmodule Chinelo.Case do
  @moduledoc """
  Helpers for exercising the DSL without a terminal.
  """

  alias Chinelo.{DSL, Render, State, Tree}

  @doc """
  Compiles a quoted Chinelo block into a runnable widget tree.

  This is what `Chinelo.app/2` does to your block, minus the running, so tests
  can look at the tree the macro actually produces rather than a hand-written
  approximation of it.
  """
  defmacro build(do: block) do
    tree = DSL.build(block)

    quote do
      import Chinelo.Actions, only: [alert: 1, value: 1], warn: false
      unquote(tree)
    end
  end

  @doc "Renders a prepared tree to plain text lines."
  def draw(tree, state \\ %State{}) do
    {tree, _widgets} = Tree.prepare(tree)
    tree |> Render.screen(state) |> Render.to_strings()
  end

  @doc "Renders an already-prepared tree, for tests that need the widget map."
  def draw_prepared(tree, state), do: tree |> Render.screen(state) |> Render.to_strings()
end
