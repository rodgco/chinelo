defmodule Chinelo.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/rodg/chinelo"

  def project do
    [
      app: :chinelo,
      version: @version,
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: "GUIs you can slip on. A tiny GUI toolkit for Elixir, with no dependencies.",
      package: package(),
      docs: docs()
    ]
  end

  def application do
    [extra_applications: []]
  end

  # Intentionally empty, permanently. See CLAUDE.md.
  defp deps, do: []

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      files: ~w(lib mix.exs README.md LICENSE .formatter.exs)
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md"],
      source_ref: "v#{@version}",
      source_url: @source_url
    ]
  end
end
