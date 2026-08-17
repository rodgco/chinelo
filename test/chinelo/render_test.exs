defmodule Chinelo.RenderTest do
  use ExUnit.Case, async: true
  import Chinelo.Case

  alias Chinelo.State

  describe "stack" do
    test "piles its contents downward" do
      assert draw([{:stack, [], [{:para, "one", []}, {:para, "two", []}]}]) == ["one", "two"]
    end

    test "pads every line to the width of the widest" do
      # Trailing space is trimmed by draw/2, so measure the raw block instead.
      tree = [{:stack, [], [{:para, "x", []}, {:para, "wide", []}]}]
      {tree, _} = Chinelo.Tree.prepare(tree)
      block = Chinelo.Render.screen(tree, %State{})

      assert block.width == 4
      assert Enum.all?(block.lines, &(line_width(&1) == 4))
    end
  end

  describe "flow" do
    test "lines its contents up left to right" do
      assert draw([{:flow, [], [{:para, "a", []}, {:para, "b", []}]}]) == ["a b"]
    end

    test "pads short columns so taller neighbours keep their shape" do
      tall = {:stack, [], [{:para, "1", []}, {:para, "2", []}]}
      short = {:para, "x", []}

      assert draw([{:flow, [], [tall, short]}]) == ["1 x", "2"]
    end
  end

  describe "margin" do
    test "puts blank space on all four sides" do
      assert draw([{:stack, [margin: 1], [{:para, "hi", []}]}]) == ["", " hi", ""]
    end

    test "compounds with nesting" do
      inner = {:stack, [margin: 1], [{:para, "x", []}]}
      assert draw([{:stack, [margin: 1], [inner]}]) == ["", "", "  x", "", ""]
    end
  end

  describe "width and height" do
    test "height pads with blank lines" do
      assert draw([{:stack, [height: 3], [{:para, "x", []}]}]) == ["x", "", ""]
    end

    test "width never truncates content that is already wider" do
      tree = [{:para, "much longer than asked for", [width: 3]}]
      assert draw(tree) == ["much longer than asked for"]
    end
  end

  describe "button" do
    test "is bracketed so it looks pressable" do
      assert draw([{:button, "Yes", [], nil}]) == ["[ Yes ]"]
    end

    test "renders focused and unfocused with the same text but different styles" do
      tree = [{:button, "Yes", [], 0}]
      {tree, _} = Chinelo.Tree.prepare(tree)

      focused = styles_in(tree, %State{focus: 0})
      blurred = styles_in(tree, %State{focus: nil})

      assert :focused in focused
      refute :focused in blurred
      assert draw_prepared(tree, %State{focus: 0}) == draw_prepared(tree, %State{focus: nil})
    end
  end

  describe "edit_line" do
    test "shows what has been typed into it" do
      tree = [{:edit_line, :who, [], 0}]
      assert draw_prepared(tree, %State{fields: %{who: "bob"}}) == ["bob"]
    end

    test "is its full width even when empty" do
      tree = [{:edit_line, :who, [width: 8], 0}]
      {tree, _} = Chinelo.Tree.prepare(tree)
      block = Chinelo.Render.screen(tree, %State{})

      assert block.width == 8
    end

    test "scrolls to keep the end of a long value visible" do
      tree = [{:edit_line, :who, [width: 5], 0}]

      assert draw_prepared(tree, %State{fields: %{who: "abcdefgh"}}) == ["efgh"]
    end
  end

  describe "text conversion" do
    test "a number is shown rather than crashed on" do
      assert draw([{:para, 42, []}]) == ["42"]
    end

    test "a term with no text form is inspected" do
      assert draw([{:para, {:a, 1}, []}]) == ["{:a, 1}"]
    end
  end

  test "the README program renders" do
    tree =
      build do
        stack margin: 1 do
          para "Chunky bacon?"

          button "Yes" do
            alert "CHUNKY BACON!"
          end
        end
      end

    assert draw(tree) == ["", " Chunky bacon?", " [ Yes ]", ""]
  end

  describe "clip" do
    setup do
      tree = [{:stack, [], [{:para, "one two three", []}, {:para, "second", []}]}]
      {tree, _} = Chinelo.Tree.prepare(tree)
      %{block: Chinelo.Render.screen(tree, %State{})}
    end

    test "drops lines past the bottom of the terminal", %{block: block} do
      clipped = Chinelo.Render.clip(block, {80, 1})

      assert Chinelo.Render.to_strings(clipped) == ["one two three"]
    end

    test "cuts lines at the right edge rather than wrapping them", %{block: block} do
      clipped = Chinelo.Render.clip(block, {7, 2})

      assert Chinelo.Render.to_strings(clipped) == ["one two", "second"]
      assert clipped.width == 7
    end

    test "leaves a block that already fits alone", %{block: block} do
      assert Chinelo.Render.clip(block, {80, 24}) == block
    end

    test "cuts across a span boundary without losing the earlier spans" do
      block = %Chinelo.Render.Block{
        lines: [[{:plain, "abc"}, {:focused, "defgh"}]],
        width: 8
      }

      assert [[{:plain, "abc"}, {:focused, "de"}]] = Chinelo.Render.clip(block, {5, 1}).lines
    end

    test "a terminal with no room produces no output" do
      block = %Chinelo.Render.Block{lines: [[{:plain, "x"}]], width: 1}

      assert Chinelo.Render.clip(block, {0, 1}).lines == [[]]
      assert Chinelo.Render.clip(block, {10, 0}).lines == []
    end
  end

  defp line_width(line) do
    Enum.reduce(line, 0, fn {_style, text}, acc -> acc + String.length(text) end)
  end

  defp styles_in(tree, state) do
    tree
    |> Chinelo.Render.screen(state)
    |> Map.fetch!(:lines)
    |> List.flatten()
    |> Enum.map(fn {style, _} -> style end)
  end
end
