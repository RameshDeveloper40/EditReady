import Foundation

extension AgentChatViewModel {
    func isCategoryAutoAllowed(_ category: AgentActionCategory) -> Bool {
        settings.autoAllowCategories.contains(category)
    }

    func setCategoryAutoAllowed(_ allowed: Bool, for category: AgentActionCategory) {
        if allowed {
            settings.autoAllowCategories.insert(category)
        } else {
            settings.autoAllowCategories.remove(category)
        }
    }

    func saveSettings() {
        defaults.set(settings.autoApplyEdits, forKey: Self.autoApplyKey)
        defaults.set(settings.detailedReplies, forKey: Self.detailedRepliesKey)
        defaults.set(
            settings.autoAllowCategories.map(\.rawValue).sorted(),
            forKey: Self.autoAllowCategoriesKey
        )
    }

    static func loadAutoAllowCategories(from defaults: UserDefaults) -> Set<AgentActionCategory> {
        guard let stored = defaults.array(forKey: autoAllowCategoriesKey) as? [String] else {
            return Set(AgentActionCategory.allCases)
        }
        return Set(stored.compactMap(AgentActionCategory.init(rawValue:)))
    }
}
