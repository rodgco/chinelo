defmodule Chinelo.RuntimeTest do
  use ExUnit.Case, async: true

  alias Chinelo.{Runtime, State, Tree}

  # State lives in the process dictionary and each test gets its own process,
  # so these run in parallel without stepping on each other.
  setup do
    on_exit(&State.clear/0)
    :ok
  end

  defp start(tree) do
    {_tree, widgets} = Tree.prepare(tree)
    State.put(%State{focus: Tree.first_focus(widgets)})
    widgets
  end

  describe "typing" do
    setup do
      %{widgets: start([{:edit_line, :who, []}])}
    end

    test "printable keys land in the focused field", %{widgets: widgets} do
      for c <- ["b", "o", "b"], do: Runtime.handle_key({:char, c}, widgets)

      assert State.value(:who) == "bob"
    end

    test "space is text in a field, not an activation", %{widgets: widgets} do
      Runtime.handle_key({:char, "a"}, widgets)
      Runtime.handle_key({:char, " "}, widgets)
      Runtime.handle_key({:char, "b"}, widgets)

      assert State.value(:who) == "a b"
    end

    test "backspace removes the last character", %{widgets: widgets} do
      for c <- ["h", "i"], do: Runtime.handle_key({:char, c}, widgets)
      Runtime.handle_key(:backspace, widgets)

      assert State.value(:who) == "h"
    end

    test "backspace on an empty field does nothing", %{widgets: widgets} do
      Runtime.handle_key(:backspace, widgets)

      assert State.value(:who) == ""
    end
  end

  describe "focus" do
    setup do
      widgets =
        start([
          {:button, "a", [], fn -> :a end},
          {:edit_line, :field, []},
          {:button, "b", [], fn -> :b end}
        ])

      %{widgets: widgets}
    end

    test "tab moves forward and wraps", %{widgets: widgets} do
      Runtime.handle_key(:tab, widgets)
      assert State.get().focus == 1

      Runtime.handle_key(:tab, widgets)
      Runtime.handle_key(:tab, widgets)
      assert State.get().focus == 0
    end

    test "shift-tab moves backward", %{widgets: widgets} do
      Runtime.handle_key(:shift_tab, widgets)

      assert State.get().focus == 2
    end

    test "typing only reaches the field that has focus", %{widgets: widgets} do
      Runtime.handle_key({:char, "x"}, widgets)
      assert State.value(:field) == ""

      Runtime.handle_key(:tab, widgets)
      Runtime.handle_key({:char, "x"}, widgets)
      assert State.value(:field) == "x"
    end
  end

  describe "buttons" do
    setup do
      me = self()
      %{widgets: start([{:button, "go", [], fn -> send(me, :clicked) end}])}
    end

    test "enter runs the handler", %{widgets: widgets} do
      Runtime.handle_key(:enter, widgets)

      assert_received :clicked
    end

    test "space runs the handler too", %{widgets: widgets} do
      Runtime.handle_key({:char, " "}, widgets)

      assert_received :clicked
    end

    test "backspace does nothing to a button", %{widgets: widgets} do
      Runtime.handle_key(:backspace, widgets)

      refute_received :clicked
    end
  end

  test "a program with nothing focusable ignores every key" do
    widgets = start([{:para, "just text", []}])

    for key <- [:enter, :tab, :backspace, {:char, "x"}] do
      Runtime.handle_key(key, widgets)
    end

    assert State.get().focus == nil
  end

  test "value/1 sees what has been typed, which is the point of naming a widget" do
    widgets = start([{:edit_line, :name, []}])
    for c <- ["a", "b"], do: Runtime.handle_key({:char, c}, widgets)

    assert Chinelo.Actions.value(:name) == "ab"
  end

  test "value/1 of an unknown name is blank rather than an error" do
    start([{:para, "x", []}])

    assert Chinelo.Actions.value(:nope) == ""
  end
end
