defmodule ExHarness.ReachRunner do
  @moduledoc """
  Runs Reach across the host project and returns the data the audit
  renderer needs (scope, taints, dead-code candidates).

  The default sources / sinks / sanitizers are tuned for plain Phoenix
  projects. Projects with custom Repo modules or HTTP clients can pass
  their own filters via `opts`.
  """

  @type result :: %{
          scope: %{modules: non_neg_integer(), nodes: non_neg_integer()},
          taints: [map()],
          dead_code: [map()]
        }

  @default_sources [
    [type: :call, function: :params],
    [type: :call, function: :body_params],
    [type: :call, function: :path_params]
  ]

  @default_sinks [
    [type: :call, module: System, function: :cmd],
    [type: :call, module: File, function: :rm],
    [type: :call, module: File, function: :rm_rf],
    [type: :call, module: :"Elixir.Phoenix.HTML", function: :raw]
  ]

  @default_sanitizers [
    [type: :call, function: :sanitize],
    [type: :call, module: :"Elixir.Phoenix.HTML", function: :html_escape]
  ]

  @doc """
  Run reach in `root`. Discovers `lib/**/*.ex` and `src/**/*.erl`.

  Options:
    * `:sources`      — override default taint sources
    * `:sinks`        — override default sinks
    * `:sanitizers`   — override default sanitizers
  """
  @spec run(String.t(), keyword()) :: result()
  def run(root, opts \\ []) do
    project = build_project(root)

    %{
      scope: %{
        modules: map_size(project.modules),
        nodes: map_size(project.nodes)
      },
      taints: collect_taints(project, opts),
      dead_code: collect_dead_code(project)
    }
  end

  defp build_project(root) do
    elixir_files = Path.wildcard(Path.join(root, "lib/**/*.ex"))
    erlang_files = Path.wildcard(Path.join(root, "src/**/*.erl"))
    Reach.Project.from_sources(elixir_files ++ erlang_files)
  end

  defp collect_taints(project, opts) do
    sources = Keyword.get(opts, :sources, @default_sources)
    sinks = Keyword.get(opts, :sinks, @default_sinks)
    sanitizers = Keyword.get(opts, :sanitizers, @default_sanitizers)

    Reach.Project.taint_analysis(project,
      sources: any_of(sources),
      sinks: any_of(sinks),
      sanitizers: any_of(sanitizers)
    )
    |> Enum.map(&describe_taint/1)
  rescue
    _ -> []
  end

  defp collect_dead_code(%Reach.Project{modules: modules}) do
    modules
    |> Map.values()
    |> Enum.flat_map(&safe_dead_code/1)
    |> Enum.map(&describe_dead/1)
  end

  defp safe_dead_code(sdg) do
    Reach.dead_code(sdg)
  rescue
    _ -> []
  end

  defp describe_taint(node) when is_map(node) do
    %{
      source: inspect(node.meta[:source] || node.meta[:function]),
      sink: inspect(node.meta[:sink] || node.meta[:function]),
      file: node.meta[:file],
      line: node.meta[:line]
    }
  end

  defp describe_taint(other), do: %{source: inspect(other)}

  defp describe_dead(node) when is_map(node) do
    %{
      module: node.meta[:module],
      function: node.meta[:function],
      arity: node.meta[:arity],
      file: node.meta[:file],
      line: node.meta[:line]
    }
  end

  defp describe_dead(other), do: %{module: inspect(other)}

  defp any_of(filters) do
    fn node ->
      Enum.any?(filters, fn kv -> Enum.all?(kv, &kv_match?(node, &1)) end)
    end
  end

  defp kv_match?(node, {:type, v}), do: node.type == v
  defp kv_match?(node, {:module, v}), do: node.meta[:module] == v
  defp kv_match?(node, {:function, v}), do: node.meta[:function] == v
  defp kv_match?(node, {:arity, v}), do: node.meta[:arity] == v
  defp kv_match?(_, _), do: true
end
