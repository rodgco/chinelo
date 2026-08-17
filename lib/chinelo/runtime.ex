defmodule Chinelo.Runtime do
  @moduledoc """
  Draw, wait for a key, do something about it, draw again.

  Chinelo runs in one process: the one that called `Chinelo.app/2`. Button
  blocks run inline in that loop, which is what makes `value(:name)` work
  without any plumbing — the handler and the state are in the same place.

  The trade is that a handler which takes a second is a second in which nothing
  redraws. For the size of program Chinelo is for, that is the right trade, and
  it is a far smaller surprise than a handler running somewhere the user's
  variables are not.
  """

  alias Chinelo.{Render, State, Terminal, Tree}

  @doc """
  Runs a prepared program. Blocks until the user quits.
  """
  def run(tree, opts \\ []) do
    {tree, widgets} = Tree.prepare(tree)
    State.put(%State{focus: Tree.first_focus(widgets)})
    Terminal.open(opts)

    try do
      loop(tree, widgets)
    after
      Terminal.close()
      State.clear()
    end
  end

  @doc """
  Shows a message and waits for Enter. Backs `alert/1`.
  """
  def alert(text) do
    box = message_box(text)

    Terminal.draw(box)
    wait_for_dismiss()
  end

  defp wait_for_dismiss do
    case Terminal.read_key() do
      :enter -> :ok
      :quit -> throw(:chinelo_quit)
      _ -> wait_for_dismiss()
    end
  end

  defp loop(tree, widgets) do
    Terminal.draw(Render.screen(tree, State.get()))

    case Terminal.read_key() do
      :quit ->
        :ok

      key ->
        handle_key(key, widgets)
        loop(tree, widgets)
    end
  catch
    # An alert can be quit out of while it is up, which needs to unwind all the
    # way past whatever handler was running.
    :chinelo_quit -> :ok
  end

  @doc """
  Applies one keypress to the current state. Public so that the interaction
  rules can be tested without a terminal attached.
  """
  def handle_key(key, widgets) do
    state = State.get()

    case {key, focused(widgets, state)} do
      {:tab, _} -> focus(state, widgets, 1)
      {:down, _} -> focus(state, widgets, 1)
      {:shift_tab, _} -> focus(state, widgets, -1)
      {:up, _} -> focus(state, widgets, -1)
      {:left, _} -> focus(state, widgets, -1)
      {:right, _} -> focus(state, widgets, 1)
      {:enter, {:button, fun}} -> activate(fun)
      {{:char, " "}, {:button, fun}} -> activate(fun)
      {{:char, c}, {:edit_line, name}} -> type(state, name, c)
      {:backspace, {:edit_line, name}} -> backspace(state, name)
      _ -> :ok
    end
  end

  defp focused(_widgets, %State{focus: nil}), do: nil
  defp focused(widgets, %State{focus: id}), do: Map.get(widgets, id)

  defp focus(state, widgets, step) do
    State.put(%{state | focus: Tree.move_focus(widgets, state.focus, step)})
  end

  defp type(state, name, char) do
    State.put(State.put_value(state, name, State.value(name) <> char))
  end

  defp backspace(state, name) do
    State.put(State.put_value(state, name, String.slice(State.value(name), 0..-2//1)))
  end

  # A broken handler should say so and let the program carry on. Losing the
  # whole window because one button block had a typo in it is the kind of thing
  # this toolkit exists to avoid.
  defp activate(fun) do
    fun.()
  rescue
    error -> alert("That button raised:\n\n" <> Exception.message(error))
  end

  defp message_box(text) do
    paras =
      text
      |> to_string()
      |> String.split("\n")
      |> Enum.map(&{:para, &1, []})

    Render.screen(
      [{:stack, [margin: 1], paras ++ [{:para, "", []}, {:para, "( press Enter )", []}]}],
      %State{}
    )
  end
end
