defmodule Codex.CurrentExecTest do
  use ExUnit.Case, async: true
  alias Codex.{Events, Items, Thread}

  test "compact tool attempts preserve the public fields" do
    raw = %{"id" => "i1", "type" => "tool_call", "tool" => "shell"}
    assert raw == raw |> Items.parse!() |> Items.to_map()
  end

  test "commentary and unphased messages cannot supersede a completed final answer" do
    thread = %Thread{codex_opts: nil, thread_opts: nil}

    events =
      for phase <- ["commentary", "final_answer", nil, "commentary"] do
        %Events.ItemCompleted{
          item: %Items.AgentMessage{phase: phase, text: Jason.encode!(%{phase: phase})}
        }
      end

    events =
      events ++
        [
          %Events.TurnCompleted{
            final_response: %Items.AgentMessage{phase: "commentary", text: "progress"}
          }
        ]

    assert {_, %{parsed: %{"phase" => "final_answer"}}, _} =
             Thread.reduce_events(thread, events, %{structured_output?: true})

    assert {_, nil, _} = Thread.reduce_events(thread, Enum.take(events, 1), %{})
  end
end
