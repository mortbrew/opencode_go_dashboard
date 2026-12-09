//
//  APIKeyAccount.swift
//  OpenCode Go
//
//  One saved OpenCode key: a label, the keychain entry that holds it, and the
//  usage percent it last reported.
//

import Foundation

struct APIKeyAccount: Identifiable, Equatable, Decodable, Encodable {
    let id: UUID
    /// Short name for the menu, for example "personal" or "teams".
    var label: String
    /// The keychain account the value is stored under.
    let keyName: String
    /// Monthly usage of the last good reading, for the menu.
    var lastPercent: Int?
    /// The key's own dashboard order of the three windows, as period raw values.
    var windowOrder: [String]?

    init(
        id: UUID = UUID(),
        label: String,
        keyName: String,
        lastPercent: Int? = nil,
        windowOrder: [String]? = nil
    ) {
        self.id = id
        self.label = label
        self.keyName = keyName
        self.lastPercent = lastPercent
        self.windowOrder = windowOrder
    }

    /// "oc_sk_••••3f9a" for the settings sheet.
    static func mask(_ key: String) -> String {
        guard key.count > 12 else { return "••••" }
        return String(key.prefix(6)) + "••••" + String(key.suffix(4))
    }
}