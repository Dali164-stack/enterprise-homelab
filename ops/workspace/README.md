# Visual operations room

Open `index.html` in a browser for the first visual workspace prototype. It has no build step, third-party dependency, credentials, API calls, or live control surface. Its service indicators, activity, queue, and quota graphic are explicitly sample content; they must not be used as a live health signal.

## What the prototype represents

- The firewall and compute VM plus core service groups.
- A sysadmin lead coordinating four specialist roles.
- A ticket queue that points back to GitHub Issues as the source of truth.
- A quota-aware operating rule: scripted checks first, one lead review by default, and specialist model work only when a question needs judgment.
- Local Longueuil time and the host's start/stop uptime window.

## Safe path to live data

The Windows health job already writes `D:\HomelabBackups\status-YYYYMMDD.json`. A future connector should read the newest report locally and expose only a minimized status payload to this page. It should show the report timestamp, age, and unavailable/stale states, and must not expose report paths, host details, secrets, or management controls to a public web server. Keep access on the host or tailnet. The page must not infer status from decorative sample indicators.

GitHub Issues remain the authoritative ticket list. If a local data adapter is added, use a read-only GitHub token kept outside the repository and scope it to the necessary repository metadata. Never place credentials in this directory or browser JavaScript.

## Agent operating model

The roster is a set of prompts and responsibilities for an active Codex or Claude session, not five background processes. Windows scheduled scripts collect status while the host is available. The lead reviews the report, routes only the highest-value question, and drafts the daily handoff. Specialists have read-only defaults; proposed infrastructure changes go through the issue/PR and rollback workflow in [`../workflow.md`](../workflow.md). This keeps model usage bounded by available quota and avoids presenting simulated agents as real-time automation.
