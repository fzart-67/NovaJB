# NovaJB — каркас приложения-хаба для rootless-джейлбрейка (iPhone X, iOS 16.7.x)

SwiftUI (iOS 16+), MVVM, весь системный слой за `JailbreakEngineProtocol`.
**Эксплойтов в проекте нет.** Активацию джейлбрейка должен выполнять внешний движок (например, открытый Dopamine, MIT); `RootlessEngine` управляет уже работающей средой `/var/jb`.

> ⚠️ Код написан без доступа к Xcode и **не компилировался** и не запускался. Ожидайте мелких правок при первой сборке. Функции, помеченные «проверить на устройстве», зависят от состава вашего bootstrap.

## Структура

```
NovaJB/
├─ project.yml                      XcodeGen-спецификация (xcodegen generate)
└─ NovaJB/
   ├─ App/NovaJBApp.swift           Точка входа, TabView, экран блокировки Face ID
   ├─ AppState.swift                Состояние, настройки (UserDefaults), единая обёртка perform()
   ├─ Domain/
   │  ├─ Models.swift               EngineState, LaunchMode, Tweak, пресеты, TweakConfig, ошибки
   │  └─ JailbreakEngineProtocol.swift   Граница UI ↔ система
   ├─ Engine/
   │  ├─ MockJailbreakEngine.swift  Имитация всех состояний (симулятор, превью, тесты)
   │  └─ RootlessEngine.swift       Реальные операции в /var/jb (activate → unsupported)
   ├─ System/
   │  ├─ ProcessRunner.swift        posix_spawn без shell, опционально от root (persona)
   │  ├─ Paths.swift                Все rootless-пути
   │  ├─ Telemetry.swift            RAM, аптайм, батарея, термосостояние, инфо об устройстве
   │  └─ Haptics.swift              Haptics + Face ID
   ├─ Views/                        Dashboard, TweakManager, Diagnostics, Settings, Theme
   └─ Resources/                    ru/en Localizable.strings, entitlements.plist
```

## Как это связано

```
SwiftUI Views ──► AppState (@MainActor) ──► JailbreakEngineProtocol
                                              ├─ MockJailbreakEngine   (симулятор / флаг MOCK)
                                              ├─ RootlessEngine ──► ProcessRunner (posix_spawn) + FileManager (/var/jb)
                                              └─ ВАШ DopamineEngine    (подключить в AppState.makeDefaultEngine())
```

## Сборка

1. `brew install xcodegen && cd NovaJB && xcodegen generate`, откройте `NovaJB.xcodeproj`.
2. **Симулятор**: запускается на Mock-движке, все экраны работают (в Настройках есть кнопка имитации ошибки).
3. **Устройство через TrollStore**:
   - Archive с отключённой подписью, затем `ldid -Sentitlements.plist NovaJB.app/NovaJB`, упаковка в `.ipa`, установка через TrollStore.
   - Для UI без реальной среды добавьте `SWIFT_ACTIVE_COMPILATION_CONDITIONS = MOCK` (строка в `project.yml`).
4. Entitlements (`Resources/entitlements.plist`): `platform-application`, `no-sandbox`, `no-container`, `persona-mgmt` (запуск утилит от root). Для App Store/обычной подписи они недействительны.

## Что реально работает, а что нет

| Функция | Mock | RootlessEngine |
|---|---|---|
| Активация / выключение | имитация | `unsupported` — нужен внешний движок |
| Респринг (`sbreload`), Userspace Reboot (`launchctl reboot userspace`) | имитация | реализовано, проверить на устройстве |
| Список и тумблеры твиков (переименование `.dylib` ↔ `.dylib.disabled`) | да | реализовано |
| Профили, экспорт/импорт JSON | да | да |
| SSH вкл/выкл + автотаймер | да | `launchctl load/unload` (проверить label plist); таймер срабатывает, только пока приложение в памяти |
| Крэш-логи `.ips` с поиском виновного `.dylib` | пример | реализовано (regex по `/DynamicLibraries/…`) |
| Системный лог | пример | через `log show`, если утилита есть |
| Смена пароля root/mobile | проверка | `pw usermod -h 0` — проверить наличие `pw` в bootstrap |
| Очистка кэша | имитация | только `apt-get clean` |
| Скорость анимаций, Hide Jailbreak | имитация | `unsupported` — нужен компаньон-твик / поддержка движка |
| RAM, аптайм, заряд, термосостояние, модель | реальные | реальные |

Не реализовано в MVP: реальная ёмкость/циклы батареи (нужен IOKit), температура SoC в градусах.

## Roadmap

В вашем промпте поле «любимые идеи» осталось незаполненным, поэтому выбраны такие (замените по вкусу):
**№33** безопасный тест твика с таймером · **№80** снапшоты конфигурации · **№79** Panic Clean · **№94** Siri Shortcuts · **№93** виджеты · **№50** телеметрия батареи через IOKit · **№99** отчёт в ZIP · **№101** onboarding.

Дальше от MVP: (1) подключить реальный движок за протоколом; (2) проверить пути и утилиты на устройстве; (3) юнит-тесты на Mock (`activate` → `.jailbroken`/`.safeMode`/`.error`, импорт/экспорт конфигурации); (4) собрать `.ipa`, подписать ldid, установить через TrollStore; (5) пункты Roadmap.


## Что добавлено в NovaJB v2

1. **Исправлен баг прав доступа в `RootlessEngine.setTweak`** — переименование `.dylib` ↔ `.dylib.disabled` теперь выполняется через `ProcessRunner` (`/var/jb/bin/mv` от имени root), а не через `FileManager.default.moveItem` от процесса `mobile`.
2. **Вкладка «Остров» (`IslandAndHubView`)**:
   - Интерактивное превью **Dynamic Island для iPhone X** с обтеканием штатной чёлки, выбором стороны иконки таймера (слева/справа) и защитой статус-бара (время, сеть, Wi-Fi и батарея остаются видимыми).
   - **20 встроенных твиков** с группировкой, поиском и мгновенной синхронизацией в общий plist `/var/jb/var/mobile/Library/Preferences/com.example.novajb.tweaks.plist` + Darwin-уведомлением `com.example.novajb.prefs.changed`.
3. **Компаньон-твик `CompanionTweak/` (Theos rootless)**:
   - Готовый каркас `Tweak.xm` + `Makefile` + `control` для сборки `.deb` (`make package THEOS_PACKAGE_SCHEME=rootless`) с окном `NovaIslandWindow` поверх SpringBoard и базовыми хуками.
