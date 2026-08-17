defmodule Chinelo.Actions do
  @moduledoc """
  The two verbs that are available inside a `button` block.

  These are ordinary functions rather than macros, and they are imported into
  the block by `Chinelo.app/2` rather than being globally available, so they
  only mean anything where they make sense.
  """

  @doc """
  Shows a message and waits for the user to press Enter.
  """
  def alert(text), do: Chinelo.Runtime.alert(text)

  @doc """
  Reads what a named widget currently says.

      edit_line :name
      button "greet" do
        alert "hello, " <> value(:name)
      end

  Returns `""` for a name that was never given to a widget, so a typo in a name
  shows up as an empty greeting rather than a crash.
  """
  def value(name), do: Chinelo.State.value(name)
end
