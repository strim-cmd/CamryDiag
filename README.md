# CamryDiag — iOS starter

Персональный OBD-II клиент для Toyota Camry 2013 2.0 и Wi-Fi ELM327.

## Состояние
STAGE 5.0 — verified by GitHub Actions run `46607281923` on commit `bcfec90c8734adcb0fa5cfc5ddf33c0c64e417dc`: iOS Simulator build passed and 319 XCTest cases across 23 suites passed. Stage 5.1 read-only readiness audit is complete. Stage 5.2 passed GitHub Actions run `46627073258` after commit `c3b3b9f`. A real Wi-Fi ELM327 smoke test of generic OBD-II has been completed; it does not cover ABS, SRS, TCM, body modules or Toyota Enhanced Diagnostics. Details: `DEVELOPMENT_STATE.md`, `HARDWARE_VALIDATION.md`, `CODE_AUDIT.md` and `CamryDiag/Documentation/DiagnosticLogging.md`.

Stage 3.1 (historical): сохранено разделение на слои, добавлены конфигурация XcodeGen, XCTest target и тесты для OBD-парсера, ELM-фрейминга, use case, Domain-состояний и ограничения очереди команд. Сборка и тесты не запускались в этом окружении: Windows, Xcode недоступен. На момент Stage 3.1 приложение не было готово к установке без Mac с Xcode, подписи и проверки на реальном iPhone/ELM327; текущий аппаратный статус — в `HARDWARE_VALIDATION.md`.

## Сборка и тесты
Источник Xcode-проекта — `project.yml`; готовый `.xcodeproj` не хранится в репозитории.

1. На Mac установите Xcode 16.4 и XcodeGen 2.49.0.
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
- Bundle Identifier и Team ID не хранятся в исходниках и не выдумываются: Bundle ID передаётся через локальный build setting или CI repository variable; Team ID нужен только для device build.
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
- Реализованные PID и ответы ЭБУ прошли smoke-проверку на конкретном автомобиле и
  адаптере; длительная стабильность и не-силовые блоки не проверены. Это
  диагностический инструмент, не замена профессиональной проверке.

## Historical validation status (Stage 3.2, GitHub Actions)
| Check | Status |
|---|---|
| Commit `fa0d643a7d23cba74c001349b58482c4e9caa75e` | Published to `origin/opencode/setup` |
| GitHub Actions run `45872011030` | `success`; job `140089545277` |
| Build application for iOS Simulator | PASS; no compile errors found in uploaded logs |
| Bundle metadata | Confirmed indirectly; final raw `.app/Info.plist` not uploaded |
| Simulator installation | PASS; no `MissingBundleID` or `MissingBundleExecutable` |
| XCTest execution | PASS; `Executed 25 tests, with 0 failures (0 unexpected)` |
| XCTest cases executed | PASS; six required suites confirmed |
| Physical iPhone / Wi-Fi ELM327 / Camry | Not tested as of Stage 3.2 |

Current hardware status is recorded in `HARDWARE_VALIDATION.md`; this and the Stage 3.1 table below remain historical snapshots.

Suite results: `OBDParserFixtureTests` 6/6, `ELMProtocolTests` 3/3, `ELM327ClientQueueTests` 5/5, `ELMEndpointValidatorTests` 3/3, `DiagnosticsUseCaseTests` 6/6, `DomainStateTests` 2/2.

Known warnings: Swift 6 concurrency warnings in `CamryDiagTests/FakeDiagnosticSession.swift`; AppIntents metadata warnings; Node.js 20 deprecation/`DEP0040`/`DEP0169`. XcodeGen is pinned to `2.49.0` in CI and documented for local builds. These are backlog items, not Stage 3.2 failures.

## Validation status (Stage 3.1, historical)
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
| Simulator / iPhone / ELM327 / Camry | Not tested as of Stage 3.1 |

## Следующий этап
Stage 5.0 и Stage 5.2 прошли CI (run `46607281923` и run `46627073258`). Выполнена аппаратная smoke-проверка generic OBD-II на реальном Wi-Fi ELM327; результаты и ограничения — в `HARDWARE_VALIDATION.md`. Следующий шаг — отдельно оценить необходимость проверки длительной стабильности и переподключения; ABS/SRS/TCM/кузовные ECU и Toyota Enhanced Diagnostics не проверялись. Подробный статус: `DEVELOPMENT_STATE.md`.

## License
Original CamryDiag source code is released under the MIT License; see `LICENSE`. Third-party components, if any, remain under their own licenses and are not covered by this grant.
