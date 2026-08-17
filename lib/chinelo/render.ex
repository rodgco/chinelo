defmodule Chinelo.Render do
  @moduledoc """
  Turns a widget tree into styled lines. Pure — no terminal, no state, no IO.

  Everything here is a function of `(tree, state)`, so the whole layout engine
  can be tested by comparing strings, and a rendering bug can be reproduced
  without a terminal attached.

  ## Why spans and not strings

  A line is a list of `{style, text}` spans rather than a string with escape
  codes baked in. Escape codes have length but occupy no columns, so a string
  carrying its own colour is a string that lies about its width, and every
  padding calculation downstream is then wrong. Keeping style beside the text
  instead of inside it means `width/1` is just the sum of the text lengths.
  `Chinelo.Terminal` turns spans into escape codes at the last moment.

  Styles are named after intent (`:focused`, `:field`) rather than appearance,
  so the terminal module decides what they look like.
  """

  alias Chinelo.State

  defmodule Block do
    @moduledoc """
    A rectangle of rendered output: `lines` is a list of lines, each a list of
    `{style, text}` spans, and every line is exactly `width` columns wide.
    """
    defstruct lines: [], width: 0
  end

  @gutter 1
  @default_field_width 20

  @doc """
  Renders a prepared tree into a `Block`.
  """
  def screen(tree, %State{} = state) do
    tree
    |> Enum.map(&block(&1, state))
    |> vstack()
  end

  @doc """
  Trims a block to fit a terminal of `{columns, rows}`.

  A program that draws more lines than the terminal has scrolls, and once the
  screen has scrolled the cursor-home-and-redraw trick stops landing where it
  should — so the surplus is cut here rather than sent and regretted. Content is
  clipped, never wrapped: a wrapped line would push everything below it down and
  corrupt the layout for the rest of the screen.
  """
  def clip(%Block{} = block, {columns, rows}) do
    lines =
      block.lines
      |> Enum.take(rows)
      |> Enum.map(&clip_line(&1, columns))

    %Block{lines: lines, width: min(block.width, columns)}
  end

  defp clip_line(_spans, columns) when columns <= 0, do: []
  defp clip_line([], _columns), do: []

  defp clip_line([{style, text} | rest], columns) do
    case String.length(text) do
      length when length <= columns ->
        [{style, text} | clip_line(rest, columns - length)]

      _ ->
        [{style, String.slice(text, 0, columns)}]
    end
  end

  @doc "The plain text of a block, one string per line. Used by tests."
  def to_strings(%Block{lines: lines}) do
    Enum.map(lines, fn line ->
      line |> Enum.map_join("", fn {_style, text} -> text end) |> String.trim_trailing()
    end)
  end

  # -- nodes ---------------------------------------------------------------

  defp block({:stack, opts, children}, state) do
    children
    |> Enum.map(&block(&1, state))
    |> vstack()
    |> margin(opts)
    |> at_least(opts)
  end

  defp block({:flow, opts, children}, state) do
    children
    |> Enum.map(&block(&1, state))
    |> hstack()
    |> margin(opts)
    |> at_least(opts)
  end

  defp block({:para, text, opts}, _state) do
    [{:plain, printable(text)}] |> one_line() |> at_least(opts)
  end

  defp block({:title, text, opts}, _state) do
    [{:title, printable(text)}] |> one_line() |> at_least(opts)
  end

  defp block({:button, label, opts, id}, state) do
    style = if state.focus == id, do: :focused, else: :button

    [{style, "[ " <> printable(label) <> " ]"}]
    |> one_line()
    |> at_least(opts)
  end

  defp block({:edit_line, name, opts, id}, state) do
    width = Keyword.get(opts, :width, @default_field_width)
    text = Map.get(state.fields, name, "")

    # The cursor sits after the last character, so a full field still shows one
    # cell of cursor rather than silently having nowhere to put it.
    shown = String.slice(text, max(0, String.length(text) - width + 1), width - 1)
    filler = String.duplicate(" ", max(0, width - String.length(shown) - 1))

    spans =
      if state.focus == id do
        [{:field, shown}, {:cursor, " "}, {:field, filler}]
      else
        [{:field, shown <> " " <> filler}]
      end

    spans |> one_line() |> at_least(Keyword.delete(opts, :width))
  end

  # -- combining -----------------------------------------------------------

  defp vstack([]), do: %Block{}

  defp vstack(blocks) do
    width = blocks |> Enum.map(& &1.width) |> Enum.max()
    lines = Enum.flat_map(blocks, fn b -> Enum.map(b.lines, &pad_to(&1, width)) end)
    %Block{lines: lines, width: width}
  end

  defp hstack([]), do: %Block{}

  defp hstack(blocks) do
    height = blocks |> Enum.map(&length(&1.lines)) |> Enum.max()

    columns =
      Enum.map(blocks, fn b ->
        lines = Enum.map(b.lines, &pad_to(&1, b.width))
        lines ++ List.duplicate(blank(b.width), height - length(lines))
      end)

    lines =
      case height do
        0 ->
          []

        _ ->
          Enum.map(0..(height - 1), fn row ->
            columns
            |> Enum.map(&Enum.at(&1, row))
            |> Enum.intersperse([{:plain, String.duplicate(" ", @gutter)}])
            |> Enum.concat()
          end)
      end

    width = blocks |> Enum.map(& &1.width) |> Enum.sum()
    %Block{lines: lines, width: width + @gutter * (length(blocks) - 1)}
  end

  # -- box model -----------------------------------------------------------

  defp margin(block, opts) do
    case Keyword.get(opts, :margin, 0) do
      0 ->
        block

      m ->
        side = {:plain, String.duplicate(" ", m)}
        lines = Enum.map(block.lines, fn line -> [side] ++ line ++ [side] end)
        width = block.width + 2 * m
        blanks = List.duplicate(blank(width), m)
        %Block{lines: blanks ++ lines ++ blanks, width: width}
    end
  end

  defp at_least(block, opts) do
    width = max(block.width, Keyword.get(opts, :width, 0))
    height = max(length(block.lines), Keyword.get(opts, :height, 0))

    lines =
      block.lines
      |> Enum.map(&pad_to(&1, width))
      |> Kernel.++(List.duplicate(blank(width), height - length(block.lines)))

    %Block{lines: lines, width: width}
  end

  # -- lines ---------------------------------------------------------------

  defp one_line(spans), do: %Block{lines: [spans], width: width(spans)}

  defp blank(width), do: [{:plain, String.duplicate(" ", width)}]

  defp width(spans), do: Enum.reduce(spans, 0, fn {_, t}, acc -> acc + String.length(t) end)

  defp pad_to(spans, width) do
    case width - width(spans) do
      short when short > 0 -> spans ++ [{:plain, String.duplicate(" ", short)}]
      _ -> spans
    end
  end

  # `para 42` should show 42 rather than raising, but a term with no text
  # representation is better inspected than crashed on.
  defp printable(value) when is_binary(value), do: value

  defp printable(value) do
    if String.Chars.impl_for(value), do: to_string(value), else: inspect(value)
  end
end
