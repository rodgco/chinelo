defmodule Chinelo.DSL do
  @moduledoc """
  Turns a Chinelo block into a widget tree, at compile time.

  This is the "macro that walks your block" from the README. It runs over the
  quoted block given to `Chinelo.app/2` and rewrites each verb into a tuple, so
  that `stack do ... end` nests the way it looks like it nests.

  The walk is deliberately strict: anything that is not one of the verbs in the
  vocabulary table is a compile error rather than being passed through. The
  vocabulary is meant to be small and knowable, and a confusing error at the
  moment you invent a verb is friendlier than a window that silently lacks a
  widget.

  Two things are *not* rewritten:

    * the body of a `button`, which stays ordinary Elixir wrapped in a closure,
      so it closes over the surrounding scope like any other block; and
    * the arguments to any verb, which stay expressions and are evaluated at
      runtime — `para some_variable` works.

  ## Node shapes

      {:stack, opts, children}
      {:flow, opts, children}
      {:para, text, opts}
      {:title, text, opts}
      {:edit_line, name | nil, opts}
      {:button, label, opts, (-> any)}

  """

  @containers [:stack, :flow]

  @doc """
  Walks `block` and returns quoted code that builds the widget tree.
  """
  def build(block) do
    block
    |> statements()
    |> Enum.map(&widget/1)
  end

  defp statements({:__block__, _meta, stmts}), do: stmts
  defp statements(nil), do: []
  defp statements(stmt), do: [stmt]

  # stack do ... end / stack margin: 10 do ... end
  defp widget({container, _meta, args}) when container in @containers do
    {opts, block} = container_args!(container, args)
    children = build(block)
    quote do: {unquote(container), unquote(opts), unquote(children)}
  end

  # button "label" do ... end
  defp widget({:button, _meta, args}) do
    {label, opts, body} = button_args!(args)

    quote do
      {:button, unquote(label), unquote(opts), fn -> unquote(body) end}
    end
  end

  # para "text" / title "text", width: 200
  defp widget({verb, _meta, args}) when verb in [:para, :title] do
    {text, opts} = text_args!(verb, args)
    quote do: {unquote(verb), unquote(text), unquote(opts)}
  end

  # edit_line / edit_line :name / edit_line :name, width: 200
  defp widget({:edit_line, _meta, args}) do
    {name, opts} = edit_line_args!(args)
    quote do: {:edit_line, unquote(name), unquote(opts)}
  end

  defp widget({verb, meta, args}) when is_atom(verb) and is_list(args) do
    raise_at(meta, """
    `#{verb}` is not a Chinelo verb.

    The vocabulary is: stack, flow, para, title, button, edit_line.
    (`alert` and `value` are available inside a button block.)
    """)
  end

  defp widget(other) do
    raise_at([], """
    expected a Chinelo verb, got:

        #{Macro.to_string(other)}

    Only widget verbs may appear directly in a stack or flow. Ordinary Elixir
    belongs inside a button block.
    """)
  end

  defp container_args!(_container, [[{:do, block}]]), do: {[], block}
  defp container_args!(_container, [opts, [{:do, block}]]), do: {opts, block}

  defp container_args!(container, _args) do
    raise_at([], "`#{container}` takes an optional keyword list and a do block.")
  end

  defp button_args!([label, [{:do, body}]]), do: {label, [], body}
  defp button_args!([label, opts, [{:do, body}]]), do: {label, opts, body}

  defp button_args!(_args) do
    raise_at([], ~S{`button` takes a label and a do block: button "Yes" do ... end})
  end

  defp text_args!(_verb, [text]), do: {text, []}
  defp text_args!(_verb, [text, opts]), do: {text, opts}

  defp text_args!(verb, _args) do
    raise_at([], "`#{verb}` takes a string and an optional keyword list.")
  end

  # A bare `edit_line` with no parentheses parses as a variable reference, so
  # its arguments come through as the context atom rather than an empty list.
  defp edit_line_args!(context) when is_atom(context), do: {nil, []}
  defp edit_line_args!([]), do: {nil, []}
  defp edit_line_args!([name]), do: {name, []}
  defp edit_line_args!([name, opts]), do: {name, opts}

  defp edit_line_args!(_args) do
    raise_at([], "`edit_line` takes an optional name and an optional keyword list.")
  end

  defp raise_at(_meta, message) do
    raise CompileError, description: String.trim(message)
  end
end
