# Statuser Examples & Templates

[![CI](https://github.com/statuser-cloud/examples/actions/workflows/ci.yml/badge.svg)](https://github.com/statuser-cloud/examples/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[Русский](README.md) | English

Production-ready scripts and configs for [Statuser](https://statuser.cloud) — website, API, server, cron job, and database backup monitoring.

Includes templates for:
- PostgreSQL, MySQL/MariaDB, and MS SQL Server backups with Heartbeat reporting;
- a generic `cron` heartbeat wrapper;
- `systemd` timers with an `OnFailure` fallback helper;
- GitHub Actions and GitLab CI workflows using `@statuser/cli`.

## Repository Contents

| Directory | Contents | Requirements |
| --- | --- | --- |
| [backups/postgresql/](backups/postgresql/) | `pg_dump` + `gzip` integrity check, isolated per-DB rotation, and heartbeat reporting | `pg_dump`, `gzip`, `curl` |
| [backups/mysql/](backups/mysql/) | `mysqldump --single-transaction --events` + `gzip` check, isolated rotation, and heartbeat | `mysqldump`, `gzip`, `curl` |
| [backups/mssql/](backups/mssql/) | PowerShell backup via `sqlcmd -b`, `.bak` verification, isolated rotation, and heartbeat | `sqlcmd`, PowerShell |
| [cron/](cron/) | Generic `heartbeat-wrapper.sh` for any cron command | `bash`, `curl` |
| [systemd/](systemd/) | `backup.service`, `backup.timer`, `statuser-fail@.service`, and `statuser-fail.sh` (`OnFailure`) | `systemd`, `curl` |
| [ci/](ci/) | GitHub Actions and GitLab CI workflows for `@statuser/cli` | Node.js / `npx` |

## Two Ways to Send Heartbeats

Create a **Heartbeat** server in the [Statuser dashboard](https://statuser.cloud) (available on **Pro** and **Team** plans) and copy its URL (`https://hb.statuser.cloud/<token>`).

1. **Zero-dependency `curl`:**
   - success: `POST https://hb.statuser.cloud/<token>`
   - failure: `POST https://hb.statuser.cloud/<token>/fail` — opens an incident immediately without waiting for the missed-check deadline.
   - scripts feed the URL to `curl` over `--config -` (`stdin`), keeping the token out of `ps` arguments.
2. **Official [Statuser CLI](https://github.com/statuser-cloud/cli):**
   ```bash
   set -a && . /etc/statuser/backup.env && set +a
   exec /usr/local/bin/statuser run -- /opt/scripts/backup.sh
   ```
   The CLI captures the child exit code, retries transient network errors, and sends `/fail` on non-zero exit codes.

## Quick Crontab Example

Store heartbeat URLs/tokens and DB credentials in a `chmod 600` file (`/etc/statuser/backup.env`) and source it at launch so secrets never appear in `/etc/cron.d`, `ps`, or cron `CMD` logs:

```cron
# /etc/cron.d/statuser-backups
0 3 * * * root bash -c 'set -a && . /etc/statuser/backup.env && set +a && exec /opt/scripts/heartbeat-wrapper.sh -- /opt/scripts/backup-only.sh'
```

## See Also

- [Heartbeat Monitoring Docs](https://statuser.cloud/docs/heartbeat)
- [Statuser CLI](https://github.com/statuser-cloud/cli)
- [Statuser MCP Server](https://github.com/statuser-cloud/mcp)
- [Statuser Cloud GitHub Organization](https://github.com/statuser-cloud)

## License

MIT — see [LICENSE](LICENSE).
