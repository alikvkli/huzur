import Foundation
import os
import Security

public protocol HatimGroupCredentialStore: Sendable {
    func load() -> [HatimGroupCredential]
    @discardableResult func save(_ credentials: [HatimGroupCredential]) -> Bool
}

/// Üye anahtarlarını tek generic password öğesinde saklar (HG-NFR-003).
/// `kSecAttrAccessibleAfterFirstUnlock`, iCloud eşitlemesi kapalı, erişim grubu yok.
public struct HatimGroupKeychain: HatimGroupCredentialStore {
    private let service: String
    private let account: String

    public init(
        service: String = "com.cloudkit.vakit.hatim-groups",
        account: String = "credentials.v1"
    ) {
        self.service = service
        self.account = account
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
        ]
    }

    public func load() -> [HatimGroupCredential] {
        var query = baseQuery
        query[kSecReturnData as String] = kCFBooleanTrue
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return []
        }
        guard let decoded = try? JSONDecoder().decode([LossyElement<HatimGroupCredential>].self, from: data) else {
            return []
        }
        return decoded.compactMap(\.value)
    }

    @discardableResult
    public func save(_ credentials: [HatimGroupCredential]) -> Bool {
        if credentials.isEmpty {
            let status = SecItemDelete(baseQuery as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }

        guard let data = try? JSONEncoder().encode(credentials) else {
            return false
        }

        let updateStatus = SecItemUpdate(
            baseQuery as CFDictionary,
            [kSecValueData as String: data] as CFDictionary
        )
        if updateStatus == errSecSuccess {
            return true
        }
        guard updateStatus == errSecItemNotFound else {
            return false
        }

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }
}

/// UI testi ve birim test için bellek içi kimlik deposu.
public final class HatimGroupMemoryCredentials: HatimGroupCredentialStore {
    private let storage: OSAllocatedUnfairLock<[HatimGroupCredential]>

    public init(_ credentials: [HatimGroupCredential] = []) {
        self.storage = OSAllocatedUnfairLock(initialState: credentials)
    }

    public func load() -> [HatimGroupCredential] {
        storage.withLock { $0 }
    }

    @discardableResult
    public func save(_ credentials: [HatimGroupCredential]) -> Bool {
        storage.withLock { $0 = credentials }
        return true
    }
}
