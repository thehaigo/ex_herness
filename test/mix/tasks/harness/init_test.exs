defmodule Mix.Tasks.Harness.InitTest do
  use ExUnit.Case, async: false

  @moduletag :tmp_dir

  test "writes audit reports under .harness/", %{tmp_dir: tmp} do
    File.mkdir_p!(Path.join(tmp, "lib"))

    File.write!(Path.join(tmp, "lib/sample.ex"), """
    defmodule Sample do
      def hello, do: :world
    end
    """)

    File.write!(Path.join(tmp, "mix.lock"), "%{}\n")

    Mix.Tasks.Harness.Init.run(["--root", tmp, "--skip", "dialyzer"])

    audits = Path.wildcard(Path.join(tmp, ".harness/audit-*.md"))
    assert length(audits) == 1

    latest = File.read!(Path.join(tmp, ".harness/latest.md"))
    assert latest =~ "# ex_harness audit"
    assert latest =~ "Modules analyzed:"
    assert latest =~ "Reach taints"
    assert latest =~ "Reach dead code"

    json = File.read!(Path.join(tmp, ".harness/latest.json"))
    decoded = Jason.decode!(json)
    assert decoded["metadata"]["root"] == tmp
    assert is_nil(decoded["dialyzer"])
    assert is_map(decoded["reach"])
  end

  test "skipping both runners still writes a report", %{tmp_dir: tmp} do
    File.write!(Path.join(tmp, "mix.lock"), "%{}\n")

    Mix.Tasks.Harness.Init.run(["--root", tmp, "--skip", "dialyzer,reach"])

    md = File.read!(Path.join(tmp, ".harness/latest.md"))
    assert md =~ "Dialyzer"
    assert md =~ "_skipped_"
  end
end
