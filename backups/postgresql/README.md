# Бэкап PostgreSQL с контролем в Statuser

`backup-postgres.sh` делает сжатый SQL-дамп базы через `pg_dump`, проверяет целостность `.sql.gz`, чистит старые копии внутри изолированного каталога конкретного экземпляра и базы (`BACKUP_DIR/<host>_<port>/<db>-<hash>/`) и отправляет сигнал Heartbeat в [Statuser](https://statuser.cloud).

Если возникает ошибка на любом этапе после чтения URL heartbeat (включая отсутствие `PGDATABASE` или нужных утилит), скрипт сразу отправляет `POST https://hb.statuser.cloud/<token>/fail` через `curl --config -` (без передачи токена в `argv`).

## Переменные окружения

| Переменная | Обязательно | По умолчанию | Назначение |
| --- | --- | --- | --- |
| `PGDATABASE` | да | — | Имя базы данных |
| `STATUSER_HEARTBEAT_URL` | да* | — | Полный URL сервера Heartbeat (`https://hb.statuser.cloud/<token>`) |
| `STATUSER_HEARTBEAT_TOKEN` | да* | — | Альтернатива `STATUSER_HEARTBEAT_URL`: только токен |
| `PGHOST` | нет | `localhost` | Хост PostgreSQL или каталог сокета (например `/var/run/postgresql` для peer-аутентификации) |
| `PGPORT` | нет | `5432` | Порт PostgreSQL |
| `PGUSER` | нет | `postgres` | Пользователь PostgreSQL |
| `BACKUP_DIR` | нет | `/var/backups/postgresql` | Корневой каталог для хранения дампов |
| `RETENTION_DAYS` | нет | `14` | Через сколько дней удалять старые `.sql.gz` |

\* Нужно указать либо `STATUSER_HEARTBEAT_URL`, либо `STATUSER_HEARTBEAT_TOKEN`.

## Подготовка и запуск в cron

1. Подготовьте каталог под владельца, от которого запускается бэкап:
   ```bash
   sudo install -d -o postgres -g postgres -m 700 /var/backups/postgresql
   ```
2. Задайте подключение (`PGHOST=/var/run/postgresql` для локальной peer-аутентификации или `~/.pgpass` с `chmod 600` / `PGPASSWORD` для TCP) и сохраните настройки в `/etc/statuser/pg-app.env` (`chown postgres:postgres`, `chmod 600`):
   ```ini
   PGDATABASE=app
   PGHOST=/var/run/postgresql
   BACKUP_DIR=/var/backups/postgresql
   STATUSER_HEARTBEAT_URL=https://hb.statuser.cloud/<token>
   ```
3. Запускайте из cron без указания токена в командной строке:
   ```cron
   # /etc/cron.d/postgres-backup
   15 3 * * * postgres bash -c 'set -a && . /etc/statuser/pg-app.env && set +a && exec /opt/scripts/backup-postgres.sh'
   ```
