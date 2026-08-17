defmodule Chinelo.Tree do
  @moduledoc """
  Prepares the tree built by `Chinelo.DSL` for running.

  Two things happen here, both once at startup:

    * every focusable widget (`button`, `edit_line`) is given a sequential
      integer id, in the order it appears on screen, so that Tab moves focus
      the way reading order says it should; and
    * button closures are lifted out of the tree into a lookup map, so the
      tree that reaches the renderer is plain data with no funs in it.

  The second point is what lets the renderer be a pure function that tests can
  compare against expected output.
  """

  @doc """
  Returns `{tree, widgets}`.

  `widgets` maps a focus id to `{:button, fun}` or `{:edit_line, name}`.
  """
  def prepare(tree) do
    {tree, {widgets, _next}} = walk_all(tree, {%{}, 0})
    {tree, widgets}
  end

  @doc "The focus id that should be focused first, or `nil` if nothing is focusable."
  def first_focus(widgets) when map_size(widgets) == 0, do: nil
  def first_focus(widgets), do: widgets |> Map.keys() |> Enum.min()

  @doc "Moves focus by `step`, wrapping around. Returns `nil` if nothing is focusable."
  def move_focus(widgets, current, step) do
    case widgets |> Map.keys() |> Enum.sort() do
      [] -> nil
      ids -> Enum.at(ids, rem(index_of(ids, current) + step + length(ids), length(ids)))
    end
  end

  defp index_of(ids, current) do
    Enum.find_index(ids, &(&1 == current)) || 0
  end

  defp walk_all(nodes, acc) do
    Enum.map_reduce(nodes, acc, &walk/2)
  end

  defp walk({container, opts, children}, acc) when container in [:stack, :flow] do
    {children, acc} = walk_all(children, acc)
    {{container, opts, children}, acc}
  end

  defp walk({:button, label, opts, fun}, {widgets, id}) do
    {{:button, label, opts, id}, {Map.put(widgets, id, {:button, fun}), id + 1}}
  end

  defp walk({:edit_line, name, opts}, {widgets, id}) do
    name = name || {:auto, id}
    {{:edit_line, name, opts, id}, {Map.put(widgets, id, {:edit_line, name}), id + 1}}
  end

  defp walk(leaf, acc), do: {leaf, acc}
end
