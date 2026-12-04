import Foundation

/// Общее хранилище между приложением и виджетом (App Groups).
///
/// При установке через AltStore / SideStore идентификатор группы переписывается
/// (к нему добавляется Team ID), а итоговые идентификаторы кладутся в Info.plist
/// под ключом `ALTAppGroups`. Поэтому сначала пробуем их, потом базовый ID.
/// Если группа недоступна (например, подпись без App Groups), используем
/// обычный UserDefaults: приложение продолжит работать, но виджет данных не увидит.
enum SharedStore {
    static let baseGroupID = "group.com.myschedule.app"
    static let dataKey = "data"

    private static var candidateGroupIDs: [String] {
        var ids: [String] = []
        if let rewritten = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            ids.append(contentsOf: rewritten)
        }
        ids.append(baseGroupID)
        return ids
    }

    static let defaults: UserDefaults = {
        for id in candidateGroupIDs {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) != nil,
               let d = UserDefaults(suiteName: id) {
                return d
            }
        }
        return .standard
    }()

    static func save(_ json: String) {
        defaults.set(json, forKey: dataKey)
    }

    static func load() -> String? {
        defaults.string(forKey: dataKey)
    }
}
