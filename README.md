# CamryDiag — iOS starter

Персональный OBD-II клиент для Toyota Camry 2013 2.0 и Wi-Fi ELM327.

## Состояние
Stage 3.1: сохранено разделение на слои, добавлены конфигурация XcodeGen, XCTest target и тесты для OBD-парсера, ELM-фрейминга, use case, Domain-состояний и ограничения очереди команд. Сборка и тесты не запускались в этом окружении: Windows, Xcode недоступен. Приложение всё ещё не готово к установке без Mac с Xcode, подписи и проверки на реальном iPhone/ELM327.

## Сборка и тесты
Источник Xcode-проекта — `project.yml`; готовый `.xcodeproj` не хранится в репозитории.

1. На Mac установите Xcode 14.3+ и XcodeGen.
2. В корне репозитория выполните `xcodegen generate`.
3. Передайте локальные значения через build settings; в репозитории они не хранятся:
   - `CAMRYDIAG_BUNDLE_IDENTIFIER` — ваш Bundle Identifier;
   - `CAMRYDIAG_DEVELOPMENT_TEAM` — Team ID только для сборки на устройство.
4. Для тестов в симуляторе:
   ```bash
   xcodebuild -project CamryDiag.xcodeproj -scheme CamryDiag \
     -destination 'generic/platform=iOS Simulator' \
     -resultBundlePath TestResults.xcresult \
     CAMRYDIAG_BUNDLE_IDENTIFIER="<your.bundle.id>" \
     test
   ```
5. Для сборки на устройство:
   ```bash
   xcodebuild -project CamryDiag.xcodeproj -scheme CamryDiag \
     -destination 'generic/platform=iOS' \
     CAMRYDIAG_BUNDLE_IDENTIFIER="<your.bundle.id>" \
     CAMRYDIAG_DEVELOPMENT_TEAM="<your-team-id>" \
     CODE_SIGNING_ALLOWED=YES \
     build
   ```
 6. Подключите iPhone к Wi-Fi сети адаптера ELM327 и укажите реальные IP и порт в интерфейсе.
    Предзаполненных адресов и портов нет; уточните значения в инструкции к адаптеру.


## Важно
- Bundle Identifier и Team ID неизвестны и не выдумываются: значения передаются локально через build settings.
- Разрешение локальной сети задано в `CamryDiag/Info.plist`; `NSAllowsLocalNetworking` не ограничивает Network.framework, поэтому адрес дополнительно проверяется как локальный.
- Очередь команд ELM327 ограничена восемью ожидающими командами; это защита реализации, не свойство адаптера или ЭБУ.
- Отправка команд ограничена настроенными OBD-командами и фиксированными AT-командами инициализации; Mode 04 и другие неподдерживаемые команды отклоняются.
- Фикстуры ответов в `OBDParserFixtures.swift` — детерминированные тестовые примеры; подлинность реальных capture-данных адаптера/автомобиля не заявляется.
- Для сборки, подписи и установки приложения на iPhone нужен Mac с Xcode.
- iPhone обычно не поддерживает классический Bluetooth SPP ELM327; выбран Wi-Fi адаптер.
- Адреса и порты ELM327 не стандартизованы. Не предполагайте, что у всех адаптеров одинаковые IP/порт.
- Стандартные OBD-II PID не гарантируют доступ к ABS, SRS, АКПП и другим блокам.
- Удаление DTC может сбросить readiness-мониторы и freeze-frame. Не удаляйте ошибки,
  пока не сохранены диагностические данные.
- Не используйте приложение во время движения. Подключение и наблюдение выполняйте
  безопасно, предпочтительно на стоянке.
- Реализованные PID, частоты опроса и ответы ЭБУ нужно проверить на конкретном автомобиле
  и адаптере. Это диагностический инструмент, не замена профессиональной проверке.

## Validation status (Stage 3.1)
| Check | Status |
|---|---|
| `project.yml` and Info.plist written | Passed |
| `project.yml` YAML parse | Passed via Python `yaml.safe_load` |
| `Info.plist` XML parse | Passed via Python `plistlib.loads` |
| `git diff --check` | Passed; LF/CRLF warnings only for `CamryDiagApp.swift` and `README.md` |
| XCTest sources written | Passed |
| `xcodegen generate` | Not run — XcodeGen unavailable here |
| Swift build | Not run — Swift/Xcode unavailable here |
| XCTest execution | Not run — Xcode unavailable here |
| Simulator / iPhone / ELM327 / Camry | Not tested |

## Следующий этап
На Mac запустить `xcodegen generate` и `xcodebuild test`, исправить найденные ошибки,
затем провести независимое ревью Stage 3.1. Только после прохождения gate можно обсуждать Stage 4.
Проверка реального ELM327 (IP/порт, ответы ATI и ATDP) и сверка PID с автомобилем остаётся отдельным hardware-этапом.

Исходный код в текущем состоянии — непроверенный прототип. См. PROJECT_CONTEXT.md и AGENTS.md.
