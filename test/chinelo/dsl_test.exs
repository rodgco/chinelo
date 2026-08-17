defmodule Chinelo.DSLTest do
  use ExUnit.Case, async: true
  import Chinelo.Case

  alias Chinelo.DSL

  describe "shapes" do
    test "para and title carry their text and options" do
      tree =
        build do
          para "hello"
          title "big", width: 40
        end

      assert [{:para, "hello", []}, {:title, "big", [width: 40]}] = tree
    end

    test "stack nests, and nests again" do
      tree =
        build do
          stack margin: 1 do
            para "outer"

            flow do
              para "inner"
            end
          end
        end

      assert [{:stack, [margin: 1], [{:para, "outer", []}, {:flow, [], [{:para, "inner", []}]}]}] =
               tree
    end

    test "edit_line may be anonymous or named" do
      tree =
        build do
          edit_line
          edit_line :name
          edit_line :sized, width: 10
        end

      assert [
               {:edit_line, nil, []},
               {:edit_line, :name, []},
               {:edit_line, :sized, [width: 10]}
             ] = tree
    end
  end

  describe "arguments are expressions" do
    test "para renders a variable from the surrounding scope" do
      greeting = "from outside"

      tree =
        build do
          para greeting
        end

      assert [{:para, "from outside", []}] = tree
    end
  end

  describe "button blocks" do
    test "become closures that are not run at build time" do
      tree =
        build do
          button "Yes" do
            send(self(), :ran)
          end
        end

      assert [{:button, "Yes", [], fun}] = tree
      refute_received :ran

      fun.()
      assert_received :ran
    end

    test "close over the surrounding scope" do
      captured = "bacon"

      tree =
        build do
          button "Yes" do
            send(self(), {:got, captured})
          end
        end

      [{:button, _, _, fun}] = tree
      fun.()

      assert_received {:got, "bacon"}
    end
  end

  describe "errors" do
    test "an invented verb names the vocabulary" do
      assert_raise CompileError, ~r/`marquee` is not a Chinelo verb/, fn ->
        DSL.build(quote do: marquee("hi"))
      end
    end

    test "the error points at alert and value for stray Elixir" do
      assert_raise CompileError, ~r/alert.*value.*button block/s, fn ->
        DSL.build(quote do: alert("boom"))
      end
    end

    test "a bare literal is rejected rather than silently dropped" do
      assert_raise CompileError, ~r/expected a Chinelo verb/, fn ->
        DSL.build(quote do: 42)
      end
    end

    test "an operator is reported as the verb it looks like" do
      assert_raise CompileError, ~r/`\+` is not a Chinelo verb/, fn ->
        DSL.build(quote do: 1 + 1)
      end
    end

    test "button without a block is a compile error" do
      assert_raise CompileError, ~r/label and a do block/, fn ->
        DSL.build(quote do: button("Yes"))
      end
    end
  end
end
