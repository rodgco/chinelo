defmodule Chinelo.TerminalTest do
  @moduledoc """
  Key decoding and drawing, without taking over the real terminal.

  `capture_io/2` supplies both a fake stdin and a fake stdout, so the parts of
  `Chinelo.Terminal` that read and write can be exercised. `open/0` and
  `close/0` are deliberately never called here — they run `stty` against the
  real controlling terminal, and a test that leaves the developer's shell
  without echo is worse than an untested one.
  """

  use ExUnit.Case, async: true
  import ExUnit.CaptureIO

  alias Chinelo.{Render, Terminal}

  defp key(input) do
    capture_io(input, fn -> send(self(), {:key, Terminal.read_key()}) end)

    receive do
      {:key, key} -> key
    after
      0 -> flunk("read_key/0 returned nothing")
    end
  end

  describe "read_key" do
    test "printable characters come back as themselves" do
      assert key("a") == {:char, "a"}
      assert key("Z") == {:char, "Z"}
      assert key(" ") == {:char, " "}
    end

    test "both kinds of Enter are Enter" do
      assert key("\r") == :enter
      assert key("\n") == :enter
    end

    test "tab and shift-tab" do
      assert key("\t") == :tab
      assert key("\e[Z") == :shift_tab
    end

    test "backspace arrives as either 8 or 127 depending on the terminal" do
      assert key(<<127>>) == :backspace
      assert key(<<8>>) == :backspace
    end

    test "arrow keys are decoded from their escape sequences" do
      assert key("\e[A") == :up
      assert key("\e[B") == :down
      assert key("\e[C") == :right
      assert key("\e[D") == :left
    end

    test "Ctrl-C quits, because raw mode means no signal is coming" do
      assert key(<<3>>) == :quit
    end

    test "end of input quits rather than looping forever" do
      assert key("") == :quit
    end

    test "an unrecognised escape sequence is ignored, not mistaken for a key" do
      assert key("\e[Q") == :unknown
    end
  end

  describe "draw" do
    test "homes the cursor, clears each line, and clears what is below" do
      block = %Render.Block{lines: [[{:plain, "hi"}]], width: 2}
      output = capture_io(fn -> Terminal.draw(block) end)

      assert output =~ "\e[H"
      assert output =~ "hi"
      assert output =~ "\e[K"
      assert output =~ "\e[J"
    end

    test "plain spans are written without any escape codes around them" do
      block = %Render.Block{lines: [[{:plain, "plain"}]], width: 5}
      output = capture_io(fn -> Terminal.draw(block) end)

      assert output =~ "plain\e[K"
    end

    test "a styled span is wrapped and then reset" do
      block = %Render.Block{lines: [[{:focused, "on"}]], width: 2}
      output = capture_io(fn -> Terminal.draw(block) end)

      assert output =~ "\e[7mon\e[0m"
    end

    test "lines end with a carriage return, since raw mode does not add one" do
      block = %Render.Block{lines: [[{:plain, "a"}], [{:plain, "b"}]], width: 1}
      output = capture_io(fn -> Terminal.draw(block) end)

      assert output =~ "a\e[K\r\n"
      assert output =~ "b\e[K\r\n"
    end
  end

  describe "size" do
    test "always answers with a usable pair of positive numbers" do
      assert {columns, rows} = Terminal.size()
      assert is_integer(columns) and columns > 0
      assert is_integer(rows) and rows > 0
    end
  end
end
