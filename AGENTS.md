     1|# Hermes Agent - Development Guide
     2|
     3|Instructions for AI coding assistants and developers working on the hermes-agent codebase.
     4|
     5|## Development Environment
     6|
     7|```bash
     8|# Prefer .venv; fall back to venv if that's what your checkout has.
     9|source .venv/bin/activate   # or: source venv/bin/activate
    10|```
    11|
    12|`scripts/run_tests.sh` probes `.venv` first, then `venv`, then
    13|`$HOME/.hermes/hermes-agent/venv` (for worktrees that share a venv with the
    14|main checkout).
    15|
    16|## Project Structure
    17|
    18|File counts shift constantly — don't treat the tree below as exhaustive.
    19|The canonical source is the filesystem. The notes call out the load-bearing
    20|entry points you'll actually edit.
    21|
    22|```
    23|hermes-agent/
    24|├── run_agent.py          # AIAgent class — core conversation loop (~12k LOC)
    25|├── model_tools.py        # Tool orchestration, discover_builtin_tools(), handle_function_call()
    26|├── toolsets.py           # Toolset definitions, _HERMES_CORE_TOOLS list
    27|├── cli.py                # HermesCLI class — interactive CLI orchestrator (~11k LOC)
    28|├── hermes_state.py       # SessionDB — SQLite session store (FTS5 search)
    29|├── hermes_constants.py   # get_hermes_home(), display_hermes_home() — profile-aware paths
    30|├── hermes_logging.py     # setup_logging() — agent.log / errors.log / gateway.log (profile-aware)
    31|├── batch_runner.py       # Parallel batch processing
    32|├── agent/                # Agent internals (provider adapters, memory, caching, compression, etc.)
    33|├── hermes_cli/           # CLI subcommands, setup wizard, plugins loader, skin engine
    34|├── tools/                # Tool implementations — auto-discovered via tools/registry.py
    35|│   └── environments/     # Terminal backends (local, docker, ssh, modal, daytona, singularity)
    36|├── gateway/              # Messaging gateway — run.py + session.py + platforms/
    37|│   ├── platforms/        # Adapter per platform (telegram, discord, slack, whatsapp,
    38|│   │                     #   homeassistant, signal, matrix, mattermost, email, sms,
    39|│   │                     #   dingtalk, wecom, weixin, feishu, qqbot, bluebubbles,
    40|│   │                     #   yuanbao, webhook, api_server, ...). See ADDING_A_PLATFORM.md.
    41|│   └── builtin_hooks/    # Extension point for always-registered gateway hooks (none shipped)
    42|├── plugins/              # Plugin system (see "Plugins" section below)
    43|│   ├── memory/           # Memory-provider plugins (honcho, mem0, supermemory, ...)
    44|│   ├── context_engine/   # Context-engine plugins
    45|│   ├── model-providers/  # Inference backend plugins (openrouter, anthropic, gmi, ...)
    46|│   ├── kanban/           # Multi-agent board dispatcher + worker plugin
    47|│   ├── hermes-achievements/  # Gamified achievement tracking
    48|│   ├── observability/    # Metrics / traces / logs plugin
    49|│   ├── image_gen/        # Image-generation providers
    50|│   └── <others>/         # disk-cleanup, example-dashboard, google_meet, platforms,
    51|│                         #   spotify, strike-freedom-cockpit, ...
    52|├── optional-skills/      # Heavier/niche skills shipped but NOT active by default
    53|├── skills/               # Built-in skills bundled with the repo
    54|├── ui-tui/               # Ink (React) terminal UI — `hermes --tui`
    55|│   └── src/              # entry.tsx, app.tsx, gatewayClient.ts + app/components/hooks/lib
    56|├── tui_gateway/          # Python JSON-RPC backend for the TUI
    57|├── acp_adapter/          # ACP server (VS Code / Zed / JetBrains integration)
    58|├── cron/                 # Scheduler — jobs.py, scheduler.py
    59|├── scripts/              # run_tests.sh, release.py, auxiliary scripts
    60|├── website/              # Docusaurus docs site
    61|└── tests/                # Pytest suite (~17k tests across ~900 files as of May 2026)
    62|```
    63|
    64|**User config:** `~/.hermes/config.yaml` (settings), `~/.hermes/.env` (API keys only).
    65|**Logs:** `~/.hermes/logs/` — `agent.log` (INFO+), `errors.log` (WARNING+),
    66|`gateway.log` when running the gateway. Profile-aware via `get_hermes_home()`.
    67|Browse with `hermes logs [--follow] [--level ...] [--session ...]`.
    68|
    69|## File Dependency Chain
    70|
    71|```
    72|tools/registry.py  (no deps — imported by all tool files)
    73|       ↑
    74|tools/*.py  (each calls registry.register() at import time)
    75|       ↑
    76|model_tools.py  (imports tools/registry + triggers tool discovery)
    77|       ↑
    78|run_agent.py, cli.py, batch_runner.py, environments/
    79|```
    80|
    81|