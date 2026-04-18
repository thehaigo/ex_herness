defmodule ExHarness.AuditTest do
  use ExUnit.Case, async: true

  alias ExHarness.Audit

  defp metadata do
    %{
      root: "/tmp/proj",
      timestamp: ~U[2026-04-18 12:00:00Z],
      elixir: "1.19.5",
      otp: "28",
      lock_digest: "abc123"
    }
  end

  test "render/3 includes core sections" do
    md = Audit.render(metadata(), nil, nil)
    assert md =~ "# ex_harness audit"
    assert md =~ "Elixir: 1.19.5"
    assert md =~ "## Dialyzer"
    assert md =~ "## Next actions"
  end

  test "render/3 reports dialyzer top files" do
    dialyzer = %{
      findings: [
        %{file: "lib/a.ex", line: 1, kind: "no_return", message: "x"},
        %{file: "lib/a.ex", line: 2, kind: "no_return", message: "x"},
        %{file: "lib/b.ex", line: 3, kind: "no_return", message: "x"}
      ],
      summary: %{total: 3}
    }

    md = Audit.render(metadata(), dialyzer, nil)
    assert md =~ "Total findings: 3"
    assert md =~ "`lib/a.ex` — 2"
    assert md =~ "`lib/b.ex` — 1"
    assert md =~ "Resolve dialyzer findings"
  end

  test "render/3 reports reach scope and taints" do
    reach = %{
      scope: %{modules: 5, nodes: 42},
      taints: [%{source: "params", sink: "System.cmd", file: "lib/x.ex", line: 10}],
      dead_code: [%{module: "M", function: "f", arity: 0}]
    }

    md = Audit.render(metadata(), nil, reach)
    assert md =~ "Modules analyzed: 5"
    assert md =~ "params → System.cmd"
    assert md =~ "lib/x.ex:10"
    assert md =~ "M.f/0"
    assert md =~ "Audit each tainted source→sink"
    assert md =~ "Review dead-code candidates"
  end

  test "to_json/3 returns serialisable map" do
    json = Audit.to_json(metadata(), nil, nil)
    assert json.metadata.root == "/tmp/proj"
    assert json.metadata.timestamp == "2026-04-18T12:00:00Z"
    assert json.dialyzer == nil
    assert json.reach == nil
  end
end
