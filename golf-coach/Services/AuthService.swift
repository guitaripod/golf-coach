import AuthenticationServices
import Combine
import CommonCrypto
import Foundation
import Security

struct AuthUser: Codable, Hashable, Sendable {
    let id: String
    let email: String?
    let name: String?
}

protocol AuthProviding: AnyObject, Sendable {
    var currentUser: AuthUser? { get }
    func signIn(presenter: any ASAuthorizationControllerPresentationContextProviding) async throws -> AuthUser
    func signOut() throws
    func token() -> String?
    func ensureCurrentUserRow()
    func refreshMe() async
}

enum AuthError: Error, CustomStringConvertible {
    case credentialMissing
    case identityTokenMissing
    case backend(Int, String)
    case decoding(String)
    case canceled

    var description: String {
        switch self {
        case .credentialMissing: return "No Apple ID credential."
        case .identityTokenMissing: return "Apple identity token missing."
        case .backend(let code, let body): return "Backend \(code): \(body)"
        case .decoding(let msg): return "Decoding failed: \(msg)"
        case .canceled: return "Sign-in canceled"
        }
    }
}

final class AuthService: NSObject, AuthProviding, @unchecked Sendable {
    static let shared = AuthService()

    private let session: URLSession
    private var pendingNonce: String?
    private let lock = NSLock()
    private var cached: AuthUser?

    private override init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)
        super.init()
        if let id = try? KeychainStore.get(.userID) {
            if let record = try? DatabaseManager.shared.fetchUser(id: id),
               (record.email != nil || record.name != nil) {
                cached = AuthUser(id: record.id, email: record.email, name: record.name)
            } else {
                cached = AuthUser(id: id, email: nil, name: nil)
            }
        }
    }

    var currentUser: AuthUser? { lock.withLock { cached } }

    var hasValidSession: Bool { token() != nil }

    func token() -> String? {
        (try? KeychainStore.get(.appJWT))
    }

    func signIn(presenter: any ASAuthorizationControllerPresentationContextProviding) async throws -> AuthUser {
        let rawNonce = Self.randomNonceString()
        pendingNonce = rawNonce

        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256Hex(rawNonce)

        let credential = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, any Error>) in
            let controller = ASAuthorizationController(authorizationRequests: [request])
            let delegate = SignInDelegate(continuation: continuation)
            controller.delegate = delegate
            controller.presentationContextProvider = presenter
            objc_setAssociatedObject(controller, &signInRetainerKey, delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            controller.performRequests()
        }

        guard let identityTokenData = credential.identityToken,
              let identityToken = String(data: identityTokenData, encoding: .utf8) else {
            throw AuthError.identityTokenMissing
        }

        let user = try await exchange(identityToken: identityToken, rawNonce: rawNonce, fullName: credential.fullName)
        lock.withLock { cached = user }
        ensureLocalUserRow(user)
        return user
    }

    private func ensureLocalUserRow(_ user: AuthUser) {
        let record = UserRecord(
            id: user.id,
            appleSub: user.id,
            email: user.email,
            name: user.name,
            createdAt: Date()
        )
        do {
            _ = try DatabaseManager.shared.upsertUser(record)
        } catch {
            AppLogger.error("local user row upsert failed: \(error)", category: .database)
        }
    }

    func ensureCurrentUserRow() {
        guard let user = currentUser else { return }
        do {
            try DatabaseManager.shared.ensureUserExists(id: user.id)
            if user.email != nil || user.name != nil {
                ensureLocalUserRow(user)
            }
        } catch {
            AppLogger.error("ensureUserExists failed: \(error)", category: .database)
        }
    }

    func refreshMe() async {
        guard let token = token(), let userId = currentUser?.id else { return }
        let url = Secrets.baseURL.appendingPathComponent("v1/me")
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                AppLogger.warning("me refresh status \((response as? HTTPURLResponse)?.statusCode ?? -1)", category: .auth)
                return
            }
            struct Resp: Decodable {
                let user: U
                struct U: Decodable { let id: String; let email: String?; let name: String? }
            }
            let decoded = try JSONDecoder().decode(Resp.self, from: data)
            let updated = AuthUser(id: decoded.user.id, email: decoded.user.email, name: decoded.user.name)
            lock.withLock { cached = updated }
            ensureLocalUserRow(updated)
            AppLogger.info("me refreshed: \(decoded.user.name ?? "no-name") · \(decoded.user.email ?? "no-email")", category: .auth)
            _ = userId
        } catch {
            AppLogger.error("me refresh failed: \(error)", category: .auth)
        }
    }

    func signOut() throws {
        try KeychainStore.delete(.appJWT)
        try KeychainStore.delete(.userID)
        lock.withLock { cached = nil }
        do {
            try DatabaseManager.shared.eraseAllUserData()
        } catch {
            AppLogger.error("erase local data on sign-out failed: \(error)", category: .database)
        }
    }

    private func exchange(identityToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws -> AuthUser {
        let url = Secrets.baseURL.appendingPathComponent("v1/auth/apple")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        struct Body: Encodable {
            let identityToken: String
            let rawNonce: String
            let fullName: FullName?

            struct FullName: Encodable {
                let givenName: String?
                let familyName: String?
            }
        }
        let body = Body(
            identityToken: identityToken,
            rawNonce: rawNonce,
            fullName: fullName.map { Body.FullName(givenName: $0.givenName, familyName: $0.familyName) }
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AuthError.backend(-1, "non-http response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let snippet = String(data: data, encoding: .utf8)?.prefix(200) ?? ""
            throw AuthError.backend(http.statusCode, String(snippet))
        }

        struct Resp: Decodable {
            let token: String
            let user: U
            struct U: Decodable { let id: String; let email: String?; let name: String? }
        }
        do {
            let decoded = try JSONDecoder().decode(Resp.self, from: data)
            try KeychainStore.set(decoded.token, for: .appJWT)
            try KeychainStore.set(decoded.user.id, for: .userID)
            return AuthUser(id: decoded.user.id, email: decoded.user.email, name: decoded.user.name)
        } catch {
            throw AuthError.decoding(String(describing: error))
        }
    }

    private static func randomNonceString(length: Int = 32) -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")
        var bytes = [UInt8](repeating: 0, count: length)
        _ = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        return String(bytes.map { chars[Int($0) % chars.count] })
    }

    private static func sha256Hex(_ input: String) -> String {
        var hash = [UInt8](repeating: 0, count: 32)
        let data = Array(input.utf8)
        CC_SHA256(data, CC_LONG(data.count), &hash)
        return hash.map { String(format: "%02x", $0) }.joined()
    }
}

private nonisolated(unsafe) var signInRetainerKey: UInt8 = 0

private final class SignInDelegate: NSObject, ASAuthorizationControllerDelegate {
    private let continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, any Error>
    nonisolated init(continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, any Error>) {
        self.continuation = continuation
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        if let credential = authorization.credential as? ASAuthorizationAppleIDCredential {
            continuation.resume(returning: credential)
        } else {
            continuation.resume(throwing: AuthError.credentialMissing)
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) {
        let nsError = error as NSError
        if nsError.domain == ASAuthorizationError.errorDomain,
           let code = ASAuthorizationError.Code(rawValue: nsError.code),
           code == .canceled {
            continuation.resume(throwing: AuthError.canceled)
        } else {
            continuation.resume(throwing: error)
        }
    }
}

import CommonCrypto
