# Claude Code Insights Sync

Aggregate [Claude Code](https://claude.ai/code) session data from multiple machines into one repo, then run `/insights` for a combined cross-machine report. Optionally distribute a shared `CLAUDE.md` back to all machines.

## How It Works

```
Machine A (cron) ──┐
Machine B (cron) ──┤──▶  GitHub Repo  ──▶  Local sync  ──▶  /insights
Machine C (cron) ──┘     (weekly data)     (merge all)     (combined report)
```

Each machine pushes its Claude Code session data (facets + metadata) organized by ISO week. A sync script merges all machines' data locally so `/insights` produces a combined report.

**Bidirectional flow:**
- **Up**: Each machine pushes session data via cron
- **Down**: Shared `context/CLAUDE.md` (behavioral rules from insights) is pulled to all machines

## Example Output

View the [demo report](https://mantas21.github.io/claude-code-insights-sync/docs/demo-report.html) to see what a combined `/insights` report looks like.

## Repo Structure

```
your-private-repo/
  scripts/            # from this OSS repo
  context/
    CLAUDE.md         # generated from insights, pulled by all machines
  .env                # your tokens (gitignored)
  2026-W12/
    macbook/
      facets/uuid.json
      session-meta/uuid.json
    vps-root/
      facets/uuid.json
      session-meta/uuid.json
```

## Setup

### 1. Create your private data repo

```bash
gh repo create my-claude-insights --private
git clone https://github.com/YOU/my-claude-insights.git ~/.claude-insights-sync
```

### 2. Copy scripts into it

```bash
cp -r /path/to/claude-code-insights-sync/scripts ~/.claude-insights-sync/
chmod +x ~/.claude-insights-sync/scripts/*.sh
```

### 3. Create `.env`

```bash
cp /path/to/claude-code-insights-sync/.env.example ~/.claude-insights-sync/.env
```

Edit `.env` with your values:

```
GITHUB_TOKEN=ghp_your_token_here
GITHUB_REPO=your-username/my-claude-insights
MACHINE_NAME=macbook
```

The token needs `repo` scope. Use a descriptive `MACHINE_NAME` (e.g., `macbook`, `vps-root`, `work-laptop`).

### 4. Add cron

```bash
(crontab -l 2>/dev/null; echo "0 3 * * * \$HOME/.claude-insights-sync/scripts/commit-facets.sh >> \$HOME/.claude-insights-sync/cron.log 2>&1") | crontab -
```

Repeat steps 1-4 on each machine (same private repo, different `MACHINE_NAME`).

### 5. First run

Push existing session data immediately:

```bash
~/.claude-insights-sync/scripts/commit-facets.sh
```

## Running Combined Insights

On whichever machine you want the combined report:

```bash
~/.claude-insights-sync/scripts/sync-and-insights.sh
```

Then open Claude Code and run `/insights`. The session count should reflect data from all machines.

## Generating Shared CLAUDE.md

After running `/insights`, ask Claude Code to generate behavioral rules from the report:

```
Read ~/.claude/usage-data/report.html. Based on the friction patterns, suggestions, and what works:
1. Write ~/.claude-insights-sync/context/CLAUDE.md with two sections:
   - ## Working Style — behavioral rules (friction fixes, what to avoid, confirmed approaches)
   - ## Environment Context — infrastructure details (hosts, services, users, tools)
Keep it under 60 lines. Be specific and actionable — no generic advice.
```

Review the output, then commit and push:

```bash
cd ~/.claude-insights-sync
git add context/CLAUDE.md
git commit -m "context: weekly CLAUDE.md update"
git push
```

All machines will pull the updated `CLAUDE.md` on their next cron tick.

See [`context/CLAUDE.md.example`](context/CLAUDE.md.example) for the expected format.

## Prerequisites

- Git
- Python 3 (for ISO week calculation)
- [Claude Code](https://claude.ai/code) CLI
- GitHub Personal Access Token with `repo` scope

## How the Scripts Work

**`commit-facets.sh`** (runs via cron on each machine):
1. Reads session data from `~/.claude/usage-data/`
2. Calculates ISO week from session timestamps
3. Copies files to `YYYY-WXX/<machine-name>/` folders
4. Commits and pushes to your private repo
5. Pulls shared `context/CLAUDE.md` if newer than local copy

**`sync-and-insights.sh`** (run manually for combined reports):
1. Pulls all machines' data from the repo
2. Merges into local `~/.claude/usage-data/`
3. Prompts you to run `/insights` in Claude Code

## Safety

This OSS repo includes a pre-push hook that blocks accidental pushes of data files (`.json`, `.html`). After cloning, activate it:

```bash
git config core.hooksPath .githooks
```

The `.gitignore` also excludes all data patterns (`20*-W*/`, `*.html`, `.env`, `context/CLAUDE.md`).

## License

MIT
