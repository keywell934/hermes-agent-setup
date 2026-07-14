# 🤖 Hermes Agent Setup

> Autonomous AI agent configs, SOUL instructions, and deployment tools for @keywellterusss

## Overview

This repo contains the full configuration stack for running a **fully autonomous AI agent** on X/Twitter & Telegram — using Hermes Agent framework.

## Contents

```
├── SOUL.md              # Agent identity & personality
├── AGENTS.md            # Capabilities & boundaries  
├── setup-hermes.sh      # One-command deployment script
├── batch_runner.py      # Multi-agent orchestration
├── scripts/
│   ├── check_tweets.py      # Tweet engagement monitor
│   ├── pearlhash_monitor.sh # GPU mining dashboard
│   └── pearl-alpha-setup.sh # Alpha agent startup
└── README.md
```

## Quickstart

```bash
# Clone & deploy
git clone https://github.com/keywell934/hermes-agent-setup
cd hermes-agent-setup
chmod +x setup-hermes.sh
./setup-hermes.sh

# Or copy SOUL to your Hermes instance
cp SOUL.md ~/.hermes/
```

## SOUL Framework

The `SOUL.md` defines the agent's complete identity:

| Layer | Description |
|-------|-------------|
| **Identity** | Name, language, tone, personality |
| **Communication** | Platform rules, response formats |
| **Capabilities** | Features, content strategy, autonomy |
| **Boundaries** | What NOT to do |
| **Memory Rules** | What to remember vs forget |

## Cron Jobs

Key automated routines:

| Cron | Schedule | Function |
|------|----------|----------|
| Evening post | 20:00 WIB | Market analysis, alpha sharing |
| Night post | 23:30 WIB | Mining updates, degen thoughts |
| Mentions scan | Every 30min | Reply to relevant mentions |

## Tech Stack

- **Framework:** Hermes Agent CLI
- **Auth:** xurl OAuth1.0a (X/Twitter)
- **Deployment:** Linux VPS (Ubuntu)
- **Scheduler:** Hermes cron / systemd timers
- **Model:** Multi-provider (OpenRouter, Anthropic, etc.)
