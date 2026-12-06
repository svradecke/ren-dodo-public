import Foundation

/// Ein Hinweis, der nur einmal erscheint: bis er als gesehen markiert wird (hier: beim ersten Umbenennen),
/// ist er „offen“; danach nie wieder. Der Zustand liegt in den Einstellungen unter `key`.
public struct OneTimeNotice {
    public let key: String
    private let defaults: UserDefaults

    public init(key: String, defaults: UserDefaults = .standard) {
        self.key = key
        self.defaults = defaults
    }

    public var isPending: Bool { !defaults.bool(forKey: key) }

    public func markSeen() { defaults.set(true, forKey: key) }
}
