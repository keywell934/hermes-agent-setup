     1|#!/bin/bash
     2|# ============================================================================
     3|# Hermes Agent Setup Script
     4|# ============================================================================
     5|# Quick setup for developers who cloned the repo manually.
     6|# Uses uv for desktop/server setup and Python's stdlib venv + pip on Termux.
     7|#
     8|# Usage:
     9|#   ./setup-hermes.sh
    10|#
    11|# This script:
    12|# 1. Detects desktop/server vs Android/Termux setup path
    13|# 2. Creates a Python 3.11 virtual environment
    14|# 3. Installs the appropriate dependency set for the platform
    15|# 4. Creates .env from template (if not exists)
    16|# 5. Symlinks the 'hermes' CLI command into a user-facing bin dir
    17|# 6. Runs the setup wizard (optional)
    18|# ============================================================================
    19|
    20|set -e
    21|
    22|# Colors
    23|GREEN='\033[0;32m'
    24|YELLOW='\033[0;33m'
    25|CYAN='\033[0;36m'
    26|RED='\033[0;31m'
    27|NC='\033[0m'
    28|
    29|SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    30|cd "$SCRIPT_DIR"
    31|
    32|# Prevent uv from discovering config files (uv.toml, pyproject.toml) from the
    33|# wrong user's home directory when running under sudo -u <user>.  See #21269.
    34|export UV_NO_CONFIG=1
    35|
    36|PYTHON_VERSION="3.11"
    37|
    38|is_termux() {
    39|    [ -n "${TERMUX_VERSION:-}" ] || [[ "${PREFIX:-}" == *"com.termux/files/usr"* ]]
    40|}
    41|
    42|get_command_link_dir() {
    43|    if is_termux && [ -n "${PREFIX:-}" ]; then
    44|        echo "$PREFIX/bin"
    45|    else
    46|        echo "$HOME/.local/bin"
    47|    fi
    48|}
    49|
    50|get_command_link_display_dir() {
    51|    if is_termux && [ -n "${PREFIX:-}" ]; then
    52|        echo '$PREFIX/bin'
    53|    else
    54|        echo '~/.local/bin'
    55|    fi
    56|}
    57|
    58|echo ""
    59|echo -e "${CYAN}⚕ Hermes Agent Setup${NC}"
    60|echo ""
    61|
    62|# ============================================================================
    63|# Install / locate uv
    64|# ============================================================================
    65|
    66|echo -e "${CYAN}→${NC} Checking for uv..."
    67|
    68|UV_CMD=""
    69|if is_termux; then
    70|    echo -e "${CYAN}→${NC} Termux detected — using Python's stdlib venv + pip instead of uv"
    71|else
    72|    if command -v uv &> /dev/null; then
    73|        UV_CMD="uv"
    74|    elif [ -x "$HOME/.local/bin/uv" ]; then
    75|        UV_CMD="$HOME/.local/bin/uv"
    76|    elif [ -x "$HOME/.cargo/bin/uv" ]; then
    77|        UV_CMD="$HOME/.cargo/bin/uv"
    78|    fi
    79|
    80|    if [ -n "$UV_CMD" ]; then
    81|        UV_VERSION=$($UV_CMD --version 2>/dev/null)
    82|        echo -e "${GREEN}✓${NC} uv found ($UV_VERSION)"
    83|    else
    84|        echo -e "${CYAN}→${NC} Installing uv..."
    85|        # Capture installer output so a failure shows the user WHY
    86|        # (network, glibc mismatch on old distros, missing curl, disk
    87|        # full, etc.) instead of "✗ Failed to install uv" with zero
    88|        # diagnostic.  Two-stage to avoid `curl | sh` masking curl
    89|        # failures (sh exits 0 on empty stdin under no pipefail).
    90|        _uv_log="$(mktemp 2>/dev/null || echo "/tmp/hermes-uv-install.$$.log")"
    91|        _uv_installer="$(mktemp 2>/dev/null || echo "/tmp/hermes-uv-installer.$$.sh")"
    92|        if ! curl -LsSf https://astral.sh/uv/install.sh -o "$_uv_installer" 2>"$_uv_log"; then
    93|            echo -e "${RED}✗${NC} Failed to download uv installer."
    94|            sed 's/^/    /' "$_uv_log" >&2
    95|            echo -e "${CYAN}→${NC} Install manually: https://docs.astral.sh/uv/"
    96|            rm -f "$_uv_log" "$_uv_installer"
    97|            exit 1
    98|        fi
    99|        if sh "$_uv_installer" >>"$_uv_log" 2>&1; then
   100|            rm -f "$_uv_installer"
   101|            if [ -x "$HOME/.local/bin/uv" ]; then
   102|                UV_CMD="$HOME/.local/bin/uv"
   103|            elif [ -x "$HOME/.cargo/bin/uv" ]; then
   104|                UV_CMD="$HOME/.cargo/bin/uv"
   105|            fi
   106|
   107|            if [ -n "$UV_CMD" ]; then
   108|                rm -f "$_uv_log"
   109|                UV_VERSION=$($UV_CMD --version 2>/dev/null)
   110|                echo -e "${GREEN}✓${NC} uv installed ($UV_VERSION)"
   111|            else
   112|                echo -e "${RED}✗${NC} uv installer reported success but binary not found. Add ~/.local/bin to PATH and retry."
   113|                echo -e "${CYAN}→${NC} Installer output:"
   114|                sed 's/^/    /' "$_uv_log" >&2
   115|                rm -f "$_uv_log"
   116|                exit 1
   117|            fi
   118|        else
   119|            echo -e "${RED}✗${NC} Failed to install uv."
   120|            echo -e "${CYAN}→${NC} Installer output:"
   121|            sed 's/^/    /' "$_uv_log" >&2
   122|            echo -e "${CYAN}→${NC} Install manually: https://docs.astral.sh/uv/"
   123|            rm -f "$_uv_log" "$_uv_installer"
   124|            exit 1
   125|        fi
   126|    fi
   127|fi
   128|
   129|# ============================================================================
   130|# Python check (uv can provision it automatically)
   131|# ============================================================================
   132|
   133|echo -e "${CYAN}→${NC} Checking Python $PYTHON_VERSION..."
   134|
   135|if is_termux; then
   136|    if command -v python >/dev/null 2>&1; then
   137|        PYTHON_PATH="$(command -v python)"
   138|        if "$PYTHON_PATH" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 11) else 1)' 2>/dev/null; then
   139|            PYTHON_FOUND_VERSION=$($PYTHON_PATH --version 2>/dev/null)
   140|            echo -e "${GREEN}✓${NC} $PYTHON_FOUND_VERSION found"
   141|        else
   142|            echo -e "${RED}✗${NC} Termux Python must be 3.11+"
   143|            echo "    Run: pkg install python"
   144|            exit 1
   145|        fi
   146|    else
   147|        echo -e "${RED}✗${NC} Python not found in Termux"
   148|        echo "    Run: pkg install python"
   149|        exit 1
   150|    fi
   151|else
   152|    if $UV_CMD python find "$PYTHON_VERSION" &> /dev/null; then
   153|        PYTHON_PATH=$($UV_CMD python find "$PYTHON_VERSION")
   154|        PYTHON_FOUND_VERSION=$($PYTHON_PATH --version 2>/dev/null)
   155|        echo -e "${GREEN}✓${NC} $PYTHON_FOUND_VERSION found"
   156|    else
   157|        echo -e "${CYAN}→${NC} Python $PYTHON_VERSION not found, installing via uv..."
   158|        $UV_CMD python install "$PYTHON_VERSION"
   159|        PYTHON_PATH=$($UV_CMD python find "$PYTHON_VERSION")
   160|        PYTHON_FOUND_VERSION=$($PYTHON_PATH --version 2>/dev/null)
   161|        echo -e "${GREEN}✓${NC} $PYTHON_FOUND_VERSION installed"
   162|    fi
   163|fi
   164|
   165|# ============================================================================
   166|# Virtual environment
   167|# ============================================================================
   168|
   169|echo -e "${CYAN}→${NC} Setting up virtual environment..."
   170|
   171|if [ -d "venv" ]; then
   172|    echo -e "${CYAN}→${NC} Removing old venv..."
   173|    rm -rf venv
   174|fi
   175|
   176|if is_termux; then
   177|    "$PYTHON_PATH" -m venv venv
   178|    echo -e "${GREEN}✓${NC} venv created with stdlib venv"
   179|else
   180|    $UV_CMD venv venv --python "$PYTHON_VERSION"
   181|    echo -e "${GREEN}✓${NC} venv created (Python $PYTHON_VERSION)"
   182|fi
   183|
   184|export VIRTUAL_ENV="$SCRIPT_DIR/venv"
   185|SETUP_PYTHON="$SCRIPT_DIR/venv/bin/python"
   186|
   187|# ============================================================================
   188|# Dependencies
   189|# ============================================================================
   190|
   191|echo -e "${CYAN}→${NC} Installing dependencies..."
   192|
   193|if is_termux; then
   194|    export ANDROID_API_LEVEL="$(getprop ro.build.version.sdk 2>/dev/null || printf '%s' "${ANDROID_API_LEVEL:-}")"
   195|    echo -e "${CYAN}→${NC} Termux detected — installing the tested Android bundle"
   196|    "$SETUP_PYTHON" -m pip install --upgrade pip setuptools wheel
   197|    if [ -f "constraints-termux.txt" ]; then
   198|        "$SETUP_PYTHON" -m pip install -e ".[termux]" -c constraints-termux.txt || {
   199|            echo -e "${YELLOW}⚠${NC} Termux bundle install failed, falling back to base install..."
   200|            "$SETUP_PYTHON" -m pip install -e "." -c constraints-termux.txt
   201|        }
   202|    else
   203|        "$SETUP_PYTHON" -m pip install -e ".[termux]" || "$SETUP_PYTHON" -m pip install -e "."
   204|    fi
   205|    echo -e "${GREEN}✓${NC} Dependencies installed"
   206|else
   207|    # Prefer uv sync with lockfile (hash-verified installs) when available,
   208|    # fall back to pip install for compatibility or when lockfile is stale.
   209|    #
   210|    # Multi-tier pip fallback. Goal: ONE compromised PyPI package
   211|    # (mistralai 2.4.6 in May 2026 → quarantined) shouldn't silently demote
   212|    # a fresh setup to "core only". Edit _BROKEN_EXTRAS when a transitive
   213|    # breaks; users keep voice / honcho / google / slack / matrix etc. even
   214|    # if mistral can't resolve.
   215|    _BROKEN_EXTRAS=()  # populate when an extra becomes unresolvable
   216|    _ALL_EXTRAS=(
   217|        modal daytona vercel messaging matrix cron cli dev tts-premium slack
   218|        pty honcho mcp homeassistant sms acp voice dingtalk feishu google
   219|        bedrock web youtube
   220|    )
   221|    _SAFE_EXTRAS=()
   222|    for _e in "${_ALL_EXTRAS[@]}"; do
   223|        _skip=false
   224|        for _b in "${_BROKEN_EXTRAS[@]}"; do
   225|            [ "$_e" = "$_b" ] && _skip=true && break
   226|        done
   227|        [ "$_skip" = false ] && _SAFE_EXTRAS+=("$_e")
   228|    done
   229|    _SAFE_SPEC=".[$(IFS=,; echo "${_SAFE_EXTRAS[*]}")]"
   230|    _try_install() {
   231|        $UV_CMD pip install -e ".[all]" \
   232|            || $UV_CMD pip install -e "$_SAFE_SPEC" \
   233|            || $UV_CMD pip install -e "."
   234|    }
   235|
   236|    if [ -f "uv.lock" ]; then
   237|        # Hash-verified install (preferred). The lockfile records SHA256
   238|        # hashes for every transitive — a compromised transitive would have
   239|        # a different hash and be REJECTED by uv. This is the only path
   240|        # that protects against transitive-package supply-chain attacks
   241|        # (the direct deps in pyproject.toml are exact-pinned, but
   242|        # `uv pip install` re-resolves transitives fresh from PyPI).
   243|        echo -e "${CYAN}→${NC} Using uv.lock for hash-verified installation..."
   244|        echo -e "${CYAN}→${NC} (first run on a fresh venv can take 1-5 minutes; uv prints progress below)"
   245|        # Critical flag choice: `--extra all`, NOT `--all-extras`. The
   246|        # latter installs every [project.optional-dependencies] key,
   247|        # bypassing the curated [all] extra and pulling backends like
   248|        # [matrix] (python-olm needs make on Windows) and [rl] (git+https
   249|        # deps that fail offline). See pyproject.toml's [all] for the
   250|        # curated set, and tools/lazy_deps.py for backends that install
   251|        # at first use.
   252|        # Also: stream stderr through directly so the user sees uv's
   253|        # progress UI instead of staring at a frozen prompt.
   254|        if UV_PROJECT_ENVIRONMENT="$SCRIPT_DIR/venv" $UV_CMD sync --extra all --locked; then
   255|            echo -e "${GREEN}✓${NC} Dependencies installed (hash-verified via uv.lock)"
   256|        else
   257|            echo -e "${YELLOW}⚠${NC} Lockfile sync failed (see uv output above)."
   258|            echo -e "${YELLOW}⚠${NC} Falling back to PyPI resolve — transitives will NOT be hash-verified."
   259|            _try_install
   260|            echo -e "${GREEN}✓${NC} Dependencies installed (transitives re-resolved, not hash-verified)"
   261|        fi
   262|    else
   263|        echo -e "${YELLOW}⚠${NC} uv.lock not found — installing without hash verification of transitives."
   264|        _try_install
   265|        echo -e "${GREEN}✓${NC} Dependencies installed (transitives re-resolved, not hash-verified)"
   266|    fi
   267|fi
   268|
   269|# ============================================================================
   270|# ============================================================================
   271|# Optional: ripgrep (for faster file search)
   272|# ============================================================================
   273|
   274|echo -e "${CYAN}→${NC} Checking ripgrep (optional, for faster search)..."
   275|
   276|if command -v rg &> /dev/null; then
   277|    echo -e "${GREEN}✓${NC} ripgrep found"
   278|else
   279|    echo -e "${YELLOW}⚠${NC} ripgrep not found (file search will use grep fallback)"
   280|    read -p "Install ripgrep for faster search? [Y/n] " -n 1 -r
   281|    echo
   282|    if [[ $REPLY =~ ^[Yy]$ ]] || [[ -z $REPLY ]]; then
   283|        INSTALLED=false
   284|
   285|        if is_termux; then
   286|            pkg install -y ripgrep && INSTALLED=true
   287|        else
   288|            # Check if sudo is available
   289|            if command -v sudo &> /dev/null && sudo -n true 2>/dev/null; then
   290|                if command -v apt &> /dev/null; then
   291|                    sudo apt install -y ripgrep && INSTALLED=true
   292|                elif command -v dnf &> /dev/null; then
   293|                    sudo dnf install -y ripgrep && INSTALLED=true
   294|                fi
   295|            fi
   296|
   297|            # Try brew (no sudo needed)
   298|            if [ "$INSTALLED" = false ] && command -v brew &> /dev/null; then
   299|                brew install ripgrep && INSTALLED=true
   300|            fi
   301|
   302|            # Try cargo (no sudo needed)
   303|            if [ "$INSTALLED" = false ] && command -v cargo &> /dev/null; then
   304|                echo -e "${CYAN}→${NC} Trying cargo install (no sudo required)..."
   305|                cargo install ripgrep && INSTALLED=true
   306|            fi
   307|        fi
   308|
   309|        if [ "$INSTALLED" = true ]; then
   310|            echo -e "${GREEN}✓${NC} ripgrep installed"
   311|        else
   312|            echo -e "${YELLOW}⚠${NC} Auto-install failed. Install options:"
   313|            if is_termux; then
   314|                echo "    pkg install ripgrep          # Termux / Android"
   315|            else
   316|                echo "    sudo apt install ripgrep     # Debian/Ubuntu"
   317|                echo "    brew install ripgrep         # macOS"
   318|                echo "    cargo install ripgrep        # With Rust (no sudo)"
   319|            fi
   320|            echo "    https://github.com/BurntSushi/ripgrep#installation"
   321|        fi
   322|    fi
   323|fi
   324|
   325|# ============================================================================
   326|# Environment file
   327|# ============================================================================
   328|
   329|if [ ! -f ".env" ]; then
   330|    if [ -f ".env.example" ]; then
   331|        cp .env.example .env
   332|        echo -e "${GREEN}✓${NC} Created .env from template"
   333|    fi
   334|else
   335|    echo -e "${GREEN}✓${NC} .env exists"
   336|fi
   337|
   338|# ============================================================================
   339|# PATH setup — symlink hermes into a user-facing bin dir
   340|# ============================================================================
   341|
   342|echo -e "${CYAN}→${NC} Setting up hermes command..."
   343|
   344|HERMES_BIN="$SCRIPT_DIR/venv/bin/hermes"
   345|COMMAND_LINK_DIR="$(get_command_link_dir)"
   346|COMMAND_LINK_DISPLAY_DIR="$(get_command_link_display_dir)"
   347|mkdir -p "$COMMAND_LINK_DIR"
   348|ln -sf "$HERMES_BIN" "$COMMAND_LINK_DIR/hermes"
   349|echo -e "${GREEN}✓${NC} Symlinked hermes → $COMMAND_LINK_DISPLAY_DIR/hermes"
   350|
   351|if is_termux; then
   352|    export PATH="$COMMAND_LINK_DIR:$PATH"
   353|    echo -e "${GREEN}✓${NC} $COMMAND_LINK_DISPLAY_DIR is already on PATH in Termux"
   354|else
   355|    # Determine the appropriate shell config file
   356|    SHELL_CONFIG=""
   357|    if [[ "$SHELL" == *"zsh"* ]]; then
   358|        SHELL_CONFIG="$HOME/.zshrc"
   359|    elif [[ "$SHELL" == *"bash"* ]]; then
   360|        SHELL_CONFIG="$HOME/.bashrc"
   361|        [ ! -f "$SHELL_CONFIG" ] && SHELL_CONFIG="$HOME/.bash_profile"
   362|    else
   363|        # Fallback to checking existing files
   364|        if [ -f "$HOME/.zshrc" ]; then
   365|            SHELL_CONFIG="$HOME/.zshrc"
   366|        elif [ -f "$HOME/.bashrc" ]; then
   367|            SHELL_CONFIG="$HOME/.bashrc"
   368|        elif [ -f "$HOME/.bash_profile" ]; then
   369|            SHELL_CONFIG="$HOME/.bash_profile"
   370|        fi
   371|    fi
   372|
   373|    if [ -n "$SHELL_CONFIG" ]; then
   374|        # Touch the file just in case it doesn't exist yet but was selected
   375|        touch "$SHELL_CONFIG" 2>/dev/null || true
   376|
   377|        if ! echo "$PATH" | tr ':' '\n' | grep -q "^$HOME/.local/bin$"; then
   378|            if ! grep -q '\.local/bin' "$SHELL_CONFIG" 2>/dev/null; then
   379|                echo "" >> "$SHELL_CONFIG"
   380|                echo "# Hermes Agent — ensure ~/.local/bin is on PATH" >> "$SHELL_CONFIG"
   381|                echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$SHELL_CONFIG"
   382|                echo -e "${GREEN}✓${NC} Added ~/.local/bin to PATH in $SHELL_CONFIG"
   383|            else
   384|                echo -e "${GREEN}✓${NC} ~/.local/bin already in $SHELL_CONFIG"
   385|            fi
   386|        else
   387|            echo -e "${GREEN}✓${NC} ~/.local/bin already on PATH"
   388|        fi
   389|    fi
   390|fi
   391|
   392|# ============================================================================
   393|# Seed bundled skills into ~/.hermes/skills/
   394|# ============================================================================
   395|
   396|HERMES_SKILLS_DIR="${HERMES_HOME:-$HOME/.hermes}/skills"
   397|mkdir -p "$HERMES_SKILLS_DIR"
   398|
   399|echo ""
   400|echo "Syncing bundled skills to ~/.hermes/skills/ ..."
   401|if "$SCRIPT_DIR/venv/bin/python" "$SCRIPT_DIR/tools/skills_sync.py" 2>/dev/null; then
   402|    echo -e "${GREEN}✓${NC} Skills synced"
   403|else
   404|    # Fallback: copy if sync script fails (missing deps, etc.)
   405|    if [ -d "$SCRIPT_DIR/skills" ]; then
   406|        cp -rn "$SCRIPT_DIR/skills/"* "$HERMES_SKILLS_DIR/" 2>/dev/null || true
   407|        echo -e "${GREEN}✓${NC} Skills copied"
   408|    fi
   409|fi
   410|
   411|# ============================================================================
   412|# Done
   413|# ============================================================================
   414|
   415|echo ""
   416|echo -e "${GREEN}✓ Setup complete!${NC}"
   417|echo ""
   418|echo "Next steps:"
   419|echo ""
   420|if is_termux; then
   421|    echo "  1. Run the setup wizard to configure API keys:"
   422|    echo "     hermes setup"
   423|    echo ""
   424|    echo "  2. Start chatting:"
   425|    echo "     hermes"
   426|    echo ""
   427|else
   428|    echo "  1. Reload your shell:"
   429|    echo "     source $SHELL_CONFIG"
   430|    echo ""
   431|    echo "  2. Run the setup wizard to configure API keys:"
   432|    echo "     hermes setup"
   433|    echo ""
   434|    echo "  3. Start chatting:"
   435|    echo "     hermes"
   436|    echo ""
   437|fi
   438|echo "Other commands:"
   439|echo "  hermes status        # Check configuration"
   440|if is_termux; then
   441|    echo "  hermes gateway       # Run gateway in foreground"
   442|else
   443|    echo "  hermes gateway install # Install gateway service (messaging + cron)"
   444|fi
   445|echo "  hermes cron list     # View scheduled jobs"
   446|echo "  hermes doctor        # Diagnose issues"
   447|echo ""
   448|
   449|# Ask if they want to run setup wizard now
   450|read -p "Would you like to run the setup wizard now? [Y/n] " -n 1 -r
   451|echo
   452|if [[ $REPLY =~ ^[Yy]$ ]] || [[ -z $REPLY ]]; then
   453|    echo ""
   454|    # Run directly with venv Python (no activation needed)
   455|    "$SCRIPT_DIR/venv/bin/python" -m hermes_cli.main setup
   456|fi
   457|