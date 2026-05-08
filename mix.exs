defmodule ExHarness.MixProject do
  use Mix.Project

  @version "0.1.3"
  @source_url "https://github.com/thehaigo/ex_harness"

  def project do
    [
      app: :ex_harness,
      version: @version,
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      dialyzer: dialyzer(),
      description: description(),
      package: package(),
      source_url: @source_url,
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:igniter, "~> 0.6", optional: true},
      {:reach, "~> 2.2"},
      {:makeup_js, "~> 0.1", only: [:dev, :test]},
      {:jason, "~> 1.4"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_dna, "~> 1.3", only: [:dev, :test], runtime: false},
      {:ex_slop, "~> 0.2", only: [:dev, :test], runtime: false}
    ]
  end

  defp aliases do
    [
      precommit: [
        "compile --warnings-as-errors",
        "deps.unlock --unused",
        "format",
        "credo --strict",
        "ex_dna",
        "dialyzer --format short",
        "test"
      ]
    ]
  end

  defp dialyzer do
    [
      plt_local_path: "priv/plts/dialyzer.plt",
      plt_core_path: "priv/plts/dialyzer-core.plt",
      plt_add_apps: [:ex_unit, :mix, :igniter],
      flags: [:error_handling, :unknown, :no_opaque]
    ]
  end

  defp description do
    "One-command installer for an Elixir static-analysis suite " <>
      "(credo, dialyxir, ex_dna, ex_slop, boundary, reach) plus a " <>
      "`mix harness.init` whole-codebase audit."
  end

  defp package do
    [
      maintainers: ["thehaigo"],
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      files: ~w(lib mix.exs README.md CHANGELOG.md LICENSE .formatter.exs)
    ]
  end

  defp docs do
    [
      main: "ExHarness",
      source_ref: "v#{@version}",
      extras: ["README.md", "CHANGELOG.md"]
    ]
  end

  def cli do
    [preferred_envs: [docs: :dev, precommit: :test]]
  end
end
