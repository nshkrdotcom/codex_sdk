Code.require_file("support/example_helper.exs", __DIR__)
alias CodexExamples.Support
Support.init!()
# Retry only an idempotent local CLI query. Never replay a potentially billable turn.
{:ok, result} =
  Codex.Retry.with_retry(
    fn ->
      Codex.CLI.run(["--version"], Support.command_opts(codex_opts: Support.codex_options!()))
    end,
    max_attempts: 3,
    base_delay_ms: 200
  )

0 = result.exit_code
IO.puts(String.trim(result.stdout))
