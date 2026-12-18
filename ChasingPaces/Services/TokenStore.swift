import Foundation
import Security

protocol TokenStore {
    func load() -> String?
    func save(_ token: String)
    func clear()
}

/// Stores the token in the Keychain, which is encrypted and excluded from
/// plain backups, unlike UserDefaults.
struct KeychainTokenStore: TokenStore {
    private let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.mistyadeoye.chasingpaces.session",
        kSecAttrAccount as String: "token",
    ]

    func load() -> String? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func save(_ token: String) {
        clear()
        var item = query
        item[kSecValueData as String] = Data(token.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }

    func clear() {
        SecItemDelete(query as CFDictionary)
    }
}

final class InMemoryTokenStore: TokenStore {
    private var token: String?

    init(token: String? = nil) { self.token = token }

    func load() -> String? { token }
    func save(_ token: String) { self.token = token }
    func clear() { token = nil }
}
