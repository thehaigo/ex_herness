defmodule ExHarness.Audit do
  @moduledoc """
  Pure functions that render an audit report from dialyzer + reach
  results.

  The renderer never touches the file system. Mix tasks pass the
  collected results in and write the returned string.
  """

  @type metadata :: %{
          required(:root) => String.t(),
          required(:timestamp) => DateTime.t(),
          optional(:elixir) => String.t(),
          optional(:otp) => String.t(),
          optional(:lock_digest) => String.t() | nil
        }

  @type dialyzer_result ::
          %{required(:findings) => [map()], required(:summary) => map()}
          | nil

  @type reach_result ::
          %{
            required(:scope) => map(),
            required(:taints) => [map()],
            required(:dead_code) => [map()]
          }
          | nil

  @doc """
  Renders the audit report as Markdown.
  """
  @spec render(metadata(), dialyzer_result(), reach_result()) :: String.t()
  def render(metadata, dialyzer, reach) do
    [
      header(metadata),
      dialyzer_section(dialyzer),
      reach_scope_section(reach),
      reach_taint_section(reach),
      reach_dead_code_section(reach),
      next_actions_section(dialyzer, reach)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n\n")
    |> Kernel.<>("\n")
  end

  @doc """
  Renders the audit report as JSON-serialisable map.
  """
  @spec to_json(metadata(), dialyzer_result(), reach_result()) :: map()
  def to_json(metadata, dialyzer, reach) do
    %{
      metadata: %{
        root: metadata.root,
        timestamp: DateTime.to_iso8601(metadata.timestamp),
        elixir: metadata[:elixir],
        otp: metadata[:otp],
        lock_digest: metadata[:lock_digest]
      },
      dialyzer: dialyzer,
      reach: reach
    }
  end

  defp header(metadata) do
    """
    # ex_harness audit

    - Root: `#{metadata.root}`
    - Timestamp: #{DateTime.to_iso8601(metadata.timestamp)}
    - Elixir: #{metadata[:elixir] || "n/a"}
    - OTP: #{metadata[:otp] || "n/a"}
    - mix.lock digest: #{metadata[:lock_digest] || "n/a"}
    """
    |> String.trim_trailing()
  end

  defp dialyzer_section(nil), do: "## Dialyzer\n\n_skipped_"

  defp dialyzer_section(%{findings: findings, summary: summary}) do
    top =
      findings
      |> Enum.group_by(& &1.file)
      |> Enum.map(fn {file, list} -> {file, length(list)} end)
      |> Enum.sort_by(fn {_, n} -> -n end)
      |> Enum.take(10)

    rows =
      Enum.map_join(top, "\n", fn {file, count} -> "- `#{file}` — #{count}" end)

    """
    ## Dialyzer

    - Total findings: #{summary[:total] || length(findings)}

    ### Top files

    #{if rows == "", do: "_no findings_", else: rows}
    """
    |> String.trim_trailing()
  end

  defp reach_scope_section(nil), do: nil

  defp reach_scope_section(%{scope: scope}) do
    """
    ## Reach scope

    - Modules analyzed: #{scope[:modules] || 0}
    - IR nodes: #{scope[:nodes] || 0}
    """
    |> String.trim_trailing()
  end

  defp reach_taint_section(nil), do: nil

  defp reach_taint_section(%{taints: taints}) do
    body =
      case taints do
        [] ->
          "_no taint paths detected_"

        list ->
          list
          |> Enum.take(50)
          |> Enum.map_join("\n", fn t ->
            "- #{t[:source] || "src"} → #{t[:sink] || "sink"} " <>
              "(#{t[:file] || "?"}:#{t[:line] || "?"})"
          end)
      end

    """
    ## Reach taints (project-wide)

    #{body}
    """
    |> String.trim_trailing()
  end

  defp reach_dead_code_section(nil), do: nil

  defp reach_dead_code_section(%{dead_code: dead}) do
    body =
      case dead do
        [] ->
          "_no dead-code candidates_"

        list ->
          list
          |> Enum.take(50)
          |> Enum.map_join("\n", fn d ->
            "- `#{d[:module] || "?"}.#{d[:function] || "?"}/#{d[:arity] || "?"}`"
          end)
      end

    """
    ## Reach dead code (top 50)

    #{body}
    """
    |> String.trim_trailing()
  end

  defp next_actions_section(dialyzer, reach) do
    actions =
      []
      |> maybe_dialyzer_action(dialyzer)
      |> maybe_taint_action(reach)
      |> maybe_dead_code_action(reach)

    body =
      case actions do
        [] -> "_clean — nothing actionable detected_"
        list -> Enum.map_join(list, "\n", &("- " <> &1))
      end

    """
    ## Next actions

    #{body}
    """
    |> String.trim_trailing()
  end

  defp maybe_dialyzer_action(acc, %{findings: findings}) when findings != [] do
    [
      "Resolve dialyzer findings starting with the busiest file. " <>
        "Re-run `mix dialyzer --format short` after each fix."
      | acc
    ]
  end

  defp maybe_dialyzer_action(acc, _), do: acc

  defp maybe_taint_action(acc, %{taints: taints}) when taints != [] do
    [
      "Audit each tainted source→sink path. " <>
        "Add a sanitiser, parameterise the call, or document why it is safe."
      | acc
    ]
  end

  defp maybe_taint_action(acc, _), do: acc

  defp maybe_dead_code_action(acc, %{dead_code: dead}) when dead != [] do
    [
      "Review dead-code candidates: delete unused private functions, " <>
        "or wire them up if they were forgotten."
      | acc
    ]
  end

  defp maybe_dead_code_action(acc, _), do: acc
end
