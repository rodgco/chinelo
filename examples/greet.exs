# mix run examples/greet.exs
#
# Naming a widget is how you read it back later.

Chinelo.app title: "greet" do
  stack margin: 1 do
    title "Who are you?"

    flow do
      para "name:"
      edit_line :name, width: 24
    end

    flow do
      button "greet" do
        case value(:name) do
          "" -> alert "You have not typed anything yet."
          name -> alert "hello, " <> name
        end
      end

      button "shout" do
        alert String.upcase("hello, " <> value(:name))
      end
    end
  end
end
