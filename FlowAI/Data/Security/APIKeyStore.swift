import Foundation
import Security

protocol APIKeyStore {
    func load() -> String?
    /// `nil` removes the key. Returns whether it worked.
    @discardableResult func save(_ key: String?) -> Bool
}

/// The key lives in the user's Keychain and nowhere else.
struct KeychainAPIKeyStore: APIKeyStore {
    private var query: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.kaziabid.FlowAI",
            kSecAttrAccount: "anthropic-api-key",
        ]
    }

    func load() -> String? {
        var request = query
        request[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func save(_ key: String?) -> Bool {
        let removed = SecItemDelete(query as CFDictionary)
        guard let key else { return removed == errSecSuccess || removed == errSecItemNotFound }
        var item = query
        item[kSecValueData] = Data(key.utf8)
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
