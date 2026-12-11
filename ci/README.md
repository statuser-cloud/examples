# Шаблоны CI/CD для GitHub Actions и GitLab CI

Готовые файлы пайплайнов для [@statuser/cli](https://github.com/statuser-cloud/cli):

- [github-actions/deploy-with-maintenance.yml](github-actions/deploy-with-maintenance.yml) — открывает ограниченное по времени окно обслуживания (`maintenance-windows start --for 30m`) перед деплоем, сериализует деплои через `concurrency` и закрывает окно после завершения.
- [github-actions/scenarios-deploy.yml](github-actions/scenarios-deploy.yml) — прогоняет все Playwright-сценарии ровно с теми путями, локациями, таймаутами и `env`, которые описаны в `statuser.json`, затем выкатывает их через `statuser scenarios deploy`.
- [gitlab-ci/deploy-pause-resume.yml](gitlab-ci/deploy-pause-resume.yml) — деплой в GitLab CI только для основной ветки (`rules`) с `resource_group` от параллельных запусков и автоистекающим окном обслуживания на 30 минут.

## Почему окно обслуживания надёжнее `servers pause`

- `maintenance-windows start --for 30m` автоматически истекает через 30 минут, даже если раннер пропадёт во время деплоя или job прервётся по таймауту (в отличие от бессрочной паузы `servers pause`, при которой сбой или пропуск `after_script` / `if: always()` оставит проверки на паузе вручную до ручного снятия).
- Проверки и история инцидентов во время окна продолжают работать, глушатся только уведомления.

## Что нужно настроить

1. Создайте API-ключ в [панели Statuser](https://statuser.cloud/my/account/api-keys) и добавьте его в защищённые секреты CI как `STATUSER_API_KEY`.
2. Узнайте ID проекта через `statuser projects list` и подставьте вместо `100000` в `STATUSER_PROJECT` (или в `statuser.json` для сценариев).
3. Подберите `--for` под реальное максимальное время вашего деплоя.
