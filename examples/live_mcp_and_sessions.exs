Mix.Task.run("app.start")
Code.require_file("support/example_helper.exs", __DIR__)
alias CodexExamples.Support
Support.init!()

alias Codex.{AppServer, Thread}
opts = Support.codex_options!()
{:ok, conn} = AppServer.connect(opts)

count =
  try do
    {:ok, %{"data" => servers}} = AppServer.Mcp.list_servers(conn, detail: :tools_and_auth_only)
    length(servers)
  after
    AppServer.disconnect(conn)
  end

IO.puts("MCP servers on first page: #{count}")
{:ok, thread} = Codex.start_thread(opts, Support.thread_opts!())
{:ok, first} = Thread.run(thread, "Remember the MCP page count #{count}. Reply OK. No tools.")

{:ok, second} =
  Thread.run(first.thread, "What was the page count? Reply only with the number. No tools.")

true = is_binary(first.thread.thread_id) and first.thread.thread_id == second.thread.thread_id
IO.puts("Resumed answer: #{second.final_response.text}")
