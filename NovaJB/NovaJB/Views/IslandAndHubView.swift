import SwiftUI

struct IslandAndHubView: View {
    @EnvironmentObject private var app: AppState
    @State private var searchText = ""

    private var filteredGroups: [(BuiltInTweakGroup, [BuiltInTweakItem])] {
        BuiltInTweakGroup.allCases.compactMap { group in
            let items = app.builtInTweaks.filter { item in
                item.group == group && (
                    searchText.isEmpty ||
                    item.title.localizedCaseInsensitiveContains(searchText) ||
                    item.subtitle.localizedCaseInsensitiveContains(searchText)
                )
            }
            return items.isEmpty ? nil : (group, items)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    IPhoneXIslandPreview(config: app.islandConfig, accent: app.accent)
                        .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                        .listRowBackground(Color.clear)
                } header: {
                    Text("island.preview.header")
                } footer: {
                    Text("island.preview.footer")
                }

                Section("island.settings.header") {
                    Toggle("island.enable", isOn: $app.islandConfig.enabled)
                        .tint(app.accent)

                    Picker("island.timerSide", selection: $app.islandConfig.timerSide) {
                        ForEach(IslandTimerSide.allCases) { side in
                            Text(side.title).tag(side)
                        }
                    }

                    Toggle("island.wrapNotch", isOn: $app.islandConfig.wrapAroundNotch)
                        .tint(app.accent)

                    Toggle("island.preserveStatusBar", isOn: $app.islandConfig.preserveStatusBar)
                        .tint(app.accent)

                    Toggle("island.glow", isOn: $app.islandConfig.showGlowBorder)
                        .tint(app.accent)

                    Stepper(value: $app.islandConfig.defaultTimerSeconds, in: 30...3600, step: 30) {
                        HStack {
                            Text("island.timerDuration")
                            Spacer()
                            Text(formatTimer(app.islandConfig.defaultTimerSeconds))
                                .font(.system(.subheadline, design: .monospaced))
                                .foregroundStyle(app.accent)
                        }
                    }
                }

                ForEach(filteredGroups, id: \.0) { group, items in
                    Section {
                        ForEach(items) { item in
                            BuiltInTweakRow(item: item)
                        }
                    } header: {
                        Text(group.rawValue)
                    }
                }
            }
            .novaList()
            .searchable(text: $searchText, prompt: Text("island.searchTweaks"))
            .navigationTitle(Text("island.title"))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Haptics.tap()
                        Task { await app.respring() }
                    } label: {
                        Label("quick.respring", systemImage: "arrow.clockwise")
                    }
                    .disabled(!app.engineState.isActive || app.isBusy)
                }
            }
        }
    }

    private func formatTimer(_ sec: Int) -> String {
        String(format: "%02d:%02d", sec / 60, sec % 60)
    }
}

// MARK: - Интерактивное превью Dynamic Island на iPhone X

private struct IPhoneXIslandPreview: View {
    let config: DynamicIslandConfig
    let accent: Color

    @State private var expanded = false
    @State private var timerRunning = true
    @State private var remaining: Int = 300
    private let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .top) {
                // Имитация верхней части экрана iPhone X
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.08, green: 0.12, blue: 0.22), Color(red: 0.03, green: 0.04, blue: 0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 2)
                    )
                    .frame(height: expanded ? 196 : 112)

                // Статус-бар iPhone X: время слева, сеть + Wi-Fi + батарея справа (ВСЕГДА ВИДНЫ)
                HStack {
                    Text("09:41")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    HStack(spacing: 5) {
                        Image(systemName: "cellularbars")
                        Image(systemName: "wifi")
                        Image(systemName: "battery.100")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .opacity(config.preserveStatusBar ? 1 : (expanded ? 0.15 : 1))

                // Стоковая чёлка iPhone X + обтекающий Dynamic Island
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        // Расширенный остров, плавно обтекающий чёлку сверху и вниз
                        if config.enabled {
                            islandBody
                                .onTapGesture {
                                    if config.hapticFeedback { Haptics.tap() }
                                    withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                                        expanded.toggle()
                                    }
                                }
                        }

                        // Физическая чёлка iPhone X (датчики Face ID и динамик)
                        NotchShape()
                            .fill(Color.black)
                            .frame(width: 154, height: 26)
                            .overlay(
                                Capsule()
                                    .fill(Color.white.opacity(0.16))
                                    .frame(width: 44, height: 4)
                                    .padding(.top, 6),
                                alignment: .top
                            )
                            .allowsHitTesting(false)
                    }
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.78), value: expanded)
            .animation(.easeInOut(duration: 0.2), value: config)

            Text(expanded ? "Нажмите на остров, чтобы свернуть вокруг чёлки" : "Нажмите на иконку таймера, чтобы раскрыть остров")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear { remaining = config.defaultTimerSeconds }
        .onChange(of: config.defaultTimerSeconds) { newVal in remaining = newVal }
        .onReceive(clock) { _ in
            guard timerRunning, config.enabled else { return }
            if remaining > 0 { remaining -= 1 } else { remaining = config.defaultTimerSeconds }
        }
    }

    @ViewBuilder
    private var islandBody: some View {
        if expanded {
            // Раскрытое состояние: обтекает стоковую чёлку вниз, оставляя статус-бар сверху нетронутым
            VStack(spacing: 12) {
                Spacer().frame(height: 24) // место под физическую чёлку
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(accent.opacity(0.18))
                            .frame(width: 38, height: 38)
                        Image(systemName: "timer")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Таймер")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(.system(size: 24, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    Button {
                        if config.hapticFeedback { Haptics.tap() }
                        timerRunning.toggle()
                    } label: {
                        Image(systemName: timerRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 36, height: 36)
                            .background(accent, in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        if config.hapticFeedback { Haptics.tap() }
                        remaining += 60
                    } label: {
                        Text("+1м")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.15), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
            }
            .frame(width: config.wrapAroundNotch ? 286 : 260)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(config.showGlowBorder ? accent.opacity(0.65) : Color.white.opacity(0.12), lineWidth: 1.2)
            )
            .padding(.top, config.preserveStatusBar ? 34 : 4)
            .shadow(color: config.showGlowBorder ? accent.opacity(0.35) : .clear, radius: 12, y: 4)
        } else {
            // Свёрнутое состояние: компактная капсула, обтекающая нижний край чёлки + иконка таймера слева или справа
            HStack(spacing: 8) {
                if config.timerSide == .left {
                    timerMiniBadge
                    Spacer(minLength: 4)
                    Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(accent)
                } else {
                    Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(accent)
                    Spacer(minLength: 4)
                    timerMiniBadge
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 26)
            .padding(.bottom, 6)
            .frame(width: 174)
            .background(Color.black, in: UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 18,
                bottomTrailingRadius: 18,
                topTrailingRadius: 0
            ))
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 18,
                    bottomTrailingRadius: 18,
                    topTrailingRadius: 0
                )
                .strokeBorder(config.showGlowBorder ? accent.opacity(0.55) : Color.white.opacity(0.14), lineWidth: 1)
            )
        }
    }

    private var timerMiniBadge: some View {
        Image(systemName: "timer")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(accent)
    }
}

/// Контур штатной чёлки iPhone X.
private struct NotchShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r: CGFloat = 14
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY),
                       control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r),
                       control: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct BuiltInTweakRow: View {
    @EnvironmentObject private var app: AppState
    let item: BuiltInTweakItem

    var body: some View {
        Toggle(isOn: Binding(
            get: { item.enabled },
            set: { newValue in
                Haptics.tap()
                app.setBuiltInTweak(id: item.id, enabled: newValue)
            }
        )) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 16))
                    .foregroundStyle(item.enabled ? app.accent : .secondary)
                    .frame(width: 24, height: 24)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.title).font(.subheadline.weight(.medium))
                        if item.requiresRespring {
                            Text("Respring")
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.orange.opacity(0.18), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                    }
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .tint(app.accent)
    }
}
