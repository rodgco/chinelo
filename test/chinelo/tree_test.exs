defmodule Chinelo.TreeTest do
  use ExUnit.Case, async: true

  alias Chinelo.Tree

  describe "prepare" do
    test "numbers focusable widgets in reading order, across nesting" do
      tree = [
        {:stack, [],
         [
           {:button, "first", [], fn -> :a end},
           {:flow, [], [{:edit_line, :field, []}, {:button, "third", [], fn -> :c end}]}
         ]}
      ]

      {tree, widgets} = Tree.prepare(tree)

      assert [{:stack, [], [{:button, "first", [], 0}, {:flow, [], [edit, button]}]}] = tree
      assert {:edit_line, :field, [], 1} = edit
      assert {:button, "third", [], 2} = button

      assert {:button, _} = widgets[0]
      assert {:edit_line, :field} = widgets[1]
      assert {:button, _} = widgets[2]
    end

    test "lifts handlers out of the tree entirely" do
      tree = [{:button, "go", [], fn -> :ran end}]
      {tree, widgets} = Tree.prepare(tree)

      refute tree |> :erlang.term_to_binary() |> is_nil()
      assert [{:button, "go", [], 0}] = tree
      assert {:button, fun} = widgets[0]
      assert fun.() == :ran
    end

    test "gives an anonymous edit_line a name of its own" do
      {tree, widgets} = Tree.prepare([{:edit_line, nil, []}])

      assert [{:edit_line, {:auto, 0}, [], 0}] = tree
      assert {:edit_line, {:auto, 0}} = widgets[0]
    end

    test "leaves non-focusable widgets alone" do
      {tree, widgets} = Tree.prepare([{:para, "hi", []}, {:title, "yo", []}])

      assert [{:para, "hi", []}, {:title, "yo", []}] = tree
      assert widgets == %{}
    end
  end

  describe "focus" do
    setup do
      {_tree, widgets} =
        Tree.prepare([
          {:button, "a", [], fn -> :a end},
          {:button, "b", [], fn -> :b end},
          {:button, "c", [], fn -> :c end}
        ])

      %{widgets: widgets}
    end

    test "starts on the first widget", %{widgets: widgets} do
      assert Tree.first_focus(widgets) == 0
    end

    test "wraps forward off the end", %{widgets: widgets} do
      assert Tree.move_focus(widgets, 2, 1) == 0
    end

    test "wraps backward off the start", %{widgets: widgets} do
      assert Tree.move_focus(widgets, 0, -1) == 2
    end

    test "a program with nothing focusable has no focus" do
      {_tree, widgets} = Tree.prepare([{:para, "just text", []}])

      assert Tree.first_focus(widgets) == nil
      assert Tree.move_focus(widgets, nil, 1) == nil
    end
  end
end
