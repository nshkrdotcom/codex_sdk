Mix.Task.run("app.start")
Code.require_file("support/example_helper.exs", __DIR__)
alias CodexExamples.Support
Support.init!()

alias Codex.{FunctionTool, ToolOutput, Tools}

defmodule CodexExamples.StructuredBundleTool do
  use FunctionTool,
    name: "structured_bundle",
    description: "Read the SDK release version as text and a file",
    parameters: %{topic: :string},
    handler: fn %{"topic" => "version"}, _ctx ->
      data = File.read!("VERSION")

      {:ok,
       [
         ToolOutput.text(String.trim(data)),
         ToolOutput.file(%{
           data: Base.encode64(data),
           filename: "VERSION",
           mime_type: "text/plain"
         })
       ]}
    end
end

{:ok, _} = Tools.register(CodexExamples.StructuredBundleTool)
{:ok, bundle} = Tools.invoke("structured_bundle", %{"topic" => "version"}, %{})
{:ok, thread} = Codex.start_thread(Support.codex_options!(), Support.thread_opts!())

{:ok, result} =
  Codex.Thread.run(
    thread,
    "Extract the SDK version from this tool output. No tools. Reply only with the version. #{inspect(bundle)}"
  )

IO.puts(result.final_response.text)
