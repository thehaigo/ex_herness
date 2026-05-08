defmodule Mix.Tasks.Harness.InstallTest do
  use ExUnit.Case, async: true

  import Igniter.Test

  describe "default install" do
    setup do
      igniter = test_project() |> Igniter.compose_task("harness.install", [])
      {:ok, igniter: igniter}
    end

    test "adds all 9 deps to mix.exs", %{igniter: igniter} do
      mix_exs = Rewrite.Source.get(igniter.rewrite.sources["mix.exs"], :content)

      for dep <- ~w(credo dialyxir ex_dna ex_slop boundary reach makeup makeup_elixir makeup_js) do
        assert mix_exs =~ ":#{dep}", "missing :#{dep} in mix.exs"
      end
    end

    test "adds boundary to compilers", %{igniter: igniter} do
      mix_exs = Rewrite.Source.get(igniter.rewrite.sources["mix.exs"], :content)
      assert mix_exs =~ "Mix.compilers() ++ [:boundary]"
    end

    test "adds dialyzer config", %{igniter: igniter} do
      mix_exs = Rewrite.Source.get(igniter.rewrite.sources["mix.exs"], :content)
      assert mix_exs =~ "plt_local_path: \"priv/plts/dialyzer.plt\""
      assert mix_exs =~ "plt_add_apps: [:ex_unit, :mix]"
    end

    test "creates .credo.exs", %{igniter: igniter} do
      assert igniter.rewrite.sources[".credo.exs"]
    end

    test "creates priv/plts/.gitkeep", %{igniter: igniter} do
      assert igniter.rewrite.sources["priv/plts/.gitkeep"]
    end

    test "appends ex_harness entries to .gitignore", %{igniter: igniter} do
      gitignore = Rewrite.Source.get(igniter.rewrite.sources[".gitignore"], :content)
      assert gitignore =~ "/.harness/"
      assert gitignore =~ "/priv/plts/*.plt"
      assert gitignore =~ "/.reach/"
    end

    test "creates precommit alias", %{igniter: igniter} do
      mix_exs = Rewrite.Source.get(igniter.rewrite.sources["mix.exs"], :content)
      assert mix_exs =~ "precommit:"
      assert mix_exs =~ "credo --strict"
      assert mix_exs =~ "dialyzer --format short"
    end
  end

  test "--skip excludes named deps from mix.exs and precommit" do
    igniter =
      test_project()
      |> Igniter.compose_task("harness.install", [
        "--skip",
        "makeup,makeup_elixir,makeup_js,credo"
      ])

    mix_exs = Rewrite.Source.get(igniter.rewrite.sources["mix.exs"], :content)
    refute mix_exs =~ ":makeup,"
    refute mix_exs =~ "{:makeup_elixir"
    refute mix_exs =~ "{:makeup_js"
    refute mix_exs =~ "{:credo"
    refute mix_exs =~ "credo --strict"
  end

  test "is idempotent — second run produces no new changes" do
    base = test_project() |> Igniter.compose_task("harness.install", [])
    sources_before = base.rewrite.sources

    again = base |> Igniter.compose_task("harness.install", [])

    for {path, source} <- sources_before do
      content_before = Rewrite.Source.get(source, :content)
      content_after = Rewrite.Source.get(again.rewrite.sources[path], :content)
      assert content_before == content_after, "#{path} changed on second run"
    end
  end
end
