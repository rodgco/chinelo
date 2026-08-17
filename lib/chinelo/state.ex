defmodule Chinelo.State do
  @moduledoc """
  What the widgets currently say, and which one has focus.

  This lives in the process dictionary, which is normally the wrong answer, but
  here it is the right one: Chinelo runs in exactly one process, and `value/1`
  is called from inside a button block that is running inline in that same
  process. Threading a state variable into a closure the user wrote is not
  possible, and an extra process for a single-threaded program would be
  ceremony for its own sake.

  Nothing outside the running program can see this, and a Chinelo program that
  has ended leaves nothing behind.
  """

  @key :chinelo_state

  defstruct focus: nil, fields: %{}

  @type t :: %__MODULE__{focus: nil | non_neg_integer(), fields: %{term() => String.t()}}

  @doc "Reads the current state, or a blank one if no program is running."
  def get, do: Process.get(@key, %__MODULE__{})

  @doc "Replaces the current state."
  def put(%__MODULE__{} = state), do: Process.put(@key, state)

  @doc "Clears the state. Called when a program ends."
  def clear, do: Process.delete(@key)

  @doc "Reads what a named widget currently says."
  def value(name), do: Map.get(get().fields, name, "")

  @doc "Sets what a named widget says."
  def put_value(%__MODULE__{} = state, name, text) do
    %{state | fields: Map.put(state.fields, name, text)}
  end
end
