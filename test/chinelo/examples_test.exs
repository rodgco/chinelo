defmodule Chinelo.ExamplesTest do
  @moduledoc """
  Every file in `examples/` is compiled and rendered here.

  The examples are the closest thing Chinelo has to documentation that can be
  wrong, so they are checked the same way the library is. This catches an
  example that uses a verb that no longer exists, or one that renders to
  nothing, without needing a terminal to run it in.
  """

  use ExUnit.Case, async: true

  alias Chinelo.{DSL, Render, State, Tree}

  @examples Path.wildcard("examples/*.exs")

  test "the examples directory is not empty" do
    assert @examples != [], "expected at least one example to check"
  end

  for path <- @examples do
    test "#{path} builds and renders something" do
      lines = unquote(path) |> File.read!() |> render_example()

      assert lines != []
      refute Enum.all?(lines, &(&1 == "")), "example rendered nothing but blank lines"
    end
  end

  defp render_example(source) do
    tree =
      source
      |> Code.string_to_quoted!()
      |> app_block!()
      |> DSL.build()
      |> evaluate()

    {tree, _widgets} = Tree.prepare(tree)

    tree
    |> Render.screen(%State{})
    |> Render.to_strings()
  end

  # The example is a `Chinelo.app` call; reach past it to the block it wraps.
  defp app_block!({{:., _, [{:__aliases__, _, [:Chinelo]}, :app]}, _, args}) do
    case List.last(args) do
      [{:do, block}] -> block
      _ -> flunk("Chinelo.app call had no do block")
    end
  end

  defp app_block!({:__block__, _, statements}) do
    statements |> List.last() |> app_block!()
  end

  defp app_block!(other) do
    flunk("expected an example to be a single Chinelo.app call, got: #{Macro.to_string(other)}")
  end

  defp evaluate(tree_ast) do
    {tree, _bindings} =
      Code.eval_quoted(
        quote do
          import Chinelo.Actions, only: [alert: 1, value: 1], warn: false
          unquote(tree_ast)
        end
      )

    tree
  end
end
