import WidgetKit
import SwiftUI

private extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

/// Палитра из index.html / ScheduleWidget.kt
enum Theme {
    static let surface = Color(hex: 0x161B25)
    static let text = Color(hex: 0xE9ECF2)
    static let muted = Color(hex: 0x8A93A6)

    static func color(_ accent: Accent) -> Color {
        switch accent {
        case .blue:  return Color(hex: 0x7AA2FF)
        case .amber: return Color(hex: 0xF2B661)
        case .grey:  return Color(hex: 0x8A93A6)
        }
    }
}

/// Обратный отсчёт, который система тикает сама (без перезагрузки таймлайна), как Chronometer на Android.
struct CountdownText: View {
    let from: Date
    let end: Date

    var body: some View {
        let start = min(from, end)
        Text(timerInterval: start...end,
             pauseTime: end,
             countsDown: true,
             showsHours: end.timeIntervalSince(start) >= 3600)
            .monospacedDigit()
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ScheduleWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScheduleEntry

    private var info: ScheduleInfo { entry.info }
    private var accent: Color { Theme.color(info.accent) }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:      inlineView
            case .accessoryRectangular: rectangularView
            case .systemSmall:          homeView(small: true)
            default:                    homeView(small: false)
            }
        }
        .containerBackground(for: .widget) { background }
    }

    // Тёмная карточка с цветной полосой слева (как accent-ImageView в Android-виджете)
    @ViewBuilder
    private var background: some View {
        switch family {
        case .accessoryInline, .accessoryRectangular, .accessoryCircular:
            Color.clear
        default:
            ZStack(alignment: .leading) {
                Theme.surface
                accent.frame(width: 5)
            }
        }
    }

    // MARK: Домашний экран (small / medium)

    private func homeView(small: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(info.status)
                .font(.system(size: small ? 12 : 14, weight: .semibold))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(info.title)
                .font(.system(size: small ? 18 : 24, weight: .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(small ? 2 : 1)
                .minimumScaleFactor(0.7)

            if !info.room.isEmpty {
                Text(info.room)
                    .font(.system(size: small ? 13 : 15))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            if let end = info.countdownEnd {
                CountdownText(from: entry.date, end: end)
                    .font(.system(size: small ? 30 : 40, weight: .heavy))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if !info.next.isEmpty {
                Text(info.next)
                    .font(.system(size: small ? 11 : 13))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(2)
            }
        }
        .padding(.leading, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Экран блокировки

    private var rectangularView: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(info.status)
                .font(.caption2)
                .lineLimit(1)
                .widgetAccentable()
            Text(info.room.isEmpty ? info.title : "\(info.title), \(info.room)")
                .font(.headline)
                .lineLimit(1)
            if let end = info.countdownEnd {
                CountdownText(from: entry.date, end: end)
                    .font(.system(.body, design: .rounded).weight(.semibold))
            } else if !info.next.isEmpty {
                Text(info.next)
                    .font(.caption2)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var inlineView: some View {
        if let end = info.countdownEnd {
            Text("\(info.title) · ")
                + Text(timerInterval: min(entry.date, end)...end, pauseTime: end, countsDown: true, showsHours: false)
        } else {
            Text(info.title)
        }
    }
}
