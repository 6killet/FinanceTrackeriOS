import Foundation

@MainActor
final class TransactionSyncService: ObservableObject {
    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncTime: Date?
    @Published private(set) var lastSyncError: String?

    private let config: SupabaseConfig
    private let authService: AuthService
    private let transactionRepository: TransactionRepository
    private let urlSession: URLSession

    init(
        config: SupabaseConfig,
        authService: AuthService,
        transactionRepository: TransactionRepository,
        urlSession: URLSession = .shared
    ) {
        self.config = config
        self.authService = authService
        self.transactionRepository = transactionRepository
        self.urlSession = urlSession
    }

    var pendingTransactionsCount: Int {
        transactionRepository.syncStatusCount(.pending)
    }

    var failedTransactionsCount: Int {
        transactionRepository.syncStatusCount(.failed)
    }

    func syncNow() {
        Task {
            await syncTransactions()
        }
    }

    func syncTransactions() async {
        guard isSyncing == false else { return }
        guard let session = await authService.getValidSession() else {
            lastSyncError = "User is not authenticated"
            print("Supabase sync skipped: user is not authenticated")
            return
        }
        let userId = session.userId
        let accessToken = session.accessToken

        isSyncing = true
        defer { isSyncing = false }

        let allSyncableTransactions = transactionRepository.getTransactionsNeedingSync()
        let transactions = allSyncableTransactions.filter { transaction in
            transaction.userId == nil || transaction.userId == userId
        }
        let skippedTransactionsCount = allSyncableTransactions.count - transactions.count
        if skippedTransactionsCount > 0 {
            print("Supabase sync skipped \(skippedTransactionsCount) transactions owned by a different local user")
        }

        guard transactions.isEmpty == false else {
            lastSyncTime = Date()
            lastSyncError = nil
            return
        }

        var latestError: String?
        var syncedCount = 0
        var failedCount = 0

        for transaction in transactions {
            do {
                let payload = makePayload(transaction: transaction, userId: userId)
                logPayload(transaction: transaction)
                let (data, response) = try await urlSession.data(for: makeUpsertRequest(payload: payload, accessToken: accessToken))
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw SyncError.invalidResponse
                }

                guard (200...299).contains(httpResponse.statusCode) else {
                    throw SyncError.httpStatus(httpResponse.statusCode, responseBody(from: data))
                }

                transactionRepository.markSynced(id: transaction.id)
                syncedCount += 1
            } catch {
                let message = error.localizedDescription
                latestError = message
                failedCount += 1
                transactionRepository.markFailed(
                    id: transaction.id,
                    nextRetryAt: Date().addingTimeInterval(nextRetryDelay(for: transaction.retryCount + 1))
                )
                print("Supabase transaction sync failed for \(transaction.id): \(message)")
            }
        }

        lastSyncTime = Date()
        lastSyncError = latestError
        print("Supabase transaction sync finished: synced \(syncedCount) of \(transactions.count), failed \(failedCount)")
    }

    private func makeUpsertRequest(payload: [String: Any], accessToken: String) -> URLRequest {
        var components = URLComponents(
            url: config.restURL.appendingPathComponent("transactions"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "on_conflict", value: "user_id,client_idempotency_key")
        ]

        var request = URLRequest(url: components?.url ?? config.restURL.appendingPathComponent("transactions"))
        request.httpMethod = "POST"
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        return request
    }

    private func makePayload(transaction: Transaction, userId: UUID) -> [String: Any] {
        var payload: [String: Any] = [
            "id": transaction.id.uuidString,
            "user_id": userId.uuidString,
            "type": transaction.type.rawValue,
            "amount": NSDecimalNumber(decimal: transaction.amount),
            "currency": transaction.currencyCode,
            "note": transaction.note,
            "raw_input": transaction.rawInput,
            "occurred_at": isoString(from: transaction.occurredAt),
            "created_at": isoString(from: transaction.createdAt),
            "client_idempotency_key": transaction.clientIdempotencyKey,
            "sync_status": TransactionSyncStatus.synced.rawValue,
            "source": "manual"
        ]

        payload["account_id"] = serverUUIDString(transaction.accountID)
        payload["category_id"] = nil
        if let deletedAt = transaction.deletedAt {
            payload["deleted_at"] = isoString(from: deletedAt)
        }

        return payload
    }

    private func logPayload(transaction: Transaction) {
        print(
            """
            Supabase transaction sync payload: id=\(transaction.id.uuidString), amount=\(transaction.amount), type=\(transaction.type.rawValue), client_idempotency_key=\(transaction.clientIdempotencyKey), deleted_at_exists=\(transaction.deletedAt != nil)
            """
        )
    }

    private func serverUUIDString(_ value: String) -> String? {
        UUID(uuidString: value)?.uuidString
    }

    private func isoString(from date: Date) -> String {
        Self.isoFormatter.string(from: date)
    }

    private func nextRetryDelay(for retryCount: Int) -> TimeInterval {
        min(pow(2, Double(max(retryCount, 1))) * 60, 3_600)
    }

    private func responseBody(from data: Data) -> String {
        String(data: data, encoding: .utf8) ?? "<non-utf8 body>"
    }

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private enum SyncError: LocalizedError {
        case invalidResponse
        case httpStatus(Int, String)

        var errorDescription: String? {
            switch self {
            case .invalidResponse:
                return "Invalid Supabase sync response"
            case let .httpStatus(statusCode, body):
                return "Supabase sync status \(statusCode): \(body)"
            }
        }
    }
}
