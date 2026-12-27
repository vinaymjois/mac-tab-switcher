import Foundation

/// How the switcher lays out its windows. Chosen from the menu bar and remembered between launches.
enum SwitcherStyle: String, CaseIterable {
    case cards
    case list

    private static let defaultsKey = "switcherStyle"

    static var saved: SwitcherStyle {
        get { SwitcherStyle(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .cards }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
    }

    var menuTitle: String {
        switch self {
        case .cards: return "Cards"
        case .list: return "List"
        }
    }
}
