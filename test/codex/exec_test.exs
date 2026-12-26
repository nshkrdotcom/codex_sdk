defmodule Codex.ExecTest do
  use ExUnit.Case, async: true

  alias Codex.TestSupport.Env

  import ExUnit.CaptureLog

  alias CliSubprocessCore.GovernedAuthority, as: CoreGovernedAuthority
  alias CliSubprocessCore.TestSupport.FakeSSH
  alias Codex.Config.Defaults
  alias Codex.{Events, Exec, Items, Options, Thread}
  alias Codex.Exec.CancellationRegistry
  alias Codex.Exec.Options, as: ExecOptions
  alias Codex.Runtime.Exec, as: RuntimeExec
  alias Codex.TestSupport.FixtureScripts
  alias Codex.TestSupport.GovernedAuthority
  alias Codex.Thread.Options, as: ThreadOptions
  import Codex.Test.ModelFixtures

  @moduletag :capture_log

  test "injects custom env into codex exec processes" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      echo "{\\"type\\":\\"turn.completed\\",\\"turn_id\\":\\"turn_env\\",\\"thread_id\\":\\"thread_env\\",\\"final_response\\":{\\"type\\":\\"text\\",\\"text\\":\\"${CUSTOM_ENV}\\"}}"
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    exec_opts = %{
      codex_opts: codex_opts,
      env: %{"CUSTOM_ENV" => "injected-value"}
    }

    assert {:ok, %{events: events}} = Exec.run("hi", exec_opts)

    assert Enum.any?(events, fn
             %Events.TurnCompleted{final_response: response} ->
               final_text(response) == "injected-value"

             _ ->
               false
           end)
  end

  test "sets default exec originator env when not provided" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      echo "{\\"type\\":\\"turn.completed\\",\\"turn_id\\":\\"turn_originator\\",\\"thread_id\\":\\"thread_originator\\",\\"final_response\\":{\\"type\\":\\"text\\",\\"text\\":\\"${CODEX_INTERNAL_ORIGINATOR_OVERRIDE}\\"}}"
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    assert {:ok, %{events: events}} = Exec.run("originator", %{codex_opts: codex_opts})

    assert Enum.any?(events, fn
             %Events.TurnCompleted{final_response: response} ->
               final_text(response) == "codex_sdk_elixir"

             _ ->
               false
           end)
  end

  test "preserves caller-provided originator env override" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      echo "{\\"type\\":\\"turn.completed\\",\\"turn_id\\":\\"turn_originator_custom\\",\\"thread_id\\":\\"thread_originator_custom\\",\\"final_response\\":{\\"type\\":\\"text\\",\\"text\\":\\"${CODEX_INTERNAL_ORIGINATOR_OVERRIDE}\\"}}"
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    exec_opts = %{
      codex_opts: codex_opts,
      env: %{"CODEX_INTERNAL_ORIGINATOR_OVERRIDE" => "caller-set-originator"}
    }

    assert {:ok, %{events: events}} = Exec.run("originator", exec_opts)

    assert Enum.any?(events, fn
             %Events.TurnCompleted{final_response: response} ->
               final_text(response) == "caller-set-originator"

             _ ->
               false
           end)
  end

  test "governed exec ignores ambient API env when clear_env materializes auth" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      exit 0
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    previous = System.get_env("OPENAI_API_KEY")
    Env.put("OPENAI_API_KEY", "ambient-openai-key")

    on_exit(fn ->
      case previous do
        nil -> Env.delete("OPENAI_API_KEY")
        value -> Env.put("OPENAI_API_KEY", value)
      end
    end)

    {:ok, codex_opts} =
      Options.new(%{
        governed_authority:
          GovernedAuthority.command_refs(
            command: script_path,
            env: %{
              "CODEX_HOME" => "/tmp/materialized-codex-home",
              "CODEX_API_KEY" => "materialized-key",
              "OPENAI_API_KEY" => "materialized-key",
              "OPENAI_BASE_URL" => "https://materialized.example.com/v1"
            }
          )
      })

    assert {:ok, exec_opts} = ExecOptions.new(%{codex_opts: codex_opts, clear_env?: true})

    assert {:ok, rendered} = RuntimeExec.render_for_test(exec_opts: exec_opts, input: "hi")
    assert rendered.env["OPENAI_API_KEY"] == "materialized-key"
    refute rendered.env["OPENAI_API_KEY"] == "ambient-openai-key"
  end

  test "governed exec renders materialized env only when clear_env is enabled" do
    GovernedAuthority.with_clean_ambient(fn ->
      script_path =
        temp_script("""
        #!/usr/bin/env bash
        exit 0
        """)
        |> tap(&on_exit(fn -> File.rm_rf(&1) end))

      {:ok, codex_opts} =
        Options.new(%{
          governed_authority:
            GovernedAuthority.command_refs(
              command: script_path,
              env: %{
                "CODEX_HOME" => "/tmp/materialized-codex-home",
                "CODEX_API_KEY" => "materialized-key",
                "OPENAI_API_KEY" => "materialized-key",
                "OPENAI_BASE_URL" => "https://materialized.example.com/v1"
              }
            )
        })

      assert {:ok, exec_opts} =
               ExecOptions.new(%{
                 codex_opts: codex_opts,
                 clear_env?: true
               })

      assert {:ok, rendered} = RuntimeExec.render_for_test(exec_opts: exec_opts, input: "hi")
      assert rendered.clear_env? == true
      assert rendered.env["CODEX_API_KEY"] == "materialized-key"
      assert rendered.env["OPENAI_API_KEY"] == "materialized-key"
      assert rendered.env["OPENAI_BASE_URL"] == "https://materialized.example.com/v1"
      assert rendered.env["CODEX_HOME"] == "/tmp/materialized-codex-home"

      assert {:ok, session_opts} =
               RuntimeExec.build_session_options(
                 exec_opts: exec_opts,
                 input: "hi",
                 subscriber: self()
               )

      assert %CoreGovernedAuthority{} = core_authority = session_opts[:governed_authority]
      assert core_authority.authority_ref == codex_opts.governed_authority.authority_ref
      assert core_authority.env == codex_opts.governed_authority.env
      refute is_struct(core_authority, Codex.GovernedAuthority)

      assert {:error, {:governed_clear_env_required, :exec, false}} =
               ExecOptions.new(%{codex_opts: codex_opts, clear_env?: false})

      assert {:error, {:governed_option_supplementation, :exec, :env}} =
               ExecOptions.new(%{
                 codex_opts: codex_opts,
                 env: %{"OPENAI_API_KEY" => "smuggled-key"}
               })

      assert {:error, {:governed_execution_surface_mismatch, :surface_kind}} =
               ExecOptions.new(%{
                 codex_opts: codex_opts,
                 execution_surface: %{
                   surface_kind: :ssh_exec,
                   transport_options: [destination: "smuggled.example"],
                   target_id: "target-codex-test",
                   lease_ref: "lease-codex-test"
                 }
               })
    end)
  end

  test "governed exec revalidates expiry at the launch boundary" do
    assert {:ok, codex_opts} =
             Options.new(%{governed_authority: GovernedAuthority.command_refs()})

    expired_authority = %{
      codex_opts.governed_authority
      | expires_at: DateTime.add(DateTime.utc_now(), -1, :second)
    }

    assert {:ok, exec_opts} =
             ExecOptions.new(%{
               codex_opts: %{codex_opts | governed_authority: expired_authority}
             })

    assert {:error, :expired_governed_materialization} =
             RuntimeExec.render_for_test(exec_opts: exec_opts, input: "expired")
  end

  test "keeps SDK cancellation token out of stable CLI argv" do
    capture_path =
      Path.join(System.tmp_dir!(), "codex_exec_args_#{System.unique_integer([:positive])}")

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    exec_opts = %{codex_opts: codex_opts, cancellation_token: "cancel-me"}

    assert {:ok, _} = Exec.run("cancel", exec_opts)

    args = read_captured_args(capture_path)

    refute "--cancellation-token" in args
    refute "cancel-me" in args
  end

  test "governed exec unregisters cancellation state after exact materialization exits" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      echo '{"type":"turn.completed","turn_id":"turn_governed","thread_id":"thread_governed","final_response":{"type":"text","text":"done"}}'
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    token = "governed-cancel-#{System.unique_integer([:positive])}"

    authority =
      GovernedAuthority.command_refs(
        command: script_path,
        env: %{
          "CODEX_HOME" => "/tmp/materialized-codex-home",
          "CODEX_API_KEY" => "CANCEL-MATERIALIZED-SECRET",
          "OPENAI_API_KEY" => "CANCEL-MATERIALIZED-SECRET",
          "OPENAI_BASE_URL" => "https://materialized.example.com/v1"
        }
      )

    assert {:ok, codex_opts} = Options.new(%{governed_authority: authority})
    {:ok, launch} = ExecOptions.new(%{codex_opts: codex_opts, cancellation_token: token})

    assert {:ok, %{args: args}} =
             RuntimeExec.render_for_test(exec_opts: launch, input: "cancel cleanup")

    refute "--cancellation-token" in args

    assert {:ok, _result} =
             Exec.run("cancel cleanup", %{
               codex_opts: codex_opts,
               cancellation_token: token
             })

    assert CancellationRegistry.transports_for_token(token) == []
    refute inspect(codex_opts) =~ "CANCEL-MATERIALIZED-SECRET"
  end

  test "exec preserves execution_surface over fake SSH" do
    fake_ssh = FakeSSH.new!()

    capture_path =
      Path.join(System.tmp_dir!(), "codex_exec_fake_ssh_#{System.unique_integer([:positive])}")

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
          FakeSSH.cleanup(fake_ssh)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    assert {:ok, _result} =
             Exec.run("hello over ssh", %{
               codex_opts: codex_opts,
               execution_surface: [
                 surface_kind: :ssh_exec,
                 transport_options:
                   FakeSSH.transport_options(fake_ssh,
                     destination: "exec.test.example",
                     port: 2222
                   )
               ]
             })

    assert FakeSSH.wait_until_written(fake_ssh, 1_000) == :ok
    assert FakeSSH.read_manifest!(fake_ssh) =~ "destination=exec.test.example"
  end

  test "enriches thread.started metadata with effective model and reasoning effort" do
    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.cat_fixture()
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} =
      Options.new(%{
        api_key: "test",
        codex_path_override: script_path,
        model: default_model(),
        reasoning_effort: :medium
      })

    {:ok, thread_opts} = ThreadOptions.new(%{})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, result} = Thread.run(thread, "metadata")

    started =
      Enum.find(result.events, fn
        %Events.ThreadStarted{} -> true
        _ -> false
      end)

    assert started != nil
    assert started.metadata["labels"] == %{"topic" => "demo"}
    assert started.metadata["model"] == default_model()
    assert started.metadata["reasoning_effort"] == "medium"
    assert get_in(started.metadata, ["config", "model_reasoning_effort"]) == "medium"
  end

  test "forwards exec CLI flags and config overrides" do
    capture_path =
      Path.join(System.tmp_dir!(), "codex_exec_flags_#{System.unique_integer([:positive])}")

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    {:ok, thread_opts} =
      ThreadOptions.new(%{
        profile: "team",
        oss: true,
        local_provider: "ollama",
        full_auto: true,
        output_last_message: "/tmp/last_message.txt",
        color: :always,
        config_overrides: %{
          "features.web_search_request" => true,
          "model" => "o3"
        }
      })

    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "flags")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert fetch_flag_value(args, "--profile") == "team"

    assert ~s(model_provider="ollama") in flag_values(args, "--config")

    assert "--approve-for-me" in args
    refute "--full-auto" in args

    assert fetch_flag_value(args, "--output-last-message") == "/tmp/last_message.txt"

    assert fetch_flag_value(args, "--color") == "always"

    assert "features.web_search_request=true" in flag_values(args, "--config")
    assert ~s(model="o3") in flag_values(args, "--config")
  end

  test "payload-derived local oss settings override legacy thread flags" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_payload_oss_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    codex_opts = %Options{
      api_key: nil,
      codex_path_override: script_path,
      model: "gpt-oss:20b",
      reasoning_effort: :xhigh,
      model_payload: %{
        provider_backend: :oss,
        reasoning: "xhigh",
        backend_metadata: %{"oss_provider" => "ollama"}
      }
    }

    {:ok, thread_opts} = ThreadOptions.new(%{})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "payload oss")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert ~s(model_provider="ollama") in flag_values(args, "--config")
    assert ~s(model="gpt-oss:20b") in flag_values(args, "--config")
  end

  test "forwards options-level global config overrides as --config flags" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_global_overrides_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} =
      Options.new(%{
        api_key: "test",
        codex_path_override: script_path,
        config: %{
          "approval_policy" => "never",
          "sandbox_workspace_write" => %{"network_access" => true}
        }
      })

    {:ok, thread_opts} = ThreadOptions.new(%{})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "global config overrides")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    configs = flag_values(args, "--config")

    assert ~s(approval_policy="never") in configs
    assert "sandbox_workspace_write.network_access=true" in configs
  end

  test "uses --json, omits sandbox and approval policy defaults, and defaults web search to cached" do
    capture_path =
      Path.join(System.tmp_dir!(), "codex_exec_json_args_#{System.unique_integer([:positive])}")

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, thread_opts} = ThreadOptions.new(%{})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "json flags")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert "--json" in args
    refute "--experimental-json" in args
    refute "--sandbox" in args

    refute Enum.any?(flag_values(args, "--config"), fn value ->
             String.starts_with?(value, "approval_policy=")
           end)

    assert ~s(web_search="cached") in flag_values(args, "--config")
  end

  test "serializes granular ask_for_approval policies as config overrides" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_granular_approval_args_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    {:ok, thread_opts} =
      ThreadOptions.new(%{
        ask_for_approval: %{
          type: :granular,
          sandbox_approval: true,
          rules: true,
          request_permissions: true
        }
      })

    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "granular approval policy")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    configs = flag_values(args, "--config")

    assert "approval_policy.granular.sandbox_approval=true" in configs
    assert "approval_policy.granular.rules=true" in configs
    assert "approval_policy.granular.request_permissions=true" in configs
    assert "approval_policy.granular.skill_approval=false" in configs
    assert "approval_policy.granular.mcp_elicitations=false" in configs
  end

  test "forwards model provider and instruction overrides via config" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_override_args_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    {:ok, thread_opts} =
      ThreadOptions.new(%{
        model_provider: "mistral",
        base_instructions: "base",
        developer_instructions: "dev",
        model_reasoning_summary: :concise,
        model_verbosity: :high,
        model_context_window: 8192,
        model_supports_reasoning_summaries: true,
        history_persistence: "local",
        history_max_bytes: 128_000
      })

    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "overrides")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    configs = flag_values(args, "--config")

    assert ~s(model_provider="mistral") in configs
    assert ~s(base_instructions="base") in configs
    assert ~s(developer_instructions="dev") in configs
    assert ~s(model_reasoning_summary="concise") in configs
    assert ~s(model_verbosity="high") in configs
    assert "model_context_window=8192" in configs
    assert "model_supports_reasoning_summaries=true" in configs
    assert ~s(history.persistence="local") in configs
    assert "history.max_bytes=128000" in configs
  end

  test "forwards provider tuning overrides for model provider" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_tuning_args_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    {:ok, thread_opts} =
      ThreadOptions.new(%{
        model_provider: "mistral",
        request_max_retries: 7,
        stream_max_retries: 11,
        stream_idle_timeout_ms: 123_000
      })

    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "tuning")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    configs = flag_values(args, "--config")

    assert "model_providers.mistral.request_max_retries=7" in configs
    assert "model_providers.mistral.stream_max_retries=11" in configs
    assert "model_providers.mistral.stream_idle_timeout_ms=123000" in configs
  end

  test "forwards sandbox and shell environment policy overrides via config" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_policy_args_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    {:ok, thread_opts} =
      ThreadOptions.new(%{
        sandbox_policy: %{
          type: :workspace_write,
          writable_roots: ["/tmp"],
          network_access: false,
          exclude_tmpdir_env_var: true,
          exclude_slash_tmp: true
        },
        shell_environment_policy: %{
          inherit: "core",
          ignore_default_excludes: false,
          exclude: ["AWS_*"],
          include_only: ["PATH"],
          set: %{"FOO" => "bar"}
        }
      })

    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "policies")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    configs = flag_values(args, "--config")

    assert ~s(sandbox_workspace_write.writable_roots=["/tmp"]) in configs
    assert "sandbox_workspace_write.network_access=false" in configs
    assert "sandbox_workspace_write.exclude_tmpdir_env_var=true" in configs
    assert "sandbox_workspace_write.exclude_slash_tmp=true" in configs
    assert ~s(shell_environment_policy.inherit="core") in configs
    assert "shell_environment_policy.ignore_default_excludes=false" in configs
    assert ~s(shell_environment_policy.exclude=["AWS_*"]) in configs
    assert ~s(shell_environment_policy.include_only=["PATH"]) in configs
    assert ~s(shell_environment_policy.set={"FOO"="bar"}) in configs
  end

  test "enables web search when configured" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_web_search_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, thread_opts} = ThreadOptions.new(%{web_search_enabled: true})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "web search")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert "features.web_search_request=true" in flag_values(args, "--config")
  end

  test "emits web search disabled override when explicitly disabled via web_search_enabled" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_web_search_disabled_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, thread_opts} = ThreadOptions.new(%{web_search_enabled: false})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "web search disabled")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert ~s(web_search="disabled") in flag_values(args, "--config")
  end

  test "emits web search disabled override when explicitly disabled via web_search_mode" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_web_search_mode_disabled_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, thread_opts} = ThreadOptions.new(%{web_search_mode: :disabled})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "web search mode disabled")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert ~s(web_search="disabled") in flag_values(args, "--config")
  end

  test "forwards dangerously bypass flag to codex exec" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_danger_args_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, thread_opts} = ThreadOptions.new(%{dangerously_bypass_approvals_and_sandbox: true})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:ok, _} = Thread.run(thread, "danger")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert Enum.any?(args, &(&1 == "--dangerously-bypass-approvals-and-sandbox"))
  end

  test "resume args precede image args in built CLI args" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_resume_image_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    attachment = %Codex.Files.Attachment{
      id: "att_1",
      name: "test.png",
      path: "/tmp/test.png",
      checksum: "abc",
      size: 100,
      persist: false,
      inserted_at: System.system_time(:millisecond),
      ttl_ms: 86_400_000
    }

    {:ok, thread_opts} = ThreadOptions.new(%{attachments: [attachment]})
    thread = Thread.build(codex_opts, thread_opts, thread_id: "thread_resume_img")

    assert {:ok, _} = Thread.run(thread, "hello")

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    resume_idx = Enum.find_index(args, &(&1 == "resume"))
    image_idx = Enum.find_index(args, &(&1 == "--image"))

    assert resume_idx, "expected resume arg in: #{inspect(args)}"
    assert image_idx, "expected --image arg in: #{inspect(args)}"
    assert resume_idx < image_idx, "resume (#{resume_idx}) must precede --image (#{image_idx})"
  end

  test "config override precedence: global < derived < thread < turn (later wins)" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_precedence_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} =
      Options.new(%{
        api_key: "test",
        codex_path_override: script_path,
        model_personality: :pragmatic,
        config: %{"model_personality" => "friendly"}
      })

    {:ok, thread_opts} =
      ThreadOptions.new(%{
        config_overrides: [{"model_personality", "none"}]
      })

    thread = Thread.build(codex_opts, thread_opts)

    turn_opts = %{config_overrides: [{"model_personality", "override"}]}

    assert {:ok, _} = Thread.run(thread, "precedence", turn_opts)

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    personality_configs =
      args
      |> Enum.with_index()
      |> Enum.filter(fn {value, _} -> value == "--config" end)
      |> Enum.map(fn {_, idx} -> Enum.at(args, idx + 1) end)
      |> Enum.filter(&String.starts_with?(&1, "model_personality="))

    assert personality_configs == [
             ~s(model_personality="friendly"),
             ~s(model_personality="pragmatic"),
             ~s(model_personality="none"),
             ~s(model_personality="override")
           ]

    assert List.last(personality_configs) == ~s(model_personality="override")
  end

  test "returns error for invalid turn-level config override value" do
    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.cat_fixture()
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, thread_opts} = ThreadOptions.new(%{})
    thread = Thread.build(codex_opts, thread_opts)

    assert {:error, {:exec_failed, %Codex.Error{message: message}}} =
             Thread.run(thread, "invalid turn override", %{
               config_overrides: %{"features" => %{"web_search_request" => nil}}
             })

    assert message =~ "invalid_config_override_value"
  end

  test "auto-flattens nested config override maps in turn opts" do
    capture_path =
      Path.join(
        System.tmp_dir!(),
        "codex_exec_flatten_#{System.unique_integer([:positive])}"
      )

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, thread_opts} = ThreadOptions.new(%{})
    thread = Thread.build(codex_opts, thread_opts)

    turn_opts = %{
      config_overrides: %{
        "model" => %{"personality" => "friendly"},
        "timeout" => 5000
      }
    }

    assert {:ok, _} = Thread.run(thread, "flatten", turn_opts)

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    configs = flag_values(args, "--config")

    assert ~s(model.personality="friendly") in configs
    assert "timeout=5000" in configs
  end

  test "runs exec review subcommand" do
    capture_path =
      Path.join(System.tmp_dir!(), "codex_exec_review_args_#{System.unique_integer([:positive])}")

    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.capture_args(capture_path)
      |> tap(fn path ->
        on_exit(fn ->
          File.rm_rf(path)
          File.rm_rf(capture_path)
        end)
      end)

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    assert {:ok, _} =
             Exec.review({:base_branch, "main"}, %{codex_opts: codex_opts, timeout_ms: 1_000})

    args =
      capture_path
      |> File.read!()
      |> String.trim()
      |> Codex.StringScan.split_ascii_whitespace()

    assert Enum.any?(args, &(&1 == "review"))

    assert fetch_flag_value(args, "--base") == "main"
  end

  test "stream idle timeout raises retryable transport error" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      sleep 0.3
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    exec_opts = %{
      codex_opts: codex_opts,
      stream_idle_timeout_ms: 100
    }

    {:ok, stream} = Exec.run_stream("idle", exec_opts)

    error =
      try do
        Enum.to_list(stream)
        flunk("expected idle timeout")
      rescue
        error in Codex.TransportError -> error
      end

    assert error.retryable? == true
    assert error.message =~ "idle timeout"
  end

  test "finite streams do not wait for shutdown grace after the final event" do
    script_path =
      "thread_basic.jsonl"
      |> FixtureScripts.cat_fixture()
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    {:ok, stream} = Exec.run_stream("fast shutdown", %{codex_opts: codex_opts})

    {elapsed_us, events} = :timer.tc(fn -> Enum.to_list(stream) end)

    assert length(events) == 5
    assert elapsed_us < Defaults.transport_close_grace_ms() * 1_000 - 250_000
  end

  test "caps stderr in blocking runs and marks truncation" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      for i in $(seq 1 200); do
        printf 'stderr-line-%03d\\n' "$i" 1>&2
      done
      exit 2
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    assert {:error, %Codex.TransportError{} = error} =
             Exec.run("stderr", %{codex_opts: codex_opts, max_stderr_buffer_bytes: 128})

    assert error.exit_status == 2
    assert error.stderr_truncated? == true
    assert byte_size(error.stderr || "") <= 128
    assert error.stderr =~ "stderr-line-200"
    refute error.stderr =~ "stderr-line-001"
  end

  test "caps stderr in stream runs and marks truncation" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      for i in $(seq 1 200); do
        printf 'stderr-line-%03d\\n' "$i" 1>&2
      done
      exit 2
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    {:ok, stream} =
      Exec.run_stream("stderr", %{codex_opts: codex_opts, max_stderr_buffer_bytes: 128})

    error =
      try do
        Enum.to_list(stream)
        flunk("expected non-zero exit")
      rescue
        error in Codex.TransportError -> error
      end

    assert error.exit_status == 2
    assert error.stderr_truncated? == true
    assert byte_size(error.stderr || "") <= 128
    assert error.stderr =~ "stderr-line-200"
    refute error.stderr =~ "stderr-line-001"
  end

  test "emits clarified timeout error when exec stalls" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      sleep 0.2
      echo "{\\"type\\":\\"turn.completed\\",\\"turn_id\\":\\"turn_timeout\\",\\"thread_id\\":\\"thread_timeout\\"}"
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})
    exec_opts = %{codex_opts: codex_opts, timeout_ms: 50}

    log =
      capture_log(fn ->
        assert {:error, {:codex_timeout, 50}} = Exec.run("stall", exec_opts)
      end)

    assert log =~ "codex exec timed out"
    assert log =~ "50"
  end

  test "logs invalid binary event lines safely and continues processing" do
    script_path =
      temp_script("""
      #!/usr/bin/env bash
      printf '\\377\\n'
      echo "{\\"type\\":\\"turn.completed\\",\\"turn_id\\":\\"turn_invalid\\",\\"thread_id\\":\\"thread_invalid\\",\\"final_response\\":{\\"type\\":\\"text\\",\\"text\\":\\"ok\\"}}"
      """)
      |> tap(&on_exit(fn -> File.rm_rf(&1) end))

    {:ok, codex_opts} = Options.new(%{api_key: "test", codex_path_override: script_path})

    log =
      capture_log(fn ->
        assert {:ok, %{events: events}} = Exec.run("invalid", %{codex_opts: codex_opts})

        assert Enum.any?(events, fn
                 %Events.TurnCompleted{final_response: response} ->
                   final_text(response) == "ok"

                 _ ->
                   false
               end)
      end)

    assert log =~ "Failed to decode codex event"
    assert log =~ "<<255>>"
    refute log =~ "FORMATTER ERROR"
  end

  defp final_text(%Items.AgentMessage{text: text}), do: text
  defp final_text(%{"text" => text}), do: text
  defp final_text(%{text: text}), do: text
  defp final_text(_other), do: nil

  defp fetch_flag_value(args, flag) do
    case Enum.find_index(args, &(&1 == flag)) do
      nil -> nil
      idx -> Enum.at(args, idx + 1)
    end
  end

  defp flag_values(args, flag) do
    args
    |> Enum.with_index()
    |> Enum.filter(fn {value, _idx} -> value == flag end)
    |> Enum.map(fn {_value, idx} -> Enum.at(args, idx + 1) end)
  end

  defp read_captured_args(path) do
    path
    |> File.read!()
    |> String.trim()
    |> Codex.StringScan.split_ascii_whitespace()
  end

  defp temp_script(contents) do
    path = Path.join(System.tmp_dir!(), "codex_exec_#{System.unique_integer([:positive])}")
    File.write!(path, contents)
    File.chmod!(path, 0o755)
    path
  end
end
