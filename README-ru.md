# Установка ECC в OpenCode

Этот скрипт устанавливает [ECC (Everything Claude Code)](https://github.com/affaan-m/ECC) в OpenCode и проверяет работу установки с OpenAI-compatible провайдером, например OpenCodex.

[English version / Английская версия README](README.md)

## Что делает скрипт

- Создаёт резервную копию текущей конфигурации OpenCode с отметкой времени.
- Устанавливает npm-пакет `ecc-universal`.
- Применяет полный профиль ECC для OpenCode.
- Устанавливает скомпилированные JavaScript-модули плагина и инструментов, необходимые OpenCode GUI.
- Добавляет `ecc-universal` в глобальную конфигурацию OpenCode, не заменяя список провайдеров и моделей.
- При необходимости назначает модели агентам coder, planner, reviewer и security reviewer.
- Проверяет итоговую конфигурацию OpenCode и импорты ECC-модулей.
- При необходимости выполняет короткий smoke-test OpenCode → провайдер.

## Требования

- Linux или macOS
- Bash
- Node.js и npm
- `jq`
- Установленный и настроенный OpenCode
- Настроенный OpenAI-compatible провайдер для smoke-test

Скрипт ищет OpenCode либо как команду `opencode` в `PATH`, либо по пути `~/.opencode/bin/opencode`.

## Установка

Выполните:

```bash
bash ./install-ecc-opencode.sh
```

Скрипт сохраняет существующий каталог провайдеров и моделей и создаёт новую резервную копию перед каждым запуском.

## Настройка моделей агентов

Передайте model reference, чтобы назначить ECC-агентам конкретные модели:

```bash
bash ./install-ecc-opencode.sh \
  --coder opencodex/nvidia/z-ai-glm-5.2 \
  --planner opencodex/gpt-5.6-sol#high \
  --reviewer opencodex/cursor/grok-4.6#high \
  --security opencodex/cursor/grok-4.6#high
```

| Опция | Агент ECC |
| --- | --- |
| `--coder MODEL` | `build` и модель по умолчанию |
| `--planner MODEL` | `planner`, `architect` и small model |
| `--reviewer MODEL` | `code-reviewer` |
| `--security MODEL` | `security-reviewer` |

Model reference использует формат OpenCode `provider/model#variant`. Вариант необязателен и должен поддерживаться выбранной моделью.

Используйте ID моделей, которые показывает OpenCode:

```bash
opencode models opencodex
```

Если `opencode` не находится в `PATH`, используйте `~/.opencode/bin/opencode models opencodex`.

## Smoke-test

Добавьте `--smoke-test` вместе с `--coder` или `--planner`:

```bash
bash ./install-ecc-opencode.sh \
  --planner opencodex/gpt-5.6-sol#high \
  --smoke-test
```

## После установки

Перезапустите OpenCode GUI и попробуйте:

```text
/plan
/orchestrate
/code-review
/security
```

Команде `/plan` обычно нужны конкретная задача, путь к проекту, желаемое поведение и критерии приёмки.

## Резервные копии и расположение файлов

По умолчанию скрипт использует:

- конфигурацию OpenCode: `~/.config/opencode/opencode.jsonc`;
- домашний каталог ECC/OpenCode: `~/.opencode`;
- резервные копии: `~/backup-opencode-ecc/<timestamp>/`.

Пути можно переопределить переменными окружения:

```bash
OPENCODE_HOME=/custom/path \
OPENCODE_CONFIG=/custom/path/opencode.jsonc \
BACKUP_ROOT=/custom/backups \
bash ./install-ecc-opencode.sh
```

## Устранение проблем

### `opencode: command not found`

Для Fish:

```fish
fish_add_path ~/.opencode/bin
```

Для Bash или Zsh:

```bash
export PATH="$HOME/.opencode/bin:$PATH"
```

### GUI показывает `Unexpected server error`

Посмотрите журнал:

```bash
tail -n 200 ~/.local/share/opencode/log/opencode.log
```

Скрипт устанавливает скомпилированные `.js`-модули ECC, потому что GUI загружает полный реестр инструментов. Отсутствующие модули могут приводить к ошибкам вида:

```text
ERR_MODULE_NOT_FOUND: Cannot find module .../.opencode/tools/run-tests.js
```

Запустите установщик повторно: перед изменениями он создаст новую резервную копию.

## Лицензия

Этот установщик предоставляется «как есть». ECC распространяется по собственной лицензии; подробности доступны в [репозитории ECC](https://github.com/affaan-m/ECC).
