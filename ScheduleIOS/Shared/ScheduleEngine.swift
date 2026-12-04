import Foundation

/// Логика виджета — прямой перенос ScheduleWidget.kt (compute / nextText / alarm-моменты).

enum Accent { case blue, amber, grey }

struct ScheduleInfo {
    let accent: Accent
    let status: String
    let title: String
    let room: String
    let next: String
    /// Момент, до которого идёт обратный отсчёт. nil — таймер не показываем.
    let countdownEnd: Date?
    /// Момент, когда состояние виджета изменится.
    let changeAt: Date
    /// true — нет данных или расписание пусто (нужен повторный опрос).
    var isPlaceholder: Bool = false
}

struct Bell { let start: String; let end: String }
struct Lesson { let subject: String; let room: String }
struct ScheduleData {
    let bells: [Bell]
    let lessons: [Int: [Lesson]]   // 1...5 (пн–пт)
}

struct TimelineItem {
    let date: Date
    let info: ScheduleInfo
}

enum ScheduleEngine {
    private static let forDay = ["", "В понедельник", "Во вторник", "В среду", "В четверг", "В пятницу"]

    // MARK: Разбор JSON ({bells: [[a,b]...], schedule: {"1": [[subject, room]...] ...}})

    static func isTime(_ t: String) -> Bool {
        let p = t.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2, (1...2).contains(p[0].count), p[1].count == 2 else { return false }
        return p.allSatisfy { part in part.allSatisfy { $0.isASCII && $0.isNumber } }
    }

    static func seconds(_ t: String) -> Int {
        let p = t.split(separator: ":")
        guard p.count >= 2, let h = Int(p[0]), let m = Int(p[1]) else { return 0 }
        return h * 3600 + m * 60
    }

    private static func str(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        return ""
    }

    private static func cleanTime(_ v: Any?) -> String {
        let s = str(v)
        return isTime(s) ? s : "00:00"
    }

    static func parse(_ json: String) -> ScheduleData? {
        guard let raw = json.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] else { return nil }

        var bells: [Bell] = []
        if let arr = root["bells"] as? [Any] {
            for item in arr {
                if let p = item as? [Any], p.count == 2 {
                    bells.append(Bell(start: cleanTime(p[0]), end: cleanTime(p[1])))
                }
            }
        }

        var lessons: [Int: [Lesson]] = [:]
        let sched = root["schedule"] as? [String: Any] ?? [:]
        for day in 1...5 {
            let arr = sched[String(day)] as? [Any] ?? []
            lessons[day] = arr.map { item in
                let p = item as? [Any] ?? []
                return Lesson(subject: str(p.first), room: p.count > 1 ? str(p[1]) : "")
            }
        }
        return ScheduleData(bells: bells, lessons: lessons)
    }

    static func loadData() -> ScheduleData? {
        guard let json = SharedStore.load() else { return nil }
        return parse(json)
    }

    // MARK: Форматирование

    private static func fmtRoom(_ r: String) -> String {
        r.range(of: "^\\d+[A-Za-zА-Яа-я]?$", options: .regularExpression) != nil ? "каб. \(r)" : r
    }

    private static func tail(_ r: String) -> String { r.isEmpty ? "" : ", \(r)" }

    // MARK: Состояние на момент времени

    static func compute(_ data: ScheduleData?, at now: Date, calendar: Calendar = .current) -> ScheduleInfo {
        let retry = now.addingTimeInterval(30 * 60)

        guard let data else {
            return ScheduleInfo(accent: .grey, status: "Нет данных", title: "Открой приложение", room: "",
                                next: "Запусти «Расписание» один раз, и виджет заполнится",
                                countdownEnd: nil, changeAt: retry, isPlaceholder: true)
        }

        let slots = data.bells.map { (s: seconds($0.start), e: seconds($0.end), a: $0.start, b: $0.end) }
        func lessons(_ d: Int) -> [Lesson] { data.lessons[d] ?? [] }
        func subj(_ d: Int, _ i: Int) -> String {
            let s = lessons(d)[i].subject.trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? "Урок \(i + 1)" : s
        }
        func room(_ d: Int, _ i: Int) -> String {
            fmtRoom(lessons(d)[i].room.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        let total = (1...5).reduce(0) { $0 + lessons($1).count }
        if slots.isEmpty || total == 0 {
            return ScheduleInfo(accent: .grey, status: "Расписание пусто", title: "Добавь свои уроки", room: "",
                                next: "Открой приложение и нажми «Настроить»",
                                countdownEnd: nil, changeAt: retry, isPlaceholder: true)
        }

        // Завтра, 00:01
        let nextDayStart = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
            ?? now.addingTimeInterval(86400)
        let tomorrow = nextDayStart.addingTimeInterval(60)

        func nextText(_ from: Int) -> String {
            var d = from
            for k in 1...5 {
                d = (1...4).contains(d) ? d + 1 : 1
                if !lessons(d).isEmpty {
                    let lab = (k == 1 && (1...4).contains(from)) ? "Завтра" : forDay[d]
                    return "\(lab): \(subj(d, 0)) в \(slots[0].a)\(tail(room(d, 0)))"
                }
            }
            return ""
        }

        let weekday = calendar.component(.weekday, from: now)   // вс=1, пн=2 ... сб=7
        let day = (2...6).contains(weekday) ? weekday - 1 : 0
        let comps = calendar.dateComponents([.hour, .minute, .second], from: now)
        let nowSec = (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60 + (comps.second ?? 0)

        func moment(_ sec: Int) -> Date {
            calendar.date(bySettingHour: sec / 3600, minute: (sec % 3600) / 60, second: 0, of: now)
                ?? now.addingTimeInterval(Double(sec - nowSec))
        }

        let n = day == 0 ? 0 : min(lessons(day).count, slots.count)
        if n == 0 {
            return ScheduleInfo(accent: .grey,
                                status: day == 0 ? "Выходной" : "Сегодня уроков нет",
                                title: day == 0 ? "Уроков нет" : "Свободный день",
                                room: "", next: nextText(day), countdownEnd: nil, changeAt: tomorrow)
        }

        for i in 0..<n {
            let sl = slots[i]
            if nowSec >= sl.s && nowSec < sl.e {
                let end = moment(sl.e)
                let next = i + 1 < n ? "Потом: \(subj(day, i + 1))\(tail(room(day, i + 1)))" : "Последний урок на сегодня"
                return ScheduleInfo(accent: .blue, status: "\(i + 1)-й урок · до \(sl.b)",
                                    title: subj(day, i), room: room(day, i), next: next,
                                    countdownEnd: end, changeAt: end)
            }
            if nowSec < sl.s {
                let start = moment(sl.s)
                if i == 0 {
                    return ScheduleInfo(accent: .grey, status: "До начала уроков",
                                        title: subj(day, 0), room: room(day, 0),
                                        next: "Первый урок в \(sl.a)",
                                        countdownEnd: start, changeAt: start)
                } else {
                    return ScheduleInfo(accent: .amber, status: "Перемена · до звонка",
                                        title: subj(day, i), room: room(day, i),
                                        next: "\(i + 1)-й урок начнётся в \(sl.a)",
                                        countdownEnd: start, changeAt: start)
                }
            }
        }
        return ScheduleInfo(accent: .grey, status: "Уроки закончились", title: "На сегодня всё", room: "",
                            next: nextText(day), countdownEnd: nil, changeAt: tomorrow)
    }

    // MARK: Таймлайн (аналог цепочки AlarmManager: каждое изменение состояния — новая запись)

    static func timeline(from now: Date,
                         horizon: TimeInterval = 36 * 3600,
                         maxCount: Int = 60,
                         calendar: Calendar = .current) -> [TimelineItem] {
        let data = loadData()
        var items = [TimelineItem(date: now, info: compute(data, at: now, calendar: calendar))]
        let limit = now.addingTimeInterval(horizon)

        while items.count < maxCount, let last = items.last {
            if last.info.isPlaceholder { break }
            let nextDate = last.info.changeAt
            guard nextDate > last.date, nextDate <= limit else { break }
            // +0.5 c — защита от погрешности на границе секунды (как t = at + 500 в Kotlin)
            let info = compute(data, at: nextDate.addingTimeInterval(0.5), calendar: calendar)
            items.append(TimelineItem(date: nextDate, info: info))
        }
        return items
    }
}
