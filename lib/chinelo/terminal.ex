defmodule Chinelo.Terminal do
  @moduledoc """
  The only part of Chinelo that touches the outside world.

  Everything here is escape codes and `stty`, both of which have been in every
  terminal for decades and neither of which needs installing. This is the whole
  reason the toolkit has no dependencies: the drawing surface is already there.

  ## Raw mode

  A terminal normally hands your program a line at a time, after the user
  presses Enter, and echoes what they typed. Neither is any use to a GUI. `stty
  raw -echo` turns both off so that keys arrive as they are pressed.

  `stty` is asked to operate on `/dev/tty` explicitly rather than on standard
  input, because `:os.cmd/1` does not give the spawned shell our standard
  input. `/dev/tty` is the controlling terminal of the process regardless of
  what stdin has been redirected to, which is exactly what is wanted.

  Raw mode is a global change to the user's terminal, so `open/0` and `close/0`
  must be balanced even when a program crashes — `Chinelo.Runtime` does this in
  an `after` block.
  """

  @esc "\e"
  @default_size {80, 24}
  @size_key :chinelo_terminal_size

  @doc """
  Takes over the terminal: raw mode, alternate screen, hidden cursor.
  """
  def open(opts \\ []) do
    stty("raw -echo")
    # Measured once and remembered, because the fallback path shells out to
    # stty and every draw would otherwise fork a process per keystroke.
    Process.put(@size_key, measure())
    # The alternate screen is what lets a Chinelo program exit without having
    # scribbled over the user's scrollback.
    write(@esc <> "[?1049h" <> @esc <> "[?25l")

    case Keyword.get(opts, :title) do
      nil -> :ok
      title -> write(@esc <> "]0;" <> to_string(title) <> "\a")
    end

    :ok
  end

  @doc """
  Gives the terminal back exactly as it was found.
  """
  def close do
    write(@esc <> "[?25h" <> @esc <> "[?1049l")
    stty("sane")
    Process.delete(@size_key)
    :ok
  end

  @doc """
  Draws a block at the top left, clearing whatever was there before.
  """
  def draw(%Chinelo.Render.Block{} = block) do
    %{lines: lines} = Chinelo.Render.clip(block, size())

    body =
      Enum.map_join(lines, "", fn line ->
        Enum.map_join(line, "", &paint/1) <> @esc <> "[K\r\n"
      end)

    write(@esc <> "[H" <> body <> @esc <> "[J")
  end

  @doc """
  Reads one keypress.

  Returns `:enter`, `:tab`, `:shift_tab`, `:backspace`, `:up`, `:down`,
  `:left`, `:right`, `:quit`, `{:char, "a"}`, or `:unknown`.
  """
  def read_key do
    case getc() do
      :eof -> :quit
      <<3>> -> :quit
      <<4>> -> :quit
      <<13>> -> :enter
      <<10>> -> :enter
      <<9>> -> :tab
      <<127>> -> :backspace
      <<8>> -> :backspace
      @esc -> read_escape()
      <<c>> when c >= 32 and c < 127 -> {:char, <<c>>}
      _ -> :unknown
    end
  end

  # Arrow keys arrive as three bytes. A lone Esc is indistinguishable from the
  # start of one without a timer, so Esc is deliberately not a Chinelo key —
  # Ctrl-C quits instead, and nothing waits on an ambiguous second byte.
  defp read_escape do
    case getc() do
      "[" -> read_csi()
      _ -> :unknown
    end
  end

  defp read_csi do
    case getc() do
      "A" -> :up
      "B" -> :down
      "C" -> :right
      "D" -> :left
      "Z" -> :shift_tab
      _ -> :unknown
    end
  end

  defp getc do
    case IO.getn(:stdio, "", 1) do
      :eof -> :eof
      {:error, _} -> :eof
      data -> data
    end
  end

  @doc """
  The terminal size as `{columns, rows}`.

  Measured once by `open/0` and remembered for the life of the program, so a
  terminal resized mid-program is not picked up.

  `:io.columns/0` only answers when Erlang's own tty driver is in charge, which
  it is not when a script runs under `-noshell`, so `stty` is asked directly
  before falling back to the conventional 80x24.
  """
  def size, do: Process.get(@size_key) || measure()

  defp measure do
    with :error <- io_size(),
         :error <- stty_size(),
         :error <- env_size() do
      @default_size
    end
  end

  defp io_size do
    case {:io.columns(), :io.rows()} do
      {{:ok, cols}, {:ok, rows}} -> {cols, rows}
      _ -> :error
    end
  end

  defp stty_size do
    case ~c"stty size </dev/tty 2>/dev/null" |> :os.cmd() |> to_string() |> String.split() do
      [rows, cols] -> parse_size(cols, rows)
      _ -> :error
    end
  end

  defp env_size do
    parse_size(System.get_env("COLUMNS"), System.get_env("LINES"))
  end

  defp parse_size(cols, rows) when is_binary(cols) and is_binary(rows) do
    with {cols, _} <- Integer.parse(cols),
         {rows, _} <- Integer.parse(rows),
         true <- cols > 0 and rows > 0 do
      {cols, rows}
    else
      _ -> :error
    end
  end

  defp parse_size(_, _), do: :error

  defp paint({:plain, text}), do: text
  defp paint({style, text}), do: code(style) <> text <> @esc <> "[0m"

  defp code(:title), do: @esc <> "[1m"
  defp code(:button), do: @esc <> "[1m"
  defp code(:focused), do: @esc <> "[7m"
  defp code(:field), do: @esc <> "[4m"
  defp code(:cursor), do: @esc <> "[7m"
  defp code(_), do: ""

  defp stty(args),
    do: :os.cmd(~c"stty " ++ String.to_charlist(args) ++ ~c" </dev/tty 2>/dev/null")

  defp write(data), do: IO.write(data)
end
