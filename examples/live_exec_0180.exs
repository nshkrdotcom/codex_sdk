Mix.Task.run("app.start")
Code.require_file("support/example_helper.exs", __DIR__)
alias CodexExamples.Support
alias Codex.{AppServer, Thread}
Support.init!()
opts = Support.codex_options!()
{:ok, conn} = AppServer.connect(opts, experimental_api: true)

try do
  {:ok, _config} = AppServer.config_read(conn, exclude_origins: true)

  {:ok, features} =
    AppServer.experimental_feature_list(conn, names: ["multi_agent"], compact: true)

  IO.puts("Filtered features: #{length(features["states"] || features["data"])}")
after
  AppServer.disconnect(conn)
end

{:ok, source} =
  Codex.start_thread(
    opts,
    Support.thread_opts!(read_memories: false, subagents: false, web_search_mode: :disabled)
  )

{:ok, first} = Thread.run(source, "Remember the word river. Reply only OK. Do not use tools.")
id = first.thread.thread_id
{:ok, fork} = Codex.start_thread(opts, Support.thread_opts!(fork_from: id))
{:ok, second} = Thread.run(fork, "What word did I ask you to remember? One word. No tools.")
true = is_binary(second.thread.thread_id) and second.thread.thread_id != id
IO.puts("Fork response: #{second.final_response.text}")
{:ok, third} = Thread.run(second.thread, "Repeat that word. No tools.")
true = third.thread.thread_id == second.thread.thread_id
IO.puts("Resumed fork: #{third.final_response.text}")
