# Обёртка для cron-задач

`heartbeat-wrapper.sh` запускает любую команду и после её завершения отправляет сигнал в [Statuser](https://statuser.cloud) через `curl --config -` (`stdin`), не раскрывая токен в аргументах процесса:
- при коде возврата `0` — `POST https://hb.statuser.cloud/<token>`;
- при ненулевом коде возврата — `POST https://hb.statuser.cloud/<token>/fail`.

Итоговый код возврата скрипта совпадает с кодом самой команды: сетевая ошибка при отправке пинга запишет предупреждение в `stderr`, но не изменит результат выполненной задачи.

## Использование

Храните `STATUSER_HEARTBEAT_URL` или `STATUSER_HEARTBEAT_TOKEN` в файле окружения с правами `chmod 600` (например `/etc/statuser/sync.env`), а не прямо в строке `crontab`:

```cron
# /etc/cron.d/statuser-sync
0 4 * * * root bash -c 'set -a && . /etc/statuser/sync.env && set +a && exec /opt/scripts/heartbeat-wrapper.sh -- /opt/scripts/sync.sh'
```

> [!TIP]
> Если на сервере уже установлен `@statuser/cli`, обёртка не нужна — используйте встроенную команду:
> `0 4 * * * root bash -c 'set -a && . /etc/statuser/sync.env && set +a && exec /usr/local/bin/statuser run -- /opt/scripts/sync.sh'`
