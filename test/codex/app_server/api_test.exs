defmodule Codex.AppServer.ApiTest do
  use ExUnit.Case, async: true

  alias Codex.AppServer
  alias Codex.AppServer.Connection
  alias Codex.AppServer.Protocol
  alias Codex.Options
  alias Codex.Protocol.Plugin
  alias Codex.TestSupport.AppServerSubprocess

  setup do
    harness =
      AppServerSubprocess.new!(owner: self())
      |> AppServerSubprocess.put_current!()

    on_exit(fn -> AppServerSubprocess.cleanup(harness) end)

    {:ok, base_opts} = Options.new(%{api_key: "test"})
    codex_opts = AppServerSubprocess.codex_opts(base_opts, harness)

    {:ok, conn} =
      Connection.start_link(codex_opts,
        process_env: AppServerSubprocess.process_env(harness),
        init_timeout_ms: 200
      )

    :ok = AppServerSubprocess.attach(harness, conn)
    assert_receive {:app_server_subprocess_started, ^conn, _os_pid}
    assert_receive {:app_server_subprocess_send, ^conn, init_line}
    assert {:ok, %{"id" => 0}} = Jason.decode(init_line)

    :ok =
      AppServerSubprocess.send_stdout(
        Protocol.encode_response(0, %{"userAgent" => "codex/0.0.0"})
      )

    assert :ok == Connection.await_ready(conn, 200)
    assert_receive {:app_server_subprocess_send, ^conn, _initialized_line}

    {:ok, conn: conn}
  end

  test "turn_start/4 encodes UserInput blocks", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", [
          %{type: :text, text: "hi"},
          %{type: :local_image, path: "/tmp/a.png"}
        ])
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"

    assert [
             %{"type" => "text", "text" => "hi"},
             %{"type" => "localImage", "path" => "/tmp/a.png"}
           ] = params["input"]

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn_start/4 encodes sandbox policy overrides", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi",
          sandbox_policy: %{
            type: :workspace_write,
            writable_roots: ["/tmp"],
            network_access: true
          }
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert %{
             "type" => "workspaceWrite",
             "writableRoots" => ["/tmp"],
             "networkAccess" => true
           } = params["sandboxPolicy"]

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "thread_resume/3 encodes history and path", %{conn: conn} do
    history = [%{"type" => "ghost_snapshot", "ghost_commit" => %{"id" => "ghost_1"}}]

    task =
      Task.async(fn ->
        AppServer.thread_resume(conn, "thr_1", history: history, path: "/tmp/rollout.jsonl")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/resume", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["history"] == history
    assert params["path"] == "/tmp/rollout.jsonl"

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{"thread" => %{"id" => "thr_1"}})
    )

    assert {:ok, %{"thread" => %{"id" => "thr_1"}}} = Task.await(task, 200)
  end

  test "thread_start/2 encodes none personality from atom", %{conn: conn} do
    task = Task.async(fn -> AppServer.thread_start(conn, personality: :none) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["personality"] == "none"

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"thread" => %{}}))

    assert {:ok, %{"thread" => _}} = Task.await(task, 200)
  end

  test "thread_start/2 encodes current upstream experimental thread params", %{conn: conn} do
    environments = [%{"environmentId" => "env_1", "cwd" => "file:///workspace"}]

    selected_capability_roots = [
      %{
        "id" => "root_1",
        "location" => %{
          "type" => "environment",
          "environmentId" => "env_1",
          "path" => "file:///workspace/.codex/plugins/demo"
        }
      }
    ]

    task =
      Task.async(fn ->
        AppServer.thread_start(conn,
          allow_provider_model_fallback: true,
          runtime_workspace_roots: ["/workspace"],
          history_mode: :paginated,
          thread_source: :user,
          environments: environments,
          selected_capability_roots: selected_capability_roots
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["allowProviderModelFallback"] == true
    assert params["runtimeWorkspaceRoots"] == ["/workspace"]
    assert params["historyMode"] == "paginated"
    assert params["threadSource"] == "user"
    assert params["environments"] == environments
    assert params["selectedCapabilityRoots"] == selected_capability_roots

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"thread" => %{}}))

    assert {:ok, %{"thread" => _}} = Task.await(task, 200)
  end

  test "upstream fixture documents thread start permissions wire shape" do
    fixture =
      "test/fixtures/upstream/cfead68e5/thread_start_permissions_request.json"
      |> File.read!()
      |> Jason.decode!()

    assert fixture["method"] == "thread/start"
    assert fixture["params"]["permissions"] == ":workspace"
    refute Map.has_key?(fixture["params"], "permissionProfile")
  end

  test "thread_resume/3 encodes none personality from string", %{conn: conn} do
    task = Task.async(fn -> AppServer.thread_resume(conn, "thr_1", personality: "none") end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/resume", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["personality"] == "none"

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"thread" => %{}}))

    assert {:ok, %{"thread" => _}} = Task.await(task, 200)
  end

  test "thread start and resume encode approvals reviewer", %{conn: conn} do
    start_task =
      Task.async(fn ->
        AppServer.thread_start(conn, approvals_reviewer: :auto_review)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, start_line}

    assert {:ok, %{"id" => start_id, "method" => "thread/start", "params" => start_params}} =
             Jason.decode(start_line)

    assert start_params["approvalsReviewer"] == "auto_review"

    AppServerSubprocess.send_stdout(Protocol.encode_response(start_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(start_task, 200)

    resume_task =
      Task.async(fn ->
        AppServer.thread_resume(conn, "thr_1", approvals_reviewer: :guardian_subagent)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, resume_line}

    assert {:ok, %{"id" => resume_id, "method" => "thread/resume", "params" => resume_params}} =
             Jason.decode(resume_line)

    assert resume_params["threadId"] == "thr_1"
    assert resume_params["approvalsReviewer"] == "guardian_subagent"

    AppServerSubprocess.send_stdout(Protocol.encode_response(resume_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(resume_task, 200)
  end

  test "thread and turn start encode granular approval policies with upstream external tagging",
       %{
         conn: conn
       } do
    approval_policy = %{
      type: :granular,
      sandbox_approval: true,
      rules: true,
      request_permissions: true
    }

    thread_task =
      Task.async(fn ->
        AppServer.thread_start(conn, approval_policy: approval_policy)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, thread_line}

    assert {:ok, %{"id" => thread_id, "method" => "thread/start", "params" => thread_params}} =
             Jason.decode(thread_line)

    assert thread_params["approvalPolicy"] == %{
             "granular" => %{
               "sandbox_approval" => true,
               "rules" => true,
               "skill_approval" => false,
               "request_permissions" => true,
               "mcp_elicitations" => false
             }
           }

    AppServerSubprocess.send_stdout(Protocol.encode_response(thread_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(thread_task, 200)

    turn_task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi", approval_policy: approval_policy)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, turn_line}

    assert {:ok, %{"id" => turn_id, "method" => "turn/start", "params" => turn_params}} =
             Jason.decode(turn_line)

    assert turn_params["threadId"] == "thr_1"
    assert turn_params["approvalPolicy"] == thread_params["approvalPolicy"]

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(turn_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(turn_task, 200)
  end

  test "experimental_feature_enablement_set/2 uses the upstream method and payload", %{
    conn: conn
  } do
    task =
      Task.async(fn ->
        AppServer.experimental_feature_enablement_set(conn, apps: true, plugins: false)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "experimentalFeature/enablement/set",
              "params" => params
            }} =
             Jason.decode(request_line)

    assert params == %{
             "enablement" => %{
               "apps" => true,
               "plugins" => false
             }
           }

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{"enablement" => params["enablement"]})
    )

    assert {:ok, %{"enablement" => %{"apps" => true, "plugins" => false}}} =
             Task.await(task, 200)
  end

  test "experimental_feature_enablement_set/2 allows an empty enablement map", %{
    conn: conn
  } do
    task =
      Task.async(fn ->
        AppServer.experimental_feature_enablement_set(conn, %{})
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "experimentalFeature/enablement/set",
              "params" => %{"enablement" => %{}}
            }} =
             Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"enablement" => %{}}))

    assert {:ok, %{"enablement" => %{}}} = Task.await(task, 200)
  end

  test "thread_start/2 rejects malformed granular approval policies without sending a request", %{
    conn: conn
  } do
    assert {:error, {:invalid_ask_for_approval, _reason}} =
             AppServer.thread_start(conn,
               approval_policy: %{granular: %{request_permissions: "yes"}}
             )

    refute_receive {:app_server_subprocess_send, ^conn, _request_line}, 50
  end

  test "thread_fork/3 encodes fork params", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.thread_fork(conn, "thr_1", path: "/tmp/rollout.jsonl", model: "gpt-5.3-codex")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/fork", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["path"] == "/tmp/rollout.jsonl"
    assert params["model"] == "gpt-5.3-codex"

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"thread" => %{}}))

    assert {:ok, %{"thread" => _}} = Task.await(task, 200)
  end

  test "thread_resume/3 and thread_fork/3 encode paginated-history params", %{conn: conn} do
    resume_task =
      Task.async(fn ->
        AppServer.thread_resume(conn, "thr_1",
          runtime_workspace_roots: ["/workspace"],
          initial_turns_page: %{limit: 10, sort_direction: :desc, items_view: :summary}
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, resume_line}

    assert {:ok, %{"id" => resume_id, "method" => "thread/resume", "params" => resume_params}} =
             Jason.decode(resume_line)

    assert resume_params["threadId"] == "thr_1"
    assert resume_params["runtimeWorkspaceRoots"] == ["/workspace"]

    assert resume_params["initialTurnsPage"] == %{
             "limit" => 10,
             "sortDirection" => "desc",
             "itemsView" => "summary"
           }

    AppServerSubprocess.send_stdout(Protocol.encode_response(resume_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(resume_task, 200)

    fork_task =
      Task.async(fn ->
        AppServer.thread_fork(conn, "thr_1",
          last_turn_id: "turn_7",
          runtime_workspace_roots: ["/workspace"],
          thread_source: "feature:automation"
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, fork_line}

    assert {:ok, %{"id" => fork_id, "method" => "thread/fork", "params" => fork_params}} =
             Jason.decode(fork_line)

    assert fork_params["threadId"] == "thr_1"
    assert fork_params["lastTurnId"] == "turn_7"
    assert fork_params["runtimeWorkspaceRoots"] == ["/workspace"]
    assert fork_params["threadSource"] == "feature:automation"

    AppServerSubprocess.send_stdout(Protocol.encode_response(fork_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(fork_task, 200)
  end

  test "thread_fork/3 does not inject startup history or duplicate context params", %{
    conn: conn
  } do
    task = Task.async(fn -> AppServer.thread_fork(conn, "thr_1") end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/fork", "params" => params}} =
             Jason.decode(request_line)

    assert params == %{"threadId" => "thr_1"}
    refute Map.has_key?(params, "history")
    refute Map.has_key?(params, "input")
    refute Map.has_key?(params, "baseInstructions")
    refute Map.has_key?(params, "developerInstructions")

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"thread" => %{}}))

    assert {:ok, %{"thread" => _}} = Task.await(task, 200)
  end

  test "thread start, resume, and fork encode service controls", %{conn: conn} do
    start_task =
      Task.async(fn ->
        AppServer.thread_start(conn,
          ephemeral: true,
          service_name: "codex-elixir-tests",
          service_tier: :flex
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, start_line}

    assert {:ok, %{"id" => start_id, "method" => "thread/start", "params" => start_params}} =
             Jason.decode(start_line)

    assert start_params["ephemeral"] == true
    assert start_params["serviceName"] == "codex-elixir-tests"
    assert start_params["serviceTier"] == "flex"

    AppServerSubprocess.send_stdout(Protocol.encode_response(start_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(start_task, 200)

    resume_task =
      Task.async(fn ->
        AppServer.thread_resume(conn, "thr_1", service_tier: "priority")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, resume_line}

    assert {:ok, %{"id" => resume_id, "method" => "thread/resume", "params" => resume_params}} =
             Jason.decode(resume_line)

    assert resume_params["threadId"] == "thr_1"
    assert resume_params["serviceTier"] == "priority"

    AppServerSubprocess.send_stdout(Protocol.encode_response(resume_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(resume_task, 200)

    fork_task =
      Task.async(fn ->
        AppServer.thread_fork(conn, "thr_1", ephemeral: true, service_tier: :auto)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, fork_line}

    assert {:ok, %{"id" => fork_id, "method" => "thread/fork", "params" => fork_params}} =
             Jason.decode(fork_line)

    assert fork_params["threadId"] == "thr_1"
    assert fork_params["ephemeral"] == true
    assert fork_params["serviceTier"] == "auto"

    AppServerSubprocess.send_stdout(Protocol.encode_response(fork_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(fork_task, 200)
  end

  test "thread start, resume, and fork encode permissions and history controls", %{
    conn: conn
  } do
    permission_profile = ":workspace"

    start_task =
      Task.async(fn ->
        AppServer.thread_start(conn,
          permission_profile: permission_profile,
          persist_extended_history: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, start_line}

    assert {:ok, %{"id" => start_id, "method" => "thread/start", "params" => start_params}} =
             Jason.decode(start_line)

    assert start_params["permissions"] == permission_profile
    refute Map.has_key?(start_params, "permissionProfile")
    assert start_params["persistExtendedHistory"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(start_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(start_task, 200)

    resume_task =
      Task.async(fn ->
        AppServer.thread_resume(conn, "thr_1",
          permissions: permission_profile,
          exclude_turns: true,
          persist_extended_history: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, resume_line}

    assert {:ok, %{"id" => resume_id, "method" => "thread/resume", "params" => resume_params}} =
             Jason.decode(resume_line)

    assert resume_params["permissions"] == permission_profile
    refute Map.has_key?(resume_params, "permissionProfile")
    assert resume_params["excludeTurns"] == true
    assert resume_params["persistExtendedHistory"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(resume_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(resume_task, 200)

    fork_task =
      Task.async(fn ->
        AppServer.thread_fork(conn, "thr_1",
          permissionProfile: permission_profile,
          exclude_turns: true,
          persist_extended_history: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, fork_line}

    assert {:ok, %{"id" => fork_id, "method" => "thread/fork", "params" => fork_params}} =
             Jason.decode(fork_line)

    assert fork_params["permissions"] == permission_profile
    refute Map.has_key?(fork_params, "permissionProfile")
    assert fork_params["excludeTurns"] == true
    assert fork_params["persistExtendedHistory"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(fork_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(fork_task, 200)
  end

  test "thread start rejects conflicting sandbox and permissions without sending a request", %{
    conn: conn
  } do
    assert {:error, {:conflicting_permissions, :sandbox}} =
             AppServer.thread_start(conn, permissions: ":workspace", sandbox: :read_only)

    refute_receive {:app_server_subprocess_send, ^conn, _request_line}, 50
  end

  test "thread and turn encode explicit service tier null and default sentinel", %{conn: conn} do
    start_task = Task.async(fn -> AppServer.thread_start(conn, service_tier: :default) end)

    assert_receive {:app_server_subprocess_send, ^conn, start_line}

    assert {:ok, %{"id" => start_id, "method" => "thread/start", "params" => start_params}} =
             Jason.decode(start_line)

    assert start_params["serviceTier"] == "default"

    AppServerSubprocess.send_stdout(Protocol.encode_response(start_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(start_task, 200)

    resume_task = Task.async(fn -> AppServer.thread_resume(conn, "thr_1", service_tier: nil) end)

    assert_receive {:app_server_subprocess_send, ^conn, resume_line}

    assert {:ok, %{"id" => resume_id, "method" => "thread/resume", "params" => resume_params}} =
             Jason.decode(resume_line)

    assert Map.has_key?(resume_params, "serviceTier")
    assert resume_params["serviceTier"] == nil

    AppServerSubprocess.send_stdout(Protocol.encode_response(resume_id, %{"thread" => %{}}))
    assert {:ok, %{"thread" => _}} = Task.await(resume_task, 200)

    turn_task = Task.async(fn -> AppServer.turn_start(conn, "thr_1", "hi", service_tier: nil) end)

    assert_receive {:app_server_subprocess_send, ^conn, turn_line}

    assert {:ok, %{"id" => turn_id, "method" => "turn/start", "params" => turn_params}} =
             Jason.decode(turn_line)

    assert Map.has_key?(turn_params, "serviceTier")
    assert turn_params["serviceTier"] == nil

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(turn_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(turn_task, 200)
  end

  test "thread_revert/3 encodes beforeTurnId", %{conn: conn} do
    task = Task.async(fn -> AppServer.thread_revert(conn, "thr_1", "turn_2") end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/revert", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["beforeTurnId"] == "turn_2"

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "ok"}))

    assert {:ok, %{"status" => "ok"}} = Task.await(task, 200)
  end

  test "thread_read/3 encodes includeTurns", %{conn: conn} do
    task = Task.async(fn -> AppServer.thread_read(conn, "thr_1", include_turns: true) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/read", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["includeTurns"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"thread" => %{}}))

    assert {:ok, %{"thread" => _}} = Task.await(task, 200)
  end

  test "thread_loaded_list/2 encodes cursor and limit", %{conn: conn} do
    task = Task.async(fn -> AppServer.thread_loaded_list(conn, cursor: "cursor", limit: 10) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/loaded/list", "params" => params}} =
             Jason.decode(request_line)

    assert params["cursor"] == "cursor"
    assert params["limit"] == 10

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "thread lifecycle wrappers encode current upstream params", %{conn: conn} do
    list_task =
      Task.async(fn ->
        AppServer.thread_list(conn,
          sort_key: :updated_at,
          archived: false,
          source_kinds: [:app_server, :sub_agent_review],
          cwd: "/tmp/project",
          search_term: "checkout"
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, list_line}

    assert {:ok, %{"id" => list_id, "method" => "thread/list", "params" => list_params}} =
             Jason.decode(list_line)

    assert list_params["sortKey"] == "updated_at"
    assert list_params["archived"] == false
    assert list_params["sourceKinds"] == ["appServer", "subAgentReview"]
    assert list_params["cwd"] == "/tmp/project"
    assert list_params["searchTerm"] == "checkout"

    AppServerSubprocess.send_stdout(Protocol.encode_response(list_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(list_task, 200)

    unsubscribe_task = Task.async(fn -> AppServer.thread_unsubscribe(conn, "thr_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, unsubscribe_line}

    assert {:ok,
            %{
              "id" => unsubscribe_id,
              "method" => "thread/unsubscribe",
              "params" => %{"threadId" => "thr_1"}
            }} = Jason.decode(unsubscribe_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(unsubscribe_id, %{"status" => "unsubscribed"})
    )

    assert {:ok, %{"status" => "unsubscribed"}} = Task.await(unsubscribe_task, 200)

    rename_task = Task.async(fn -> AppServer.thread_name_set(conn, "thr_1", "Renamed") end)
    assert_receive {:app_server_subprocess_send, ^conn, rename_line}

    assert {:ok,
            %{
              "id" => rename_id,
              "method" => "thread/name/set",
              "params" => %{"threadId" => "thr_1", "name" => "Renamed"}
            }} = Jason.decode(rename_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(rename_id, %{"status" => "ok"}))
    assert {:ok, %{"status" => "ok"}} = Task.await(rename_task, 200)

    metadata_task =
      Task.async(fn ->
        AppServer.thread_metadata_update(conn, "thr_1",
          git_info: %{sha: nil, branch: "main", origin_url: nil}
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, metadata_line}

    assert {:ok,
            %{
              "id" => metadata_id,
              "method" => "thread/metadata/update",
              "params" => metadata_params
            }} = Jason.decode(metadata_line)

    assert metadata_params["threadId"] == "thr_1"
    assert metadata_params["gitInfo"] == %{"sha" => nil, "branch" => "main", "originUrl" => nil}

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(metadata_id, %{"thread" => %{"id" => "thr_1"}})
    )

    assert {:ok, %{"thread" => %{"id" => "thr_1"}}} = Task.await(metadata_task, 200)

    unarchive_task = Task.async(fn -> AppServer.thread_unarchive(conn, "thr_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, unarchive_line}

    assert {:ok,
            %{
              "id" => unarchive_id,
              "method" => "thread/unarchive",
              "params" => %{"threadId" => "thr_1"}
            }} = Jason.decode(unarchive_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(unarchive_id, %{"thread" => %{"id" => "thr_1"}})
    )

    assert {:ok, %{"thread" => %{"id" => "thr_1"}}} = Task.await(unarchive_task, 200)
  end

  test "thread_inject_items/3 encodes raw response items", %{conn: conn} do
    items = [
      %{
        "type" => "message",
        "role" => "assistant",
        "content" => [%{"type" => "output_text", "text" => "Recovered context"}]
      }
    ]

    task = Task.async(fn -> AppServer.thread_inject_items(conn, "thr_1", items) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "thread/inject_items",
              "params" => %{"threadId" => "thr_1", "items" => ^items}
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{}))
    assert {:ok, %{}} = Task.await(task, 200)
  end

  test "thread_start/2 encodes session start source", %{conn: conn} do
    task = Task.async(fn -> AppServer.thread_start(conn, session_start_source: :startup) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["sessionStartSource"] == "startup"

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{"thread" => %{"id" => "thr_1"}})
    )

    assert {:ok, %{"thread" => %{"id" => "thr_1"}}} = Task.await(task, 200)
  end

  test "thread_memory_mode_set/3 normalizes atom modes", %{conn: conn} do
    task = Task.async(fn -> AppServer.thread_memory_mode_set(conn, "thr_1", :disabled) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "thread/memoryMode/set",
              "params" => %{"threadId" => "thr_1", "mode" => "disabled"}
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{}))
    assert {:ok, %{}} = Task.await(task, 200)
  end

  test "memory_reset/1 encodes the upstream method", %{conn: conn} do
    task = Task.async(fn -> AppServer.memory_reset(conn) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}
    assert {:ok, %{"id" => req_id, "method" => "memory/reset"}} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{}))
    assert {:ok, %{}} = Task.await(task, 200)
  end

  test "skills_config_write/3 encodes path and enabled", %{conn: conn} do
    task = Task.async(fn -> AppServer.skills_config_write(conn, "/tmp/skill", true) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "skills/config/write", "params" => params}} =
             Jason.decode(request_line)

    assert params["path"] == "/tmp/skill"
    assert params["enabled"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "ok"}))

    assert {:ok, %{"status" => "ok"}} = Task.await(task, 200)
  end

  test "config_requirements/1 encodes request", %{conn: conn} do
    task = Task.async(fn -> AppServer.config_requirements(conn) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "configRequirements/read"}} =
             Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "collaboration_mode_list/1 encodes request", %{conn: conn} do
    task = Task.async(fn -> AppServer.collaboration_mode_list(conn) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "collaborationMode/list"}} =
             Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "apps_list/2 encodes cursor and limit", %{conn: conn} do
    task = Task.async(fn -> AppServer.apps_list(conn, cursor: "c1", limit: 2) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "app/list", "params" => params}} =
             Jason.decode(request_line)

    assert params["cursor"] == "c1"
    assert params["limit"] == 2

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "apps_list/2 encodes thread gating and force refetch", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.apps_list(conn, thread_id: "thr_1", force_refetch: true)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "app/list", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["forceRefetch"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "thread_list/2 normalizes legacy source kind aliases", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.thread_list(conn,
          source_kinds: [:mcp, "subagent", :sub_agent_thread_spawn]
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/list", "params" => params}} =
             Jason.decode(request_line)

    assert params["sourceKinds"] == ["appServer", "subAgent", "subAgentThreadSpawn"]

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "thread_list/2 encodes sort key, direction, and state db filter", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.thread_list(conn,
          sort_key: :updated_at,
          sort_direction: :asc,
          archived: true,
          use_state_db_only: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/list", "params" => params}} =
             Jason.decode(request_line)

    assert params["sortKey"] == "updated_at"
    assert params["sortDirection"] == "asc"
    assert params["archived"] == true
    assert params["useStateDbOnly"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "0.180 request options survive encoding including false", %{conn: conn} do
    for {method, call, expected} <- [
          {"thread/items/read", fn -> AppServer.thread_items_read(conn, "t", "turn", ["i"]) end,
           %{"turnId" => "turn", "itemIds" => ["i"]}},
          {"account/organizationMessages/dismiss",
           fn -> AppServer.Account.dismiss_organization_message(conn, "m", "s") end,
           %{"messageId" => "m", "scopeId" => "s"}},
          {"config/read", fn -> AppServer.config_read(conn, exclude_origins: true) end,
           %{"excludeOrigins" => true}},
          {"experimentalFeature/list",
           fn ->
             AppServer.experimental_feature_list(conn,
               names: ["hooks"],
               compact: false,
               thread_id: "t"
             )
           end, %{"names" => ["hooks"], "compact" => false, "threadId" => "t"}},
          {"thread/turns/list",
           fn -> AppServer.thread_turns_list(conn, "t", defer_images: false) end,
           %{"deferImages" => false}},
          {"thread/items/list",
           fn ->
             AppServer.thread_items_list(conn, "t",
               defer_images: true,
               turn_id: "turn",
               defer_output: %{command_execution: true, mcp_tool_call: false}
             )
           end,
           %{
             "deferImages" => true,
             "deferOutput" => %{"commandExecution" => true, "mcpToolCall" => false}
           }}
        ] do
      task = Task.async(call)
      assert_receive {:app_server_subprocess_send, ^conn, line}
      %{"id" => id, "method" => ^method, "params" => params} = Jason.decode!(line)
      assert Map.take(params, Map.keys(expected)) == expected
      AppServerSubprocess.send_stdout(Protocol.encode_response(id, %{"data" => []}))
      assert {:ok, _} = Task.await(task)
    end
  end

  test "thread_turns_list/3 encodes pagination params", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.thread_turns_list(conn, "thr_1",
          cursor: "cur_1",
          limit: 25,
          sort_direction: :desc,
          items_view: :not_loaded
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "thread/turns/list", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["cursor"] == "cur_1"
    assert params["limit"] == 25
    assert params["sortDirection"] == "desc"
    assert params["itemsView"] == "notLoaded"

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "thread_items_list/3 and thread_search/2 encode current pagination params", %{conn: conn} do
    items_task =
      Task.async(fn ->
        AppServer.thread_items_list(conn, "thr_1",
          turn_id: "turn_1",
          cursor: "cur_1",
          limit: 50,
          sort_direction: :asc
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, items_line}

    assert {:ok, %{"id" => items_id, "method" => "thread/items/list", "params" => items_params}} =
             Jason.decode(items_line)

    assert items_params == %{
             "threadId" => "thr_1",
             "turnId" => "turn_1",
             "cursor" => "cur_1",
             "limit" => 50,
             "sortDirection" => "asc"
           }

    AppServerSubprocess.send_stdout(Protocol.encode_response(items_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(items_task, 200)

    search_task =
      Task.async(fn ->
        AppServer.thread_search(conn,
          search_term: "checkout",
          cursor: "cur_2",
          limit: 20,
          sort_key: :updated_at,
          sort_direction: :desc,
          source_kinds: [:app_server, :sub_agent],
          archived: false
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, search_line}

    assert {:ok, %{"id" => search_id, "method" => "thread/search", "params" => search_params}} =
             Jason.decode(search_line)

    assert search_params == %{
             "searchTerm" => "checkout",
             "cursor" => "cur_2",
             "limit" => 20,
             "sortKey" => "updated_at",
             "sortDirection" => "desc",
             "sourceKinds" => ["appServer", "subAgent"],
             "archived" => false
           }

    AppServerSubprocess.send_stdout(Protocol.encode_response(search_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(search_task, 200)
  end

  test "turn_start/4 encodes personality and collaboration mode", %{conn: conn} do
    collab = %Codex.Protocol.CollaborationMode{
      mode: :plan,
      model: "gpt-5.3-codex",
      reasoning_effort: :high,
      developer_instructions: "Plan carefully."
    }

    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi",
          personality: :friendly,
          output_schema: %{"type" => "object"},
          collaboration_mode: collab
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["personality"] == "friendly"
    assert %{"type" => "object"} = params["outputSchema"]

    assert %{
             "mode" => "plan",
             "settings" => %{
               "model" => "gpt-5.3-codex",
               "reasoning_effort" => "high",
               "developer_instructions" => "Plan carefully."
             }
           } = params["collaborationMode"]

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn_start/4 encodes permissions and environments", %{conn: conn} do
    permission_profile = ":workspace"

    environments = [
      %{
        "id" => "remote_1",
        "displayName" => "Remote",
        "kind" => "remote"
      }
    ]

    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi",
          permission_profile: permission_profile,
          environments: environments
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["permissions"] == permission_profile
    refute Map.has_key?(params, "permissionProfile")
    assert params["environments"] == environments

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn_start/4 encodes pair_programming collaboration mode", %{conn: conn} do
    collab = %Codex.Protocol.CollaborationMode{
      mode: :pair_programming,
      model: "gpt-5.4",
      reasoning_effort: :medium,
      developer_instructions: "Keep output practical."
    }

    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi", collaboration_mode: collab)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert %{
             "mode" => "pair_programming",
             "settings" => %{
               "model" => "gpt-5.4",
               "reasoning_effort" => "medium",
               "developer_instructions" => "Keep output practical."
             }
           } =
             params["collaborationMode"]

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn_start/4 omits nil collaboration mode settings", %{conn: conn} do
    collab = %Codex.Protocol.CollaborationMode{
      mode: :plan,
      model: nil,
      reasoning_effort: :medium,
      developer_instructions: nil
    }

    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi", collaboration_mode: collab)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert %{
             "mode" => "plan",
             "settings" => %{
               "model" => "gpt-6.3-astra",
               "reasoning_effort" => "medium"
             }
           } = params["collaborationMode"]

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn APIs encode mention input and steering preconditions", %{conn: conn} do
    start_task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", [%{type: :mention, name: "@docs", path: "app://docs"}])
      end)

    assert_receive {:app_server_subprocess_send, ^conn, start_line}

    assert {:ok, %{"id" => start_id, "method" => "turn/start", "params" => start_params}} =
             Jason.decode(start_line)

    assert start_params["input"] == [
             %{"type" => "mention", "name" => "@docs", "path" => "app://docs"}
           ]

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(start_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(start_task, 200)

    steer_task =
      Task.async(fn ->
        AppServer.turn_steer(conn, "thr_1", "continue", expected_turn_id: "turn_1")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, steer_line}

    assert {:ok, %{"id" => steer_id, "method" => "turn/steer", "params" => steer_params}} =
             Jason.decode(steer_line)

    assert steer_params["threadId"] == "thr_1"
    assert steer_params["expectedTurnId"] == "turn_1"
    assert steer_params["input"] == [%{"type" => "text", "text" => "continue"}]

    AppServerSubprocess.send_stdout(Protocol.encode_response(steer_id, %{"turnId" => "turn_1"}))
    assert {:ok, %{"turnId" => "turn_1"}} = Task.await(steer_task, 200)
  end

  test "turn_start/4 encodes permissions aliases with the current upstream key", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi", permission_profile: ":workspace")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["permissions"] == ":workspace"
    refute Map.has_key?(params, "permissionProfile")

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn_start/4 encodes current upstream turn params", %{conn: conn} do
    additional_context = %{
      "editor-selection" => %{"value" => "selected text", "kind" => "application"}
    }

    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi",
          client_user_message_id: "client-msg-1",
          additional_context: additional_context,
          runtime_workspace_roots: ["/workspace"],
          effort: "provider-custom",
          service_tier: :default
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["clientUserMessageId"] == "client-msg-1"
    assert params["additionalContext"] == additional_context
    assert params["runtimeWorkspaceRoots"] == ["/workspace"]
    assert params["effort"] == "provider-custom"
    assert params["serviceTier"] == "default"

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn_start/4 rejects conflicting sandbox policy and permissions without sending", %{
    conn: conn
  } do
    assert {:error, {:conflicting_permissions, :sandbox_policy}} =
             AppServer.turn_start(conn, "thr_1", "hi",
               permissions: ":workspace",
               sandbox_policy: :read_only
             )

    refute_receive {:app_server_subprocess_send, ^conn, _request_line}, 50
  end

  test "turn APIs encode responses api client metadata", %{conn: conn} do
    metadata = %{"session_source" => "sdk", "lane" => "tests"}

    start_task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "hi", responsesapi_client_metadata: metadata)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, start_line}

    assert {:ok, %{"id" => start_id, "method" => "turn/start", "params" => start_params}} =
             Jason.decode(start_line)

    assert start_params["responsesapiClientMetadata"] == metadata

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(start_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(start_task, 200)

    steer_task =
      Task.async(fn ->
        AppServer.turn_steer(conn, "thr_1", "continue",
          expected_turn_id: "turn_1",
          responsesapi_client_metadata: metadata
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, steer_line}

    assert {:ok, %{"id" => steer_id, "method" => "turn/steer", "params" => steer_params}} =
             Jason.decode(steer_line)

    assert steer_params["responsesapiClientMetadata"] == metadata

    AppServerSubprocess.send_stdout(Protocol.encode_response(steer_id, %{"turnId" => "turn_1"}))
    assert {:ok, %{"turnId" => "turn_1"}} = Task.await(steer_task, 200)
  end

  test "turn_start/4 encodes none personality", %{conn: conn} do
    task = Task.async(fn -> AppServer.turn_start(conn, "thr_1", "hi", personality: :none) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["personality"] == "none"

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "turn_start/4 encodes service tier", %{conn: conn} do
    task = Task.async(fn -> AppServer.turn_start(conn, "thr_1", "hi", service_tier: :flex) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "turn/start", "params" => params}} =
             Jason.decode(request_line)

    assert params["threadId"] == "thr_1"
    assert params["serviceTier"] == "flex"

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "turn" => %{"id" => "turn_1", "items" => [], "status" => "inProgress", "error" => nil}
      })
    )

    assert {:ok, %{"turn" => %{"id" => "turn_1"}}} = Task.await(task, 200)
  end

  test "skills_list/2 encodes force_reload", %{conn: conn} do
    task = Task.async(fn -> AppServer.skills_list(conn, cwds: ["/tmp"], force_reload: true) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "skills/list", "params" => params}} =
             Jason.decode(request_line)

    assert params["cwds"] == ["/tmp"]
    assert params["forceReload"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %{"data" => []}} = Task.await(task, 200)
  end

  test "skills and plugin wrappers encode current upstream params", %{conn: conn} do
    skills_task =
      Task.async(fn ->
        AppServer.skills_list(conn,
          cwds: ["/tmp/project"],
          per_cwd_extra_user_roots: [
            %{cwd: "/tmp/project", extra_user_roots: ["/tmp/skills"]}
          ]
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, skills_line}

    assert {:ok, %{"id" => skills_id, "method" => "skills/list", "params" => skills_params}} =
             Jason.decode(skills_line)

    assert skills_params["perCwdExtraUserRoots"] == [
             %{"cwd" => "/tmp/project", "extraUserRoots" => ["/tmp/skills"]}
           ]

    AppServerSubprocess.send_stdout(Protocol.encode_response(skills_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(skills_task, 200)

    remote_list_task =
      Task.async(fn ->
        AppServer.skills_remote_list(conn,
          hazelnut_scope: :workspace_shared,
          product_surface: :codex,
          enabled: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, remote_list_line}

    assert {:ok,
            %{
              "id" => remote_list_id,
              "method" => "skills/remote/list",
              "params" => remote_list_params
            }} = Jason.decode(remote_list_line)

    assert remote_list_params == %{
             "hazelnutScope" => "workspace-shared",
             "productSurface" => "codex",
             "enabled" => true
           }

    AppServerSubprocess.send_stdout(Protocol.encode_response(remote_list_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(remote_list_task, 200)

    remote_export_task = Task.async(fn -> AppServer.skills_remote_export(conn, "hz_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, remote_export_line}

    assert {:ok,
            %{
              "id" => remote_export_id,
              "method" => "skills/remote/export",
              "params" => %{"hazelnutId" => "hz_1"}
            }} = Jason.decode(remote_export_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(remote_export_id, %{"id" => "hz_1"}))
    assert {:ok, %{"id" => "hz_1"}} = Task.await(remote_export_task, 200)

    plugin_list_task =
      Task.async(fn ->
        AppServer.plugin_list(conn,
          cwds: ["/tmp/project"],
          marketplace_kinds: [:local, :workspace_directory]
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, plugin_list_line}

    assert {:ok,
            %{"id" => plugin_list_id, "method" => "plugin/list", "params" => plugin_list_params}} =
             Jason.decode(plugin_list_line)

    assert plugin_list_params["cwds"] == ["/tmp/project"]
    assert plugin_list_params["marketplaceKinds"] == ["local", "workspace-directory"]
    refute Map.has_key?(plugin_list_params, "forceRemoteSync")

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(plugin_list_id, %{"marketplaces" => []})
    )

    assert {:ok, %{"marketplaces" => []}} = Task.await(plugin_list_task, 200)

    install_task =
      Task.async(fn -> AppServer.plugin_install(conn, "/tmp/market", "demo-plugin") end)

    assert_receive {:app_server_subprocess_send, ^conn, install_line}

    assert {:ok,
            %{
              "id" => install_id,
              "method" => "plugin/install",
              "params" => %{"marketplacePath" => "/tmp/market", "pluginName" => "demo-plugin"}
            }} = Jason.decode(install_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(install_id, %{"appsNeedingAuth" => []})
    )

    assert {:ok, %{"appsNeedingAuth" => []}} = Task.await(install_task, 200)

    uninstall_task = Task.async(fn -> AppServer.plugin_uninstall(conn, "plugin_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, uninstall_line}

    assert {:ok,
            %{
              "id" => uninstall_id,
              "method" => "plugin/uninstall",
              "params" => %{"pluginId" => "plugin_1"}
            }} = Jason.decode(uninstall_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(uninstall_id, %{}))
    assert {:ok, %{}} = Task.await(uninstall_task, 200)

    install_sync_task =
      Task.async(fn ->
        AppServer.plugin_install(conn, "/tmp/market", "demo-plugin", force_remote_sync: true)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, install_sync_line}

    assert {:ok,
            %{
              "id" => install_sync_id,
              "method" => "plugin/install",
              "params" => %{
                "marketplacePath" => "/tmp/market",
                "pluginName" => "demo-plugin",
                "forceRemoteSync" => true
              }
            }} = Jason.decode(install_sync_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(install_sync_id, %{}))
    assert {:ok, %{}} = Task.await(install_sync_task, 200)

    uninstall_sync_task =
      Task.async(fn ->
        AppServer.plugin_uninstall(conn, "plugin_1", force_remote_sync: true)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, uninstall_sync_line}

    assert {:ok,
            %{
              "id" => uninstall_sync_id,
              "method" => "plugin/uninstall",
              "params" => %{"pluginId" => "plugin_1", "forceRemoteSync" => true}
            }} = Jason.decode(uninstall_sync_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(uninstall_sync_id, %{}))
    assert {:ok, %{}} = Task.await(uninstall_sync_task, 200)

    plugin_read_task =
      Task.async(fn -> AppServer.plugin_read(conn, "/tmp/marketplace.json", "demo-plugin") end)

    assert_receive {:app_server_subprocess_send, ^conn, plugin_read_line}

    assert {:ok,
            %{
              "id" => plugin_read_id,
              "method" => "plugin/read",
              "params" => %{
                "marketplacePath" => "/tmp/marketplace.json",
                "pluginName" => "demo-plugin"
              }
            }} = Jason.decode(plugin_read_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(plugin_read_id, %{"plugin" => %{}}))
    assert {:ok, %{"plugin" => %{}}} = Task.await(plugin_read_task, 200)

    experimental_task =
      Task.async(fn -> AppServer.experimental_feature_list(conn, cursor: "cur", limit: 5) end)

    assert_receive {:app_server_subprocess_send, ^conn, experimental_line}

    assert {:ok,
            %{
              "id" => experimental_id,
              "method" => "experimentalFeature/list",
              "params" => %{"cursor" => "cur", "limit" => 5}
            }} = Jason.decode(experimental_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(experimental_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(experimental_task, 200)
  end

  test "marketplace_add/3 encodes source, ref, and sparse paths", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.marketplace_add(conn, "./marketplace",
          ref_name: "main",
          sparse_paths: ["plugins/foo", "skills/bar"]
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "marketplace/add",
              "params" => %{
                "source" => "./marketplace",
                "refName" => "main",
                "sparsePaths" => ["plugins/foo", "skills/bar"]
              }
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "marketplaceName" => "debug",
        "installedRoot" => "/tmp/marketplace",
        "alreadyAdded" => false
      })
    )

    assert {:ok, %{"marketplaceName" => "debug", "alreadyAdded" => false}} =
             Task.await(task, 200)
  end

  test "environment_add/4 and environment_info/2 encode current environment API", %{conn: conn} do
    add_task =
      Task.async(fn ->
        AppServer.environment_add(conn, "env_1", "ws://127.0.0.1:9001", connect_timeout_ms: 1_500)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, add_line}

    assert {:ok,
            %{
              "id" => add_id,
              "method" => "environment/add",
              "params" => add_params
            }} = Jason.decode(add_line)

    assert add_params == %{
             "environmentId" => "env_1",
             "execServerUrl" => "ws://127.0.0.1:9001",
             "connectTimeoutMs" => 1_500
           }

    AppServerSubprocess.send_stdout(Protocol.encode_response(add_id, %{}))
    assert {:ok, %{}} = Task.await(add_task, 200)

    info_task = Task.async(fn -> AppServer.environment_info(conn, "env_1") end)

    assert_receive {:app_server_subprocess_send, ^conn, info_line}

    assert {:ok,
            %{
              "id" => info_id,
              "method" => "environment/info",
              "params" => %{"environmentId" => "env_1"}
            }} = Jason.decode(info_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(info_id, %{
        "shell" => %{"name" => "bash", "path" => "/bin/bash"},
        "cwd" => "file:///workspace"
      })
    )

    assert {:ok, %{"shell" => %{"name" => "bash", "path" => "/bin/bash"}, "cwd" => cwd}} =
             Task.await(info_task, 200)

    assert cwd == "file:///workspace"
  end

  test "environment_info/2 preserves upstream error codes", %{conn: conn} do
    unknown_task = Task.async(fn -> AppServer.environment_info(conn, "missing") end)

    assert_receive {:app_server_subprocess_send, ^conn, unknown_line}

    assert {:ok, %{"id" => unknown_id, "method" => "environment/info"}} =
             Jason.decode(unknown_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_error(unknown_id, -32_600, "unknown environment")
    )

    assert {:error, %{"code" => -32_600, "message" => "unknown environment"}} =
             Task.await(unknown_task, 200)

    failure_task = Task.async(fn -> AppServer.environment_info(conn, "env_1") end)

    assert_receive {:app_server_subprocess_send, ^conn, failure_line}

    assert {:ok, %{"id" => failure_id, "method" => "environment/info"}} =
             Jason.decode(failure_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_error(failure_id, -32_603, "environment info failed")
    )

    assert {:error, %{"code" => -32_603, "message" => "environment info failed"}} =
             Task.await(failure_task, 200)
  end

  test "environment responses surface additive registration metadata unchanged", %{conn: conn} do
    add_task =
      Task.async(fn ->
        AppServer.environment_add(conn, "env_pending", "ws://127.0.0.1:9002")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, add_line}
    assert {:ok, %{"id" => add_id, "method" => "environment/add"}} = Jason.decode(add_line)

    response = %{
      "environmentId" => "env_pending",
      "registrationStatus" => "pending",
      "futureRegistrationField" => %{"retryAfterMs" => 250}
    }

    AppServerSubprocess.send_stdout(Protocol.encode_response(add_id, response))
    assert {:ok, ^response} = Task.await(add_task, 200)
  end

  test "marketplace_remove/2 and marketplace_upgrade/2 encode current params", %{conn: conn} do
    remove_task = Task.async(fn -> AppServer.marketplace_remove(conn, "debug") end)

    assert_receive {:app_server_subprocess_send, ^conn, remove_line}

    assert {:ok,
            %{
              "id" => remove_id,
              "method" => "marketplace/remove",
              "params" => %{"marketplaceName" => "debug"}
            }} = Jason.decode(remove_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(remove_id, %{"marketplaceName" => "debug", "installedRoot" => nil})
    )

    assert {:ok, %{"marketplaceName" => "debug"}} = Task.await(remove_task, 200)

    upgrade_task =
      Task.async(fn -> AppServer.marketplace_upgrade(conn, marketplace_name: "debug") end)

    assert_receive {:app_server_subprocess_send, ^conn, upgrade_line}

    assert {:ok,
            %{
              "id" => upgrade_id,
              "method" => "marketplace/upgrade",
              "params" => %{"marketplaceName" => "debug"}
            }} = Jason.decode(upgrade_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(upgrade_id, %{
        "selectedMarketplaces" => ["debug"],
        "upgradedRoots" => ["/tmp/marketplace"],
        "errors" => []
      })
    )

    assert {:ok, %{"selectedMarketplaces" => ["debug"], "errors" => []}} =
             Task.await(upgrade_task, 200)
  end

  test "device key wrappers encode create, public, and sign params", %{conn: conn} do
    create_task =
      Task.async(fn ->
        AppServer.device_key_create(conn,
          account_user_id: "user_1",
          client_id: "client_1",
          protection_policy: :allow_os_protected_nonextractable
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, create_line}

    assert {:ok, %{"id" => create_id, "method" => "device/key/create", "params" => create_params}} =
             Jason.decode(create_line)

    assert create_params == %{
             "accountUserId" => "user_1",
             "clientId" => "client_1",
             "protectionPolicy" => "allow_os_protected_nonextractable"
           }

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(create_id, %{
        "keyId" => "key_1",
        "publicKeySpkiDerBase64" => "pub",
        "algorithm" => "ecdsa_p256_sha256_asn1_der",
        "protectionClass" => "os_protected_nonextractable"
      })
    )

    assert {:ok, %{"keyId" => "key_1"}} = Task.await(create_task, 200)

    public_task = Task.async(fn -> AppServer.device_key_public(conn, "key_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, public_line}

    assert {:ok,
            %{
              "id" => public_id,
              "method" => "device/key/public",
              "params" => %{"keyId" => "key_1"}
            }} = Jason.decode(public_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(public_id, %{
        "keyId" => "key_1",
        "publicKeySpkiDerBase64" => "pub",
        "algorithm" => "ecdsa_p256_sha256_asn1_der",
        "protectionClass" => "os_protected_nonextractable"
      })
    )

    assert {:ok, %{"keyId" => "key_1"}} = Task.await(public_task, 200)

    payload = %{
      "type" => "remoteControlClientEnrollment",
      "nonce" => "nonce",
      "audience" => "remote_control_client_enrollment",
      "challengeId" => "challenge_1",
      "targetOrigin" => "https://example.com",
      "targetPath" => "/client/enroll",
      "accountUserId" => "user_1",
      "clientId" => "client_1",
      "deviceIdentitySha256Base64url" => "hash",
      "challengeExpiresAt" => 1_800_000_000
    }

    sign_task = Task.async(fn -> AppServer.device_key_sign(conn, "key_1", payload) end)
    assert_receive {:app_server_subprocess_send, ^conn, sign_line}

    assert {:ok, %{"id" => sign_id, "method" => "device/key/sign", "params" => sign_params}} =
             Jason.decode(sign_line)

    assert sign_params == %{"keyId" => "key_1", "payload" => payload}

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(sign_id, %{
        "signatureDerBase64" => "sig",
        "signedPayloadBase64" => "signed",
        "algorithm" => "ecdsa_p256_sha256_asn1_der"
      })
    )

    assert {:ok, %{"signatureDerBase64" => "sig"}} = Task.await(sign_task, 200)
  end

  @tag :tmp_dir
  test "request_typed/5 loads the wire encoder before the first request", %{
    conn: conn,
    tmp_dir: tmp_dir
  } do
    [{module, beam}] =
      Code.compile_string("""
      defmodule Codex.AppServer.ColdRequestParams do
        defstruct [:plugin_name]
        def to_map(params), do: %{"pluginName" => params.plugin_name}
      end
      """)

    File.write!(Path.join(tmp_dir, "#{module}.beam"), beam)
    assert :code.delete(module)
    :code.purge(module)
    assert Code.prepend_path(tmp_dir)
    assert :code.is_loaded(module) == false

    on_exit(fn ->
      Code.delete_path(tmp_dir)
      :code.delete(module)
      :code.purge(module)
    end)

    params = %{__struct__: module, plugin_name: "demo-plugin"}

    task =
      Task.async(fn ->
        AppServer.request_typed(conn, "plugin/read", params, Plugin.UninstallResponse)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request}
    assert %{"id" => id, "params" => %{"pluginName" => "demo-plugin"}} = Jason.decode!(request)

    AppServerSubprocess.send_stdout(Protocol.encode_response(id, %{}))
    assert {:ok, %Plugin.UninstallResponse{}} = Task.await(task, 200)
  end

  test "request_typed/5 encodes param structs and parses typed responses", %{
    conn: conn
  } do
    task =
      Task.async(fn ->
        AppServer.request_typed(
          conn,
          "plugin/read",
          %Plugin.ReadParams{
            marketplace_path: "/tmp/marketplace.json",
            plugin_name: "demo-plugin"
          },
          Plugin.ReadResponse,
          timeout_ms: 30_000
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "plugin/read",
              "params" => %{
                "marketplacePath" => "/tmp/marketplace.json",
                "pluginName" => "demo-plugin"
              }
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "plugin" => %{
          "marketplaceName" => "codex-curated",
          "marketplacePath" => "/tmp/marketplace.json",
          "summary" => %{
            "id" => "demo-plugin@codex-curated",
            "name" => "demo-plugin",
            "source" => %{"type" => "local", "path" => "/tmp/plugins/demo-plugin"},
            "installed" => false,
            "enabled" => false,
            "installPolicy" => "AVAILABLE",
            "authPolicy" => "ON_INSTALL"
          },
          "skills" => [],
          "apps" => [],
          "mcpServers" => []
        }
      })
    )

    assert {:ok, %Plugin.ReadResponse{plugin: %Plugin.Detail{marketplace_name: "codex-curated"}}} =
             Task.await(task, 200)
  end

  test "request_typed/5 remains generic for non-plugin methods with plain params", %{
    conn: conn
  } do
    task =
      Task.async(fn ->
        AppServer.request_typed(
          conn,
          "experimentalFeature/list",
          [cursor: "cur"],
          Plugin.UninstallResponse,
          timeout_ms: 30_000
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "experimentalFeature/list",
              "params" => %{"cursor" => "cur"}
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"data" => []}))

    assert {:ok, %Plugin.UninstallResponse{extra: %{"data" => []}}} = Task.await(task, 200)
  end

  test "request_typed/5 returns adapted parse errors for invalid typed payloads", %{
    conn: conn
  } do
    task =
      Task.async(fn ->
        AppServer.request_typed(
          conn,
          "plugin/list",
          %Plugin.ListParams{},
          Plugin.ListResponse,
          timeout_ms: 30_000
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "plugin/list"}} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"marketplaces" => "bad"}))

    assert {:error, {:invalid_plugin_list_response, details}} = Task.await(task, 200)
    assert is_binary(details.message)
    assert is_map(details.errors)
    assert is_list(details.issues)
  end

  test "request_typed/5 returns adapted parse errors for invalid nested typed payloads", %{
    conn: conn
  } do
    task =
      Task.async(fn ->
        AppServer.request_typed(
          conn,
          "plugin/list",
          %Plugin.ListParams{},
          Plugin.ListResponse,
          timeout_ms: 30_000
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "plugin/list"}} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "marketplaces" => [
          %{
            "name" => "codex-curated",
            "path" => "/tmp/marketplace.json",
            "plugins" => [
              %{
                "id" => "demo-plugin@codex-curated",
                "name" => "demo-plugin",
                "source" => %{"type" => "local", "path" => "/tmp/plugins/demo-plugin"},
                "installed" => "yes",
                "enabled" => true,
                "installPolicy" => "AVAILABLE",
                "authPolicy" => "ON_INSTALL"
              }
            ]
          }
        ]
      })
    )

    assert {:error, {:invalid_plugin_list_response, details}} = Task.await(task, 200)
    assert is_binary(details.message)
    assert is_map(details.errors)
    assert is_list(details.issues)
  end

  test "typed plugin wrappers preserve wire parity and return typed structs", %{
    conn: conn
  } do
    plugin_list_task =
      Task.async(fn ->
        AppServer.plugin_list_typed(conn,
          cwds: ["/tmp/project"],
          marketplace_kinds: [:local, :workspace_directory]
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, plugin_list_line}

    assert {:ok,
            %{"id" => plugin_list_id, "method" => "plugin/list", "params" => plugin_list_params}} =
             Jason.decode(plugin_list_line)

    assert plugin_list_params["cwds"] == ["/tmp/project"]
    assert plugin_list_params["marketplaceKinds"] == ["local", "workspace-directory"]
    refute Map.has_key?(plugin_list_params, "forceRemoteSync")

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(plugin_list_id, %{"marketplaces" => []})
    )

    assert {:ok, %Plugin.ListResponse{marketplaces: []}} = Task.await(plugin_list_task, 200)

    install_task =
      Task.async(fn ->
        AppServer.plugin_install_typed(conn, "/tmp/market", "demo-plugin",
          force_remote_sync: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, install_line}

    assert {:ok,
            %{
              "id" => install_id,
              "method" => "plugin/install",
              "params" => %{
                "marketplacePath" => "/tmp/market",
                "pluginName" => "demo-plugin",
                "forceRemoteSync" => true
              }
            }} = Jason.decode(install_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(install_id, %{
        "authPolicy" => "ON_INSTALL",
        "appsNeedingAuth" => []
      })
    )

    assert {:ok, %Plugin.InstallResponse{auth_policy: :on_install, apps_needing_auth: []}} =
             Task.await(install_task, 200)

    uninstall_task =
      Task.async(fn ->
        AppServer.plugin_uninstall_typed(conn, "plugin_1", force_remote_sync: true)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, uninstall_line}

    assert {:ok,
            %{
              "id" => uninstall_id,
              "method" => "plugin/uninstall",
              "params" => %{"pluginId" => "plugin_1", "forceRemoteSync" => true}
            }} = Jason.decode(uninstall_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(uninstall_id, %{}))
    assert {:ok, %Plugin.UninstallResponse{}} = Task.await(uninstall_task, 200)

    plugin_read_task =
      Task.async(fn ->
        AppServer.plugin_read_typed(conn, "/tmp/marketplace.json", "demo-plugin")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, plugin_read_line}

    assert {:ok,
            %{
              "id" => plugin_read_id,
              "method" => "plugin/read",
              "params" => %{
                "marketplacePath" => "/tmp/marketplace.json",
                "pluginName" => "demo-plugin"
              }
            }} = Jason.decode(plugin_read_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(plugin_read_id, %{
        "plugin" => %{
          "marketplaceName" => "codex-curated",
          "marketplacePath" => "/tmp/marketplace.json",
          "summary" => %{
            "id" => "demo-plugin@codex-curated",
            "name" => "demo-plugin",
            "source" => %{"type" => "local", "path" => "/tmp/plugins/demo-plugin"},
            "installed" => false,
            "enabled" => false,
            "installPolicy" => "AVAILABLE",
            "authPolicy" => "ON_INSTALL"
          },
          "skills" => [],
          "apps" => [],
          "mcpServers" => []
        }
      })
    )

    assert {:ok, %Plugin.ReadResponse{plugin: %Plugin.Detail{marketplace_name: "codex-curated"}}} =
             Task.await(plugin_read_task, 200)
  end

  test "thread_shell_command/3 encodes request", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.thread_shell_command(conn, "thr_1", "git status --short")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "thread/shellCommand",
              "params" => %{"threadId" => "thr_1", "command" => "git status --short"}
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{}))
    assert {:ok, %{}} = Task.await(task, 200)
  end

  test "fuzzy_file_search/3 encodes query roots and cancellation token", %{
    conn: conn
  } do
    task =
      Task.async(fn ->
        AppServer.fuzzy_file_search(conn, "readme",
          roots: ["/tmp"],
          cancellation_token: "tok-1"
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "fuzzyFileSearch", "params" => params}} =
             Jason.decode(request_line)

    assert params["query"] == "readme"
    assert params["roots"] == ["/tmp"]
    assert params["cancellationToken"] == "tok-1"

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"files" => []}))

    assert {:ok, %{"files" => []}} = Task.await(task, 200)
  end

  test "filesystem wrappers encode current upstream params", %{conn: conn} do
    read_task = Task.async(fn -> AppServer.fs_read_file(conn, "/tmp/demo.txt") end)
    assert_receive {:app_server_subprocess_send, ^conn, read_line}

    assert {:ok,
            %{
              "id" => read_id,
              "method" => "fs/readFile",
              "params" => %{"path" => "/tmp/demo.txt"}
            }} = Jason.decode(read_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(read_id, %{"dataBase64" => "aGVsbG8="})
    )

    assert {:ok, %{"dataBase64" => "aGVsbG8="}} = Task.await(read_task, 200)

    write_task =
      Task.async(fn -> AppServer.fs_write_file(conn, "/tmp/demo.txt", "aGVsbG8=") end)

    assert_receive {:app_server_subprocess_send, ^conn, write_line}

    assert {:ok,
            %{
              "id" => write_id,
              "method" => "fs/writeFile",
              "params" => %{"path" => "/tmp/demo.txt", "dataBase64" => "aGVsbG8="}
            }} = Jason.decode(write_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(write_id, %{}))
    assert {:ok, %{}} = Task.await(write_task, 200)

    create_task =
      Task.async(fn ->
        AppServer.fs_create_directory(conn, "/tmp/demo/nested", recursive: true)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, create_line}

    assert {:ok,
            %{
              "id" => create_id,
              "method" => "fs/createDirectory",
              "params" => %{"path" => "/tmp/demo/nested", "recursive" => true}
            }} = Jason.decode(create_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(create_id, %{}))
    assert {:ok, %{}} = Task.await(create_task, 200)

    metadata_task = Task.async(fn -> AppServer.fs_get_metadata(conn, "/tmp/demo.txt") end)
    assert_receive {:app_server_subprocess_send, ^conn, metadata_line}

    assert {:ok,
            %{
              "id" => metadata_id,
              "method" => "fs/getMetadata",
              "params" => %{"path" => "/tmp/demo.txt"}
            }} = Jason.decode(metadata_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(metadata_id, %{
        "isDirectory" => false,
        "isFile" => true,
        "createdAtMs" => 1,
        "modifiedAtMs" => 2
      })
    )

    assert {:ok,
            %{
              "isDirectory" => false,
              "isFile" => true,
              "createdAtMs" => 1,
              "modifiedAtMs" => 2
            }} = Task.await(metadata_task, 200)

    read_directory_task = Task.async(fn -> AppServer.fs_read_directory(conn, "/tmp/demo") end)
    assert_receive {:app_server_subprocess_send, ^conn, read_directory_line}

    assert {:ok,
            %{
              "id" => read_directory_id,
              "method" => "fs/readDirectory",
              "params" => %{"path" => "/tmp/demo"}
            }} = Jason.decode(read_directory_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(read_directory_id, %{
        "entries" => [
          %{"fileName" => "demo.txt", "isDirectory" => false, "isFile" => true}
        ]
      })
    )

    assert {:ok,
            %{
              "entries" => [%{"fileName" => "demo.txt", "isDirectory" => false, "isFile" => true}]
            }} = Task.await(read_directory_task, 200)

    remove_task =
      Task.async(fn -> AppServer.fs_remove(conn, "/tmp/demo", recursive: true, force: true) end)

    assert_receive {:app_server_subprocess_send, ^conn, remove_line}

    assert {:ok,
            %{
              "id" => remove_id,
              "method" => "fs/remove",
              "params" => %{"path" => "/tmp/demo", "recursive" => true, "force" => true}
            }} = Jason.decode(remove_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(remove_id, %{}))
    assert {:ok, %{}} = Task.await(remove_task, 200)

    copy_task =
      Task.async(fn ->
        AppServer.fs_copy(conn, "/tmp/demo.txt", "/tmp/demo-copy.txt", recursive: false)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, copy_line}

    assert {:ok,
            %{
              "id" => copy_id,
              "method" => "fs/copy",
              "params" => %{
                "sourcePath" => "/tmp/demo.txt",
                "destinationPath" => "/tmp/demo-copy.txt",
                "recursive" => false
              }
            }} = Jason.decode(copy_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(copy_id, %{}))
    assert {:ok, %{}} = Task.await(copy_task, 200)
  end

  test "filesystem watch wrappers encode watch ids", %{conn: conn} do
    watch_task = Task.async(fn -> AppServer.fs_watch(conn, "watch_1", "/tmp/demo.txt") end)
    assert_receive {:app_server_subprocess_send, ^conn, watch_line}

    assert {:ok,
            %{
              "id" => watch_id,
              "method" => "fs/watch",
              "params" => %{"watchId" => "watch_1", "path" => "/tmp/demo.txt"}
            }} = Jason.decode(watch_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(watch_id, %{"path" => "/private/tmp/demo.txt"})
    )

    assert {:ok, %{"path" => "/private/tmp/demo.txt"}} = Task.await(watch_task, 200)

    unwatch_task = Task.async(fn -> AppServer.fs_unwatch(conn, "watch_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, unwatch_line}

    assert {:ok,
            %{
              "id" => unwatch_id,
              "method" => "fs/unwatch",
              "params" => %{"watchId" => "watch_1"}
            }} = Jason.decode(unwatch_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(unwatch_id, %{}))
    assert {:ok, %{}} = Task.await(unwatch_task, 200)
  end

  test "fuzzy file search session wrappers encode current upstream params", %{
    conn: conn
  } do
    start_task =
      Task.async(fn -> AppServer.fuzzy_file_search_session_start(conn, "sess_1", ["/tmp"]) end)

    assert_receive {:app_server_subprocess_send, ^conn, start_line}

    assert {:ok,
            %{
              "id" => start_id,
              "method" => "fuzzyFileSearch/sessionStart",
              "params" => %{"sessionId" => "sess_1", "roots" => ["/tmp"]}
            }} = Jason.decode(start_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(start_id, %{}))
    assert {:ok, %{}} = Task.await(start_task, 200)

    update_task =
      Task.async(fn -> AppServer.fuzzy_file_search_session_update(conn, "sess_1", "readme") end)

    assert_receive {:app_server_subprocess_send, ^conn, update_line}

    assert {:ok,
            %{
              "id" => update_id,
              "method" => "fuzzyFileSearch/sessionUpdate",
              "params" => %{"sessionId" => "sess_1", "query" => "readme"}
            }} = Jason.decode(update_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(update_id, %{}))
    assert {:ok, %{}} = Task.await(update_task, 200)

    stop_task = Task.async(fn -> AppServer.fuzzy_file_search_session_stop(conn, "sess_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, stop_line}

    assert {:ok,
            %{
              "id" => stop_id,
              "method" => "fuzzyFileSearch/sessionStop",
              "params" => %{"sessionId" => "sess_1"}
            }} = Jason.decode(stop_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(stop_id, %{}))
    assert {:ok, %{}} = Task.await(stop_task, 200)
  end

  test "config_write/4 encodes merge strategy and key_path", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.config_write(conn, "features.web_search_request", true, merge_strategy: :upsert)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "config/value/write", "params" => params}} =
             Jason.decode(request_line)

    assert params["keyPath"] == "features.web_search_request"
    assert params["value"] == true
    assert params["mergeStrategy"] == "upsert"

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "status" => "ok",
        "version" => "v1",
        "filePath" => "/tmp/config.toml",
        "overriddenMetadata" => nil
      })
    )

    assert {:ok, %{"status" => "ok"}} = Task.await(task, 200)
  end

  test "config and external-agent wrappers encode reload and import params", %{
    conn: conn
  } do
    batch_task =
      Task.async(fn ->
        AppServer.config_batch_write(
          conn,
          [%{key_path: "apps.demo.enabled", value: true}],
          reload_user_config: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, batch_line}

    assert {:ok, %{"id" => batch_id, "method" => "config/batchWrite", "params" => batch_params}} =
             Jason.decode(batch_line)

    assert batch_params["reloadUserConfig"] == true

    AppServerSubprocess.send_stdout(Protocol.encode_response(batch_id, %{"status" => "ok"}))
    assert {:ok, %{"status" => "ok"}} = Task.await(batch_task, 200)

    detect_task =
      Task.async(fn ->
        AppServer.external_agent_config_detect(conn, include_home: true, cwds: ["/tmp/project"])
      end)

    assert_receive {:app_server_subprocess_send, ^conn, detect_line}

    assert {:ok,
            %{
              "id" => detect_id,
              "method" => "externalAgentConfig/detect",
              "params" => %{"includeHome" => true, "cwds" => ["/tmp/project"]}
            }} = Jason.decode(detect_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(detect_id, %{"items" => []}))
    assert {:ok, %{"items" => []}} = Task.await(detect_task, 200)

    import_task =
      Task.async(fn ->
        AppServer.external_agent_config_import(conn, [
          %{"itemType" => "CONFIG", "description" => "Import", "cwd" => "/tmp/project"}
        ])
      end)

    assert_receive {:app_server_subprocess_send, ^conn, import_line}

    assert {:ok,
            %{
              "id" => import_id,
              "method" => "externalAgentConfig/import",
              "params" => %{
                "migrationItems" => [
                  %{"itemType" => "CONFIG", "description" => "Import", "cwd" => "/tmp/project"}
                ]
              }
            }} = Jason.decode(import_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(import_id, %{}))
    assert {:ok, %{}} = Task.await(import_task, 200)
  end

  test "command_write_stdin/4 encodes process and stdin payloads", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.command_write_stdin(conn, "proc_1", "y\n",
          thread_id: "thr_1",
          turn_id: "turn_1",
          item_id: "item_1",
          yield_time_ms: 120,
          max_output_tokens: 64
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"id" => req_id, "method" => "command/exec/write", "params" => params}} =
             Jason.decode(request_line)

    assert params["processId"] == "proc_1"
    assert params["deltaBase64"] == Base.encode64("y\n")
    refute Map.has_key?(params, "threadId")
    refute Map.has_key?(params, "yieldTimeMs")

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "ok"}))

    assert {:ok, %{"status" => "ok"}} = Task.await(task, 200)
  end

  test "command exec wrappers encode streaming fields and follow-up requests", %{
    conn: conn
  } do
    exec_task =
      Task.async(fn ->
        AppServer.command_exec(conn, ["bash", "-lc", "echo hi"],
          process_id: "proc_1",
          tty: true,
          stream_stdin: true,
          stream_stdout_stderr: true,
          output_bytes_cap: 4_096,
          disable_output_cap: false,
          disable_timeout: true,
          cwd: "/tmp",
          env: %{"FOO" => "bar", "DROP" => nil},
          size: %{rows: 24, cols: 80},
          sandbox_policy: %{type: :workspace_write, writable_roots: ["/tmp"]}
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, exec_line}

    assert {:ok, %{"id" => exec_id, "method" => "command/exec", "params" => exec_params}} =
             Jason.decode(exec_line)

    assert exec_params["processId"] == "proc_1"
    assert exec_params["tty"] == true
    assert exec_params["streamStdin"] == true
    assert exec_params["streamStdoutStderr"] == true
    assert exec_params["outputBytesCap"] == 4096
    assert exec_params["disableTimeout"] == true
    assert exec_params["cwd"] == "/tmp"
    assert exec_params["env"] == %{"FOO" => "bar", "DROP" => nil}
    assert exec_params["size"] == %{"rows" => 24, "cols" => 80}

    assert exec_params["sandboxPolicy"] == %{
             "type" => "workspaceWrite",
             "writableRoots" => ["/tmp"]
           }

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(exec_id, %{"exitCode" => 0, "stdout" => "", "stderr" => ""})
    )

    assert {:ok, %{"exitCode" => 0}} = Task.await(exec_task, 200)

    write_task =
      Task.async(fn ->
        AppServer.command_exec_write(conn, "proc_1", delta: "abc", close_stdin: true)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, write_line}

    assert {:ok,
            %{
              "id" => write_id,
              "method" => "command/exec/write",
              "params" => %{
                "processId" => "proc_1",
                "deltaBase64" => write_delta,
                "closeStdin" => true
              }
            }} = Jason.decode(write_line)

    assert write_delta == Base.encode64("abc")
    AppServerSubprocess.send_stdout(Protocol.encode_response(write_id, %{}))
    assert {:ok, %{}} = Task.await(write_task, 200)

    terminate_task = Task.async(fn -> AppServer.command_exec_terminate(conn, "proc_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, terminate_line}

    assert {:ok,
            %{
              "id" => terminate_id,
              "method" => "command/exec/terminate",
              "params" => %{"processId" => "proc_1"}
            }} = Jason.decode(terminate_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(terminate_id, %{}))
    assert {:ok, %{}} = Task.await(terminate_task, 200)

    resize_task =
      Task.async(fn -> AppServer.command_exec_resize(conn, "proc_1", rows: 40, cols: 120) end)

    assert_receive {:app_server_subprocess_send, ^conn, resize_line}

    assert {:ok,
            %{
              "id" => resize_id,
              "method" => "command/exec/resize",
              "params" => %{"processId" => "proc_1", "size" => %{"rows" => 40, "cols" => 120}}
            }} = Jason.decode(resize_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(resize_id, %{}))
    assert {:ok, %{}} = Task.await(resize_task, 200)
  end

  test "account login_start encodes apiKey, chatgpt, and chatgptAuthTokens variants", %{
    conn: conn
  } do
    task1 = Task.async(fn -> AppServer.Account.login_start(conn, {:api_key, "sk-test"}) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line1}

    assert {:ok, %{"id" => req_id1, "method" => "account/login/start", "params" => params1}} =
             Jason.decode(request_line1)

    assert params1 == %{"type" => "apiKey", "apiKey" => "sk-test"}

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id1, %{"type" => "apiKey"}))
    assert {:ok, %{"type" => "apiKey"}} = Task.await(task1, 200)

    task2 = Task.async(fn -> AppServer.Account.login_start(conn, :chatgpt) end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line2}

    assert {:ok, %{"id" => req_id2, "method" => "account/login/start", "params" => params2}} =
             Jason.decode(request_line2)

    assert params2 == %{"type" => "chatgpt"}

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id2, %{
        "type" => "chatgpt",
        "loginId" => "login_1",
        "authUrl" => "https://example.com"
      })
    )

    assert {:ok, %{"type" => "chatgpt"}} = Task.await(task2, 200)

    task3 =
      Task.async(fn ->
        AppServer.Account.login_start(conn, %{
          "type" => "chatgptAuthTokens",
          "accessToken" => "token",
          "chatgptAccountId" => "acct_1",
          "chatgptPlanType" => "pro"
        })
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line3}

    assert {:ok, %{"id" => req_id3, "method" => "account/login/start", "params" => params3}} =
             Jason.decode(request_line3)

    assert params3 == %{
             "type" => "chatgptAuthTokens",
             "accessToken" => "token",
             "chatgptAccountId" => "acct_1",
             "chatgptPlanType" => "pro"
           }

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id3, %{"type" => "chatgptAuthTokens"})
    )

    assert {:ok, %{"type" => "chatgptAuthTokens"}} = Task.await(task3, 200)
  end

  test "account login_start encodes current ChatGPT login presentation options", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.Account.login_start(conn, :chatgpt,
          app_brand: :chatgpt,
          codex_streamlined_login: true,
          use_hosted_login_success_page: true
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "account/login/start",
              "params" => %{
                "type" => "chatgpt",
                "appBrand" => "chatgpt",
                "codexStreamlinedLogin" => true,
                "useHostedLoginSuccessPage" => true
              }
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(req_id, %{
        "type" => "chatgpt",
        "loginId" => "login_1",
        "authUrl" => "https://example.com"
      })
    )

    assert {:ok, %{"type" => "chatgpt"}} = Task.await(task, 200)
  end

  test "account add credits nudge email encodes credit type", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.Account.send_add_credits_nudge_email(conn, :usage_limit)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok,
            %{
              "id" => req_id,
              "method" => "account/sendAddCreditsNudgeEmail",
              "params" => %{"creditType" => "usage_limit"}
            }} = Jason.decode(request_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "sent"}))

    assert {:ok, %{"status" => "sent"}} = Task.await(task, 200)
  end

  test "account usage/workspace-messages/reset-credit wrappers encode current params", %{
    conn: conn
  } do
    usage_task = Task.async(fn -> AppServer.Account.usage(conn) end)
    assert_receive {:app_server_subprocess_send, ^conn, usage_line}

    assert {:ok, %{"id" => usage_id, "method" => "account/usage/read", "params" => nil}} =
             Jason.decode(usage_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(usage_id, %{
        "summary" => %{"lifetimeTokens" => 100},
        "dailyUsageBuckets" => nil
      })
    )

    assert {:ok, %{"summary" => %{"lifetimeTokens" => 100}}} = Task.await(usage_task, 200)

    messages_task = Task.async(fn -> AppServer.Account.workspace_messages(conn) end)
    assert_receive {:app_server_subprocess_send, ^conn, messages_line}

    assert {:ok,
            %{
              "id" => messages_id,
              "method" => "account/workspaceMessages/read",
              "params" => nil
            }} = Jason.decode(messages_line)

    AppServerSubprocess.send_stdout(
      Protocol.encode_response(messages_id, %{"featureEnabled" => true, "messages" => []})
    )

    assert {:ok, %{"featureEnabled" => true, "messages" => []}} =
             Task.await(messages_task, 200)

    consume_task =
      Task.async(fn ->
        AppServer.Account.consume_rate_limit_reset_credit(conn, credit_id: "credit_1")
      end)

    assert_receive {:app_server_subprocess_send, ^conn, consume_line}

    assert {:ok,
            %{
              "id" => consume_id,
              "method" => "account/rateLimitResetCredit/consume",
              "params" => %{"creditId" => "credit_1"}
            }} = Jason.decode(consume_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(consume_id, %{"status" => "ok"}))

    assert {:ok, %{"status" => "ok"}} = Task.await(consume_task, 200)
  end

  test "consume_rate_limit_reset_credit/2 omits creditId when not supplied", %{conn: conn} do
    task = Task.async(fn -> AppServer.Account.consume_rate_limit_reset_credit(conn) end)
    assert_receive {:app_server_subprocess_send, ^conn, request_line}

    assert {:ok, %{"method" => "account/rateLimitResetCredit/consume", "params" => %{} = params}} =
             Jason.decode(request_line)

    refute Map.has_key?(params, "creditId")

    req_id = Jason.decode!(request_line)["id"]
    AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "ok"}))
    assert {:ok, %{"status" => "ok"}} = Task.await(task, 200)
  end

  test "model, realtime, and windows sandbox wrappers encode current params", %{
    conn: conn
  } do
    model_task = Task.async(fn -> AppServer.model_list(conn, include_hidden: true, limit: 3) end)
    assert_receive {:app_server_subprocess_send, ^conn, model_line}

    assert {:ok,
            %{
              "id" => model_id,
              "method" => "model/list",
              "params" => %{"includeHidden" => true, "limit" => 3}
            }} = Jason.decode(model_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(model_id, %{"data" => []}))
    assert {:ok, %{"data" => []}} = Task.await(model_task, 200)

    realtime_start_task =
      Task.async(fn ->
        AppServer.thread_realtime_start(conn, "thr_1", "Listen",
          session_id: "rt_1",
          output_modality: :audio
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, realtime_start_line}

    assert {:ok,
            %{
              "id" => realtime_start_id,
              "method" => "thread/realtime/start",
              "params" => %{
                "threadId" => "thr_1",
                "prompt" => "Listen",
                "outputModality" => "audio",
                "sessionId" => "rt_1"
              }
            }} = Jason.decode(realtime_start_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(realtime_start_id, %{}))
    assert {:ok, %{}} = Task.await(realtime_start_task, 200)

    realtime_audio_task =
      Task.async(fn ->
        AppServer.thread_realtime_append_audio(conn, "thr_1",
          data: "YmFzZTY0",
          sample_rate: 24_000,
          num_channels: 1,
          samples_per_channel: 512
        )
      end)

    assert_receive {:app_server_subprocess_send, ^conn, realtime_audio_line}

    assert {:ok,
            %{
              "id" => realtime_audio_id,
              "method" => "thread/realtime/appendAudio",
              "params" => %{
                "threadId" => "thr_1",
                "audio" => %{
                  "data" => "YmFzZTY0",
                  "sampleRate" => 24_000,
                  "numChannels" => 1,
                  "samplesPerChannel" => 512
                }
              }
            }} = Jason.decode(realtime_audio_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(realtime_audio_id, %{}))
    assert {:ok, %{}} = Task.await(realtime_audio_task, 200)

    realtime_text_task =
      Task.async(fn -> AppServer.thread_realtime_append_text(conn, "thr_1", "hello") end)

    assert_receive {:app_server_subprocess_send, ^conn, realtime_text_line}

    assert {:ok,
            %{
              "id" => realtime_text_id,
              "method" => "thread/realtime/appendText",
              "params" => %{"threadId" => "thr_1", "text" => "hello"}
            }} = Jason.decode(realtime_text_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(realtime_text_id, %{}))
    assert {:ok, %{}} = Task.await(realtime_text_task, 200)

    realtime_stop_task = Task.async(fn -> AppServer.thread_realtime_stop(conn, "thr_1") end)
    assert_receive {:app_server_subprocess_send, ^conn, realtime_stop_line}

    assert {:ok,
            %{
              "id" => realtime_stop_id,
              "method" => "thread/realtime/stop",
              "params" => %{"threadId" => "thr_1"}
            }} = Jason.decode(realtime_stop_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(realtime_stop_id, %{}))
    assert {:ok, %{}} = Task.await(realtime_stop_task, 200)

    windows_task =
      Task.async(fn -> AppServer.windows_sandbox_setup_start(conn, :unelevated, cwd: "/tmp") end)

    assert_receive {:app_server_subprocess_send, ^conn, windows_line}

    assert {:ok,
            %{
              "id" => windows_id,
              "method" => "windowsSandbox/setupStart",
              "params" => %{"mode" => "unelevated", "cwd" => "/tmp"}
            }} = Jason.decode(windows_line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(windows_id, %{"started" => true}))
    assert {:ok, %{"started" => true}} = Task.await(windows_task, 200)
  end

  describe "thread_compact/2" do
    test "encodes thread/compact/start requests", %{conn: conn} do
      task =
        Task.async(fn ->
          AppServer.thread_compact(conn, "thr_123")
        end)

      assert_receive {:app_server_subprocess_send, ^conn, request_line}

      assert {:ok,
              %{
                "id" => req_id,
                "method" => "thread/compact/start",
                "params" => %{"threadId" => "thr_123"}
              }} = Jason.decode(request_line)

      AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "started"}))

      assert {:ok, %{"status" => "started"}} = Task.await(task, 200)
    end
  end

  describe "Stage 5 P1 wrappers" do
    test "thread_delete/2 encodes threadId", %{conn: conn} do
      task = Task.async(fn -> AppServer.thread_delete(conn, "thr_123") end)
      assert_receive {:app_server_subprocess_send, ^conn, request_line}

      assert {:ok,
              %{
                "id" => req_id,
                "method" => "thread/delete",
                "params" => %{"threadId" => "thr_123"}
              }} =
               Jason.decode(request_line)

      AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"deleted" => true}))
      assert {:ok, %{"deleted" => true}} = Task.await(task, 200)
    end

    test "thread_settings_update/3 encodes overrides including double-option serviceTier", %{
      conn: conn
    } do
      task =
        Task.async(fn ->
          AppServer.thread_settings_update(conn, "thr_123",
            cwd: "/tmp",
            approval_policy: :on_request,
            approvals_reviewer: :auto_review,
            sandbox_policy: %{type: :workspace_write, writable_roots: ["/tmp"]},
            model: "gpt-6-luna",
            service_tier: nil,
            effort: :high,
            summary: :concise
          )
        end)

      assert_receive {:app_server_subprocess_send, ^conn, request_line}

      assert {:ok, %{"id" => req_id, "method" => "thread/settings/update", "params" => params}} =
               Jason.decode(request_line)

      assert params["threadId"] == "thr_123"
      assert params["cwd"] == "/tmp"
      assert params["approvalPolicy"] == "on-request"
      assert params["approvalsReviewer"] == "auto_review"
      assert params["sandboxPolicy"]["type"] == "workspaceWrite"
      assert params["model"] == "gpt-6-luna"
      assert Map.has_key?(params, "serviceTier")
      assert params["serviceTier"] == nil
      assert params["effort"] == "high"
      assert params["summary"] == "concise"

      AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "queued"}))
      assert {:ok, %{"status" => "queued"}} = Task.await(task, 200)
    end

    test "thread_settings_update/3 omits serviceTier entirely when not supplied", %{conn: conn} do
      task =
        Task.async(fn ->
          AppServer.thread_settings_update(conn, "thr_123", model: "gpt-6-luna")
        end)

      assert_receive {:app_server_subprocess_send, ^conn, request_line}

      assert {:ok, %{"id" => req_id, "params" => params}} = Jason.decode(request_line)
      refute Map.has_key?(params, "serviceTier")

      AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "queued"}))
      assert {:ok, %{"status" => "queued"}} = Task.await(task, 200)
    end

    test "background terminal wrappers encode thread-scoped params", %{conn: conn} do
      clean_task =
        Task.async(fn -> AppServer.thread_background_terminals_clean(conn, "thr_1") end)

      assert_receive {:app_server_subprocess_send, ^conn, clean_line}

      assert {:ok,
              %{
                "id" => clean_id,
                "method" => "thread/backgroundTerminals/clean",
                "params" => %{"threadId" => "thr_1"}
              }} = Jason.decode(clean_line)

      AppServerSubprocess.send_stdout(Protocol.encode_response(clean_id, %{}))
      assert {:ok, %{}} = Task.await(clean_task, 200)

      list_task =
        Task.async(fn ->
          AppServer.thread_background_terminals_list(conn, "thr_1", limit: 10, cursor: "abc")
        end)

      assert_receive {:app_server_subprocess_send, ^conn, list_line}

      assert {:ok,
              %{
                "id" => list_id,
                "method" => "thread/backgroundTerminals/list",
                "params" => %{"threadId" => "thr_1", "limit" => 10, "cursor" => "abc"}
              }} = Jason.decode(list_line)

      AppServerSubprocess.send_stdout(
        Protocol.encode_response(list_id, %{"data" => [], "nextCursor" => nil})
      )

      assert {:ok, %{"data" => []}} = Task.await(list_task, 200)

      terminate_task =
        Task.async(fn ->
          AppServer.thread_background_terminals_terminate(conn, "thr_1", "proc_1")
        end)

      assert_receive {:app_server_subprocess_send, ^conn, terminate_line}

      assert {:ok,
              %{
                "id" => terminate_id,
                "method" => "thread/backgroundTerminals/terminate",
                "params" => %{"threadId" => "thr_1", "processId" => "proc_1"}
              }} = Jason.decode(terminate_line)

      AppServerSubprocess.send_stdout(
        Protocol.encode_response(terminate_id, %{"terminated" => true})
      )

      assert {:ok, %{"terminated" => true}} = Task.await(terminate_task, 200)
    end

    test "permission_profile_list/2 encodes pagination params", %{conn: conn} do
      task =
        Task.async(fn -> AppServer.permission_profile_list(conn, limit: 5, cursor: "next") end)

      assert_receive {:app_server_subprocess_send, ^conn, request_line}

      assert {:ok,
              %{
                "id" => req_id,
                "method" => "permissionProfile/list",
                "params" => %{"limit" => 5, "cursor" => "next"}
              }} = Jason.decode(request_line)

      AppServerSubprocess.send_stdout(
        Protocol.encode_response(req_id, %{"data" => [], "nextCursor" => nil})
      )

      assert {:ok, %{"data" => []}} = Task.await(task, 200)
    end

    test "model_provider_capabilities_read/1 sends an empty request", %{conn: conn} do
      task = Task.async(fn -> AppServer.model_provider_capabilities_read(conn) end)
      assert_receive {:app_server_subprocess_send, ^conn, request_line}

      assert {:ok, %{"id" => req_id, "method" => "modelProvider/capabilities/read"}} =
               Jason.decode(request_line)

      AppServerSubprocess.send_stdout(
        Protocol.encode_response(req_id, %{
          "namespaceTools" => true,
          "imageGeneration" => true,
          "webSearch" => false
        })
      )

      assert {:ok, %{"namespaceTools" => true}} = Task.await(task, 200)
    end

    test "thread_realtime_start/4 encodes flushTranscriptTailOnSessionEnd", %{conn: conn} do
      task =
        Task.async(fn ->
          AppServer.thread_realtime_start(conn, "thr_1", "hello",
            flush_transcript_tail_on_session_end: true
          )
        end)

      assert_receive {:app_server_subprocess_send, ^conn, request_line}

      assert {:ok, %{"id" => req_id, "params" => params}} = Jason.decode(request_line)
      assert params["flushTranscriptTailOnSessionEnd"] == true

      AppServerSubprocess.send_stdout(Protocol.encode_response(req_id, %{"status" => "ok"}))
      assert {:ok, %{"status" => "ok"}} = Task.await(task, 200)
    end

    test "thread_realtime_append_speech/3 and thread_realtime_list_voices/1 encode params", %{
      conn: conn
    } do
      speech_task =
        Task.async(fn ->
          AppServer.thread_realtime_append_speech(conn, "thr_1", "hello there")
        end)

      assert_receive {:app_server_subprocess_send, ^conn, speech_line}

      assert {:ok,
              %{
                "id" => speech_id,
                "method" => "thread/realtime/appendSpeech",
                "params" => %{"threadId" => "thr_1", "text" => "hello there"}
              }} = Jason.decode(speech_line)

      AppServerSubprocess.send_stdout(Protocol.encode_response(speech_id, %{}))
      assert {:ok, %{}} = Task.await(speech_task, 200)

      voices_task = Task.async(fn -> AppServer.thread_realtime_list_voices(conn) end)
      assert_receive {:app_server_subprocess_send, ^conn, voices_line}

      assert {:ok,
              %{"id" => voices_id, "method" => "thread/realtime/listVoices", "params" => %{}}} =
               Jason.decode(voices_line)

      AppServerSubprocess.send_stdout(Protocol.encode_response(voices_id, %{"voices" => []}))
      assert {:ok, %{"voices" => []}} = Task.await(voices_task, 200)
    end
  end

  test "0.172 provider and goal methods preserve wire omission and explicit null", %{conn: conn} do
    assert_rpc(conn, "modelProvider/list", %{}, %{"data" => []}, fn ->
      AppServer.model_provider_list(conn)
    end)

    assert_rpc(conn, "modelProvider/default/set", %{"providerId" => "openai"}, %{}, fn ->
      AppServer.model_provider_default_set(conn, "openai")
    end)

    assert_rpc(
      conn,
      "modelProvider/config/write",
      %{"settings" => %{"type" => "customGateway", "providerId" => "example", "baseUrl" => nil}},
      %{},
      fn ->
        AppServer.model_provider_config_write(conn, %{
          "type" => "customGateway",
          "providerId" => "example",
          "baseUrl" => nil
        })
      end
    )

    assert_rpc(
      conn,
      "thread/goal/set",
      %{"threadId" => "thr_1", "objective" => "ok", "origin" => "user", "status" => "paused"},
      %{"goal" => %{"status" => "paused"}},
      fn ->
        AppServer.thread_goal_set(conn, "thr_1", objective: "ok", origin: :user, status: :paused)
      end
    )

    assert_rpc(
      conn,
      "thread/goal/set",
      %{"threadId" => "thr_1", "tokenBudget" => nil},
      %{"goal" => %{}},
      fn ->
        AppServer.thread_goal_set(conn, "thr_1", token_budget: nil)
      end
    )

    assert_rpc(conn, "thread/goal/get", %{"threadId" => "thr_1"}, %{"goal" => nil}, fn ->
      AppServer.thread_goal_get(conn, "thr_1")
    end)

    assert_rpc(
      conn,
      "thread/goal/clear",
      %{"threadId" => "thr_1", "origin" => "automatic"},
      %{"cleared" => false},
      fn ->
        AppServer.thread_goal_clear(conn, "thr_1", origin: :automatic)
      end
    )
  end

  test "0.172 search and list preserve filters and occurrence cursors", %{conn: conn} do
    assert_rpc(
      conn,
      "thread/list",
      %{
        "includedThreadIds" => [],
        "sectionId" => nil,
        "currentAccountOnly" => false,
        "excludedThreadIds" => ["thr_x"]
      },
      %{"data" => []},
      fn ->
        AppServer.thread_list(conn,
          included_thread_ids: [],
          section_id: nil,
          current_account_only: false,
          excluded_thread_ids: ["thr_x"]
        )
      end
    )

    assert_rpc(
      conn,
      "thread/search",
      %{
        "searchTerm" => "sample",
        "includeAttachedThreads" => true,
        "currentAccountOnly" => false,
        "sortKey" => "recency_at"
      },
      %{"data" => []},
      fn ->
        AppServer.thread_search(conn, "sample",
          include_attached_threads: true,
          current_account_only: false,
          sort_key: :recency_at
        )
      end
    )

    result = %{
      "data" => [%{"snippet" => "x", "range" => %{"start" => 0, "end" => 1}}],
      "nextCursor" => "opaque"
    }

    assert_rpc(
      conn,
      "thread/searchOccurrences",
      %{"threadId" => "thr_1", "searchTerm" => "sample", "cursor" => "previous", "limit" => 1},
      result,
      fn ->
        AppServer.thread_search_occurrences(conn, "thr_1", "sample", cursor: "previous", limit: 1)
      end
    )

    assert {:error, :explicit_request_id_requires_remote_connection} =
             AppServer.thread_search_stream(conn, "search-a", "sample")
  end

  test "turn start forwards the caller's cyber program", %{conn: conn} do
    task =
      Task.async(fn ->
        AppServer.turn_start(conn, "thr_1", "ok", cyber_access_program: :standard)
      end)

    assert_receive {:app_server_subprocess_send, ^conn, line}

    assert %{
             "id" => id,
             "method" => "turn/start",
             "params" => %{"cyberAccessProgram" => "standard"}
           } = Jason.decode!(line)

    AppServerSubprocess.send_stdout(Protocol.encode_response(id, %{}))
    assert {:ok, %{}} = Task.await(task, 500)
  end

  defp assert_rpc(conn, method, params, response, callback) do
    task = Task.async(callback)
    assert_receive {:app_server_subprocess_send, ^conn, line}, 500
    assert %{"id" => id, "method" => ^method, "params" => ^params} = Jason.decode!(line)
    AppServerSubprocess.send_stdout(Protocol.encode_response(id, response))
    assert {:ok, ^response} = Task.await(task, 500)
  end

  test "rejects invalid item deferral before sending", %{conn: conn} do
    assert {:error, _} =
             AppServer.thread_items_list(conn, "t", defer_output: true, turn_id: "turn")

    assert {:error, _} =
             AppServer.thread_items_list(conn, "t", defer_output: %{command_execution: true})

    assert {:error, _} = AppServer.thread_items_read(conn, "t", "turn", [])
  end
end
