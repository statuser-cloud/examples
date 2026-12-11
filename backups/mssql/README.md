# Бэкап MS SQL Server с контролем в Statuser

`backup-mssql.ps1` создаёт резервную копию базы через `sqlcmd -b` (флаг `-b` обязателен, чтобы T-SQL ошибка вернула ненулевой код выхода), проверяет, что файл `.bak` создан и не пустой, удаляет старые бэкапы в изолированном каталоге (`BACKUP_DIR\<server>\<db>-<hash>\`, всегда сохраняя текущую копию даже при `RETENTION_DAYS=0`) и отправляет сигнал Heartbeat в [Statuser](https://statuser.cloud).

При любой ошибке после определения URL heartbeat блок `catch` сразу отправляет `POST https://hb.statuser.cloud/<token>/fail`.

## Переменные окружения

| Переменная | Обязательно | По умолчанию | Назначение |
| --- | --- | --- | --- |
| `MSSQL_DATABASE` | да | — | Имя базы данных |
| `STATUSER_HEARTBEAT_URL` | да* | — | Полный URL сервера Heartbeat (`https://hb.statuser.cloud/<token>`) |
| `STATUSER_HEARTBEAT_TOKEN` | да* | — | Альтернатива `STATUSER_HEARTBEAT_URL`: только токен |
| `MSSQL_SERVER` | нет | `localhost` | Экземпляр SQL Server (`localhost` или `server\instance`) |
| `MSSQL_USER` | нет | — | Пользователь SQL (если не задан — используется Windows Auth `-E`) |
| `MSSQL_PASSWORD` | при `MSSQL_USER` | — | Пароль SQL (передаётся через `SQLCMDPASSWORD`, не в аргументах процесса) |
| `MSSQL_COMPRESSION` | нет | `false` | Передайте `true`, чтобы добавить `WITH COMPRESSION` (не поддерживается в SQL Server Express) |
| `BACKUP_DIR` | нет | `C:\Backups\MSSQL` | Локальный каталог SQL Server для `.bak`-файлов |
| `RETENTION_DAYS` | нет | `14` | Через сколько дней удалять старые `.bak` (`0` — оставить только свежую копию) |

\* Нужно указать либо `STATUSER_HEARTBEAT_URL`, либо `STATUSER_HEARTBEAT_TOKEN`.

> [!IMPORTANT]
> Скрипт предполагает запуск на том же хосте, где работает SQL Server. Настройте закрытые ACL на `BACKUP_DIR`: права записи нужны учётной записи службы SQL Server (`MSSQLSERVER` / `NT Service\MSSQL...`) и учётной записи Планировщика задач, а чтение для остальных локальных пользователей должно быть отключено.
