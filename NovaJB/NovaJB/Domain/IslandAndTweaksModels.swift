import Foundation

// MARK: - Настройки Dynamic Island для iPhone X

enum IslandTimerSide: String, CaseIterable, Identifiable, Codable, Sendable {
    case left
    case right

    var id: String { rawValue }

    var title: String {
        switch self {
        case .left:  return "Слева от чёлки"
        case .right: return "Справа от чёлки"
        }
    }
}

struct DynamicIslandConfig: Codable, Equatable, Sendable {
    var enabled: Bool = true
    var timerSide: IslandTimerSide = .right
    /// Обтекает контур штатной чёлки iPhone X и раскрывается вниз.
    var wrapAroundNotch: Bool = true
    /// Не перекрывает статус-бар (время слева, сеть/Wi-Fi/батарея справа всегда видны).
    var preserveStatusBar: Bool = true
    /// Длительность быстрого таймера по умолчанию (сек).
    var defaultTimerSeconds: Int = 300
    var showGlowBorder: Bool = true
    var hapticFeedback: Bool = true
}

// MARK: - 20 встроенных твиков NovaJBCompanion

enum BuiltInTweakGroup: String, CaseIterable, Identifiable, Codable, Sendable {
    case statusBar = "Статус-бар и чёлка"
    case homeAndLock = "Экран и иконки"
    case oledAndBattery = "OLED и батарея"
    case gesturesAndMedia = "Жесты, звук и видео"
    case systemAndControl = "Система и Пункт управления"

    var id: String { rawValue }
}

struct BuiltInTweakItem: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let group: BuiltInTweakGroup
    let requiresRespring: Bool
    var enabled: Bool

    static let defaultCatalog: [BuiltInTweakItem] = [
        // 1–4: Статус-бар и чёлка
        BuiltInTweakItem(
            id: "statusBarSeconds",
            title: "Секунды в часах",
            subtitle: "Показывает ЧЧ:ММ:СС в левом углу статус-бара без смещения чёлки",
            icon: "clock.badge.checkmark",
            group: .statusBar,
            requiresRespring: false,
            enabled: false
        ),
        BuiltInTweakItem(
            id: "statusBarNetSpeed",
            title: "Скорость сети под часами",
            subtitle: "Компактный индикатор КБ/с и МБ/с прямо под временем",
            icon: "speedometer",
            group: .statusBar,
            requiresRespring: false,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "batteryPercentInside",
            title: "Процент внутри батареи",
            subtitle: "Чёткий процент заряда прямо внутри иконки аккумулятора",
            icon: "battery.75",
            group: .statusBar,
            requiresRespring: false,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "hideBreadcrumbs",
            title: "Убрать стрелку «Назад» в углу",
            subtitle: "Освобождает левую часть статус-бара, чтобы время никогда не пряталось",
            icon: "arrow.uturn.backward.circle",
            group: .statusBar,
            requiresRespring: false,
            enabled: true
        ),

        // 5–9: Экран и иконки
        BuiltInTweakItem(
            id: "hideHomeBar",
            title: "Скрыть Home Bar",
            subtitle: "Убирает нижнюю полоску «Домой» в приложениях и играх на iPhone X",
            icon: "rectangle.bottomthird.inset.filled",
            group: .homeAndLock,
            requiresRespring: true,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "fiveColumnGrid",
            title: "Сетка иконок 5×6",
            subtitle: "Вмещает 5 иконок в ряд на экране iPhone X вместо 4",
            icon: "square.grid.3x3",
            group: .homeAndLock,
            requiresRespring: true,
            enabled: false
        ),
        BuiltInTweakItem(
            id: "hideIconLabels",
            title: "Скрыть подписи иконок",
            subtitle: "Минималистичный рабочий стол без текста под иконками и точек страниц",
            icon: "textformat.abc.dottedunderline",
            group: .homeAndLock,
            requiresRespring: true,
            enabled: false
        ),
        BuiltInTweakItem(
            id: "transparentDock",
            title: "Прозрачный док",
            subtitle: "Убирает размытую подложку дока на рабочем столе",
            icon: "dock.rectangle",
            group: .homeAndLock,
            requiresRespring: true,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "hideLockQuickActions",
            title: "Чистый экран блокировки",
            subtitle: "Скрывает кнопки фонарика и камеры внизу экрана блокировки",
            icon: "lock.slash",
            group: .homeAndLock,
            requiresRespring: true,
            enabled: false
        ),

        // 10–13: OLED и батарея
        BuiltInTweakItem(
            id: "oledAlwaysOn",
            title: "Always-On Display (OLED)",
            subtitle: "Экономичные часы и иконки уведомлений на чёрном экране со сдвигом пикселей",
            icon: "moon.stars.fill",
            group: .oledAndBattery,
            requiresRespring: true,
            enabled: false
        ),
        BuiltInTweakItem(
            id: "oledDarkKeyboard",
            title: "True Black OLED-клавиатура",
            subtitle: "Делает фон системной клавиатуры полностью чёрным (#000000)",
            icon: "keyboard",
            group: .oledAndBattery,
            requiresRespring: false,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "chargeLimitAlert",
            title: "Умный лимит зарядки 80%",
            subtitle: "Показывает уведомление на острове и снижает износ батареи iPhone X",
            icon: "bolt.shield.fill",
            group: .oledAndBattery,
            requiresRespring: false,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "lowPowerNoDim",
            title: "Режим энергосбережения без автоблокировки 30с",
            subtitle: "Оставляет ваш таймер экрана даже при жёлтой батарее",
            icon: "sun.max.trianglebadge.exclamationmark",
            group: .oledAndBattery,
            requiresRespring: false,
            enabled: false
        ),

        // 14–17: Жесты, звук и видео
        BuiltInTweakItem(
            id: "forcePiP",
            title: "Принудительный PiP (Картинка в картинке)",
            subtitle: "Разрешает сворачивать видео в плавающее окно в любом плеере",
            icon: "pip.enter",
            group: .gesturesAndMedia,
            requiresRespring: false,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "volumeSteps32",
            title: "Плавная громкость (32 шага)",
            subtitle: "Удваивает точность регулировки громкости кнопками",
            icon: "speaker.wave.3.fill",
            group: .gesturesAndMedia,
            requiresRespring: true,
            enabled: false
        ),
        BuiltInTweakItem(
            id: "volHoldSkip",
            title: "Переключение треков кнопками громкости",
            subtitle: "Долгое удержание «+» или «−» переключает песню при выключенном экране",
            icon: "forward.end.fill",
            group: .gesturesAndMedia,
            requiresRespring: true,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "screenshotNoFlash",
            title: "Тихий скриншот без вспышки",
            subtitle: "Убирает белую вспышку экрана и звук затвора при снимке",
            icon: "camera.viewfinder",
            group: .gesturesAndMedia,
            requiresRespring: false,
            enabled: true
        ),

        // 18–20: Система и Пункт управления
        BuiltInTweakItem(
            id: "fastAnimations",
            title: "Турбо-анимации iOS",
            subtitle: "Ускоряет открытие приложений, папок и переключение задач",
            icon: "hare.fill",
            group: .systemAndControl,
            requiresRespring: false,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "ccPowerModules",
            title: "Кнопки Respring и Safe Mode в ПУ",
            subtitle: "Добавляет быстрые тумблеры джейлбрейка в Пункт управления",
            icon: "switch.2",
            group: .systemAndControl,
            requiresRespring: true,
            enabled: true
        ),
        BuiltInTweakItem(
            id: "disableOTABadge",
            title: "Блок бейджа обновлений iOS",
            subtitle: "Убирает красный кружок и напоминания об обновлении в Настройках",
            icon: "app.badge.checkmark",
            group: .systemAndControl,
            requiresRespring: true,
            enabled: true
        ),
    ]
}
