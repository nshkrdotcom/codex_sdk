defmodule Codex.ModelsTest do
  use ExUnit.Case, async: false

  alias Codex.TestSupport.Env

  alias Codex.Models
  import Codex.Test.ModelFixtures

  setup do
    env_keys =
      ~w(
        CODEX_MODEL
        OPENAI_DEFAULT_MODEL
        CODEX_MODEL_DEFAULT
        CODEX_API_KEY
        CODEX_HOME
        CODEX_CA_CERTIFICATE
        SSL_CERT_FILE
        OPENAI_BASE_URL
      )

    original_system_path = Application.get_env(:codex_sdk, :system_config_path)

    original_env =
      env_keys
      |> Enum.map(&{&1, System.get_env(&1)})
      |> Map.new()

    Enum.each(env_keys, &Env.delete/1)

    tmp_home = Path.join(System.tmp_dir!(), "codex_home_#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmp_home)
    Env.put("CODEX_HOME", tmp_home)

    Application.put_env(
      :codex_sdk,
      :system_config_path,
      Path.join(tmp_home, "system_config.toml")
    )

    on_exit(fn ->
      Enum.each(env_keys, fn key ->
        case Map.fetch!(original_env, key) do
          nil -> Env.delete(key)
          value -> Env.put(key, value)
        end
      end)

      case original_system_path do
        nil -> Application.delete_env(:codex_sdk, :system_config_path)
        value -> Application.put_env(:codex_sdk, :system_config_path, value)
      end

      File.rm_rf(tmp_home)
    end)

    :ok
  end

  test "Astra 6.3 supports persistent reasoning and defaults to low" do
    model = "gpt-6.3-astra"
    assert Models.default_reasoning_effort(model) == :low
    efforts = [:low, :medium, :high, :xhigh, :max, :ultra, :persistent]
    assert Enum.map(Models.supported_reasoning_efforts(model), & &1.effort) == efforts

    for effort <- efforts do
      assert {:ok, ^effort} = Models.normalize_reasoning_effort(Atom.to_string(effort))

      assert {:ok, %{reasoning_effort: ^effort}} =
               Codex.Options.new(%{model: model, reasoning_effort: effort})
    end

    assert Models.coerce_reasoning_effort("gpt-6.2-sol", :persistent) == :ultra
  end

  test "list_visible/1 returns the core public codex catalog" do
    with_temp_codex_home(fn _home ->
      models = Models.list_visible(:api)

      assert Enum.map(models, & &1.id) == [
               "gpt-6.3-astra",
               "gpt-6.2-sol",
               "gpt-6.2-astra",
               "gpt-6.1-terra",
               "gpt-6.1-sol",
               "gpt-6-astra",
               "gpt-6-sol",
               "gpt-6-luna",
               "gpt-5.6-luna"
             ]

      assert Enum.any?(models, &(&1.id == "gpt-6-astra"))
      assert Enum.any?(models, &(&1.id == "gpt-6-sol"))
      assert Enum.any?(models, &(&1.id == "gpt-6-luna"))
      assert Enum.any?(models, &(&1.id == "gpt-6.1-terra"))
      refute Enum.any?(models, &(&1.id == "gpt-5.5"))
      refute Enum.any?(models, &(&1.id == "gpt-5.4-mini"))
      refute Enum.any?(models, &(&1.id == "gpt-5.2-codex"))
      refute Enum.any?(models, &(&1.id == "gpt-5.1-codex-max"))
      refute Enum.any?(models, &(&1.id == "gpt-5.1-codex-mini"))
      refute Enum.any?(models, &(&1.id == "gpt-5-codex-internal"))
      refute Enum.any?(models, &(&1.id == "gpt-5.3-codex-spark"))
      refute Enum.any?(models, &(&1.id == "codex-auto-review"))
      # Confirmed absent via a live `model/list` probe against an authenticated
      # codex-cli 0.144.1 install, 2026-07-10.
      refute Enum.any?(models, &(&1.id == "gpt-5.3-codex"))
      refute Enum.any?(models, &(&1.id == "gpt-5.2"))
      assert length(models) == 10

      assert Enum.any?(models, &(&1.id == default_model() && &1.is_default))
    end)
  end

  test "list_visible/1 no longer changes across auth modes" do
    with_temp_codex_home(fn _home ->
      assert Enum.map(Models.list_visible(:chatgpt), & &1.id) ==
               Enum.map(Models.list_visible(:api), & &1.id)

      models = Models.list_visible(:chatgpt)
      assert Enum.any?(models, &(&1.id == default_model() && &1.is_default))
      assert Models.supported_in_api?("gpt-6-astra")
      assert Models.supported_in_api?("gpt-6-sol")
      assert Models.supported_in_api?("gpt-5.6-sol")
      refute Models.supported_in_api?("gpt-5.4-mini")
      refute Models.supported_in_api?("gpt-5.3-codex-spark")
      assert Models.default_reasoning_effort("gpt-6-astra") == :low
      assert Models.default_reasoning_effort("gpt-6-sol") == :medium
      assert Models.default_reasoning_effort("gpt-6-luna") == :medium
      assert Models.default_reasoning_effort("gpt-6.1-terra") == :low
      assert Models.default_reasoning_effort(default_model()) == :medium
      assert Models.default_reasoning_effort("gpt-5.6-sol") == :medium
      assert Models.default_reasoning_effort("gpt-5.6-terra") == :medium
      assert Models.default_reasoning_effort("gpt-5.6-luna") == :medium
      assert Models.display_name("gpt-6-astra") == "GPT-6-Astra"
    end)
  end

  test "default model remains consistent across credential sources" do
    with_temp_codex_home(fn home ->
      assert Models.default_model() == "gpt-6.2-sol"
      assert Models.default_model() == default_model()

      Env.put("CODEX_API_KEY", "sk-test")
      assert Models.default_model() == default_model()
      Env.delete("CODEX_API_KEY")

      write_auth_json!(home, %{"OPENAI_API_KEY" => "sk-auth"})
      assert Models.default_model() == default_model()
    end)
  end

  test "default reasoning effort lookup supports explicitly named models" do
    with_temp_codex_home(fn home ->
      write_auth_json!(home, %{"OPENAI_API_KEY" => "sk-auth"})
      Env.put("CODEX_MODEL", "gpt-5.4-mini")

      assert Models.default_model() == default_model()
      assert Models.default_reasoning_effort("gpt-6.1-terra") == :low
    end)
  end

  test "default_model/0 no longer applies local OPENAI_DEFAULT_MODEL policy" do
    Env.put("OPENAI_DEFAULT_MODEL", "custom-model")
    assert Models.default_model() == default_model()
  end

  test "visible model listing comes from the shared core catalog" do
    with_temp_codex_home(fn home ->
      models = Models.list_visible(:api)
      assert Enum.any?(models, &(&1.id == "gpt-6-astra"))
      refute Enum.any?(models, &(&1.id == "gpt-5.4"))
      assert Enum.any?(models, &(&1.id == "gpt-6.1-terra"))
      refute Enum.any?(models, &(&1.id == "gpt-5.5"))
      refute Enum.any?(models, &(&1.id == "gpt-5.6-sol"))
      refute Enum.any?(models, &(&1.id == "gpt-5.6-terra"))
      assert Enum.any?(models, &(&1.id == "gpt-5.6-luna"))
      refute Enum.any?(models, &(&1.id == "gpt-5.4-mini"))
      refute Enum.any?(models, &(&1.id == "gpt-5.3-codex-spark"))
      refute Enum.any?(models, &(&1.id == "gpt-5.2-codex"))
      refute Enum.any?(models, &(&1.id == "gpt-5.1-codex-max"))
      refute Enum.any?(models, &(&1.id == "gpt-5.1-codex-mini"))
      refute Enum.any?(models, &(&1.id == "gpt-5-codex"))
      assert length(models) == 10

      write_config!(home, true)
      assert Enum.map(Models.list_visible(:api), & &1.id) == Enum.map(models, & &1.id)
    end)
  end

  test "default model no longer depends on cached remote model catalogs" do
    with_temp_codex_home(fn home ->
      write_models_cache!(home, [
        remote_model_info("codex-auto-balanced", 0,
          visibility: "list",
          supported_in_api: false
        ),
        remote_model_info(default_model(), 1,
          visibility: "list",
          supported_in_api: true
        )
      ])

      assert Models.default_model(:api) == default_model()
      assert Models.default_model(:chatgpt) == default_model()
    end)
  end

  test "upgrade metadata is no longer owned locally" do
    with_temp_codex_home(fn home ->
      write_models_cache!(home, [
        remote_model_info(default_model(), 0,
          visibility: "list",
          supported_in_api: true,
          upgrade: nil
        ),
        remote_model_info("gpt-5.5", 1,
          visibility: "list",
          supported_in_api: true,
          upgrade: %{
            "model" => default_model(),
            "migration_markdown" => "Learn more: https://openai.com/index/introducing-gpt-5-4/"
          }
        )
      ])

      assert Models.get_upgrade("gpt-5.5") == nil
      assert Models.get_upgrade("gpt-5.2-codex") == nil
    end)
  end

  test "normalizes reasoning effort and preserves model helpers" do
    assert Models.normalize_reasoning_effort("none") == {:ok, :none}
    assert Models.normalize_reasoning_effort("minimal") == {:ok, :minimal}
    assert Models.normalize_reasoning_effort(:none) == {:ok, :none}
    assert Models.reasoning_effort_to_string(:none) == "none"
    assert Models.normalize_reasoning_effort("xhigh") == {:ok, :xhigh}
    assert Models.reasoning_effort_to_string(:xhigh) == "xhigh"
    assert Models.normalize_reasoning_effort("max") == {:ok, :max}
    assert Models.normalize_reasoning_effort(:max) == {:ok, :max}
    assert Models.reasoning_effort_to_string(:max) == "max"
    assert Models.normalize_reasoning_effort("ultra") == {:ok, :ultra}
    assert Models.normalize_reasoning_effort(:ultra) == {:ok, :ultra}
    assert Models.reasoning_effort_to_string(:ultra) == "ultra"
    assert Models.normalize_reasoning_effort("provider-custom") == {:ok, "provider-custom"}
    assert Models.reasoning_effort_to_string("provider-custom") == "provider-custom"
    assert Models.supported_in_api?(default_model()) == true
    assert Models.tool_enabled?("gpt-6.1-terra")
    refute Models.tool_enabled?("gpt-5.1")
  end

  test "projects GPT-6.1 Terra and GPT-5.6 model-specific reasoning efforts" do
    assert Models.supported_reasoning_efforts("gpt-6.1-terra") |> Enum.map(& &1.effort) ==
             [:low, :medium, :high, :xhigh, :max, :ultra]

    assert Models.display_name("gpt-6.1-terra") == "GPT-6.1 Terra"

    assert Models.supported_reasoning_efforts("gpt-5.6-sol") |> Enum.map(& &1.effort) ==
             [:low, :medium, :high, :xhigh, :max, :ultra]

    assert Models.supported_reasoning_efforts("gpt-5.6-terra") |> Enum.map(& &1.effort) ==
             [:low, :medium, :high, :xhigh, :max, :ultra]

    assert Models.supported_reasoning_efforts("gpt-5.6-luna") |> Enum.map(& &1.effort) ==
             [:low, :medium, :high, :xhigh, :max]

    assert Models.display_name("gpt-5.6-sol") == "GPT-5.6-Sol"
    assert Models.display_name("gpt-5.6-terra") == "GPT-5.6-Terra"
    assert Models.display_name("gpt-5.6-luna") == "GPT-5.6-Luna"
  end

  test "retired Spark has no bundled capabilities" do
    assert Models.supported_reasoning_efforts("gpt-5.3-codex-spark") == []
    assert Models.default_reasoning_effort("gpt-5.3-codex-spark") == :medium
    refute Models.supported_in_api?("gpt-5.3-codex-spark")
  end

  test "coerces reasoning effort to supported values" do
    assert Models.coerce_reasoning_effort("gpt-6.1-terra", :minimal) == :low
    assert Models.coerce_reasoning_effort("gpt-6.1-terra", :xhigh) == :xhigh
    assert Models.coerce_reasoning_effort("gpt-6.1-terra", :none) == :low
    assert Models.coerce_reasoning_effort("gpt-6-luna", :ultra) == :max
    assert Models.coerce_reasoning_effort("gpt-6.1-terra", :max) == :max
    assert Models.coerce_reasoning_effort("gpt-6.1-terra", :ultra) == :ultra
    assert Models.coerce_reasoning_effort("unknown-model", :xhigh) == :xhigh
  end

  test "parse_client_version supports string and array formats" do
    assert Models.parse_client_version([1, 2, 3]) == {1, 2, 3}
    assert Models.parse_client_version("0.60.0") == {0, 60, 0}
    assert Models.parse_client_version("0.60.0-alpha.1") == {0, 60, 0}
    assert Models.parse_client_version("invalid") == {0, 0, 0}
  end

  test "remote models http options include custom CA ssl settings" do
    Env.put("CODEX_CA_CERTIFICATE", "/tmp/codex-ca.pem")

    opts = Models.remote_models_http_options()
    timeout = Keyword.fetch!(opts, :timeout)

    assert Keyword.get(opts, :ssl) == [cacertfile: "/tmp/codex-ca.pem"]
    assert is_integer(timeout)
    assert timeout > 0
  end

  test "remote models url prefers layered openai_base_url over env" do
    with_temp_codex_home(fn home ->
      Env.put("OPENAI_BASE_URL", "https://env.example.com/v1")

      File.write!(
        Path.join(home, "config.toml"),
        """
        openai_base_url = "https://config.example.com/v1"
        """
      )

      url = Models.remote_models_url()

      assert String.starts_with?(url, "https://config.example.com/v1/models?")
      assert url =~ "client_version="
    end)
  end

  defp with_temp_codex_home(fun) when is_function(fun, 1) do
    tmp_home = Path.join(System.tmp_dir!(), "codex_home_#{System.unique_integer([:positive])}")
    original_home = System.get_env("CODEX_HOME")
    original_system_path = Application.get_env(:codex_sdk, :system_config_path)
    File.mkdir_p!(tmp_home)
    Env.put("CODEX_HOME", tmp_home)

    Application.put_env(
      :codex_sdk,
      :system_config_path,
      Path.join(tmp_home, "system_config.toml")
    )

    try do
      fun.(tmp_home)
    after
      case original_home do
        nil -> Env.delete("CODEX_HOME")
        value -> Env.put("CODEX_HOME", value)
      end

      case original_system_path do
        nil -> Application.delete_env(:codex_sdk, :system_config_path)
        value -> Application.put_env(:codex_sdk, :system_config_path, value)
      end

      File.rm_rf(tmp_home)
    end
  end

  defp write_auth_json!(home, data) do
    path = Path.join(home, "auth.json")
    File.write!(path, Jason.encode!(data))
  end

  defp write_config!(home, remote_models?) do
    config = """
    [features]
    remote_models = #{remote_models?}
    """

    File.write!(Path.join(home, "config.toml"), config)
  end

  defp write_models_cache!(home, models) do
    cache = %{
      "fetched_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "etag" => "test-etag",
      "models" => models
    }

    File.write!(Path.join(home, "models_cache.json"), Jason.encode!(cache))
  end

  defp remote_model_info(slug, priority, opts) do
    visibility = Keyword.get(opts, :visibility, "list")
    supported_in_api = Keyword.get(opts, :supported_in_api, true)
    upgrade = Keyword.get(opts, :upgrade, nil)

    %{
      "slug" => slug,
      "display_name" => slug,
      "description" => "#{slug} description",
      "default_reasoning_level" => "medium",
      "supported_reasoning_levels" => [
        %{"effort" => "low", "description" => "low"},
        %{"effort" => "medium", "description" => "medium"}
      ],
      "shell_type" => "shell_command",
      "visibility" => visibility,
      "minimal_client_version" => [0, 1, 0],
      "supported_in_api" => supported_in_api,
      "priority" => priority,
      "upgrade" => upgrade,
      "base_instructions" => nil,
      "supports_reasoning_summaries" => false,
      "support_verbosity" => false,
      "default_verbosity" => nil,
      "apply_patch_tool_type" => nil,
      "truncation_policy" => %{"mode" => "bytes", "limit" => 10_000},
      "supports_parallel_tool_calls" => false,
      "context_window" => nil,
      "reasoning_summary_format" => "none",
      "experimental_supported_tools" => []
    }
  end
end
