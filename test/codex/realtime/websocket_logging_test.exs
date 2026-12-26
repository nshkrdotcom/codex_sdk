defmodule Codex.Realtime.WebSocketLoggingTest do
  use ExUnit.Case, async: false
  import ExUnit.CaptureLog
  alias Codex.Realtime.OpenAIWebSocket

  test "disconnect and termination do not log connection headers or reason payloads" do
    state = %OpenAIWebSocket{session_pid: self()}
    detail = %{conn: %{extra_headers: [{"Authorization", "Bearer synthetic-test-secret"}]}}

    log =
      capture_log(fn ->
        OpenAIWebSocket.handle_disconnect(detail, state)
        OpenAIWebSocket.terminate(detail, state)
      end)

    refute log =~ "synthetic-test-secret"
  end
end
