defmodule ExHarness.DialyzerRunnerTest do
  use ExUnit.Case, async: true

  alias ExHarness.DialyzerRunner

  test "parse/1 extracts findings from short format" do
    output = """
    lib/foo.ex:42:no_return Function bar/1 has no local return
    lib/foo.ex:55:invalid_contract The @spec for baz/2 is wrong
    not a finding line
    """

    findings = DialyzerRunner.parse(output)

    assert length(findings) == 2

    assert [
             %{file: "lib/foo.ex", line: 42, kind: "no_return"},
             %{file: "lib/foo.ex", line: 55, kind: "invalid_contract"}
           ] = findings

    assert Enum.at(findings, 0).message =~ "no local return"
  end

  test "parse/1 returns [] for empty output" do
    assert DialyzerRunner.parse("") == []
    assert DialyzerRunner.parse("just chatter\nno colons here") == []
  end
end
