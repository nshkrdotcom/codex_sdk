defmodule Codex.Runtime.Exec do
  @moduledoc """
  Session-oriented runtime kit for the common Codex exec CLI family.
  """

  @behaviour Codex.RuntimeKit

  require Logger

  alias CliSubprocessCore.Event, as: CoreEvent
  alias CliSubprocessCore.GovernedAuthority, as: CoreGovernedAuthority
  alias CliSubprocessCore.Payload
  alias CliSubprocessCore.ProcessExit, as: CoreProcessExit
  alias CliSubprocessCore.ProviderProfiles.Codex, as: CoreCodex
  alias CliSubprocessCore.ProviderProfiles.Codex.ExecControls
  alias CliSubprocessCore.Session
  alias Codex.ApprovalPolicy
  alias Codex.Config.Defaults
  alias Codex.Config.Overrides
  alias Codex.Events
  alias Codex.Exec.Options, as: ExecOptions
  alias Codex.Files.Attachment
  alias Codex.GovernedAuthority
  alias Codex.IO.Buffer
  alias Codex.Options
  alias Codex.ProcessExit
  alias Codex.Runtime.Env, as: RuntimeEnv
  alias Codex.Runtime.Exec.Profile, as: ExecProfile

  @default_session_event_tag :codex_sdk_exec_session
  @session_control_capabilities [
    :session_history,
    :session_resume,
    :session_pause,
    :session_intervene
  ]
  @known_reason_codes %{
    "cli_not_found" => :cli_not_found,
    "command_not_found" => :command_not_found,
    "invalid_input" => :invalid_input,
    "parse_error" => :parse_error,
    "permission_denied" => :permission_denied,
    "provider_error" => :provider_error,
    "transport_error" => :transport_error
  }

  def start_attempt(opts, control \\ []),
    do: CliSubprocessCore.Attempt.start(__MODULE__, opts, control)

  @impl true
  def start_session(opts) when is_list(opts) do
    with {:ok, session_opts} <- build_session_options(opts) do
      session_opts = Keyword.merge(session_opts, Keyword.take(opts, [:attempt]))
      Session.start_session(session_opts)
    end
  end

  @impl true
  def subscribe(session, pid, ref) when is_pid(session) and is_pid(pid) and is_reference(ref) do
    Session.subscribe(session, pid, ref)
  end

  @impl true
  def send_input(session, input, opts \\ []) when is_pid(session) do
    Session.send_input(session, input, opts)
  end

  @impl true
  def end_input(session) when is_pid(session), do: Session.end_input(session)

  @impl true
  def interrupt(session) when is_pid(session), do: Session.interrupt(session)

  @impl true
  def close(session) when is_pid(session), do: Session.close(session)

  @impl true
  def info(session) when is_pid(session), do: Session.info(session)

  @impl true
  def capabilities do
    (CoreCodex.capabilities() ++ @session_control_capabilities)
    |> Enum.uniq()
  end

  @spec list_provider_sessions(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_provider_sessions(opts \\ []) when is_list(opts) do
    with {:ok, sessions} <- Codex.list_sessions(opts) do
      {:ok,
       Enum.map(sessions, fn session ->
         %{
           id: session.id,
           label:
             session.originator ||
               session.metadata["title"] ||
               session.metadata[:title] ||
               session.id,
           cwd: session.cwd,
           updated_at: session.updated_at,
           source_kind: :thread_history,
           metadata: %{
             path: session.path,
             started_at: session.started_at,
             originator: session.originator,
             cli_version: session.cli_version
           },
           raw: session
         }
       end)}
    end
  end

  @doc false
  @spec session_event_tag() :: :codex_sdk_exec_session
  def session_event_tag, do: @default_session_event_tag

  @impl true
  def project_event(%CoreEvent{kind: :run_started}, state), do: {[], state}

  def project_event(%CoreEvent{raw: %{exit: _exit}}, state), do: {[], state}

  def project_event(
        %CoreEvent{
          kind: :error,
          payload: %Payload.Error{code: "parse_error", metadata: metadata}
        },
        state
      ) do
    line = Map.get(metadata, :line) || Map.get(metadata, "line") || ""

    Logger.warning("Failed to decode codex event: #{Buffer.format_binary_for_log(line)}")
    {[], state}
  end

  def project_event(%CoreEvent{raw: raw}, state) when is_map(raw) do
    case decode_public_event(raw, state) do
      {:ok, event} -> {[event], state}
      :drop -> {[], state}
    end
  end

  def project_event(_event, state), do: {[], state}

  @spec session_error(CoreEvent.t(), binary(), boolean()) :: {:error, term()} | nil
  def session_error(
        %CoreEvent{
          kind: :error,
          raw: %{exit: exit},
          payload: %Payload.Error{} = payload
        },
        stderr,
        stderr_truncated?
      ) do
    if CoreProcessExit.match?(exit) do
      {:error,
       Codex.TransportError.new(exit_code(exit),
         message: payload.message || exit_message(exit),
         stderr: stderr,
         stderr_truncated?: stderr_truncated?,
         retryable?: retryable_exit?(exit),
         reason_code: normalize_reason_code(payload.code)
       )}
    end
  end

  def session_error(_event, _stderr, _stderr_truncated?), do: nil

  @spec stderr_chunk(CoreEvent.t()) :: binary() | nil
  def stderr_chunk(%CoreEvent{kind: :stderr, payload: %Payload.Stderr{content: content}})
      when is_binary(content),
      do: content

  def stderr_chunk(_event), do: nil

  @spec build_session_options(keyword()) :: {:ok, keyword()} | {:error, term()}
  def build_session_options(opts) when is_list(opts) do
    exec_opts = Keyword.fetch!(opts, :exec_opts)
    input = Keyword.get(opts, :input)
    command_args = Keyword.get(opts, :command_args)
    subscriber = Keyword.get(opts, :subscriber)

    with %ExecOptions{} = exec_opts <- exec_opts,
         {:ok, command_spec} <-
           Options.codex_command_spec(exec_opts.codex_opts, exec_opts.execution_surface),
         {:ok, config_values} <- config_values(exec_opts),
         :ok <- validate_exec_controls(exec_opts, command_args),
         :ok <- validate_governed_runtime(exec_opts, config_values),
         {:ok, core_authority} <- cli_core_authority(exec_opts) do
      subcommand_args = command_args || command_args_for_run(exec_opts)

      session_opts =
        opts
        |> base_session_options(exec_opts, config_values, subcommand_args, core_authority)
        |> Keyword.put(:subscriber, subscriber)
        |> maybe_put_command_spec(command_spec, core_authority)
        |> Keyword.put(:stdin, normalize_prompt(input))

      {:ok, session_opts}
    else
      {:error, _} = error ->
        error

      _other ->
        {:error, :invalid_exec_options}
    end
  end

  @doc false
  @spec render_for_test(keyword()) ::
          {:ok,
           %{
             provider: :codex,
             args: [term()],
             stdin: String.t() | nil,
             cwd: term(),
             env: map(),
             clear_env?: boolean() | nil,
             execution_surface: term(),
             config_values: [term()],
             provider_native: map()
           }}
          | {:error, term()}
  def render_for_test(opts) when is_list(opts) do
    exec_opts = Keyword.fetch!(opts, :exec_opts)
    input = Keyword.get(opts, :input)
    command_args = Keyword.get(opts, :command_args)

    with %ExecOptions{} = exec_opts <- exec_opts,
         {:ok, config_values} <- config_values(exec_opts),
         :ok <- validate_exec_controls(exec_opts, command_args),
         :ok <- validate_governed_runtime(exec_opts, config_values),
         {:ok, core_authority} <- cli_core_authority(exec_opts) do
      subcommand_args = command_args || command_args_for_run(exec_opts)

      session_opts =
        base_session_options(opts, exec_opts, config_values, subcommand_args, core_authority)

      {:ok,
       %{
         provider: :codex,
         args: ExecProfile.render_args(session_opts),
         stdin: normalize_prompt(input),
         cwd: Keyword.get(session_opts, :cwd),
         env: build_env(exec_opts),
         clear_env?: exec_opts.clear_env?,
         execution_surface: exec_opts.execution_surface,
         config_values: config_values,
         provider_native: %{
           sandbox: fetch_thread_opt(exec_opts.thread, :sandbox),
           ephemeral: fetch_thread_opt(exec_opts.thread, :ephemeral) == true,
           ignore_user_config: fetch_thread_opt(exec_opts.thread, :ignore_user_config) == true,
           ignore_rules: fetch_thread_opt(exec_opts.thread, :ignore_rules) == true,
           working_directory: fetch_thread_opt(exec_opts.thread, :working_directory),
           additional_directories:
             normalize_string_list(fetch_thread_opt(exec_opts.thread, :additional_directories)),
           skip_git_repo_check: fetch_thread_opt(exec_opts.thread, :skip_git_repo_check) == true,
           output_schema: exec_opts.output_schema_path,
           full_auto: exec_opt(exec_opts, :full_auto),
           dangerously_bypass_approvals_and_sandbox:
             exec_opt(exec_opts, :dangerously_bypass_approvals_and_sandbox)
         }
       }}
    else
      {:error, _reason} = error -> error
      _other -> {:error, :invalid_exec_options}
    end
  end

  defp base_session_options(
         opts,
         %ExecOptions{} = exec_opts,
         config_values,
         subcommand_args,
         core_authority
       ) do
    base = [
      provider: :codex,
      profile: Codex.Runtime.Exec.Profile,
      metadata: session_metadata(opts, exec_opts, core_authority),
      remote: exec_opt(exec_opts, :remote),
      remote_auth_token_env: exec_opt(exec_opts, :remote_auth_token_env),
      thread_source: thread_source_for_run(exec_opts, subcommand_args),
      cyber_access_program: cyber_program(exec_opts),
      cli_profile: exec_opt(exec_opts, :profile),
      oss: payload_oss?(exec_opts),
      local_provider: payload_local_provider(exec_opts),
      full_auto: exec_opt(exec_opts, :full_auto),
      dangerously_bypass_approvals_and_sandbox:
        exec_opt(exec_opts, :dangerously_bypass_approvals_and_sandbox),
      model: normalize_option_string(exec_opts.codex_opts.model),
      model_payload: exec_opts.codex_opts.model_payload,
      color: normalize_option_string(exec_opt(exec_opts, :color)),
      output_last_message: exec_opt(exec_opts, :output_last_message),
      sandbox: sandbox_mode(fetch_thread_opt(exec_opts.thread, :sandbox)),
      ephemeral: fetch_thread_opt(exec_opts.thread, :ephemeral) == true,
      ignore_user_config: fetch_thread_opt(exec_opts.thread, :ignore_user_config) == true,
      ignore_rules: fetch_thread_opt(exec_opts.thread, :ignore_rules) == true,
      working_directory: fetch_thread_opt(exec_opts.thread, :working_directory),
      additional_directories:
        normalize_string_list(fetch_thread_opt(exec_opts.thread, :additional_directories)),
      skip_git_repo_check: fetch_thread_opt(exec_opts.thread, :skip_git_repo_check) == true,
      subcommand_args: subcommand_args,
      cancellation_token: exec_opts.cancellation_token,
      images: attachment_paths(exec_opts.attachments),
      output_schema: exec_opts.output_schema_path,
      config_values: config_values,
      env: build_env(exec_opts),
      clear_env?: exec_opts.clear_env?,
      session_event_tag: @default_session_event_tag,
      # The transport self-stops this window after its subscriber disappears,
      # and it is the only thing that reaps a child whose owner died. Setting
      # it to :infinity disabled orphan reaping outright on this lane.
      transport_headless_timeout_ms: Defaults.transport_headless_timeout_ms(),
      max_stderr_buffer_size: transport_stderr_buffer_size(exec_opts)
    ]

    base
    |> Keyword.merge(conversation_options(exec_opts))
    |> remote_session_options(exec_opts)
    |> governed_session_options(core_authority)
    |> Kernel.++(Options.execution_surface_options(exec_opts.execution_surface))
  end

  # Only explicit turn settings may override the remote server defaults.
  defp remote_session_options(options, exec_opts) do
    if remote_exec?(exec_opts) do
      Keyword.merge(options,
        model: nil,
        remote_model: fetch_turn_opt(exec_opts.turn_opts, :model),
        remote_effort:
          normalize_reasoning_value(fetch_turn_opt(exec_opts.turn_opts, :reasoning_effort)),
        model_payload: nil,
        config_values: [],
        skip_git_repo_check: false,
        cancellation_token: nil
      )
    else
      options
    end
  end

  defp governed_session_options(options, %CoreGovernedAuthority{} = authority) do
    options
    |> Keyword.drop([
      :working_directory,
      :env,
      :clear_env?,
      :config_values,
      :continuation_token,
      :cancellation_token
    ])
    |> Keyword.put(:governed_authority, authority)
  end

  defp governed_session_options(options, nil), do: options

  defp maybe_put_command_spec(options, _command_spec, %CoreGovernedAuthority{}), do: options

  defp maybe_put_command_spec(options, command_spec, nil),
    do: Keyword.put(options, :command_spec, command_spec)

  defp cli_core_authority(%ExecOptions{
         codex_opts: %Options{governed_authority: authority}
       }),
       do: GovernedAuthority.to_cli_core(authority)

  defp session_metadata(
         opts,
         %ExecOptions{codex_opts: %Options{} = codex_opts} = exec_opts,
         core_authority
       ) do
    model = unless remote_exec?(exec_opts), do: normalize_option_string(codex_opts.model)

    reasoning_effort =
      unless remote_exec?(exec_opts), do: normalize_reasoning_value(codex_opts.reasoning_effort)

    opts
    |> Keyword.get(:metadata, %{})
    |> normalize_session_metadata()
    |> Map.put_new(:lane, :codex_sdk)
    |> put_if_missing("model", model)
    |> put_reasoning_if_missing(reasoning_effort)
    |> maybe_put_reasoning_config(reasoning_effort, core_authority)
  end

  defp maybe_put_reasoning_config(metadata, _reasoning_effort, %CoreGovernedAuthority{}),
    do: metadata

  defp maybe_put_reasoning_config(metadata, reasoning_effort, nil),
    do: put_reasoning_config_if_missing(metadata, reasoning_effort)

  defp normalize_session_metadata(metadata) when is_map(metadata), do: metadata
  defp normalize_session_metadata(_metadata), do: %{}

  defp decode_public_event(raw, state) do
    event = Events.parse!(raw)
    {:ok, enrich_event(event, codex_options(state))}
  rescue
    error in ArgumentError ->
      Logger.warning("Unsupported codex event: #{Exception.message(error)}")
      :drop
  end

  defp codex_options(%{exec_opts: %ExecOptions{codex_opts: %Options{} = opts} = exec_opts}) do
    unless remote_exec?(exec_opts), do: opts
  end

  defp codex_options(%{exec_opts: %Options{} = opts}), do: opts
  defp codex_options(%{codex_opts: %Options{} = opts}), do: opts
  defp codex_options(_state), do: nil

  defp enrich_event(%Events.ThreadStarted{} = event, %Options{} = opts) do
    %Events.ThreadStarted{
      event
      | metadata: enrich_thread_started_metadata(event.metadata, opts)
    }
  end

  defp enrich_event(event, _opts), do: event

  defp enrich_thread_started_metadata(metadata, %Options{} = opts) do
    metadata =
      case metadata do
        value when is_map(value) -> value
        _ -> %{}
      end

    model = normalize_option_string(opts.model)
    reasoning_effort = normalize_reasoning_value(opts.reasoning_effort)

    metadata
    |> put_if_missing("model", model)
    |> put_reasoning_if_missing(reasoning_effort)
    |> put_reasoning_config_if_missing(reasoning_effort)
  end

  defp put_if_missing(map, _key, nil), do: map

  defp put_if_missing(map, key, value),
    do: if(Map.has_key?(map, key), do: map, else: Map.put(map, key, value))

  defp put_reasoning_if_missing(map, nil), do: map

  defp put_reasoning_if_missing(map, value) do
    if Map.has_key?(map, "reasoning_effort") or Map.has_key?(map, "reasoningEffort") do
      map
    else
      Map.put(map, "reasoning_effort", value)
    end
  end

  defp put_reasoning_config_if_missing(map, nil), do: map

  defp put_reasoning_config_if_missing(map, value) do
    case Map.get(map, "config") do
      config when is_map(config) ->
        if Map.has_key?(config, "model_reasoning_effort") do
          map
        else
          Map.put(map, "config", Map.put(config, "model_reasoning_effort", value))
        end

      _ ->
        Map.put(map, "config", %{"model_reasoning_effort" => value})
    end
  end

  defp remote_exec?(exec_opts), do: is_binary(exec_opt(exec_opts, :remote))

  defp thread_source_for_run(exec_opts, []) do
    fetch_thread_opt(exec_opts.thread, :thread_source)
  end

  defp thread_source_for_run(_exec_opts, _subcommand_args), do: nil

  defp cyber_program(exec_opts) do
    case exec_opt(exec_opts, :cyber_access_program) do
      value when value in [:daybreak_blue, "daybreakBlue"] -> "daybreak_blue"
      value when value in [:daybreak_red, "daybreakRed"] -> "daybreak_red"
      :standard -> "standard"
      value -> value
    end
  end

  defp validate_exec_controls(exec_opts, command_args) do
    remote = exec_opt(exec_opts, :remote)
    token_env = exec_opt(exec_opts, :remote_auth_token_env)

    with :ok <- validate_conversation(exec_opts, command_args || command_args_for_run(exec_opts)),
         :ok <- validate_remote_endpoint(remote, token_env),
         :ok <- validate_cyber_program(cyber_program(exec_opts), command_args) do
      if remote_exec?(exec_opts) do
        validate_remote_exec(exec_opts, command_args || command_args_for_run(exec_opts))
      else
        :ok
      end
    end
  end

  defp conversation_options(e) do
    opts =
      for key <- [:strict_config, :read_memories, :subagents, :worktree, :service_tier],
          value <- [exec_opt(e, key)],
          not is_nil(value),
          do: {key, value}

    search = fetch_thread_opt(e.thread, :web_search_mode)
    if search == :indexed, do: Keyword.put(opts, :web_search_mode, search), else: opts
  end

  defp validate_conversation(e, args) do
    cond do
      e.continuation_token != nil and
          (is_nil(e.thread) or e.thread.continuation_token != e.continuation_token) ->
        {:error, :unsupported_continuation_token}

      fetch_thread_opt(e.thread, :fork_from) && not match?(["fork", _, "-"], args) ->
        {:error, :fork_resume_conflict}

      true ->
        ExecControls.validate(conversation_options(e), conversation_mode(e, args))
    end
  end

  defp conversation_mode(e, args) do
    cond do
      remote_exec?(e) -> :remote
      e.codex_opts.governed_authority -> :restricted
      true -> mode_for_command(args)
    end
  end

  defp mode_for_command(["resume" | _]), do: :resume
  defp mode_for_command(["fork" | _]), do: :fork
  defp mode_for_command(["review" | _]), do: :review
  defp mode_for_command(_), do: :fresh

  defp validate_remote_endpoint(remote, token_env) do
    with :ok <- validate_remote_address(remote),
         :ok <- validate_remote_token_name(token_env) do
      validate_remote_token_transport(remote, token_env)
    end
  end

  defp validate_remote_address(nil), do: :ok

  defp validate_remote_address(address),
    do: if(valid_remote_address?(address), do: :ok, else: {:error, :invalid_remote_address})

  defp validate_remote_token_name(nil), do: :ok

  defp validate_remote_token_name(name),
    do: if(valid_token_env?(name), do: :ok, else: {:error, :invalid_remote_auth_token_env})

  defp validate_remote_token_transport(_remote, nil), do: :ok

  defp validate_remote_token_transport(nil, _name),
    do: {:error, :remote_auth_token_env_requires_remote}

  defp validate_remote_token_transport(remote, _name) do
    if remote_auth_transport?(remote), do: :ok, else: {:error, :invalid_remote_auth_transport}
  end

  defp validate_cyber_program(cyber, command_args) do
    cond do
      cyber not in [nil, "standard", "daybreak_blue", "daybreak_red"] ->
        {:error, :invalid_cyber_access_program}

      not is_nil(cyber) and match?(["review" | _], command_args) ->
        {:error, :cyber_access_program_unsupported_for_review}

      true ->
        :ok
    end
  end

  defp valid_remote_address?("unix://" <> path), do: not String.contains?(path, <<0>>)

  defp valid_remote_address?(address) when is_binary(address) do
    case URI.new(address) do
      {:ok,
       %URI{
         scheme: scheme,
         host: host,
         port: port,
         path: path,
         userinfo: nil,
         query: nil,
         fragment: nil
       }}
      when scheme in ["ws", "wss"] and is_binary(host) and host != "" and
             port in 1..65_535 and path in [nil, "/"] ->
        explicit_remote_port?(address, port) and
          not String.contains?(address, ["\\", "%"])

      _ ->
        false
    end
  end

  defp valid_remote_address?(_address), do: false

  defp explicit_remote_port?(address, port) do
    address
    |> String.trim_trailing("/")
    |> String.ends_with?(":" <> Integer.to_string(port))
  end

  defp remote_auth_transport?(address) do
    case URI.parse(address) do
      %URI{scheme: "wss"} -> true
      %URI{scheme: "ws", host: host} -> loopback_host?(host)
      _ -> false
    end
  end

  defp loopback_host?(host) do
    String.downcase(host) == "localhost" or
      case :inet.parse_strict_address(String.to_charlist(host)) do
        {:ok, {127, _, _, _}} -> true
        {:ok, {0, 0, 0, 0, 0, 0, 0, 1}} -> true
        _ -> false
      end
  end

  defp valid_token_env?(<<first, rest::binary>>)
       when first in ?A..?Z or first in ?a..?z or first == ?_ do
    Enum.all?(:binary.bin_to_list(rest), fn char ->
      char in ?A..?Z or char in ?a..?z or char in ?0..?9 or char == ?_
    end)
  end

  defp valid_token_env?(_value), do: false

  defp validate_remote_exec(%ExecOptions{} = exec_opts, command_args) do
    # Do not silently change a caller's sandbox, placement, or output contract.
    # Global model/reasoning defaults are intentionally server-owned on this lane.
    unsupported = [
      governed_authority: exec_opts.codex_opts.governed_authority,
      config_overrides: exec_opts.codex_opts.config_overrides,
      thread_config_overrides: fetch_thread_opt(exec_opts.thread, :config_overrides),
      turn_config_overrides: fetch_turn_opt(exec_opts.turn_opts, :config_overrides),
      thread_config: fetch_thread_opt(exec_opts.thread, :config),
      model: fetch_thread_opt(exec_opts.thread, :model),
      model_provider: fetch_thread_opt(exec_opts.thread, :model_provider),
      sandbox: sandbox_mode(fetch_thread_opt(exec_opts.thread, :sandbox)),
      sandbox_policy: fetch_thread_opt(exec_opts.thread, :sandbox_policy),
      permission_profile: fetch_thread_opt(exec_opts.thread, :permission_profile),
      working_directory: fetch_thread_opt(exec_opts.thread, :working_directory),
      additional_directories: fetch_thread_opt(exec_opts.thread, :additional_directories),
      thread_source: exec_opt(exec_opts, :thread_source),
      cyber_access_program: cyber_program(exec_opts),
      profile: exec_opt(exec_opts, :profile),
      oss: payload_oss?(exec_opts),
      local_provider: payload_local_provider(exec_opts),
      full_auto: exec_opt(exec_opts, :full_auto),
      dangerously_bypass_approvals_and_sandbox:
        exec_opt(exec_opts, :dangerously_bypass_approvals_and_sandbox),
      ephemeral: exec_opt(exec_opts, :ephemeral),
      ignore_user_config: fetch_thread_opt(exec_opts.thread, :ignore_user_config),
      ignore_rules: fetch_thread_opt(exec_opts.thread, :ignore_rules),
      ask_for_approval: fetch_thread_opt(exec_opts.thread, :ask_for_approval),
      network_access_enabled: exec_opt(exec_opts, :network_access_enabled),
      web_search_mode: fetch_thread_opt(exec_opts.thread, :web_search_mode_explicit),
      images: exec_opts.attachments,
      output_schema: exec_opts.output_schema_path,
      personality: fetch_thread_opt(exec_opts.thread, :personality),
      approvals_reviewer: fetch_thread_opt(exec_opts.thread, :approvals_reviewer),
      service_tier: fetch_thread_opt(exec_opts.thread, :service_tier),
      environments: fetch_thread_opt(exec_opts.thread, :environments),
      dynamic_tools: fetch_thread_opt(exec_opts.thread, :dynamic_tools),
      base_instructions: fetch_thread_opt(exec_opts.thread, :base_instructions),
      developer_instructions: fetch_thread_opt(exec_opts.thread, :developer_instructions),
      turn_model: not valid_remote_model?(fetch_turn_opt(exec_opts.turn_opts, :model)),
      turn_reasoning_effort:
        not valid_remote_effort?(fetch_turn_opt(exec_opts.turn_opts, :reasoning_effort)),
      turn_sandbox: fetch_turn_opt(exec_opts.turn_opts, :sandbox),
      turn_working_directory: fetch_turn_opt(exec_opts.turn_opts, :working_directory),
      derived_config: remote_derived_config(exec_opts)
    ]

    case Enum.find(unsupported, fn {key, value} -> remote_control_set?(key, value) end) do
      {key, _value} -> {:error, {:remote_exec_unsupported_option, key}}
      nil -> validate_remote_command(command_args)
    end
  end

  defp valid_remote_model?(nil), do: true

  defp valid_remote_model?(<<first, rest::binary>>) do
    model_char?(first) and
      Enum.all?(:binary.bin_to_list(rest), &(model_char?(&1) or &1 in ~c".:/-"))
  end

  defp valid_remote_model?(_), do: false

  defp model_char?(char), do: char in ?A..?Z or char in ?a..?z or char in ?0..?9 or char == ?_

  defp valid_remote_effort?(nil), do: true

  defp valid_remote_effort?(effort) when is_binary(effort) or is_atom(effort),
    do: to_string(effort) in ~w(none minimal low medium high xhigh max ultra persistent)

  defp valid_remote_effort?(_), do: false

  defp remote_derived_config(exec_opts) do
    Enum.reject(derived_config_overrides(exec_opts), fn
      {key, false} when key in ["hide_agent_reasoning", "show_raw_agent_reasoning"] ->
        true

      {"web_search", "cached"} ->
        not fetch_thread_opt(exec_opts.thread, :web_search_mode_explicit)

      _ ->
        false
    end)
  end

  defp remote_control_set?(key, value) when key in [:network_access_enabled, :ephemeral],
    do: not is_nil(value)

  defp remote_control_set?(_key, value), do: value not in [nil, false, [], %{}]

  defp validate_remote_command([]), do: :ok
  defp validate_remote_command(["resume", id]) when is_binary(id) and id != "--last", do: :ok
  defp validate_remote_command(_args), do: {:error, :remote_exec_requires_new_or_resume_by_id}

  defp command_args_for_run(%ExecOptions{} = exec_opts) do
    case {resume_args(exec_opts.thread), fetch_thread_opt(exec_opts.thread, :fork_from)} do
      {[], id} when is_binary(id) -> ["fork", id, "-"]
      {args, _} -> args
    end
  end

  defp config_values(%ExecOptions{} = exec_opts) do
    if remote_exec?(exec_opts), do: {:ok, []}, else: local_config_values(exec_opts)
  end

  defp local_config_values(%ExecOptions{} = exec_opts) do
    with {:ok, approval_values} <- approval_config_values(exec_opts.thread),
         {:ok, override_values} <- override_config_values(exec_opts) do
      {:ok,
       reasoning_config_values(exec_opts) ++
         network_access_config_values(exec_opts.thread) ++
         payload_config_values(exec_opts) ++
         approval_values ++
         override_values}
    end
  end

  defp override_config_values(exec_opts) do
    with {:ok, global_overrides} <- global_config_overrides(exec_opts),
         {:ok, thread_overrides} <- thread_config_overrides(exec_opts),
         {:ok, turn_overrides} <- turn_config_overrides(exec_opts) do
      derived_overrides = derived_config_overrides(exec_opts)

      {:ok,
       (global_overrides ++ derived_overrides ++ thread_overrides ++ turn_overrides)
       |> Overrides.cli_args()
       |> config_values_from_cli_args()}
    end
  end

  defp reasoning_config_values(%ExecOptions{codex_opts: %Options{} = opts}) do
    case normalize_reasoning_value(opts.reasoning_effort) do
      nil ->
        []

      reasoning ->
        [~s(model_reasoning_effort="#{reasoning}")]
    end
  end

  defp approval_config_values(%{thread_opts: %Codex.Thread.Options{ask_for_approval: nil}}),
    do: {:ok, []}

  defp approval_config_values(%{thread_opts: %Codex.Thread.Options{ask_for_approval: policy}}) do
    case ApprovalPolicy.to_external(policy) do
      {:ok, nil} ->
        {:ok, []}

      {:ok, value} when is_binary(value) ->
        {:ok, [~s(approval_policy="#{value}")]}

      {:ok, %{} = value} ->
        %{"approval_policy" => value}
        |> Overrides.normalize_config_overrides()
        |> case do
          {:ok, overrides} ->
            {:ok, overrides |> Overrides.cli_args() |> config_values_from_cli_args()}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp approval_config_values(_thread), do: {:ok, []}

  defp normalize_reasoning_value(nil), do: nil

  defp normalize_reasoning_value(value) when is_atom(value) do
    Codex.Models.reasoning_effort_to_string(value)
  end

  defp normalize_reasoning_value(value) when is_binary(value), do: value

  defp network_access_config_values(%{
         thread_opts: %Codex.Thread.Options{sandbox: {:external_sandbox, network_access}}
       }) do
    case network_access do
      :enabled -> ["sandbox_external.network_access=true"]
      :restricted -> ["sandbox_external.network_access=false"]
      _ -> []
    end
  end

  defp network_access_config_values(%{
         thread_opts: %Codex.Thread.Options{network_access_enabled: value}
       })
       when value in [true, false] do
    ["sandbox_workspace_write.network_access=#{value}"]
  end

  defp network_access_config_values(_thread), do: []

  defp global_config_overrides(%ExecOptions{codex_opts: %Options{} = opts}) do
    opts
    |> Map.get(:config_overrides, [])
    |> Overrides.normalize_config_overrides()
  end

  defp thread_config_overrides(%ExecOptions{
         thread: %{thread_opts: %Codex.Thread.Options{} = opts}
       }) do
    opts
    |> Map.get(:config_overrides, [])
    |> Overrides.normalize_config_overrides()
  end

  defp thread_config_overrides(_), do: {:ok, []}

  defp turn_config_overrides(%ExecOptions{turn_opts: %{} = opts}) do
    opts
    |> fetch_turn_opt(:config_overrides)
    |> Overrides.normalize_config_overrides()
  end

  defp derived_config_overrides(%ExecOptions{codex_opts: %Options{} = opts} = exec_opts) do
    thread_opts =
      case exec_opts.thread do
        %{thread_opts: %Codex.Thread.Options{} = thread_opts} -> thread_opts
        _ -> nil
      end

    overrides = Overrides.derived_overrides(opts, thread_opts)

    if match?(%{web_search_mode: :indexed}, thread_opts),
      do: List.keydelete(overrides, "web_search", 0),
      else: overrides
  end

  defp build_env(%ExecOptions{
         codex_opts: %Options{governed_authority: %GovernedAuthority{} = authority}
       }),
       do: GovernedAuthority.child_env(authority)

  defp build_env(%ExecOptions{codex_opts: %Options{} = opts, env: env} = exec_opts) do
    if remote_exec?(exec_opts) do
      RuntimeEnv.base_overrides(nil, nil) |> Map.merge(env)
    else
      RuntimeEnv.base_overrides(opts.api_key, opts.base_url)
      |> Map.merge(payload_env_overrides(opts), fn _key, _base, payload -> payload end)
      |> Map.merge(env, fn _key, _base, custom -> custom end)
    end
  end

  defp validate_governed_runtime(
         %ExecOptions{codex_opts: %Options{governed_authority: authority} = opts} = exec_opts,
         config_values
       ) do
    env = build_env(exec_opts)

    with :ok <- GovernedAuthority.validate_current(authority),
         :ok <-
           GovernedAuthority.validate_execution_surface(authority, exec_opts.execution_surface),
         :ok <- GovernedAuthority.validate_clear_env(authority, exec_opts.clear_env?, :exec),
         :ok <- GovernedAuthority.validate_runtime_env(authority, env),
         :ok <- GovernedAuthority.reject_config_overrides(authority, config_values, :exec) do
      GovernedAuthority.validate_command_override(authority, opts.codex_path_override, :exec)
    end
  end

  defp attachment_paths(attachments) do
    attachments
    |> List.wrap()
    |> Enum.flat_map(fn
      %Attachment{path: path} when is_binary(path) and path != "" -> [path]
      _attachment -> []
    end)
  end

  defp resume_args(%{thread_id: thread_id}) when is_binary(thread_id), do: ["resume", thread_id]
  defp resume_args(%{resume: :last}), do: ["resume", "--last"]
  defp resume_args(_), do: []

  defp sandbox_mode(:strict), do: "read-only"
  defp sandbox_mode(:default), do: nil
  defp sandbox_mode(:permissive), do: "danger-full-access"
  defp sandbox_mode(:read_only), do: "read-only"
  defp sandbox_mode(:workspace_write), do: "workspace-write"
  defp sandbox_mode(:danger_full_access), do: "danger-full-access"
  defp sandbox_mode(:external_sandbox), do: "external-sandbox"
  defp sandbox_mode({:external_sandbox, _network_access}), do: "external-sandbox"
  defp sandbox_mode("read-only"), do: "read-only"
  defp sandbox_mode("workspace-write"), do: "workspace-write"
  defp sandbox_mode("danger-full-access"), do: "danger-full-access"
  defp sandbox_mode("external-sandbox"), do: "external-sandbox"
  defp sandbox_mode(nil), do: nil
  defp sandbox_mode(value) when is_binary(value), do: value
  defp sandbox_mode(_), do: nil

  defp exec_opt(%ExecOptions{} = exec_opts, key) when is_atom(key) do
    case fetch_turn_opt(exec_opts.turn_opts, key) do
      nil -> fetch_thread_opt(exec_opts.thread, key)
      value -> value
    end
  end

  defp payload_oss?(%ExecOptions{codex_opts: %Options{} = opts} = exec_opts) do
    case payload_provider_backend(opts.model_payload) do
      backend when backend in [:oss, "oss"] -> true
      _ -> exec_opt(exec_opts, :oss) == true
    end
  end

  defp payload_local_provider(%ExecOptions{codex_opts: %Options{} = opts} = exec_opts) do
    case payload_backend_metadata(opts.model_payload) do
      %{"oss_provider" => provider} when is_binary(provider) and provider != "" ->
        provider

      _ ->
        exec_opt(exec_opts, :local_provider)
    end
  end

  defp payload_config_values(%ExecOptions{codex_opts: %Options{} = opts}) do
    opts.model_payload
    |> payload_backend_metadata()
    |> Map.get("config_values", [])
    |> List.wrap()
    |> Enum.filter(&(is_binary(&1) and &1 != ""))
  end

  defp payload_env_overrides(%Options{model_payload: payload}) do
    payload
    |> case do
      payload when is_map(payload) ->
        Map.get(payload, :env_overrides, Map.get(payload, "env_overrides", %{}))

      _ ->
        %{}
    end
    |> case do
      env when is_map(env) ->
        Map.new(env, fn {key, value} -> {to_string(key), to_string(value)} end)

      _ ->
        %{}
    end
  end

  defp payload_backend_metadata(payload) when is_map(payload) do
    Map.get(payload, :backend_metadata, Map.get(payload, "backend_metadata", %{}))
    |> case do
      metadata when is_map(metadata) -> metadata
      _ -> %{}
    end
  end

  defp payload_backend_metadata(_payload), do: %{}

  defp payload_provider_backend(payload) when is_map(payload) do
    Map.get(payload, :provider_backend, Map.get(payload, "provider_backend"))
  end

  defp payload_provider_backend(_payload), do: nil

  defp fetch_turn_opt(%{} = opts, key) when is_atom(key) do
    case Map.fetch(opts, key) do
      {:ok, value} ->
        value

      :error ->
        case Map.fetch(opts, Atom.to_string(key)) do
          {:ok, value} -> value
          :error -> nil
        end
    end
  end

  defp fetch_thread_opt(%{thread_opts: %Codex.Thread.Options{} = opts}, key) when is_atom(key) do
    case Map.fetch(opts, key) do
      {:ok, value} -> value
      :error -> nil
    end
  end

  defp fetch_thread_opt(_thread, _key), do: nil

  defp normalize_option_string(nil), do: nil
  defp normalize_option_string(value) when is_atom(value), do: Atom.to_string(value)
  defp normalize_option_string(value) when is_binary(value) and value != "", do: value
  defp normalize_option_string(_value), do: nil

  defp normalize_string_list(values) when is_list(values) do
    Enum.filter(values, &(is_binary(&1) and &1 != ""))
  end

  defp normalize_string_list(_values), do: []

  defp normalize_prompt(value) when is_binary(value) and value != "", do: value
  defp normalize_prompt(_value), do: nil

  defp config_values_from_cli_args(args) when is_list(args) do
    args
    |> Enum.chunk_every(2)
    |> Enum.flat_map(fn
      ["--config", value] -> [value]
      _other -> []
    end)
  end

  defp transport_stderr_buffer_size(%ExecOptions{max_stderr_buffer_bytes: nil}), do: 262_145

  defp transport_stderr_buffer_size(%ExecOptions{max_stderr_buffer_bytes: max_bytes})
       when is_integer(max_bytes) and max_bytes > 0 do
    max_bytes + 1
  end

  defp transport_stderr_buffer_size(_exec_opts), do: 262_145

  defp exit_code(exit) do
    case CoreProcessExit.status(exit) do
      :success -> 0
      :exit -> core_exit_code(exit)
      :signal -> normalized_exit_code(exit)
      _other -> core_exit_code(exit)
    end
  end

  defp core_exit_code(exit) do
    case CoreProcessExit.code(exit) do
      code when is_integer(code) -> code
      _other -> -1
    end
  end

  defp normalized_exit_code(exit) do
    case ProcessExit.exit_status(exit) do
      {:ok, status} -> status
      :unknown -> -1
    end
  end

  defp exit_message(exit) do
    code = CoreProcessExit.code(exit)
    status = CoreProcessExit.status(exit)
    signal = CoreProcessExit.signal(exit)
    reason = CoreProcessExit.reason(exit)

    cond do
      status == :exit and is_integer(code) ->
        "codex executable exited with status #{code}"

      status == :signal ->
        "codex executable exited due to signal #{inspect(signal)}"

      true ->
        "codex executable exited: #{inspect(reason)}"
    end
  end

  defp normalize_reason_code(nil), do: nil
  defp normalize_reason_code(code) when is_atom(code), do: code

  defp normalize_reason_code(code) when is_binary(code) do
    normalized =
      code
      |> String.downcase()
      |> String.replace("-", "_")

    Map.get(@known_reason_codes, normalized, :provider_error)
  end

  defp retryable_exit?(exit), do: Codex.TransportError.retryable_status?(exit_code(exit))
end
