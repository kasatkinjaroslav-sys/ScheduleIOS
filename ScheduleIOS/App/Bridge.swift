import Foundation
import WidgetKit

/// Мост между JS (index.html) и нативной частью.
/// JS: window.webkit.messageHandlers.schedule.postMessage(<JSON-строка>)
/// Swift: сохраняем в App Group и сразу обновляем виджет.
enum Bridge {
    static let handlerName = "schedule"

    private static var pendingReload: DispatchWorkItem?

    /// Скрипт, который выполняется до загрузки страницы:
    /// отдаёт странице последнее сохранённое расписание (источник истины на iOS).
    static func initialScript() -> String {
        let literal: String
        if let stored = SharedStore.load(),
           let data = try? JSONSerialization.data(withJSONObject: [stored]),
           let arr = String(data: data, encoding: .utf8) {
            literal = "(\(arr))[0]"
        } else {
            literal = "null"
        }
        return "window.__nativeInitial = \(literal); window.__iosNative = true;"
    }

    /// Вызывается при каждом изменении данных в приложении.
    static func receive(_ json: String) {
        guard let data = json.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              obj["bells"] is [Any], obj["schedule"] is [String: Any],
              json.utf8.count < 1_000_000 else { return }

        SharedStore.save(json)
        scheduleWidgetReload()
    }

    /// Обновление виджета с коротким объединением вызовов (пока пользователь печатает по букве).
    private static func scheduleWidgetReload() {
        pendingReload?.cancel()
        let work = DispatchWorkItem { WidgetCenter.shared.reloadAllTimelines() }
        pendingReload = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }
}
