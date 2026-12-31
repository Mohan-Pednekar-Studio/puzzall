import Foundation
import PuzzleCore
import Security

/// The snapshot the Watch app leaves for its complications, kept as `WidgetShare` keeps the
/// iPhone's: one keychain item in the access group the two are signed with.
enum GlanceShare {
    /// The key of the encoded snapshot in the iPhone's application context.
    static let contextKey = "glance"

    private static var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword,
         kSecAttrService: "com.mohanpednekar.puzzall.glance",
         kSecAttrAccount: "snapshot"]
    }

    static func decode(_ data: Data) -> GlanceSnapshot? {
        try? JSONDecoder().decode(GlanceSnapshot.self, from: data)
    }

    /// False when the keychain refuses, as in an unsigned simulator build.
    @discardableResult
    static func write(_ snapshot: GlanceSnapshot) -> Bool {
        guard let data = try? JSONEncoder().encode(snapshot) else { return false }
        // Complications draw while the Watch is locked.
        let values: [CFString: Any] = [kSecValueData: data,
                                       kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(item as CFDictionary, values as CFDictionary)
        guard status == errSecItemNotFound else { return status == errSecSuccess }
        return SecItemAdd(item.merging(values) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    static func read() -> GlanceSnapshot? {
        var result: CFTypeRef?
        let query = item.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return decode(data)
    }
}
