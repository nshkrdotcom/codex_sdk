# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.24.0] - 2026-12-25

### Added

- Use `Runtime.Exec.start_attempt/2` to receive a dedicated session and a cleanup handle.
- Fork a Codex Exec thread by ID, resume its new history and select local memory, subagent, worktree, service tier, strict config and indexed search options.
- Filter app-server feature pages, omit config origins, defer image and output payloads, select a login method and dismiss organization messages.
- Pass explicit remote turn models and effort, retrieve deferred items by ID and decode Exec history markers and collaboration calls.
- Preserve environment-aware file change paths, MCP progress and plugin installation paths.

### Changed

- Use the Codex 0.180.0 picker default of GPT-6.3 Astra at low effort. Translate legacy automatic review to `--approve-for-me`. Live examples use actual CLI and tool results.

### Fixed

- Close unused raw session input so headless prompts finish, resolve bare shell executables on PATH and keep cancellation tokens local on governed runs.
- Use the GA Realtime WebSocket protocol and `gpt-realtime-2.1`. Handle audio, history, tool output and agent transfers. Keep authentication headers out of disconnect and termination logs.

## [0.23.1] - 2026-12-25

- Require `cli_subprocess_core ~> 0.12.0` for compatibility with ASM 0.18.0.
- Use local Core for sibling development and Hex for package builds.
- Require Plug 1.21.0 and refresh the dependency lock.

## [0.23.0] - 2026-12-18

- Use thread/revert with a turn ID in place of count-based rollback. Preserve structured results on the app-server path, prefer completed final answers and decode compact exec tool attempts.

## [0.22.3] - 2026-12-11

- Render thread `skills_enabled` as `skills.include_instructions`. Codex CLI 0.177.1 rejects the obsolete `features.skills` override.

## [0.22.2] - 2026-12-11

### Changed

- Require CLI Subprocess Core 0.10.5 for bounded process cleanup and a matching native erlexec helper. The GPT-6.3 Astra settings and GPT-6.2 Sol default are unchanged.

## [0.22.1] - 2026-12-11

### Added

- Support GPT-6.3 Astra and its persistent reasoning effort. GPT-6.2 Sol remains the default at medium effort.

### Changed

- Require CLI Subprocess Core 0.10.4. Hide GPT-5.6 Sol and Terra in the picker while retaining explicit selection.
- Refresh dependencies including Bandit, Plug and WebSockex.

## [0.22.0] - 2026-11-25

### Added

- Stable 0.172.0 app-server provider selection and settings patches, thread goals,
  history filters and occurrence search; experimental correlated remote search.
- Remote structured exec, new-thread source and per-turn Cyber program forwarding.
- Experimental Bedrock discovery, setup, GovCloud advisory and managed AWS key login/store shapes.
- Scoped MCP status, resource, tool and OAuth requests, and prompt-cache-write usage.
- Source parity inventory, targeted fixtures and opt-in live scenarios.

### Changed

- Update Zoi to 0.20 and refresh the Hex dependency lock.

### Fixed

- Retain explicit null and empty inclusion filters, terminal `willRetry: false`,
  account update reasons, and redacted AWS key IDs. Scope-aware MCP errors no
  longer fall back to a different registration. Keep SDK cancellation tokens
  internal instead of sending an unsupported CLI flag.

- Reject unsafe authenticated exec URLs and explicit incompatible remote
  settings. Forward `clear_env?` to the child launch.
- Keep explicit search IDs unique for a WebSocket connection, drop late search
  partials, and retain buffered host requests for matching subscribers.
- Redact submitted Bedrock access keys from SDK disconnect diagnostics. Require
  Core 0.10.3 to keep child stderr out of OTP crash reports.

## [0.21.6] - 2026-11-17

### Fixed

- Load typed app-server parameter encoders before the first request so plugin reads use the required wire field names.
- Forward runner flags to the SDK examples and report invalid plugin requests as errors.

## [0.21.5] - 2026-11-11

### Changed

- Use CLI Subprocess Core 0.9.6 for GPT-6.2 Sol and Astra. The authenticated November 17 catalog defaults to GPT-6.2 Sol at medium effort.
- Refresh direct dependency requirements and the Hex lockfile.

## [0.21.4] - 2026-10-26

### Fixed

- Rank max and ultra reasoning efforts when coercing unsupported values, avoiding a crash with current model metadata.

### Changed

- Require `cli_subprocess_core ~> 0.9.5` for the current eight-model Codex catalog, including GPT-6.1 Terra, with GPT-6.1 Sol as the low-effort default.
- Update all direct dependency requirements and the complete Hex lockfile to current stable releases, including Zoi 0.19.0.
- Require Bandit 1.14.0 and Req 0.7.5 so consumers using current Bandit no longer need an override.
- Supply CAStore for warning-free ExCoveralls compilation. gproc remains at the latest compatible 1.2.0 because current grpcbox requires `~> 1.2.0`.

## [0.21.3] - 2026-09-29

### Changed

- Update dependency requirements and lockfile to the latest compatible published releases, including Core 0.9.3.

## [0.21.2] - 2026-09-29

### Changed

- Require `cli_subprocess_core ~> 0.9.2` for GPT-6.1 Sol and the current Codex picker, with low default reasoning effort.

## [0.21.1] - 2026-09-26

### Changed

- Require `cli_subprocess_core ~> 0.9.1`, including its verified large Codex prompt transport fix.

## [0.21.0] - 2026-09-26

### Changed

- Use `cli_subprocess_core ~> 0.9.0` for the current Codex picker, including GPT-6 Sol and GPT-6 Luna with medium default reasoning effort.
- Keep Astra as the default and preserve explicit unknown-model passthrough.

## [0.20.0] - 2026-09-17

### Added

- Support for GPT-6 Astra (`gpt-6-astra`, `gpt-6`, `astra`), OpenAI's frontier reasoning and autonomous agentic coding model.
- Use `cli_subprocess_core ~> 0.8.0` and its authenticated CLI 0.153.4 catalog: Astra defaults to `:low` and supports through `:ultra` in the CLI.
- Match live picker visibility, ordering, and reasoning defaults; retired picker entries remain eligible for explicit unknown-model passthrough.
- Resolve Elixir 1.20 compiler and test deprecation warnings.
- Preserve example-specific arguments after `--` while validating shared placement flags.

## [0.19.0] - 2026-08-11

### Fixed

- Interrupted app-server streams now complete instead of waiting indefinitely.
- App-server sanitization preserves meaningful empty arrays.
- Full-auto and explicit approval policies are projected consistently across
  transports.
- Fresh consumer builds no longer emit Codex-owned compiler warnings that had
  been hidden by incremental repository builds.

### Changed

- Updated the runtime boundary to `cli_subprocess_core ~> 0.7.0`, making the
  SDK compatible with the current Agent Session Manager dependency graph.
- Release checks now prove that repository-only `build_support` tooling is
  excluded from the published package.

## [0.18.1] - 2026-07-27

### Changed

- Release metadata now targets `cli_subprocess_core ~> 0.4.1`, allowing this
  SDK to resolve alongside `agent_session_manager` 0.12.1.

## [0.18.0] - 2026-07-27

### Fixed

- Publish preflight now verifies the exact local sibling release on Hex, so an
  older package version cannot falsely satisfy release readiness. Nested
  package tasks resolve the helper-owning repository, and manifest self-entries
  are excluded from prerequisites.
- **Orphan reaping is enabled on the exec lane.** `Codex.Runtime.Exec` passed
  `headless_timeout_ms: :infinity` to the shared session, which disabled the
  transport's headless window — the only mechanism that removes a subprocess
  whose owning process has died. It now passes the declared
  `transport_headless_timeout_ms` (5 s).
- The app-server sanitizer no longer redacts the `isSecret` protocol flag.
  `Macro.underscore("isSecret")` is `is_secret`, which matched the
  secret-key heuristic and replaced a boolean with `"[REDACTED]"`, so the
  schema then correctly rejected the payload. `is_secret` is a rendering flag
  telling the client to mask the answer it collects, never credential material.
- The sanitizer's five redactions are reimplemented as literal binary scanners.
  Behavior is byte-identical, verified by a parity harness over 40,056 inputs.
- OAuth context resolution no longer requires the child environment to
  equal the authority's materialized launch environment. Resolving an OAuth
  context launches no child process and legitimately reads a caller-supplied
  `process_env`, as `guides/09-oauth-and-login.md` documents. The launch-time
  invariant is unchanged and still enforced at its three real call sites.

### Changed

- The exec lane carries typed ephemeral, user-config, and rules-isolation
  options through to `codex exec`, allowing completion-only callers to exclude
  ambient configuration, MCP servers, hooks, and policy rules.
- Validated the new exec isolation flags against the installed
  `codex-cli 0.145.0` command surface without claiming a new live model-list
  probe.
- Refreshed release locks to `zoi` 0.18.7, patched Bandit 1.12.3, patched Mint
  1.9.3, and PlugCrypto 2.2.0.
- Release metadata now targets `cli_subprocess_core ~> 0.3.0`.

## [0.17.0] - 2026-07-13

### Added

- GPT-5.6 Sol, Terra, and Luna projections plus the public, text-only
  GPT-5.3-Codex-Spark ChatGPT Pro preview from the shared core catalog, with
  live model-specific defaults and `max`/`ultra` reasoning support (`ultra` is
  not valid for Luna or Spark).
- Current app-server ChatGPT login presentation options: `app_brand`,
  `codex_streamlined_login`, and `use_hosted_login_success_page`.
- Typed plugin `install_policy_source` support for `WORKSPACE_SETTING` and
  `IMPLICIT_CANONICAL_APP`.
- App-server dynamic host tool support through `Codex.Thread.Options.dynamic_tools`,
  rendering upstream `dynamicTools` on both `thread/start` and `thread/resume`,
  plus live documentation and `examples/live_app_server_dynamic_tools.exs` for
  `DynamicToolCallRequested` / `Codex.AppServer.respond/3` handling.
- App-server parity wrappers for `marketplace/add`, `thread/inject_items`,
  `thread/memoryMode/set`, `memory/reset`, `fs/watch`, `fs/unwatch`,
  `mcpServer/resource/read`, and `mcpServer/tool/call`, plus MCP server-status
  `detail` support.
- App-server parity coverage for `session_start_source`,
  `responsesapi_client_metadata`, realtime `output_modality`, guardian review
  metadata (`review_id`, optional `target_item_id`, `decision_source`,
  `timed_out`), realtime transcript delta/done notifications, MCP tool-call
  `mcp_app_resource_uri`, and newer MCP config aliases.
- `Codex.CLI.marketplace_add/2` for the upstream `codex marketplace add`
  command surface.
- A new operational workflows guide and a real marketplace-management example
  covering isolated `CODEX_HOME` marketplace acquisition flows.
- Upstream `permissions` support: `thread_start/2`, `thread_resume/3`,
  `thread_fork/3`, and `turn_start/4` accept `:permissions` (with
  `:permission_profile`/`:permissionProfile` back-compat aliases), rejecting
  conflicting `sandbox`/`sandbox_policy` combinations before sending.
- Reasoning effort `:max` and `:ultra`, plus custom non-empty string
  passthrough for models newer than the SDK's known effort set
  (`Codex.Models.reasoning_efforts/0`, app-server `effort` param).
- Explicit double-option `serviceTier` semantics on `thread_start`,
  `thread_resume`, `thread_fork`, `turn_start`, and the new
  `thread_settings_update/3`: omitted leaves it unchanged, explicit `nil`
  clears it.
- `environment_add/2`, `environment_info/2` (experimental remote-environment
  registration and shell/cwd discovery), `thread_items_list/3`,
  `thread_search/2`, and fork `last_turn_id`.
- New P1 app-server wrappers: `thread_delete/2`, `thread_settings_update/3`,
  `thread_background_terminals_clean/2`, `thread_background_terminals_list/2`,
  `thread_background_terminals_terminate/3`, `permission_profile_list/2`,
  `model_provider_capabilities_read/1`, `thread_realtime_append_speech/3`,
  `thread_realtime_list_voices/1`, and account `usage/1` /
  `workspace_messages/1` / `consume_rate_limit_reset_credit/2` (the latter
  accepts an optional `credit_id` to redeem a specific rate-limit reset
  credit from `rate_limits/1`'s `rateLimitResetCredits.credits` list).
- `thread_realtime_start/4` accepts `flush_transcript_tail_on_session_end`.
- `Codex.Events.AttestationGenerateRequested` and
  `Codex.Events.CurrentTimeReadRequested`, the two server-request types that
  previously had no SDK-side representation at all.
- `Codex.Options` accepts `allow_unknown_model` (default `true`, matching the
  installed `codex` CLI, which does not itself validate `--model` against
  the SDK's bundled registry): a model newer than the bundled
  `cli_subprocess_core` catalog now passes through with a logged warning
  instead of hard-failing on `Codex.Options.new/1`, matching
  `Codex.Thread.Options`'s existing behavior. Pass `allow_unknown_model:
  false` to restore strict rejection.
- `Codex.Protocol.Plugin.Summary` gains a typed `version` field
  (remote-marketplace advertised version, distinct from any locally
  materialized package version), and `plugin/list` accepts
  `marketplace_kinds`.
- Refreshed the bundled `cli_subprocess_core` Codex model catalog against an
  authenticated `codex-cli 0.144.1` `model/list` probe with hidden entries.
  The current public lineup is `gpt-5.6-sol` (default), `gpt-5.6-terra`,
  `gpt-5.6-luna`, `gpt-5.5`, `gpt-5.4`, `gpt-5.4-mini`, and
  `gpt-5.3-codex-spark`, plus the internal `codex-auto-review`; source-only
  `gpt-5.2` remains excluded. Also
  added a matching `allow_unknown` opt-in to
  `CliSubprocessCore.ModelRegistry.resolve/3` so every consumer of that
  shared core (this SDK, `claude_agent_sdk`, `agent_session_manager`) can
  pass through a model newer than its bundled catalog consistently.
- Additive terminal-turn timing and failure metadata: `TurnCompleted` now
  carries lane-appropriate `started_at`, `completed_at`, `duration_ms`,
  `time_to_first_token_ms`, and `error` values, while `TurnAborted` carries its
  available timing fields. Both event parsers remain absence-tolerant;
  authenticated `codex-cli 0.144.1` app-server capture already includes
  start/completion/duration values, while its exec JSONL completion remains
  usage-only and the parser-ahead exec shapes are source-derived fixtures.
- Typed plugin `scheduledTasks` metadata through
  `Codex.Protocol.Plugin.ScheduledTaskSummary` and
  `ScheduledTaskSchedule`, including hourly, daily, weekdays, and weekly
  schedules with lossless unknown-tag fallback.
- Opaque response-item ID regression coverage for both bare and newer prefixed
  forms, plus rollout/thread-history `ordinal` projection through session
  metadata.
- Experimental Amazon Bedrock login request support via
  `login_start(conn, {:amazon_bedrock, api_key, region})`, exact
  `amazonBedrock` wire encoding, `bedrockApiKey` auth-mode recognition, and
  auth-store persistence. The API requires `experimental_api: true`; current
  upstream publishes the schema but still returns an unimplemented error.
- Lossless unknown exec-event fallback and atom-safety enforcement through
  `.credo.exs`, `Credo.Check.Warning.UnsafeToAtom`, and
  `scripts/atom_guard.sh` in `mix ci`.
- `scripts/secrets_guard.sh` in `mix ci`, `.env` ignore policy, an
  environment-and-secrets guide, and a VERSION-to-Mix-project consistency
  test.

### Changed

- Standardized the release README on the 200px package SVG plus GitHub and MIT
  badges while retaining the established 2025 MIT copyright notice.
- Prepared the Hex release against `cli_subprocess_core ~> 0.2.0`, retaining
  the shared core as the package's only internal runtime dependency, and set
  the supported Elixir line to `~> 1.19`. Publish mode selects the released
  Hex dependency while local development retains path/GitHub/Hex fallback.
- The bundled Codex catalog now matches a live authenticated
  `codex-cli 0.144.1` `model/list` probe from 2026-07-10. `gpt-5.6-sol` is the
  live default, Spark is public but non-API, and no `gpt-5.6` compatibility
  alias is added.
- Removed the unused SDK-local `priv/models.json` and its package entry.
  `CliSubprocessCore.ModelRegistry` is now the sole runtime and packaged Codex
  catalog source; stale local dependency-cache evidence was also pruned.
- Refreshed all compatible dependencies, including Zoi 0.18.5 and patched
  Bandit/Plug/Mint/Req HTTP-stack releases.
- Local plugin path handling now accepts alternate discoverable
  `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json` layouts
  while preserving Codex-native scaffold and write defaults.
- The bundled visible model catalog and docs now match the live model lineup:
  `gpt-5.6-sol` (default), Terra, Luna, `gpt-5.5`, `gpt-5.4`,
  `gpt-5.4-mini`, the Spark preview, and internal `codex-auto-review`.
- README, guides, examples, and the example runner now document and exercise
  the expanded app-server, marketplace, MCP, guardian-review, realtime
  transcript, and thread-management surface.
- HexDocs/package metadata now includes the guides and examples directories so
  published docs can keep the guide menu intact.
- Added governed authority refs for Codex options, exec, app-server remote
  auth, OAuth context, and account-login config resolution. Standalone env,
  saved CLI auth, and native login behavior remain the default, while governed
  paths ignore or reject unmanaged ambient Codex auth/base-url/model env and
  require materialized child env for bounded effects.
- Bumped the `zoi` dependency requirement to `~> 0.18` to match
  `cli_subprocess_core`'s current requirement.
- Hardened `mix ci` with atom and secrets guards. Runtime environment
  materialization now takes a named allowlist instead of copying the entire OS
  environment; callers can still pass explicit `env`/`process_env` overrides
  for additional bounded values.
- Documented current upstream behavior for reasoning payloads and summary
  support, `personality = "none"`, Bedrock model ordering, model-announcement
  fallback, workspace-plugin hook trust, and the surviving `execpolicy check`
  command after removal of the legacy policy engine.

### Security

- Redacted credentials from `Inspect` output for auth tokens/records and
  Bedrock credentials, global/realtime/MCP/voice client configuration, and
  OAuth PKCE, browser, device, loopback, context, and session state.
- Added a secrets guard that rejects whole-environment runtime snapshots and
  unredacted secret-named struct fields. Removed tracked demo path residue and
  relocated the out-of-place constitution prose under `docs/archive/`.

### Fixed

- CLI-backed exec and app-server runs no longer force the shared-core implicit
  default model into live Codex turns. When model selection was left implicit,
  the SDK now defers to the installed CLI's auth-aware default unless the user
  explicitly pins `model:` or `CODEX_MODEL`.
- Shared example helpers no longer pin the bundled registry default into live
  CLI-backed examples when `CODEX_MODEL` is unset, so the example suite now
  follows the installed `codex` default model consistently.
- App-server `Thread.run_turn/3` failures now surface as `{:error,
  {:turn_failed, ...}}` instead of returning an empty successful result with a
  `nil` final response.
- Removed a dead `permissionProfile` param from `command_exec/3` -
  upstream's `CommandExecParams` schema never defined this field.
- Fixed a dialyzer `contract_supertype` warning on
  `Codex.Models.reasoning_efforts/0` (spec had loosened to `atom()` instead
  of the closed reasoning-effort union).

### Deferred

- Remote-control (`remoteControl/*`) and process (`process/*`) app-server
  wrappers are not yet implemented. Both surfaces remain
  `#[experimental(...)]` upstream; revisit once they stabilize.
- Dedicated `Codex.CLI` helpers for `plugin`, `plugin marketplace`,
  `remote-control`, `doctor`, `archive`/`delete`/`unarchive`, and
  `exec-server` are not yet implemented. All remain reachable today through
  `Codex.CLI.run/2`.
- The server-request "handler registry" from the original parity plan was
  implemented as an extension of the SDK's existing event +
  `Codex.AppServer.respond/3` pattern (every request type now has a typed
  event) rather than a new, parallel callback-registry abstraction.

## [0.16.1] - 2026-04-09

### Fixed

- Direct exec-runtime session metadata now carries the effective model and
  reasoning configuration, so downstream consumers that audit launched Codex
  runs can confirm the actual runtime settings without depending on later event
  enrichment.
- Runtime metadata projection now preserves caller-supplied session metadata
  while still attaching the Codex lane marker and normalized reasoning config.

## [0.16.0] - 2026-04-06

### Added

- Managed remote websocket app-server connections via
  `Codex.AppServer.connect_remote/2`, including auth-token transport policy
  checks and pid-compatible reuse of the existing request/helper surface.
- Local plugin authoring helpers plus typed plugin app-server APIs, so package
  workflows no longer depend on raw `fs/*` access or ad hoc marketplace writes.
- Local Ollama coverage across both exec and app-server examples, plus session
  recovery helpers for resuming existing Codex work with the shared runtime.

### Changed

- The common Codex exec/session lane now runs on `cli_subprocess_core` end to
  end, including generic execution surfaces, `ssh_exec` routing, shared
  transport ownership, and the final package boundary between common runtime
  work and Codex-native features.
- Model selection, reasoning defaults, and model payload normalization now come
  from the shared core registry instead of repo-local fallback policy, and the
  README/guides/examples were refreshed to document that ownership split.
- App-server and CLI parity now cover the current upstream shell-command,
  websocket auth, remote-root, plugin, collaboration, and service-tier surface.

### Fixed

- Runtime/path handling now stabilizes version-manager shims, remote binary
  discovery, guest-path handling, and approval/sandbox example behavior across
  local and SSH-backed execution.
- App-server stderr retention, auth/status projection, and realtime sequencing
  were hardened so healthy sessions stay quiet while typed failures remain
  inspectable.

## [0.15.0] - 2026-03-19

### Added

- `Codex.AppServer.connect_remote/2` for managed remote websocket app-server
  connections, including auth-token transport policy checks and pid-compatible
  reuse of the existing request/helper surface.

### Changed

- Release notes and package-facing docs now call out the final Phase 4
  ownership boundary explicitly: `cli_subprocess_core` owns every
  subprocess-backed Codex lifecycle, while `codex_sdk` keeps Codex-native
  semantics such as app-server, MCP, realtime, and voice.
- App-server and CLI parity now cover `experimentalFeature/enablement/set`,
  current websocket auth flags for `codex app-server`, root `--remote` /
  `--remote-auth-token-env` passthrough on interactive session wrappers, and
  `resume --include-non-interactive`.
- Realtime diagnostics now use a schema-compatible probe and Realtime session
  sequencing now defers follow-up `response.create` calls until the active
  response completes.

### Fixed

- ChatGPT plan claims now normalize to the SDK's canonical lowercase strings,
  including `hc -> "enterprise"` and `education -> "edu"`, before auth/status
  structs and app-server external-auth payloads are built.
- App-server connections no longer live-echo child stderr during healthy
  operation; retained stderr is still preserved for typed failure reporting.

## [0.14.0] - 2026-03-17

### Changed

- Bundled model metadata is now synced from the vendored upstream catalog in `codex/codex-rs/core/models.json`, and the Elixir model list no longer falls back to extra local-only picker presets when the catalog is present.
- SDK default selection still prefers `gpt-5.4`, while ChatGPT-auth runtime catalogs continue to prefer `codex-auto-balanced` when that model is advertised remotely.
- Example runners and example-specific docs now pin `gpt-5.4-mini` for faster live runs, while the library default remains `gpt-5.4`.
- README and guides were refreshed to document the bundled model catalog source, the current bundled picker-visible snapshot, and the distinction between bundled defaults and example pins.
- Subagent docs and API guides were audited against the vendored Rust runtime and now document the current feature gating (`features.multi_agent`, `features.enable_fanout`), runtime tool surface, inheritance semantics, CSV fan-out behavior, custom-agent precedence/nickname constraints, and current-vs-legacy collaboration item payload shapes more accurately.
- `examples/live_subagent_host_controls.exs` now exercises the full `Codex.Subagents` host-control surface (`list/2`, `children/3`, `source/1`, `parent_thread_id/1`, `child_thread?/1`, `read/3`, `await/3`), drives the live prompt-mediated multi-agent tool surface (`spawn_agent`, `resume_agent`, `send_input`, `wait`, `close_agent`), and uses the configured/default model instead of a stale hardcoded example model.

### Fixed

- Subagent/runtime parity was tightened: `collab_agent_spawn_begin` now preserves upstream `model` and `reasoning_effort` metadata, subagent source parsing accepts legacy `subagent` / `agent_type` aliases, collab tool parsing recognizes `wait_agent` aliases, and `Codex.Subagents.await/3` now always polls `thread/read` with turns included so terminal-state detection stays reliable.
- Streamed app-server turns now subscribe to the active thread instead of every thread on the shared connection while still allowing global threadless requests through, and the live subagent host-controls example now uses fresh host-control/child-turn connections plus project-scoped `thread/list` filters to avoid real-world discovery timeouts.
- App-server collaboration parsing now normalizes both current plural fields and older singular payload shapes (`receiverThreadId`, `newThreadId`, `agentStatus`) for collab tool-call items, `thread/list` source-kind normalization now accepts `:mcp` / `"subagent"` aliases consistently, and subagent source parsing now accepts the camelCase `memoryConsolidation` variant.
- The live subagent example now matches real runtime behavior by resuming a known child before issuing later-turn `send_input` calls, avoiding `agent ... not found` failures when the earlier child is no longer active in agent control.

## [0.13.0] - 2026-03-16

### Added

- `Codex.OAuth` for native ChatGPT OAuth login, refresh, status, and logout, including browser-code + PKCE loopback login, device-code fallback, upstream-compatible `auth.json` persistence, memory token stores, and app-server external-auth refresh handling.
- App-server v2 coverage for filesystem and plugin APIs, isolated managed child-process launch controls (`cwd` / `process_env`), and OAuth-aware child bootstrapping against the effective child environment.
- Approval-policy normalization and structured command, file, and permissions approval handling via internal approval-policy, request-permissions, approval-request, and approval-decision modules.
- `Codex.Subagents`, `Codex.Protocol.SessionSource`, `Codex.Protocol.SubAgentSource`, `Codex.Protocol.CollabAgentState`, `Codex.Protocol.CollabAgentRef`, and `Codex.Protocol.CollabAgentStatusEntry` for deterministic host-side subagent discovery, typed source parsing, child-thread inspection, await helpers, and collaboration lifecycle metadata.
- New runnable examples and guides for native OAuth, app-server filesystem/plugins/config overrides, and host-side subagent controls, including `guides/09-oauth-and-login.md`, `guides/10-subagents.md`, `examples/live_oauth_login.exs`, and `examples/live_subagent_host_controls.exs`.

### Changed

- Auth and config loading now respect child-process environment boundaries, layered `openai_base_url` / `[model_providers]` settings, and shared custom CA bundles (`CODEX_CA_CERTIFICATE`, then `SSL_CERT_FILE`) across CLI subprocesses, direct HTTP, MCP, OAuth, realtime, and voice requests.
- App-server transport, events, items, and notification adapters were expanded for current upstream v2 / experimental approval parity, including guardian review lifecycle events, `serverRequest/resolved`, richer approval metadata, and typed collaboration/subagent item data.
- Approval hooks and thread options now normalize both inline and upstream-tagged granular approval policies, support structured permission grants for app-server review flows, and fail fast on malformed approval configs instead of dropping them silently.
- Model metadata and defaults were refreshed around the current bundled catalog, keeping `gpt-5.4` as the SDK default while collaboration-mode presets now prefer server-advertised settings when present.
- MCP tool qualification now sanitizes OpenAI-facing tool names while preserving original server/tool identifiers for actual MCP calls, and the README/guides/examples were updated to document the new auth, approvals, config, and subagent behavior.

### Fixed

- OAuth browser login now defaults to the upstream-compatible loopback callback port `1455`.
- Subprocess startup now ensures the shared built-in transport worker is running before launching exec/app-server children, avoiding early transport failures.
- App-server connection and shutdown paths now surface initialization/exit errors more reliably and use shared process-exit helpers for cleaner teardown.
- Live approval flows now preserve command/file/request-permissions parity across exec and app-server transports, including `grant_root`, available decision metadata, and resolved-request notifications.

## [0.12.0] - 2026-03-12

### Added

- New app-server request event types: MCP elicitation (`mcp_approval_request`), permissions approval (`permissions_approval_request`), dynamic tool calls (`dynamic_tool_call_request`), and ChatGPT auth-token refresh (`chatgpt_token_refresh_request`).
- `Codex.Protocol.RequestUserInput` struct with `is_other` and `is_secret` flags for richer question payloads.
- `Codex.Protocol.Ops` module for protocol-level operation helpers.
- App-server transport now filters events by thread correlation, preventing cross-thread race conditions.
- New notification and item adapters for upstream thread lifecycle, hook lifecycle, realtime, fuzzy-file-search, and model-reroute variants.
- Expanded item type coverage in `Codex.Items` for newer upstream item variants.
- Comprehensive test suites for all new event types, transport filtering, notification/item adapters, and protocol structs.

### Changed

- `Codex.AppServer.thread_compact/2` now targets upstream `thread/compact/start` instead of the deprecated `thread/compact`.
- User-input handling across app-server and exec JSONL now supports `skill` and `mention` blocks.
- Model default selection is now catalog-derived from bundled `priv/models.json` instead of hardcoded, defaulting to `gpt-5.4` unless env overrides or fresher ChatGPT catalog data take precedence.
- Bundled `priv/models.json` re-synced with upstream; `features.remote_models` is no longer required for normal catalog/default behavior.
- Config layer loading rewritten with real TOML parsing, trust-aware project-layer enablement, cwd `config.toml` project support, and sibling `requirements.toml` merging for system config.
- App-server `Params` module expanded with builders for all new request families.
- App-server `Account` module updated for current upstream account fields.
- Documentation, guides, and example runners updated to reflect catalog-driven model defaults instead of stale `gpt-5.3-codex` / `features.remote_models` assumptions.
- Added `toml` dependency for config layer TOML parsing.

### Fixed

- App-server notifications and items no longer silently drop current upstream variants (thread lifecycle, hook lifecycle, realtime, fuzzy-file-search, model-reroute).
- `Codex.Events` parser now correctly handles all current upstream exec JSONL event shapes (~600 new lines of event coverage).
- Config defaults test expectations updated to match catalog-derived defaults.

## [0.11.0] - 2026-03-05

### Added

- Added a new `Codex.CLI` passthrough layer plus `Codex.CLI.Session` PTY/raw subprocess sessions for command-surface parity with the upstream Codex terminal client, including wrappers for root `codex`, `app`, `app-server`, `apply`, `cloud`, `completion`, `execpolicy`, `features`, `login`, `logout`, `mcp`, `mcp-server`, `resume`, `fork`, and `sandbox`.
- Added `examples/live_cli_passthrough.exs` and `examples/live_cli_session.exs` to demonstrate direct CLI passthrough and PTY-backed prompt-mode sessions.

### Changed

- Default SDK model is now `gpt-5.4` for both API-key and ChatGPT auth flows, and picker/default-marking behavior now keeps `gpt-5.4` preferred when local presets or current model catalogs are merged.
- Bundled model metadata, README/guides, and live example defaults now reflect the current Codex model lineup, including `gpt-5.4`, `gpt-5.3-codex`, `gpt-5.3-codex-spark`, and the refreshed `gpt-5.2-codex` description.
- `Codex.Thread.Options` now mirrors current Codex CLI web-search defaults when callers leave the setting untouched: cached search for normal local runs, and live search for full-access sandbox modes.
- Updated README, guides, examples, and generated-doc module groupings to document the new CLI passthrough/session layer and the revised web-search default behavior.
- Realtime `tool_choice` serialization for `{:function, name}` now emits `%{"type" => "function", "name" => name}` for `session.update` compatibility.
- Realtime and voice live examples now self-report API skip reasons (`insufficient_quota`, `realtime_model_unavailable`) and exit cleanly instead of misreporting success.
- App-server approvals demo now uses a prompt that exercises approvals more reliably and waits briefly for trailing audit messages before summarizing.
- Tool-bridging and rate-limit examples now print explicit runtime notes when transport/rate-limit data is absent so empty output is not mistaken for SDK failure.

### Fixed

- `Codex.Models` now accepts current object-shaped remote `upgrade` payloads while preserving upgrade reasoning-effort mappings.
- Stream queue close semantics now treat `close/2` as terminal, preserving already-buffered items while dropping late pushes after closure.
- App-server initialize failures now surface through `await_ready/2`, avoid sending `initialized` after init errors, and shut down the transport cleanly.
- App-server stderr retention is now capped to the shared transport tail size instead of growing without bound.
- Voice streamed-input STT sessions now complete deterministically on closed input, transcribe through the configured STT model/session config, and no longer leave the multi-turn pipeline hanging forever on already-closed streams.
- `Codex.Voice.Result` no longer exposes dead `total_output_text` bookkeeping; `add_text/2` is now side-effect-only.
- `Codex.Realtime.Session` send APIs now return `{:error, :not_connected}` once the websocket is absent instead of silently dropping outbound events.
- Realtime now surfaces `response.done` failed status payloads as `%Codex.Realtime.Events.ErrorEvent{}` (including failures received via raw server events), enabling deterministic skip/error handling in examples.
- Realtime handoff demo now uses deterministic function tool choice and correctly skips when realtime model access is unavailable.
- Voice TTS streaming now fails fast on non-success HTTP statuses and stream transport errors instead of silently yielding empty/invalid audio chunks.
- Voice multi-turn example now performs a preflight TTS quota check and skips on quota failures rather than timing out.
- Attachments demo now stages a known-good minimal PNG payload to avoid corruption/decoder drift in downstream tooling.

## [0.10.1] - 2026-02-11

### Changed

- `AgentRunner.run_streamed/3` no longer auto-injects a cancellation token when none is provided; the cancellation token is now purely opt-in.

### Fixed

- Renamed internal `ensure_cancellation_token/1` to `fetch_cancellation_token/1` to accurately reflect its read-only semantics.

## [0.10.0] - 2026-02-11

### Added

- **CancellationRegistry** (`Codex.Exec` internal), a supervised cancellation-token registry that owns the backing ETS table and manages token-to-transport mappings safely across processes.

### Changed

- `Codex.Exec` cancellation token lifecycle now routes through the internal `CancellationRegistry` instead of direct multi-process writes to a lazily-created ETS table.

### Fixed

- Eliminated intermittent ETS access-rights crashes in thread stream/property flows during cancellation and cleanup paths.
- Added regression coverage for cancellation registry registration, selective unregister behavior, and dead-process pruning.

## [0.9.0] - 2026-02-11

### Added

- **`Codex.Config.Defaults` module** — single source of truth for every tunable SDK constant (timeouts, buffer sizes, URLs, protocol versions, model names, audio parameters, telemetry IDs, and more). All values are exposed as zero-arity functions; a subset supports runtime override via `Application.get_env/3`.

- **New documentation guides**:
  - `guides/07-models-and-reasoning.md` — model selection, reasoning-effort levels, automatic coercion, and configuration layers
  - `guides/08-configuration-defaults.md` — full reference table of `Codex.Config.Defaults` tunables with runtime override instructions

- **`Codex.Realtime.Agent.default_model/0`** — public accessor for the default realtime model name, replacing hardcoded `"gpt-4o-realtime-preview"` strings.

- **`Codex.Test.ModelFixtures`** — test support module providing canonical model constants (`default_model/0`, `alt_model/0`, `max_model/0`, `realtime_model/0`, `stt_model/0`, `tts_model/0`) so tests stay in sync when defaults change upstream.

- **`Codex.Exec` ThreadStarted metadata enrichment** — `ThreadStarted` events from the exec transport are now enriched with the effective `model`, `reasoning_effort`, and `config.model_reasoning_effort` from the active `Codex.Options`, filling in values the CLI may omit.

- **`Codex.Config.Defaults` test suite** (`test/codex/config/defaults_test.exs`) — 420-line test covering every default value and all runtime-overridable keys.

### Changed

- **Centralized all magic numbers and string literals into `Codex.Config.Defaults`** — 30+ modules now reference `Defaults.*()` instead of inline constants:
  - Transport timeouts and buffer sizes (`Codex.Exec`, `Codex.IO.Transport`)
  - MCP protocol constants and timeouts (`Codex.MCP.Client`, `Codex.MCP.Transport.StreamableHTTP`)
  - App-server timeouts (`Codex.AppServer`, Codex.AppServer.Connection, Codex.AppServer.Approvals, `Codex.AppServer.Mcp`)
  - OAuth/HTTP timeouts (`Codex.MCP.OAuth`)
  - Retry/backoff parameters (`Codex.Retry`, Codex.Thread.Backoff, `Codex.RateLimit`)
  - Tool defaults (`Codex.Tools.ShellTool`, `Codex.Tools.ShellCommandTool`, `Codex.Tools.FileSearchTool`, `Codex.Tools.WebSearchTool`)
  - Audio format constants (`Codex.Realtime.Audio`)
  - Voice/TTS/STT defaults (`Codex.Voice.Config.TTSSettings`, `Codex.Voice.Input`, `Codex.Voice.Models.OpenAISTT`, `Codex.Voice.Models.OpenAITTS`, `Codex.Voice.Models.OpenAIProvider`)
  - URL defaults (`Codex.Config.BaseURL`, `Codex.Realtime.Config.ModelConfig`)
  - Session/file defaults (`Codex.Sessions`, `Codex.Files`, `Codex.Files.Registry`)
  - Stream/run config (Codex.StreamQueue, `Codex.RunResultStreaming`, `Codex.RunConfig`)
  - Telemetry constants (`Codex.Telemetry`)
  - Config layer stack (Codex.Config.LayerStack)
  - Thread options (`Codex.Thread.Options`)

- **Refactored `Codex.Models` presets** — model definitions now use shared reasoning-effort templates (`@efforts_full`, `@efforts_mini`, `@efforts_standard`, `@efforts_frontier`, `@efforts_gpt5`) and derive `model`/`display_name` from `id` via compile-time `Enum.map`, eliminating ~50 lines of duplication. Shell type map is now derived from presets rather than maintained separately.

- **`Codex.Voice.Models.OpenAIProvider`** now delegates default model names to `OpenAISTT.model_name/0` and `OpenAITTS.model_name/0` instead of duplicating strings.

- **Codex.Realtime.Session.get_model_name/1** now calls `RealtimeAgent.default_model/0` instead of hardcoding `"gpt-4o-realtime-preview"`.

- **Examples updated** to use `Codex.Models.default_model()` and `Codex.Realtime.Agent.default_model()` instead of hardcoded model strings (`conversation_and_resume.exs`, `live_mcp_and_sessions.exs`, `live_realtime_voice.exs`, `live_session_walkthrough.exs`).

- **Tests updated** to use `Codex.Test.ModelFixtures` imports instead of hardcoded model strings across `exec_test.exs`, `models_test.exs`, `options_test.exs`, `thread_test.exs`, `agent_test.exs`, `realtime_integration_test.exs`, and all voice model tests.

- ExDocs now includes a **Configuration** group listing `Codex.Config.Defaults`, `Codex.Config.BaseURL`, `Codex.Config.Overrides`, and `Codex.Config.OptionNormalizers`; `Codex.Models` is added to the Core group.

### Fixed

- Realtime sessions no longer emit duplicate `%Codex.Realtime.Events.AgentStartEvent{}` on initial connect. `AgentStartEvent` is now emitted on `TurnStartedEvent` only (while `session.update` is still sent on connection), and session tests now include regression coverage for the connect-plus-turn sequence.

## [0.8.0] - 2026-02-10

### Added

- **Realtime handoff execution** in `Codex.Realtime.Session`:
  - Handoff tool schema generation — agent `handoffs` list is automatically converted to `transfer_to_*` function tools in the `session.update` payload
  - `handle_handoff_tool_call/3` switches `state.agent`, sends new `session.update` config, and emits `%Events.HandoffEvent{}`
  - `resolve_handoff_target/4` supports `Codex.Handoff` structs (with `agent`, `on_invoke_handoff`, `input_schema`), `Codex.Realtime.Agent` structs, and plain maps
  - `get_agent_tools/1` merges regular tools and handoff tools; `find_tool/2` matches `%Handoff{tool_name: name}`

- **Codex.IO.Transport behaviour** with 10 callbacks (`start/1`, `start_link/1`, `send/2`, `end_input/1`, `subscribe/2,3`, `close/1`, `force_close/1`, `status/1`, `stderr/1`) providing a unified I/O transport layer

- **Codex.IO.Transport GenServer** implementation:
  - Task-isolated `safe_call/3` via `TaskSupervisor.async_nolink` with timeout and noproc/death handling
  - Async `send`/`end_input` via IO tasks tracked in `pending_calls` map
  - Tagged subscriber dispatch (`{:codex_io_transport, ref, event}`) and legacy dispatch
  - Queue-based stdout drain with `@max_lines_per_batch 200` and `:drain_stdout` backpressure control
  - Buffer overflow protection with overflow recovery at next newline
  - Deferred finalize exit with 25ms delay for late stdout arrival
  - Headless timeout auto-shutdown when no subscribers attach
  - Bounded stderr buffer with tail-truncation at `max_stderr_buffer_size`
  - `force_close/1` with low-level stop plus SIGKILL escalation

- **Codex.IO.Buffer** — shared line-splitting and JSON-line decoding extracted from triplicated code:
  - `split_lines/1`, `decode_json_lines/2`, `decode_complete_lines/1`, `decode_line/1`, `iodata_to_binary/1`
  - Replaces identical `split_lines/1` copies in Exec, AppServer.Protocol, and MCP.Protocol

- **Codex.TaskSupport** — async task helper with automatic `Codex.TaskSupervisor` noproc retry and `Application.ensure_all_started` fallback
  - `async_nolink/1,2` extracted from IO.Transport

- `Codex.TaskSupervisor` added to application supervision tree

- **Voice TTS `:client` injection** — Added configurable `:client` option to `OpenAITTS.new/2` for request client injection (testability)

### Changed

- **Codex.Exec migrated to IO.Transport**:
  - Replaced `start_process/2` direct low-level launch with `IO.Transport.start_link` using tagged subscription ref
  - Replaced `do_collect/3` and `next_stream_chunk/1` raw `{:stdout, os_pid, chunk}` receive with tagged `{:codex_io_transport, ref, {:message, line}}` events
  - Replaced direct low-level stop in `safe_stop/1` with monitor-based shutdown cascade via IO.Transport
  - Removed `pid`, `os_pid`, `buffer` from internal state; changed `stderr` from list to string; added `transport` and `transport_ref`
  - Deleted the legacy built-in transport startup helper, `maybe_put_env/2`, `iodata_to_binary/1`, `merge_stderr/1`, and remaining `split_lines`

- **AppServer.Connection migrated to IO.Transport**:
  - Removed `subprocess_mod`, `subprocess_opts`, `subprocess_pid`, `os_pid`, `stdout_buffer` from State; added `transport_mod`, `transport`, and `transport_ref`
  - Replaced raw built-in transport message handlers with tagged transport events
  - Deleted `resolve_subprocess_module/1`, `resolve_subprocess_opts/1`, the per-call built-in transport startup helper, and `start_opts/1`

- **MCP.Transport.Stdio migrated to IO.Transport** (same pattern as Connection)

- **Transport lifecycle hardening** (Codex.Exec):
  - `safe_stop/1` now uses monitor-based graceful shutdown escalation: `force_close` → `Process.exit(:shutdown)` → `Process.exit(:kill)` with configurable grace periods (2s / 250ms / 250ms)
  - Added `flush_transport_messages/1` to drain tagged events after shutdown
  - Simplified `send_prompt/2` from with-chain to case-chain
  - Extracted `decode_event_map/1` with function-level rescue (was inline `try`/`rescue` in `decode_line`)

- **Transport module dispatch** (Connection, MCP.Transport.Stdio):
  - Added `transport_mod` field to State structs for dynamic transport dispatch
  - Added guard clauses to `send_iolist/2` and `stop_subprocess/1` for disconnected transport safety
  - Connection: refactored `resolve_transport/1` into `normalize_transport_option/2` and `normalize_transport_value/2` clause chain

- IO.Transport `init/1` simplified from with-chain to case expression
- `normalize_payload/1` split: lists try `IO.iodata_to_binary` first, falling back to `Jason.encode!` on `ArgumentError`; added map-specific clause
- `Config.merge_settings` tool serialization refactored into `serialize_tool/1` to handle non-struct tools

- Rewired Exec, AppServer.Protocol, and MCP.Protocol to delegate line-splitting/decoding to `Codex.IO.Buffer`

- **Example hardening** (all realtime examples):
  - Added `main/0` entry points with `:ok` / `{:skip, reason}` / `{:error, reason}` return pattern
  - `insufficient_quota` detection and graceful `SKIPPED:` output instead of `System.halt(1)`
  - `safe_close/1` with rescue in all session teardown paths
  - Stats/audit collection replacing raw event printing in `realtime_basic.exs`, `live_realtime_voice.exs`, and `live_app_server_approvals.exs`
  - `Realtime.send_audio/3` calls updated with `commit: true` on final chunk
  - Voice example (`voice_multi_turn.exs`): replaced `Task.await(output_task, :infinity)` with `Task.yield/2` + `Task.shutdown/2` using 60s timeout

- **Voice TTS `instructions` field** — `maybe_add_instructions/2` now puts `instructions` as a top-level request body field instead of nesting under `extra_body`

- Updated README, getting-started guide, API guide, examples guide, and realtime-and-voice guide to reflect new handoff patterns

### Removed

- Deleted `lib/codex/app_server/subprocess.ex` and `lib/codex/app_server/subprocess/built-in transport.ex` (superseded by IO.Transport)
- Deleted triplicated `split_lines/1`, `decode_lines`, `decode_line` private functions from Exec, AppServer.Protocol, and MCP.Protocol

### Fixed

- `Config.merge_settings` now preserves explicit falsy override values (was using `||` which dropped `false`; changed to `if is_nil(override_val)`)
- Voice TTS instructions sent as top-level request body field instead of nested under `extra_body`
- Stderr test race condition resolved with sleep+ordering adjustment
- Stdio transport test fixed to track correct PIDs (fake vs wrapper)
- Added `Kernel.send/2` import guards in test fakes to avoid Transport behaviour `send/2` conflicts
- Updated log assertion to match Buffer module wording
- Buffer decode_line test updated to use sigil syntax
- Added `@moduletag :capture_log` to BufferTest
- Init failure test fixed to assert specific error tuple

## [0.7.2] - 2026-02-06

### Fixed

- OTLP enablement now honors `CODEX_OTLP_ENABLE` values like `1/0` at runtime, including startup banner reporting and telemetry configuration defaults.

### Changed

- Bumped project version metadata to `0.7.2` in `mix.exs`, `VERSION`, README install snippet, and getting-started guide.

## [0.7.1] - 2026-02-06

### Changed

- Bumped `websockex` from `~> 0.4.3` to `~> 0.5.1` (adds telemetry integration)
- Bumped `credo` from 1.7.15 to 1.7.16
- Bumped `ex_doc` from 0.40.0 to 0.40.1

## [0.7.0] - 2026-02-06

### Added

- **Realtime API**: Full integration with OpenAI Realtime API for bidirectional voice interactions
  - `Codex.Realtime` module with agent builder and session orchestration
  - `Codex.Realtime.Session` WebSocket GenServer via WebSockex with reconnection, PubSub event broadcasting, and trapped linked-socket exits
  - `Codex.Realtime.Runner` for high-level agent session management with automatic tool call handling, handoff execution, and guardrail integration
  - `Codex.Realtime.Agent` struct and builder functions for agent configuration (instructions, tools, handoffs)
  - Session-level and model-level event types (`Codex.Realtime.Events`) for comprehensive event handling
  - Configuration structs: `RealtimeSessionConfig`, `RealtimeModelConfig`, `TurnDetectionConfig`, `InputAudioTranscription`
  - Core types: `Codex.Realtime.Audio` (PCM16/G711), `Codex.Realtime.Item`, `PlaybackTracker`
  - Semantic VAD turn detection with `eagerness` parameter (`:low`, `:medium`, `:high`), `silence_duration_ms`, and `prefix_padding_ms`
  - Idempotent `subscribe/unsubscribe` with map-based subscriber tracking
  - Tool calls run outside the session callback path so other session messages stay responsive

- **Voice Pipeline**: Non-realtime STT -> Workflow -> TTS pipeline
  - `Codex.Voice.Pipeline` for single-turn and multi-turn voice flows with async `Task`-based execution
  - `Codex.Voice.Result` for streamed audio output handling
  - `Codex.Voice.Workflow` behaviour, `Codex.Voice.SimpleWorkflow` (function-based), and `Codex.Voice.AgentWorkflow` (wrapping `Codex.Agent`)
  - Multi-turn conversation history management and optional greeting support
  - STT model behaviour (`Codex.Voice.Model.STTModel`) with OpenAI implementation (`gpt-4o-transcribe`)
  - TTS model behaviour (`Codex.Voice.Model.TTSModel`) with OpenAI implementation (`gpt-4o-mini-tts`)
  - `Codex.Voice.Model.ModelProvider` behaviour for model factories
  - `Codex.Voice.Input.AudioInput` for single audio buffers and `StreamedAudioInput` for streaming
  - `Codex.Voice.Events` for voice stream events (audio, lifecycle, error)
  - `Codex.Voice.Config` for pipeline configuration with STT/TTS settings
  - WAV encoding utilities for audio file handling

- **Options-level global config overrides** (`Codex.Options.config_overrides` / `config`)
  - Emitted before derived/thread/turn overrides in exec CLI args and app-server config payload
  - Four-layer precedence: options-level < derived < thread < turn
  - Input aliases `config` and `config_overrides` with nested map auto-flattening

- **Config override runtime validation** (`Overrides.validate_overrides/1`)
  - Validates TOML-compatible types: strings, booleans, integers, floats, arrays, nested maps
  - Rejects `nil`, tuples, PIDs, functions, and non-finite floats with `{:error, {:invalid_config_override_value, path, value}}`
  - Propagated through `build_args`/`config_override_args` via `{:ok, _} | {:error, _}` return paths in Exec

- **`:none` personality variant** across `ConfigTypes`, `Options`, `Thread.Options`, exec, and app-server
  - Encode/decode round-trip, `AppServer.Params.personality/1` clauses for `:none` / `"none"`
  - Works consistently on both exec CLI and app-server transports

- **Nested config override auto-flattening** (`Overrides.flatten_config_map/1`)
  - Recursive map-to-dotted-path flattening (e.g., `%{"model" => %{"personality" => "friendly"}}` → `[{"model.personality", "friendly"}]`)
  - Auto-detected in `normalize_config_overrides` for both exec and thread options
  - Deduplicated normalizer shared between `Exec` and `Thread.Options` via `Overrides.normalize_config_overrides/1`

- **Explicit web search disable tracking** — `Thread.Options` tracks `web_search_mode_explicit` to distinguish user-set `:disabled` from default `:disabled`; only emits `web_search="disabled"` override when explicitly set

- **SDK originator environment variable** — `CODEX_INTERNAL_ORIGINATOR_OVERRIDE=codex_sdk_elixir` set in `Runtime.Env.base_overrides/2` via `Map.put_new` (caller can override in `env`)

- **Shared runtime modules** extracted from duplicated patterns:
  - `Codex.Runtime.Built-in transport` — unified built-in transport startup across Exec, Connection, Sessions, ShellTool, and MCP Stdio
  - `Codex.Runtime.Env` — subprocess environment construction shared between Exec and AppServer.Connection
  - `Codex.Runtime.KeyringWarning` — deduplicated warn-once logic from Auth and MCP.OAuth
  - `Codex.Config.BaseURL` — `OPENAI_BASE_URL` env fallback with explicit option precedence (option → env → default)
  - `Codex.Config.OptionNormalizers` — shared reasoning summary, verbosity, and history persistence validation across Options and Thread.Options

- **Process lifecycle hardening**:
  - Supervised `MetricsHeir` GenServer replacing ad-hoc spawn/register for tool metrics ETS heir
  - Concurrent stage call coalescing in `Files.Registry` via `pending_stage_requests` map
  - Expired entry collection moved into work queue tasks (non-blocking Registry GenServer)
  - `drain_waiters/2` in MCP Stdio transport for subprocess exit
  - Monitor-based cleanup for `StreamQueue` pop waiters and `OpenAISTTSession` transcript waiters on caller DOWN
  - `Task.start` over `Task.start_link` in StreamableHTTP and RunResultStreaming fallback paths (avoids cascade crashes)
  - `async_nolink` via ephemeral `TaskSupervisor` in `Voice.Pipeline`
  - `StreamQueue`-backed queues replacing Agent-backed queues in `Voice.Result` and `StreamedAudioInput` (backpressure + close semantics)
  - `StreamQueue.try_pop/1` for non-blocking dequeue
  - `ets.select_delete` replacing `ets.foldl` in `Approvals.Registry`
  - Drain pending tool calls in `Realtime.Session.terminate/1`

- **Concurrency and safety improvements**:
  - Work queue in `Files.Registry` for non-blocking file I/O
  - WebSocket exits trapped in `Realtime.Session`; tool calls run outside callback path
  - Idempotent subscribe/unsubscribe with map-based subscriber tracking
  - `terminate/1` cleanup for `StreamableHTTP`, `Registry`, and `STTSession`
  - `String.to_existing_atom` replacing `String.to_atom` in `Config.Overrides` (atom safety)
  - Explicit key maps in `ToolOutput` to avoid atom interning from untrusted input
  - ETS heir process for tool metrics table survival across owner restarts
  - Atomic tool registration via `insert_new` in `Tools.Registry`
  - Lazy-start `ConnectionSupervisor` in `AppServer.connect`

- Hardcoded local preset for `gpt-5.3-codex` as the unified SDK default model

- `config_override`, `config_override_value`, and `config_override_scalar` type specs added to `Overrides`, `Options`, and `Thread.Options`

- `Codex.Files.list_staged_result/0` for explicit `{:ok, list} | {:error, reason}` responses

- Main SDK integration: realtime/voice error types in `Codex.Error`, telemetry events for session and pipeline lifecycle, delegation functions in main `Codex` module

- **Examples**:
  - `live_realtime_voice.exs`: Full realtime voice interaction demo
  - `realtime_basic.exs`: Simple realtime session setup
  - `realtime_tools.exs`: Function calling with realtime agents
  - `realtime_handoffs.exs`: Multi-agent handoffs in realtime sessions
  - `voice_pipeline.exs`: Basic STT -> Workflow -> TTS pipeline
  - `voice_multi_turn.exs`: Multi-turn streaming conversations
  - `voice_with_agent.exs`: Using `Codex.Agent` with voice pipelines
  - `live_config_overrides.exs`: Nested config override auto-flattening (thread and turn level)
  - `live_options_config_overrides.exs`: Options-level global config overrides, precedence, and validation
  - `live_personality.exs`: Updated to exercise all three personality variants including `:none`

### Changed

- Default model updated to `gpt-5.3-codex` across all credential sources (local presets, upgrade metadata, bundled `priv/models.json`)
- Removed auth-aware default logic (chatgpt vs api key split) and `codex-auto-balanced` preference for chatgpt auth
- `Codex.Files.force_cleanup/0`, `reset!/0`, and `metrics/0` return `{:error, reason}` if the registry is unavailable
- `Codex.Files.Registry.ensure_started` and `AppServer.ensure_connection_supervisor` require application supervision
- MCP transport failures normalized to `{:error, reason}` tuples
- Unified Realtime/Voice API key resolution through `Codex.Auth` precedence chain (`CODEX_API_KEY` → `auth.json OPENAI_API_KEY` → `OPENAI_API_KEY`)
- Replaced `live_realtime_voice_stub.exs` placeholder with working implementation
- Bumped `supertester` to `~> 0.5.1`

### Fixed

- `String.to_atom` replaced with `String.to_existing_atom` in `Config.Overrides` to prevent atom table exhaustion from untrusted input
- Explicit key maps in `ToolOutput` to avoid atom interning from untrusted config payloads
- Web search disable override no longer emitted when defaults are untouched (only when explicitly set via `web_search_mode: :disabled` or `web_search_enabled: false`)
- Removed hardcoded `http_client/0` helper from `WebSearchTool`

### Documentation

- Added Realtime and Voice guide (`guides/06-realtime-and-voice.md`) and sections to examples/README.md
- Documented four-layer config override precedence (options < derived < thread < turn) in README and guides
- Documented `:none` personality variant, SDK originator env, and explicit web search disable behavior
- Updated hexdocs module groups to include all Realtime, Voice, and shared runtime modules

## [0.6.0] - 2026-01-23

### Added

- Protocol types for text elements, collaboration modes, request_user_input, elicitation, rate limit snapshots, and config enums
- Event structs for session configuration, user input requests, MCP startup updates, elicitation requests, undo/rollback, review mode, config warnings, and collaboration lifecycle updates
- Thread/turn options: web search modes, personality overrides, collaboration modes, compact prompts, raw reasoning toggle, and per-thread output schemas
- Global options: model personality, auto-compact token limit, review model, hide agent reasoning, tool output token limit, and max agent threads
- Reasoning effort levels `:minimal` and `:xhigh`
- App-server APIs for thread fork/read/rollback/loaded list, skills config writes, config requirements, collaboration modes, app listing, and MCP reloads
- App-server params for personality, output schemas, and collaboration modes on thread start/resume and turn start
- Rate limit snapshots parsed from token usage updates and stored on threads
- Live examples covering collaboration modes, personality, web search modes, thread management, and rate limit monitoring

### Changed

- Web search config handling now prefers `web_search_mode` while honoring config defaults and feature gating
- Account rate limit notifications normalize to rate limit snapshot types
- Output schemas can be configured at the thread level with turn-level overrides
- Restructured and streamlined guides

### Fixed

- App-server connections stop spawned subprocesses on initialize-send failures and ignore invalid subscriber filters
- Files/approval registries are supervised, with staged attachments cleared on registry startup to prevent orphans
- Streamable HTTP transport and streaming producers avoid blocking GenServer callbacks by running work in tasks

### Deprecated

- `web_search_enabled` on `Codex.Thread.Options` (use `web_search_mode` instead)

## [0.5.0] - 2025-12-31

### Added

- Typed model options for reasoning summaries/verbosity/context window/supports reasoning summaries
- Provider tuning options (`request_max_retries`, `stream_max_retries`, `stream_idle_timeout_ms`)
- Exec config overrides for model provider/instructions, sandbox policy details, shell env policy, and feature flags
- Opt-in retry/rate-limit handling for exec and app-server transports
- Thread rate limit snapshot storage (`thread.rate_limits` + `Thread.rate_limits/1`)
- Exec stream idle timeout handling
- Keyring auth detection with warnings when unsupported
- Forced login enforcement for app-server login flows
- Config layer parsing for dotted core keys and `model_provider`
- Exec JSONL parsing for account notifications (`account/updated`, `account/login/completed`, `account/rateLimits/updated`)
- App-server protocol parity: thread resume `history`/`path`, skills reload, and fuzzy file search helper
- Raw response item structs (ghost snapshots/compaction) plus `rawResponseItem/completed` and `deprecationNotice` events
- Session helpers for metadata preservation, apply, and undo workflows
- History persistence options on `Codex.Options` and `Codex.Thread.Options`
- Legacy app-server v1 conversation helpers (`Codex.AppServer.V1`)
- Hosted tooling parity: `shell_command`, `write_stdin`, and `view_image` tools plus aliases (`container.exec`, `local_shell`)
- Guardrail parallel execution and tool behavior semantics (`reject_content`, `raise_exception`)
- MCP JSON-RPC client with stdio + streamable HTTP transports plus resources/prompts listing
- MCP OAuth credential storage/refresh helpers and MCP config helpers (`Codex.MCP.Config`)
- Skills and custom prompt helpers (`Codex.Skills`, `Codex.Prompts`) with prompt expansion rules

### Changed

- Exec JSONL now uses `--json` (alias of `--experimental-json`)
- Exec no longer passes sandbox/approval defaults unless explicitly configured
- Exec transport failures normalize into `Codex.Error` at thread level
- Config parsing now validates core config keys (features/history/shell env/auth store)
- `Codex.MCP.Client` now speaks MCP JSON-RPC (`initialize`, `tools/list`, `tools/call`)
- Shell tool schema now uses argv arrays with `workdir`/`timeout_ms` (legacy string commands remain supported)
- ApplyPatch supports `*** Begin Patch` grammar with add/update/delete/move, retaining unified diff fallback
- WebSearch schema now supports `action` arguments and honors `features.web_search_request` gating

### Documentation

- Updated README, API reference, and transport guides for MCP/skills/prompts parity

## [0.4.5] - 2025-12-30

### Added

- Shell hosted tool with `Codex.Tools.ShellTool` for executing shell commands
- Built-in default executor using built-in transport for real command execution
- Command timeout support with configurable `:timeout_ms` option (default: 60s)
- Output truncation with configurable `:max_output_bytes` option (default: 10KB)
- Working directory support via `cwd` argument or `:cwd` option
- Approval integration for shell commands via `:approval` callback
- Custom executor support for testing and mocking shell behavior
- MCP tool discovery with `Codex.MCP.Client.list_tools/2` and `qualify?: true` option
- Tool name qualification with `mcp__<server>__<tool>` format matching upstream Rust implementation
- Tool name truncation with SHA1 hash suffix for names exceeding 64 characters
- `qualify_tool_name/2` public function for standalone tool name qualification
- `server_name` option for `Codex.MCP.Client.handshake/2` to enable qualified tool names
- Allow/deny list filtering for MCP tools via `:allow` and `:deny` options
- Tool caching with configurable bypass via `cache?: false`
- Duplicate qualified name deduplication (skips duplicates like upstream)
- MCP tool invocation with `Codex.MCP.Client.call_tool/4`
- ApplyPatch hosted tool with `Codex.Tools.ApplyPatchTool`
- Unified diff parsing and application for file create/modify/delete operations
- Dry-run support for patch validation without file modification
- Approval integration for file modifications via `:approval` callback
- Exponential backoff retry logic for MCP calls (default 3 retries, 100ms base delay, 5s max)
- Approval integration for MCP tool calls via `:approval` callback option
- Timeout control for MCP tool calls via `:timeout_ms` option (default 60s)
- Comprehensive retry module `Codex.Retry` with configurable backoff strategies
- Support for exponential, linear, constant, and custom backoff strategies
- Jitter support for retry delays to prevent thundering herd
- Customizable retry predicates via `:retry_if` option
- `on_retry` callbacks for logging and observability
- Stream retry support via `Codex.Retry.with_stream_retry/2`
- `Codex.TransportError` now includes `retryable?` field for automatic retry classification
- Telemetry events for MCP tool invocation:
  - `[:codex, :mcp, :tool_call, :start]` - When a tool call begins
  - `[:codex, :mcp, :tool_call, :success]` - On successful completion
  - `[:codex, :mcp, :tool_call, :failure]` - On failure after retries exhausted
- Rate limit detection with `Codex.RateLimit.detect/1` for automatic rate limit identification
- Rate limit handling with configurable backoff via `Codex.RateLimit.with_rate_limit_handling/2`
- Retry-After header parsing supporting both map and list header formats
- Rate limit telemetry events (`[:codex, :rate_limit, :rate_limited]`)
- Configurable rate limit delays via `:rate_limit_default_delay_ms`, `:rate_limit_max_delay_ms`, and `:rate_limit_multiplier`
- `Codex.Error.rate_limit/2` constructor for creating rate limit errors with retry hints
- `Codex.Error.rate_limit?/1` predicate for checking if an error is a rate limit error
- `Codex.Error.retry_after_ms/1` for extracting retry-after hints from errors
- `retry_after_ms` field on `Codex.Error` struct for rate limit retry hints
- FileSearch hosted tool with `Codex.Tools.FileSearchTool` for local filesystem search
- Glob pattern matching for file discovery (`**/*.ex`, `*.{ex,exs}`, etc.)
- Content search with regex support for finding text within files
- Case-sensitive/insensitive search modes via `case_sensitive` option
- Configurable result limits via `max_results` option (default: 100)
- Renamed `FileSearchTool` (vector store) to `VectorStoreSearchTool` for clarity
- WebSearch hosted tool with `Codex.Tools.WebSearchTool` for performing web searches
- Support for Tavily and Serper search providers via `:provider` option
- Mock provider for testing without API keys (`:provider => :mock`)
- HTTP client abstraction with `Codex.HTTPClient` for testability
- Custom searcher callback support for backwards compatibility and flexibility
- Configurable max results via `max_results` argument or `:max_results` option

### Changed

- `Codex.MCP.Client` struct now includes `server_name` field for tool qualification
- `call_tool/4` now uses exponential backoff by default
- `call_tool/4` default retries changed from 0 to 3 for improved resilience
- `Codex.Retry.retryable?/1` now recognizes `Codex.Error` with `:rate_limit` kind as retryable
- `Codex.Events.AccountRateLimitsUpdated` now includes optional `thread_id` and `turn_id` fields

### Fixed

### Documentation

- Added MCP Tool Discovery section to README with qualification examples
- Updated `Codex.MCP.Client` module documentation with tool name qualification details
- Added comprehensive `call_tool/4` documentation with examples for retries, backoff, approval, and telemetry

## [0.4.4] - 2025-12-29

### Added

- App-server `UserInput` list support for `Codex.Thread.run/3` and `run_streamed/3` (text/image/localImage)
- Thread/turn app-server params for model/provider/config/instructions, sandbox_policy, and experimental raw events, with defaults for model + reasoning effort
- Typed app-server notifications for reasoning summaries/deltas, command/file output deltas, terminal interaction, MCP progress, and account updates
- Exec CLI parity flags (`--profile`, `--oss`, `--local-provider`, `--full-auto`, `--dangerously-bypass-approvals-and-sandbox`, `--output-last-message`, `--color`)
- Generic `-c key=value` config overrides, exec review wrapper, and resume --last support
- Grant-root approval handling for file changes and `Codex.AppServer.command_write_stdin/4`

### Changed

- Reasoning items now preserve `summary`/`content` structure instead of flattened text
- App-server `turn.error` payloads are surfaced on `Codex.Events.TurnCompleted`

### Fixed

- Streamed turn failures now handle non-text `final_response` payloads without crashing and include `turn.error` details when present
- Structured `/new` input blocks now reset conversation state for app-server/exec turn runs and streams
- Tool guardrail and approval hook exceptions are surfaced as errors instead of crashing the turn
- Progress telemetry metadata now merges even when base metadata is nil

### Documentation

- Updated README and API reference for new input types, exec flags, and app-server deltas

## [0.4.3] - 2025-12-27

### Added

- App-server error notifications now expose `additional_details` and retry metadata
- Config layer loader that honors system/user/project `config.toml` sources

### Changed

- Remote models gating now respects `/etc/codex/config.toml` and `.codex/config.toml` layers
- `priv/models.json` synced to latest upstream format

### Documentation

- Documented config layer precedence for remote model gating in README/examples

## [0.4.2] - 2025-12-20

### Added

- Internal `Constrained` module for wrapping configuration values with validation constraints
- Internal `ConstraintError` exception for reporting constraint violations
- `:external_sandbox` sandbox mode for containerized/external sandbox environments
- `{:external_sandbox, :enabled | :restricted}` tuple variant with explicit network access control
- Support for `:admin` skill scope (reads from `/etc/codex`) - pass-through from CLI
- Support for `short_description` field in skill metadata - pass-through from CLI

### Changed

- Updated bundled `priv/models.json` to upstream (commits d7ae342ff..987dd7fde)
- Model presets updated:
  - `gpt-5.1-codex-max`: priority 0 → 1, now upgrades to `gpt-5.2-codex`
  - `gpt-5.1-codex-mini`: visibility `:list` → `:hide` (hidden by default)
  - `gpt-5.1-codex`: visibility now `:hide`
  - `gpt-5.1`: now upgrades to `gpt-5.2-codex`

### Fixed

- Normalize signal-based exits to conventional shell exit codes (`128 + signal`) when reporting `Codex.TransportError`

### Documentation

- Added `docs/20251220/` directory with comprehensive porting plan and validation

### Internal

- Synced with upstream codex-rs commits d7ae342ff..987dd7fde (32 commits)
- Added constraint system aligned with upstream `Constrained<T>` type

## [0.4.1] - 2025-12-18

### Added

- Auth-aware model defaults (ChatGPT `gpt-5.2-codex`, API `gpt-5.1-codex-max`) with `codex-auto-balanced` preference when remote models are enabled
- Full model registry port with local presets, upgrade metadata, and reasoning effort normalization including `none`
- Remote model support behind `features.remote_models`, with bundled `models.json` parsing and cache handling

### Changed

- API key handling now prioritizes `CODEX_API_KEY` and `auth.json` `OPENAI_API_KEY`; ChatGPT tokens no longer populate `api_key`
- Documentation and examples updated for the new defaults, model list, and remote model behavior

## [0.4.0] - 2025-12-17

### Breaking Changes

- `Codex.AppServer.thread_compact/2` now returns `{:error, {:unsupported, _}}` - the upstream `thread/compact` API was removed; compaction is now automatic

### Changed

- `Codex.AppServer.Mcp.list_servers/2` now uses `mcpServerStatus/list` method with automatic fallback to legacy `mcpServers/list` for older servers
- Added `Codex.AppServer.Mcp.list_server_statuses/2` as an alias

### Documentation

- Updated app-server transport guide to reflect removed `thread/compact` API
- Added skills feature flag prerequisite documentation
- Added `.codex/` sandbox read-only behavior note
- Updated config layer schema documentation for `ConfigLayerSource` tagged union

## [0.3.0] - 2025-12-14

### Added
- Multi-transport refactor: exec JSONL remains the default, and a new app-server JSON-RPC (stdio) transport is available via `transport: {:app_server, conn}`
- `Codex.AppServer` connection API plus v2 request wrappers (threads, turns, skills, models, config, review, command exec, feedback, account, MCP)
- Stateful approval handling for app-server server-initiated requests (`item/*/requestApproval`) with both hook-based auto-approval and manual `respond/3`
- Typed event/item adapters for core app-server notifications, with lossless passthrough for unknown methods/items

### Changed
- `turn/diff/updated` now surfaces `diff` as a unified diff string (app-server v2)

### Fixed
- App-server default subprocess selection and iodata sending for stdio writes

## [0.2.5] - 2025-12-13

### Fixed
- Quieted `mix test` output by default (test log capture + console logger level) while keeping logs available on failures
- Fixed an ETS race in tool registry resets that could intermittently fail in async tests

## [0.2.4] - 2025-12-13

### Added
- `examples/run_all.sh` defaults to `gpt-5.1-codex-mini` for consistent runs and reports failures without stopping the whole suite

### Fixed
- Exec subprocess env inheritance so `codex` can use CLI-login auth when no env overrides are provided
- Structured output example schema compatibility with `codex exec --output-schema`, plus clearer example error output
- Concurrency example progress output and timeouts to avoid “stuck” runs

## [0.2.3] - 2025-12-13

### Added
- Forwarded Codex CLI execution options via `Codex.Thread.Options`: sandbox mode, working directory, additional writable directories, skip-git-repo-check, web search toggle, approval policy, and workspace-write network access
- `turn_opts[:clear_env?]` to optionally clear inherited subprocess environment when spawning `codex`

### Changed
- `OPENAI_BASE_URL` is now set for the `codex` subprocess from `Codex.Options.base_url`
- Port gap analysis docs updated to reflect the wired Codex CLI surface and built-in transport hardening option

## [0.2.2] - 2025-12-13

### Added
- `auto_previous_response_id` run option via `Codex.RunConfig` (forward-compatible; requires backend `response_id` support)
- `last_response_id` on `Codex.Turn.Result` when the backend surfaces a response identifier

### Changed
- README/docs now distinguish Elixir-side OTLP exporting from codex-rs `[otel]` config.toml exporting

### Fixed
- Tool metadata is loaded before registration so hosted tools register under their declared names (e.g. `file_search`)
- Exec CLI arg compatibility: image attachments now use `--image`, and unsupported `--tool-output/--tool-failure` flags are no longer emitted

## [0.2.1] - 2025-11-29

### Added
- App-server event coverage for token usage deltas, turn diffs, and compaction notices, plus explicit thread/turn IDs on item and error notifications
- Streaming example updates to surface live usage and diff events alongside item progress
- Automatic auth fallback to Codex CLI login when API keys are absent; live two-turn walkthrough example
- Regression tests and fixtures for `/new` resets, early-exit session non-persistence, and rate-limit/sandbox error normalization
- Live usage/compaction streaming example aligned with new model defaults and reasoning effort handling
- Live exec controls example (env injection, cancellation tokens, timeout tuning) plus README/docs updates covering safe-command approval bypass
- Sandbox warning normalization updates (Windows read-only `.git` detection, world-writable dedup) and runnable example `sandbox_warnings_and_approval_bypass.exs`
- README/docs refresh covering policy-approved bypass flags and normalized sandbox warning strings
- Added `examples/live_tooling_stream.exs` to showcase streamed MCP/shell events and fallback handling when `turn.completed` omits a final response
- Live telemetry stream example (thread/turn IDs, source metadata, usage deltas, diffs, compaction savings) with README/docs references
- Live telemetry stream defaults tuned for fast runs (minimal reasoning, short prompt)

### Changed
- Thread resumption now uses `codex exec … resume <thread_id>` (no `--thread-id` flag)
- `/new` clears conversations and early-exit turns do not persist thread IDs, matching upstream CLI
- Turn failures normalize rate-limit and sandbox assessment errors into `%Codex.Error{}`
- Telemetry now propagates source info, thread/turn IDs, OTLP mTLS options, and richer token/diff/compaction signals through emitters and OTEL spans

## [0.2.0] - 2025-10-20

### Added
- Core Codex thread lifecycle with streaming, resumption, and structured output decoding (`Codex.Thread`, `Codex.Turn.Result`, `Codex.Events`, `Codex.Items`)
- GenServer-backed `Codex.Exec` process supervision, error handling, and tool invocation pipeline
- Approval policies, hook behaviour, registry support, and telemetry events for tooling approvals
- File staging registry, attachment helpers, parity fixtures, and harvesting script for Python SDK alignment
- Comprehensive telemetry module with OTLP exporter gating, metrics, and approval instrumentation
- Codex verification and parity Mix tasks, integration tests, and Supertester-powered contract suite
- Rich examples and documentation covering approvals, streaming, concurrency, observability, and design dossiers

### Changed
- Refreshed `README.md` with 0.2.0 usage guide, testing workflow, and observability configuration
- Expanded HexDocs configuration to include new guides, design notes, and release documentation
- Updated package metadata to ship changelog, examples, and assets with the Hex release

## [0.1.0] - 2025-10-11

Initial design release.

[0.24.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.23.1...v0.24.0
[0.23.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.23.0...v0.23.1
[0.23.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.22.3...v0.23.0
[0.22.3]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.22.2...v0.22.3
[0.22.2]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.22.1...v0.22.2
[0.22.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.22.0...v0.22.1
[0.22.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.21.6...v0.22.0
[0.21.6]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.21.5...v0.21.6
[0.21.5]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.21.4...v0.21.5
[0.21.4]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.21.3...v0.21.4
[0.21.3]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.21.2...v0.21.3
[0.21.2]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.21.1...v0.21.2
[0.21.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.21.0...v0.21.1
[0.21.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.20.0...v0.21.0
[0.20.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.19.0...v0.20.0
[0.19.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.18.1...v0.19.0
[0.18.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.18.0...v0.18.1
[0.18.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.17.0...v0.18.0
[0.17.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.16.1...v0.17.0
[0.16.1]: https://github.com/nshkrdotcom/codex_sdk/compare/0ac51d66507d8581c85cd30543a7cf773479ac3b...v0.16.1
[0.16.0]: https://github.com/nshkrdotcom/codex_sdk/compare/845394fc43bc7d4282ac571ed154a40b7f9548be...0ac51d66507d8581c85cd30543a7cf773479ac3b
[0.15.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.14.0...845394fc43bc7d4282ac571ed154a40b7f9548be
[0.14.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.13.0...v0.14.0
[0.13.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.12.0...v0.13.0
[0.12.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.10.1...v0.11.0
[0.10.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.10.0...v0.10.1
[0.10.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.7.2...v0.8.0
[0.7.2]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.7.1...v0.7.2
[0.7.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.4.5...v0.5.0
[0.4.5]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.4.4...v0.4.5
[0.4.4]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.4.3...v0.4.4
[0.4.3]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.2.5...v0.3.0
[0.2.5]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.2.4...v0.2.5
[0.2.4]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.2.3...v0.2.4
[0.2.3]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/nshkrdotcom/codex_sdk/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/nshkrdotcom/codex_sdk/releases/tag/v0.1.0
