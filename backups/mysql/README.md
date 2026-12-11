# Бэкап MySQL / MariaDB с контролем в Statuser

`backup-mysql.sh` создаёт логический дамп через `mysqldump --single-transaction --quick --events --routines --triggers`, сжимает его в `gzip`, проверяет целостность архива, чистит старые копии внутри изолированного каталога (`BACKUP_DIR/<instance>/<db>-<hash>/`) и отправляет сигнал Heartbeat в [Statuser](https://statuser.cloud) через `curl --config -`.

> [!NOTE]
> Флаг `--single-transaction` даёт консистентный снимок для транзакционных движков (`InnoDB`) без глобальной блокировки чтения. Для таблиц `MyISAM` под активной записью или при параллельном `DDL` консистентность на один момент времени не гарантируется — в таких случаях планируйте бэкап вне окна `DDL` или используйте блокировку таблиц.

## Файл учётных данных (`chmod 600`)

Логин и пароль не передаются флагами в командной строке: используйте `~/.my.cnf` или `MYSQL_DEFAULTS_FILE` с правами `chmod 600`:

```ini
[client]
host=localhost
user=backup_user
password=your_strong_password
```

## Переменные окружения

| Переменная | Обязательно | По умолчанию | Назначение |
| --- | --- | --- | --- |
| `MYSQL_DATABASE` | да | — | Имя базы данных |
| `STATUSER_HEARTBEAT_URL` | да* | — | Полный URL сервера Heartbeat (`https://hb.statuser.cloud/<token>`) |
| `STATUSER_HEARTBEAT_TOKEN` | да* | — | Альтернатива `STATUSER_HEARTBEAT_URL`: только токен |
| `MYSQL_INSTANCE` | нет | `default` | Идентификатор инстанса для разделения каталогов при ротации |
| `MYSQL_DEFAULTS_FILE` | нет | — | Путь к опционному файлу (если не задан, используется `~/.my.cnf`) |
| `BACKUP_DIR` | нет | `/var/backups/mysql` | Корневой каталог для хранения дампов |
| `RETENTION_DAYS` | нет | `14` | Через сколько дней удалять старые `.sql.gz` |

\* Нужно указать либо `STATUSER_HEARTBEAT_URL`, либо `STATUSER_HEARTBEAT_TOKEN`.

## Пример запуска в cron

Сохраните переменные в защищённый файл `/etc/statuser/mysql-shop.env` (`chmod 600`), чтобы токен не попадал в `/etc/cron.d` и журнал cron:

```cron
# /etc/cron.d/mysql-backup
30 3 * * * root bash -c 'set -a && . /etc/statuser/mysql-shop.env && set +a && exec /opt/scripts/backup-mysql.sh'
```
