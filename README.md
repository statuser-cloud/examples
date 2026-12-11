# Примеры и шаблоны для Statuser

[![CI](https://github.com/statuser-cloud/examples/actions/workflows/ci.yml/badge.svg)](https://github.com/statuser-cloud/examples/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Русский | [English](README.en.md)

Готовые скрипты и конфигурации для [Statuser](https://statuser.cloud) — сервиса мониторинга сайтов, API, серверов, cron-задач и бэкапов.

Внутри собраны проверенные шаблоны для:
- контроля резервного копирования PostgreSQL, MySQL/MariaDB и MS SQL Server через Heartbeat;
- универсальной обёртки для любых `cron`-задач;
- `systemd`-таймера с резервным уведомлением через `OnFailure`;
- постановки проверок на паузу и выкатки Playwright-сценариев в GitHub Actions и GitLab CI.

## Содержание репозитория

| Каталог | Что внутри | Зависимости |
| --- | --- | --- |
| [backups/postgresql/](backups/postgresql/) | Скрипт дампа `pg_dump` в `gzip`, проверка архива, ротация в отдельном каталоге базы и heartbeat | `pg_dump`, `gzip`, `curl` |
| [backups/mysql/](backups/mysql/) | Скрипт дампа `mysqldump --single-transaction --events`, проверка `gzip`, ротация и heartbeat | `mysqldump`, `gzip`, `curl` |
| [backups/mssql/](backups/mssql/) | PowerShell-скрипт бэкапа MS SQL через `sqlcmd -b`, проверка `.bak`, ротация и heartbeat | `sqlcmd`, PowerShell |
| [cron/](cron/) | Универсальная обёртка `heartbeat-wrapper.sh` для любой cron-задачи | `bash`, `curl` |
| [systemd/](systemd/) | Юниты `backup.service`, `backup.timer`, `statuser-fail@.service` и `statuser-fail.sh` для `OnFailure` | `systemd`, `curl` |
| [ci/](ci/) | Готовые пайплайны для GitHub Actions и GitLab CI (`@statuser/cli`) | Node.js / `npx` |

## Два способа отправлять Heartbeat

Для работы примеров создайте в [панели Statuser](https://statuser.cloud) сервер с протоколом **Heartbeat** (доступно на тарифах **Pro** и **Team**) и скопируйте его URL вида `https://hb.statuser.cloud/<token>`.

1. **Без установки дополнительных утилит (через `curl`):**
   - успех: `POST https://hb.statuser.cloud/<token>`
   - ошибка: `POST https://hb.statuser.cloud/<token>/fail` — Statuser откроет инцидент сразу, не дожидаясь истечения интервала ожидания.
   - скрипты передают URL в `curl` через `--config -` (`stdin`), чтобы токен не попадал в аргументы процесса (`ps`).
2. **Через официальный [CLI Statuser](https://github.com/statuser-cloud/cli):**
   ```bash
   set -a && . /etc/statuser/backup.env && set +a
   exec /usr/local/bin/statuser run -- /opt/scripts/backup.sh
   ```
   CLI сам перехватит код возврата, повторит запрос при сетевом сбое и отправит `/fail`, если команда завершилась ошибкой.

## Быстрый старт в crontab

Храните токен heartbeat и пароли БД в защищённом файле `/etc/statuser/backup.env` (`chmod 600`) и подгружайте его перед запуском, чтобы секреты не попадали в `/etc/cron.d`, историю и системный журнал cron (`CMD`):

```cron
# /etc/cron.d/statuser-backups
0 3 * * * root bash -c 'set -a && . /etc/statuser/backup.env && set +a && exec /opt/scripts/heartbeat-wrapper.sh -- /opt/scripts/backup-only.sh'
```

## Смотрите также

- [Документация по Heartbeat-мониторингу](https://statuser.cloud/docs/heartbeat)
- [CLI Statuser](https://github.com/statuser-cloud/cli)
- [MCP-сервер Statuser](https://github.com/statuser-cloud/mcp)
- [Организация Statuser Cloud на GitHub](https://github.com/statuser-cloud)

## Лицензия

MIT — см. [LICENSE](LICENSE).
