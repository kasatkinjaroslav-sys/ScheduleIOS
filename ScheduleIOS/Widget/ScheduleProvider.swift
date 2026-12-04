import WidgetKit
import SwiftUI

struct ScheduleEntry: TimelineEntry {
    let date: Date
    let info: ScheduleInfo
}

struct ScheduleProvider: TimelineProvider {

    private func sample(at date: Date) -> ScheduleEntry {
        ScheduleEntry(date: date, info: ScheduleInfo(
            accent: .blue,
            status: "3-й урок · до 11:05",
            title: "Математика",
            room: "каб. 41",
            next: "Потом: Русский язык, каб. 12",
            countdownEnd: date.addingTimeInterval(25 * 60),
            changeAt: date.addingTimeInterval(25 * 60)))
    }

    func placeholder(in context: Context) -> ScheduleEntry {
        sample(at: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        let now = Date()
        let info = ScheduleEngine.compute(ScheduleEngine.loadData(), at: now)
        if context.isPreview && info.isPlaceholder {
            completion(sample(at: now))
        } else {
            completion(ScheduleEntry(date: now, info: info))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        let items = ScheduleEngine.timeline(from: Date())
        let entries = items.map { ScheduleEntry(date: $0.date, info: $0.info) }

        let policy: TimelineReloadPolicy
        if let last = items.last, last.info.isPlaceholder {
            policy = .after(last.info.changeAt)   // нет данных — проверим снова через 30 минут
        } else {
            policy = .atEnd
        }
        completion(Timeline(entries: entries, policy: policy))
    }
}
