defmodule Codex.CLI0180Test do
  use ExUnit.Case, async: true
  alias Codex.AppServer.ItemAdapter
  alias Codex.Events.ThreadStarted
  alias Codex.Exec.Options, as: ExecOptions
  alias Codex.{Items, Options, Thread}
  alias Codex.Runtime.Exec

  defp render(attrs, extra \\ %{}) do
    with {:ok, c} <- Options.new(%{codex_path_override: "/bin/echo", reasoning_effort: :low}),
         {:ok, t} <- Thread.Options.new(attrs),
         {:ok, e} <-
           ExecOptions.new(Map.merge(%{thread: Thread.build(c, t), codex_opts: c}, extra)) do
      Exec.render_for_test(exec_opts: e, input: "hello")
    end
  end

  test "remote launch cannot ignore explicit false" do
    assert {:error, _} = render(%{remote: "ws://127.0.0.1:3000", read_memories: false})
  end

  test "an exact fork is a distinct exec command" do
    assert {:ok, %{args: args}} = render(%{fork_from: "thr-123"})
    assert Enum.take(args, -3) == ["fork", "thr-123", "-"]
    assert {:error, _} = render(%{fork_from: "--last"})
  end

  test "new local controls reach exec, including negative preferences" do
    assert {:ok, %{args: args}} =
             render(%{
               read_memories: false,
               subagents: false,
               service_tier: "flex",
               web_search_mode: :indexed,
               worktree: true
             })

    for flag <-
          ~w(--no-read-memories --no-subagents --service-tier flex --worktree --web-search indexed),
        do: assert(flag in args)
  end

  test "rejects invalid booleans and obsolete continuation tokens" do
    assert {:error, _} = Thread.Options.new(read_memories: "yes")
    assert {:error, _} = render(%{}, %{continuation_token: "deprecated"})
  end

  test "file change environment URIs and MCP progress survive round trip" do
    change = %{
      "path" => "a",
      "kind" => "update",
      "path_uri" => "file:///a",
      "move_path_uri" => "file:///b"
    }

    parsed = Items.parse!(%{"type" => "file_change", "changes" => [change]})
    assert Items.to_map(parsed)["changes"] == [change]
    item = Items.parse!(%{"type" => "mcp_tool_call", "progress" => "halfway"})
    assert Items.to_map(item)["progress"] == "halfway"
  end

  test "subsequent turns resume the new fork" do
    {:ok, c} = Options.new(%{})
    {:ok, t} = Thread.Options.new(fork_from: "source")

    {thread, _, _} =
      Thread.reduce_events(Thread.build(c, t), [%ThreadStarted{thread_id: "new"}], %{})

    assert thread.thread_opts.fork_from == nil
    {:ok, e} = ExecOptions.new(thread: thread, codex_opts: c)
    assert {:ok, %{args: args}} = Exec.render_for_test(exec_opts: e, input: "next")
    assert Enum.take(args, -2) == ["resume", "new"]
  end

  test "app-server accepts string changes and structured rename URIs" do
    changes = [
      %{"path" => "a", "kind" => "add"},
      %{
        "path" => "b",
        "pathUri" => "file:///b",
        "kind" => %{"type" => "update", "movePathUri" => "file:///c"}
      }
    ]

    assert {:ok, %{changes: [_, %{path_uri: "file:///b", move_path_uri: "file:///c"}]}} =
             ItemAdapter.to_item(%{"type" => "fileChange", "changes" => changes})
  end

  test "exec-only controls do not disappear on app-server" do
    for attr <- [
          read_memories: false,
          subagents: false,
          worktree: true,
          fork_from: "source",
          strict_config: true
        ] do
      assert {:error, _} = Thread.Options.new([attr, transport: {:app_server, self()}])
    end

    assert {:ok, %{args: args}} = render(%{strict_config: true, web_search_mode: :indexed})
    assert "--strict-config" in args
    refute ~s(web_search="indexed") in args
  end

  test "remote exec accepts explicit turn selection without projecting local defaults" do
    attrs = %{remote: "ws://127.0.0.1:3000"}

    assert {:ok, %{args: args}} =
             render(attrs, %{turn_opts: %{model: "gpt-6.3-astra", reasoning_effort: :low}})

    assert Enum.take(args, -4) == ["--model", "gpt-6.3-astra", "--effort", "low"]
    assert {:error, _} = render(attrs, %{turn_opts: %{model: "--help"}})
  end

  test "exec markers round-trip without treating function results as new calls" do
    for raw <- [
          %{"type" => "hook_prompt"},
          %{"type" => "function_call_output", "name" => "query"},
          %{"type" => "sub_agent_activity", "kind" => "interrupted"}
        ] do
      assert Items.to_map(Items.parse!(raw)) == raw
    end

    assert %{type: :collab_agent_tool_call, tool: "wait"} =
             Items.parse!(%{"type" => "collab_tool_call", "tool" => "wait"})
  end
end
