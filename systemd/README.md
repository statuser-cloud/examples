# Таймер systemd с резервным оповещением OnFailure

Комбинация `backup.service` + `backup.timer` + `statuser-fail@.service` + `statuser-fail.sh` закрывает случай, когда процесс бэкапа был убит по таймауту, OOM-киллеру или `SIGKILL` и не успел выполнить свой trap перед выходом.

## Настройка

1. Подготовьте каталог для дампов от имени пользователя `postgres` (обычно `/var/backups` принадлежит `root`, поэтому служба не сможет создать каталог сама):
   ```bash
   sudo install -d -o postgres -g postgres -m 700 /var/backups/postgresql
   ```
2. Настройте подключение PostgreSQL для пользователя `postgres`:
   - для локального сокета укажите `PGHOST=/var/run/postgresql` (peer-аутентификация),
   - или настройте `/var/lib/postgresql/.pgpass` (`chmod 600`) для TCP-подключения к `localhost`.
3. Создайте файл `/etc/statuser/backup.env` (`chown root:root /etc/statuser/backup.env && chmod 600 /etc/statuser/backup.env` — systemd читает `EnvironmentFile` от `root` до перехода на `User=postgres`):
   ```ini
   PGDATABASE=app
   PGHOST=/var/run/postgresql
   BACKUP_DIR=/var/backups/postgresql
   STATUSER_HEARTBEAT_URL=https://hb.statuser.cloud/<token>
   ```
4. Скопируйте скрипт бэкапа и обработчик отказа в `/opt/scripts/`, а юниты в `/etc/systemd/system/`:
   ```bash
   sudo install -m 755 backups/postgresql/backup-postgres.sh /opt/scripts/backup-postgres.sh
   sudo install -m 755 systemd/statuser-fail.sh /opt/scripts/statuser-fail.sh
   sudo cp systemd/backup.service systemd/backup.timer systemd/statuser-fail@.service /etc/systemd/system/
   ```
5. Включите таймер:
   ```bash
   sudo systemctl daemon-reload
   sudo systemctl enable --now backup.timer
   sudo systemctl list-timers backup.timer
   ```
