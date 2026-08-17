# mix run examples/hello.exs
#
# Tab moves between widgets, Enter presses a button, Ctrl-C leaves.

Chinelo.app title: "hello" do
  stack margin: 1 do
    para "Chunky bacon?"

    button "Yes" do
      alert "CHUNKY BACON!"
    end
  end
end
