defmodule Codex.Transport.AppServer do
  @moduledoc false

  @behaviour Codex.Transport

  alias Codex.AppServer
  alias Codex.AppServer.ApprovalRequest
  alias Codex.AppServer.Approvals, as: AppServerApprovals
  alias Codex.AppServer.Connection
  alias Codex.AppServer.NotificationAdapter
  alias Codex.Config.Overrides
  alias Codex.Events
  alias Codex.Models
  alias Codex.Options
  alias Codex.Protocol.RequestUserInput.Question, as: RequestUserInputQuestion
  alias Codex.Thread
  alias Codex.Transport.Support
  alias Codex.Turn.Result

  @cancel_registration :__codex_app_server_cancel_registration__

  @impl true
  def run_turn(%Thread{transport: {:app_server, _pid}} = thread, input, turn_opts)
      when is_binary(input) or is_list(input) do
    turn_opts = Support.normalize_turn_opts(turn_opts)

    Support.with_retry_and_rate_limit(
      fn -> run_turn_once(thread, input, turn_opts) end,
      thread.thread_opts,
      turn_opts
    )
  end

  @impl true
  def run_turn_streamed(%Thread{transport: {:app_server, conn}} = thread, input, turn_opts)
      when (is_binary(input) or is_list(input)) and is_pid(conn) do
    turn_opts = Support.normalize_turn_opts(turn_opts)

    Support.with_retry_and_rate_limit(
      fn -> run_turn_streamed_once(thread, input, turn_opts) end,
      thread.thread_opts,
      turn_opts
    )
  end

  defp run_turn_once(%Thread{} = thread, input, turn_opts) do
    with {:ok, stream} <- run_turn_streamed_once(thread, input, turn_opts) do
      events = Enum.to_list(stream)

      schema = select_turn_opt(turn_opts, :output_schema, thread.thread_opts.output_schema)
      structured? = not is_nil(schema)

      {updated_thread, final_response, usage} =
        Thread.reduce_events(thread, events, %{structured_output?: structured?})

      updated_thread =
        updated_thread
        |> Map.put(:usage, usage || thread.usage)
        |> Map.put(:pending_tool_outputs, [])
        |> Map.put(:pending_tool_failures, [])

      result = %Result{
        thread: updated_thread,
        events: events,
        final_response: final_response,
        usage: usage,
        raw: %{transport: :app_server, structured_output?: structured?},
        attempts: 1,
        last_response_id: Thread.last_response_id(events)
      }

      case Thread.extract_turn_failure(events) do
        {:error, err} -> {:error, {:turn_failed, err}}
        :ok -> {:ok, result}
      end
    end
  end

  defp run_turn_streamed_once(%Thread{transport: {:app_server, conn}} = thread, input, turn_opts) do
    :ok = register_cancel_action(turn_opts, fn -> AppServer.disconnect(conn) end)

    with {:ok, thread_id, started_event, thread_start_raw} <- ensure_thread(conn, thread),
         :ok <- Connection.subscribe(conn, thread_id: thread_id),
         {:ok, turn_id, turn_started_event, turn_start_raw} <-
           start_turn(conn, thread, thread_id, input, turn_opts),
         :ok <-
           register_cancel_action(
             turn_opts,
             turn_interrupt_action(conn, thread_id, turn_id)
           ) do
      thread = %Thread{thread | thread_id: thread_id}

      stream =
        Stream.resource(
          fn ->
            %{
              conn: conn,
              thread_id: thread_id,
              turn_id: turn_id,
              thread: thread,
              done?: false,
              buffer: [started_event, turn_started_event],
              raw: %{thread_start: thread_start_raw, turn_start: turn_start_raw},
              completion_timeout_ms: completion_timeout_ms(turn_opts),
              cancel_registration: cancel_registration(turn_opts)
            }
          end,
          &next_event/1,
          &finish_stream/1
        )

      {:ok, stream}
    else
      {:error, _} = error ->
        Connection.unsubscribe(conn)
        clear_cancel_action(turn_opts)
        error
    end
  end

  defp turn_interrupt_action(conn, thread_id, turn_id) do
    fn ->
      case AppServer.turn_interrupt(conn, thread_id, turn_id) do
        :ok -> :ok
        {:error, _reason} -> AppServer.disconnect(conn)
      end
    end
  end

  defp finish_stream(%{conn: conn, cancel_registration: registration}) do
    Connection.unsubscribe(conn)
    register_cancel_action(registration, nil)
  end

  defp cancel_registration(turn_opts) do
    fetch_opt(turn_opts, @cancel_registration)
  end

  defp clear_cancel_action(turn_opts) do
    register_cancel_action(turn_opts, nil)
  end

  defp register_cancel_action(turn_opts, action) when is_map(turn_opts) do
    turn_opts
    |> cancel_registration()
    |> register_cancel_action(action)
  end

  defp register_cancel_action(registration, action) when is_function(registration, 1) do
    registration.(action)
    :ok
  end

  defp register_cancel_action(_registration, _action), do: :ok

  @impl true
  def interrupt(%Thread{transport: {:app_server, conn}, thread_id: thread_id}, turn_id)
      when is_pid(conn) and is_binary(turn_id) do
    if is_binary(thread_id) and thread_id != "" do
      AppServer.turn_interrupt(conn, thread_id, turn_id)
    else
      {:error, :missing_thread_id}
    end
  end

  defp completion_timeout_ms(%{} = turn_opts) do
    turn_opts
    |> Map.get(:completion_timeout_ms, Map.get(turn_opts, "completion_timeout_ms"))
    |> case do
      value when is_integer(value) and value > 0 -> value
      _ -> 300_000
    end
  end

  defp ensure_thread(conn, %Thread{} = thread) do
    params = thread_start_params(thread, :start)

    if is_binary(thread.thread_id) and thread.thread_id != "" do
      resume_thread(conn, thread.thread_id, thread_start_params(thread, :resume))
    else
      start_thread(conn, params)
    end
  end

  defp resume_thread(conn, thread_id, params) do
    case AppServer.thread_resume(conn, thread_id, params) do
      {:ok, response} ->
        thread_map = get_in(response, ["thread"]) || %{}

        {:ok, thread_id, %Events.ThreadStarted{thread_id: thread_id, metadata: thread_map},
         response}

      {:error, _} = error ->
        error
    end
  end

  defp start_thread(conn, params) do
    case AppServer.thread_start(conn, params) do
      {:ok, response} ->
        thread_map = get_in(response, ["thread"]) || %{}
        thread_id = Map.get(thread_map, "id") || ""

        {:ok, thread_id, %Events.ThreadStarted{thread_id: thread_id, metadata: thread_map},
         response}

      {:error, _} = error ->
        error
    end
  end

  defp thread_start_params(%Thread{} = thread, mode) do
    config =
      thread.thread_opts.config
      |> normalize_config()
      |> Overrides.merge_config(thread.codex_opts, thread.thread_opts)
      |> maybe_apply_reasoning_effort(thread, mode)

    model =
      thread.thread_opts.model ||
        default_model(thread, mode)

    approval_policy = app_server_approval_policy(thread.thread_opts)
    sandbox = app_server_sandbox(thread.thread_opts)

    %{}
    |> maybe_put(:model, model)
    |> maybe_put(
      :model_provider,
      thread.thread_opts.model_provider || default_model_provider(thread)
    )
    |> maybe_put(:allow_provider_model_fallback, thread.thread_opts.allow_provider_model_fallback)
    |> maybe_put(:working_directory, thread.thread_opts.working_directory)
    |> maybe_put(:runtime_workspace_roots, thread.thread_opts.runtime_workspace_roots)
    |> maybe_put(:approval_policy, approval_policy)
    |> maybe_put(:approvals_reviewer, thread.thread_opts.approvals_reviewer)
    |> maybe_put(:sandbox, sandbox)
    |> maybe_put(:permission_profile, thread.thread_opts.permission_profile)
    |> maybe_put(:config, config)
    |> maybe_put(:base_instructions, thread.thread_opts.base_instructions)
    |> maybe_put(:developer_instructions, thread.thread_opts.developer_instructions)
    |> maybe_put(:personality, thread.thread_opts.personality)
    |> maybe_put(:dynamic_tools, thread.thread_opts.dynamic_tools)
    |> maybe_put(:history_mode, thread.thread_opts.history_mode)
    |> maybe_put(:thread_source, thread.thread_opts.thread_source)
    |> maybe_put(:selected_capability_roots, thread.thread_opts.selected_capability_roots)
    |> maybe_put(:environments, thread.thread_opts.environments)
    |> maybe_put(:experimental_raw_events, thread.thread_opts.experimental_raw_events)
    |> maybe_put(:persist_extended_history, thread.thread_opts.persist_extended_history)
    |> maybe_put_for_mode(:initial_turns_page, thread.thread_opts.initial_turns_page, mode, [
      :resume
    ])
    |> maybe_put_for_mode(:ephemeral, thread.thread_opts.ephemeral, mode, [:start])
    |> maybe_put_for_mode(:service_name, thread.thread_opts.service_name, mode, [:start])
    |> maybe_put_for_mode(:service_tier, thread.thread_opts.service_tier, mode, [:start, :resume])
  end

  defp start_turn(conn, %Thread{} = thread, thread_id, input, turn_opts) do
    opts = turn_start_opts(thread, turn_opts)

    case AppServer.turn_start(conn, thread_id, input, opts) do
      {:ok, response} ->
        turn_id = get_in(response, ["turn", "id"]) || ""

        {:ok, turn_id, %Events.TurnStarted{thread_id: thread_id, turn_id: turn_id}, response}

      {:error, _} = error ->
        error
    end
  end

  defp turn_start_opts(%Thread{} = thread, turn_opts) do
    []
    |> maybe_put_kw(:client_user_message_id, fetch_opt(turn_opts, :client_user_message_id))
    |> maybe_put_kw(:cwd, select_turn_opt(turn_opts, :cwd, thread.thread_opts.working_directory))
    |> maybe_put_kw(:runtime_workspace_roots, fetch_opt(turn_opts, :runtime_workspace_roots))
    |> maybe_put_kw(:model, select_turn_opt(turn_opts, :model, thread.thread_opts.model))
    |> maybe_put_kw(
      :approval_policy,
      select_turn_opt(turn_opts, :approval_policy, app_server_approval_policy(thread.thread_opts))
    )
    |> maybe_put_kw(
      :approvals_reviewer,
      select_turn_opt(turn_opts, :approvals_reviewer, thread.thread_opts.approvals_reviewer)
    )
    |> maybe_put_kw(
      :sandbox_policy,
      select_turn_opt(turn_opts, :sandbox_policy, thread.thread_opts.sandbox_policy)
    )
    |> maybe_put_kw(
      :permission_profile,
      select_turn_opt(turn_opts, :permission_profile, thread.thread_opts.permission_profile)
    )
    |> maybe_put_kw(:cyber_access_program, fetch_opt(turn_opts, :cyber_access_program))
    |> maybe_put_kw(:effort, fetch_opt(turn_opts, :effort))
    |> maybe_put_kw(:summary, fetch_opt(turn_opts, :summary))
    |> maybe_put_kw(:additional_context, fetch_opt(turn_opts, :additional_context))
    |> maybe_put_kw(
      :personality,
      select_turn_opt(turn_opts, :personality, thread.thread_opts.personality)
    )
    |> maybe_put_kw(
      :output_schema,
      select_turn_opt(turn_opts, :output_schema, thread.thread_opts.output_schema)
    )
    |> maybe_put_kw(
      :collaboration_mode,
      select_turn_opt(turn_opts, :collaboration_mode, thread.thread_opts.collaboration_mode)
    )
    |> maybe_put_kw(
      :service_tier,
      select_turn_opt(turn_opts, :service_tier, thread.thread_opts.service_tier)
    )
    |> maybe_put_kw(:environments, fetch_opt(turn_opts, :environments))
  end

  defp select_turn_opt(turn_opts, key, fallback) do
    case fetch_opt(turn_opts, key) do
      nil -> fallback
      value -> value
    end
  end

  defp app_server_approval_policy(%{ask_for_approval: nil, full_auto: true}),
    do: :on_request

  defp app_server_approval_policy(thread_opts), do: thread_opts.ask_for_approval

  defp app_server_sandbox(%{sandbox: :default, full_auto: true}), do: :workspace_write
  defp app_server_sandbox(thread_opts), do: thread_opts.sandbox

  defp next_event(%{done?: true} = state), do: {:halt, state}

  defp next_event(%{buffer: [event | rest]} = state),
    do: {[event], %{state | buffer: rest}}

  defp next_event(%{completion_timeout_ms: timeout_ms} = state) do
    receive do
      {:codex_notification, method, params} ->
        handle_notification_message(state, method, params)

      {:codex_request, id, method, params} ->
        handle_request_message(state, id, method, params)
    after
      timeout_ms ->
        {:halt, state}
    end
  end

  defp handle_notification_message(state, method, params) do
    if notification_matches?(state, method, params) do
      {:ok, event} = NotificationAdapter.to_event(method, params)
      {[event], %{state | done?: turn_completed_for_stream?(state, event)}}
    else
      next_event(state)
    end
  end

  defp handle_request_message(state, id, method, params) do
    if approval_request_matches?(state, method, params) do
      state
      |> maybe_auto_respond_request(id, method, params)
      |> case do
        :continue -> request_event_or_continue(state, id, method, params)
        other -> other
      end
    else
      request_event_or_continue(state, id, method, params)
    end
  end

  defp maybe_auto_respond_request(state, id, method, params) do
    case AppServerApprovals.maybe_auto_respond(state.conn, state.thread, id, method, params) do
      :ok -> next_event(state)
      :ignore -> :continue
    end
  end

  defp request_event_or_continue(state, id, method, params) do
    case request_event(state, id, method, params) do
      {:ok, event} -> {[event], state}
      :ignore -> next_event(state)
    end
  end

  defp turn_completed_for_stream?(state, event) do
    match?(%Events.TurnCompleted{}, event) and
      Map.get(event, :thread_id) == state.thread_id and
      Map.get(event, :turn_id) == state.turn_id
  end

  defp request_event(%{thread_id: thread_id, turn_id: turn_id}, id, method, %{} = params)
       when is_binary(method) do
    if correlated_request_method?(method) and not request_ids_match?(thread_id, turn_id, params) do
      :ignore
    else
      build_request_event(id, method, params)
    end
  end

  defp request_event(_state, _id, _method, _params), do: :ignore

  defp normalize_config(nil), do: nil
  defp normalize_config(%{} = config) when map_size(config) == 0, do: nil
  defp normalize_config(%{} = config), do: config
  defp normalize_config(_), do: nil

  defp maybe_apply_reasoning_effort(
         config,
         %Thread{codex_opts: %Options{reasoning_effort: nil}},
         _mode
       ),
       do: config

  defp maybe_apply_reasoning_effort(
         config,
         %Thread{codex_opts: %Options{reasoning_effort: effort}},
         :start
       ) do
    config = config || %{}

    if has_reasoning_effort?(config) do
      config
    else
      Map.put(config, "model_reasoning_effort", Models.reasoning_effort_to_string(effort))
    end
  end

  defp maybe_apply_reasoning_effort(config, _thread, _mode), do: config

  defp has_reasoning_effort?(%{} = config) do
    Map.has_key?(config, "model_reasoning_effort") ||
      Map.has_key?(config, :model_reasoning_effort)
  end

  defp default_model(%Thread{codex_opts: %Options{} = opts}, :start),
    do: Options.execution_model(opts)

  defp default_model(_thread, _mode), do: nil

  defp default_model_provider(%Thread{codex_opts: %Options{model_payload: payload}})
       when is_map(payload) do
    metadata =
      Map.get(payload, :backend_metadata, Map.get(payload, "backend_metadata", %{}))
      |> case do
        value when is_map(value) -> value
        _ -> %{}
      end

    case Map.get(payload, :provider_backend, Map.get(payload, "provider_backend")) do
      backend when backend in [:oss, "oss"] ->
        Map.get(metadata, "oss_provider")

      backend when backend in [:model_provider, "model_provider"] ->
        Map.get(metadata, "model_provider")

      _ ->
        nil
    end
  end

  defp default_model_provider(_thread), do: nil

  defp approval_request_matches?(%{thread_id: thread_id, turn_id: turn_id}, method, params)
       when is_binary(method) and is_map(params) do
    approval_request_method?(method) and request_ids_match?(thread_id, turn_id, params)
  end

  defp approval_request_matches?(_state, _method, _params), do: false

  defp approval_request_method?(method),
    do:
      method in [
        "item/commandExecution/requestApproval",
        "item/fileChange/requestApproval",
        "item/permissions/requestApproval"
      ]

  defp correlated_request_method?(method) do
    method in [
      "item/commandExecution/requestApproval",
      "item/fileChange/requestApproval",
      "item/tool/requestUserInput",
      "item/tool/request_user_input",
      "mcpServer/elicitation/request",
      "item/permissions/requestApproval",
      "item/tool/call",
      "currentTime/read"
    ]
  end

  defp user_input_request_method?(method),
    do: method in ["item/tool/requestUserInput", "item/tool/request_user_input"]

  defp request_user_input_event(id, %{} = params) do
    questions =
      params
      |> fetch_any(["questions", :questions])
      |> normalize_request_user_input_questions()

    %Events.RequestUserInput{
      id: id,
      thread_id: fetch_any(params, ["threadId", "thread_id"]),
      turn_id: fetch_any(params, ["turnId", "turn_id"]),
      item_id: fetch_any(params, ["itemId", "item_id"]),
      questions: questions
    }
  end

  defp build_request_event(id, method, params) do
    if user_input_request_method?(method) do
      {:ok, request_user_input_event(id, params)}
    else
      do_build_request_event(id, method, params)
    end
  end

  defp do_build_request_event(id, "mcpServer/elicitation/request", %{} = params) do
    request =
      params
      |> deep_stringify_keys()
      |> Map.drop(["threadId", "thread_id", "turnId", "turn_id", "serverName", "server_name"])

    {:ok,
     %Events.McpElicitationRequested{
       id: id,
       thread_id: fetch_any(params, ["threadId", "thread_id"]) || "",
       turn_id: fetch_any(params, ["turnId", "turn_id"]),
       server_name: fetch_any(params, ["serverName", "server_name"]) || "",
       request_mode: Map.get(request, "mode"),
       message: Map.get(request, "message"),
       request: request
     }}
  end

  defp do_build_request_event(id, "item/permissions/requestApproval", %{} = params) do
    fields = ApprovalRequest.permissions_fields(params)

    {:ok,
     %Events.PermissionsApprovalRequested{
       id: id,
       thread_id: fields.thread_id,
       turn_id: fields.turn_id,
       item_id: fields.item_id,
       reason: fields.reason,
       permissions: fields.permissions
     }}
  end

  defp do_build_request_event(id, "item/commandExecution/requestApproval", %{} = params) do
    fields = ApprovalRequest.command_fields(params)

    {:ok,
     %Events.CommandApprovalRequested{
       id: id,
       thread_id: fields.thread_id,
       turn_id: fields.turn_id,
       item_id: fields.item_id,
       approval_id: fields.approval_id,
       reason: fields.reason,
       command: fields.command,
       cwd: fields.cwd,
       command_actions: fields.command_actions,
       network_approval_context: fields.network_approval_context,
       additional_permissions: fields.additional_permissions,
       skill_metadata: fields.skill_metadata,
       proposed_execpolicy_amendment: fields.proposed_execpolicy_amendment,
       proposed_network_policy_amendments: fields.proposed_network_policy_amendments,
       available_decisions: fields.available_decisions
     }}
  end

  defp do_build_request_event(id, "item/fileChange/requestApproval", %{} = params) do
    fields = ApprovalRequest.file_fields(params)

    {:ok,
     %Events.FileApprovalRequested{
       id: id,
       thread_id: fields.thread_id,
       turn_id: fields.turn_id,
       item_id: fields.item_id,
       reason: fields.reason,
       grant_root: fields.grant_root
     }}
  end

  defp do_build_request_event(id, "item/tool/call", %{} = params) do
    {:ok,
     %Events.DynamicToolCallRequested{
       id: id,
       thread_id: fetch_any(params, ["threadId", "thread_id"]) || "",
       turn_id: fetch_any(params, ["turnId", "turn_id"]) || "",
       call_id: fetch_any(params, ["callId", "call_id"]) || "",
       tool_name: fetch_any(params, ["tool", :tool]) || "",
       arguments: fetch_any(params, ["arguments", :arguments])
     }}
  end

  defp do_build_request_event(id, "account/chatgptAuthTokens/refresh", %{} = params) do
    {:ok,
     %Events.ChatgptAuthTokensRefreshRequested{
       id: id,
       reason: fetch_any(params, ["reason", :reason]) || "",
       previous_account_id:
         fetch_any(params, ["previousAccountId", "previous_account_id", :previous_account_id])
     }}
  end

  defp do_build_request_event(id, "attestation/generate", %{}) do
    {:ok, %Events.AttestationGenerateRequested{id: id}}
  end

  defp do_build_request_event(id, "currentTime/read", %{} = params) do
    {:ok,
     %Events.CurrentTimeReadRequested{
       id: id,
       thread_id: fetch_any(params, ["threadId", "thread_id"]) || ""
     }}
  end

  defp do_build_request_event(_id, _method, _params), do: :ignore

  defp normalize_request_user_input_questions(nil), do: []

  defp normalize_request_user_input_questions(questions) when is_list(questions) do
    Enum.map(questions, fn question ->
      question
      |> normalize_request_user_input_question()
      |> RequestUserInputQuestion.from_map()
    end)
  end

  defp normalize_request_user_input_questions(_), do: []

  defp normalize_request_user_input_question(%{} = question) do
    deep_stringify_keys(question)
  end

  defp normalize_request_user_input_question(other), do: deep_stringify_keys(other)

  defp deep_stringify_keys(value), do: ApprovalRequest.deep_stringify_keys(value)

  defp request_ids_match?(thread_id, turn_id, params) do
    request_thread_id =
      fetch_any(params, ["threadId", "thread_id"]) || get_in(params, ["thread", "id"])

    request_turn_id = fetch_any(params, ["turnId", "turn_id"])

    matches_id?(thread_id, request_thread_id) and matches_id?(turn_id, request_turn_id)
  end

  defp notification_matches?(%{thread_id: thread_id, turn_id: turn_id}, method, params)
       when is_binary(method) and is_map(params) do
    params_thread_id =
      fetch_any(params, ["threadId", "thread_id"]) || get_in(params, ["thread", "id"])

    params_turn_id =
      fetch_any(params, ["turnId", "turn_id"]) || get_in(params, ["turn", "id"])

    matches_id?(thread_id, params_thread_id) and matches_id?(turn_id, params_turn_id)
  end

  defp notification_matches?(_state, _method, _params), do: false

  defp fetch_opt(%{} = map, key) when is_atom(key) do
    fetch_any(map, [key, Atom.to_string(key)])
  end

  defp fetch_any(%{} = map, keys) when is_list(keys) do
    Enum.find_value(keys, &Map.get(map, &1))
  end

  defp matches_id?(_expected, nil), do: true
  defp matches_id?(_expected, ""), do: true
  defp matches_id?(expected, expected), do: true
  defp matches_id?(_expected, _actual), do: false

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp maybe_put_for_mode(map, key, value, mode, allowed_modes) do
    if mode in allowed_modes do
      maybe_put(map, key, value)
    else
      map
    end
  end

  defp maybe_put_kw(list, _key, nil), do: list
  defp maybe_put_kw(list, _key, ""), do: list
  defp maybe_put_kw(list, key, value), do: Keyword.put(list, key, value)
end
