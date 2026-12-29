import Foundation

/// StepFun Step Plan quota adapter.
///
/// GET /step_plan/v1/usage, Bearer auth, monthly Credit buckets.
public struct StepProvider: QuotaProvider {
    public let id = "stepfun"
    public let displayName = "StepFun Step Plan"

    public static let defaultEndpoint = URL(string: "https://api.stepfun.com/step_plan/v1/usage")!

    private let apiKey: String
    private let endpoint: URL
    private let httpClient: any HTTPClient
    private let now: @Sendable () -> Date

    public init(
        apiKey: String,
        endpoint: URL = StepProvider.defaultEndpoint,
        httpClient: any HTTPClient = URLSessionHTTPClient(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.apiKey = apiKey
        self.endpoint = endpoint
        self.httpClient = httpClient
        self.now = now
    }

    public func fetchQuota() async throws -> ProviderQuota {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let response: HTTPResponse
        do {
            response = try await httpClient.send(request)
        } catch {
            throw ProviderSupport.transportError(error, provider: displayName)
        }
        try ProviderSupport.validateHTTP(response, provider: displayName)

        let decoded: StepUsageResponse
        do {
            decoded = try JSONDecoder().decode(StepUsageResponse.self, from: response.data)
        } catch {
            throw ProviderError.unavailable("StepFun: 响应不是合法 JSON", kind: .invalidResponse)
        }

        guard let quota = decoded.quota else {
            throw ProviderError.unavailable("StepFun: 响应缺少 quota", kind: .invalidResponse)
        }
        if quota.allowed == false {
            throw ProviderError.unavailable("StepFun: quota.allowed=false (\(quota.reason ?? "unknown"))",
                                            kind: .businessError)
        }

        let buckets = quota.credit_buckets ?? []
        guard !buckets.isEmpty else {
            throw ProviderError.unavailable("StepFun: 接口未返回额度明细", kind: .invalidResponse)
        }

        var dimensions: [QuotaDimension] = []
        var usedIDs = Set<String>()
        for bucket in buckets {
            guard let total = Self.decimalValue(bucket.total),
                  let remaining = Self.decimalValue(bucket.remaining) else { continue }
            let used = max(0, total - remaining)
            let type = bucket.type ?? "bucket"
            let baseID = "stepfun.\(type)"
            var id = baseID
            var suffix = 2
            while usedIDs.contains(id) {
                id = "\(baseID).\(suffix)"
                suffix += 1
            }
            usedIDs.insert(id)

            dimensions.append(QuotaDimension(
                id: id,
                name: Self.bucketName(type),
                kind: .monthly,
                unit: "credits",
                total: total,
                used: used,
                remaining: remaining,
                remainingPercent: total > 0 ? remaining / total * 100 : nil,
                usedPercent: bucket.used_percent,
                resetAt: ProviderSupport.dateFromMilliseconds(bucket.resets_at_ms),
                expiresAt: ProviderSupport.dateFromMilliseconds(bucket.expires_at_ms)
            ))
        }

        guard !dimensions.isEmpty else {
            throw ProviderError.unavailable("StepFun: 响应中没有可用的 credit bucket", kind: .invalidResponse)
        }

        return ProviderQuota(
            providerID: id,
            planName: decoded.plan?.name,
            dimensions: dimensions,
            fetchedAt: now(),
            status: .normal,
            message: nil,
            rawPayload: response.data
        )
    }

    private static func decimalValue(_ raw: String?) -> Double? {
        guard let raw, let value = Decimal(string: raw) else { return nil }
        return NSDecimalNumber(decimal: value).doubleValue
    }

    private static func bucketName(_ type: String) -> String {
        switch type {
        case "subscription": return "Step Plan 额度"
        case "bonus": return "赠送额度"
        default: return type
        }
    }
}

private struct StepUsageResponse: Decodable {
    let schema_version: Int?
    let observed_at_ms: Double?
    let scope: String?
    let plan: StepPlan?
    let quota: StepQuota?
}

private struct StepPlan: Decodable {
    let state: String?
    let family: String?
    let name: String?
    let subscription: StepSubscription?
}

private struct StepSubscription: Decodable {
    let id: String?
    let expires_at_ms: Double?
}

private struct StepQuota: Decodable {
    let state: String?
    let allowed: Bool?
    let reason: String?
    let windows: [StepWindow]?
    let credit_buckets: [StepCreditBucket]?
}

private struct StepWindow: Decodable {
    // The current API returns an empty array for windows; its item shape is undocumented.
    // Decode nothing specific and ignore unknown fields.
}

private struct StepCreditBucket: Decodable {
    let type: String?
    let total: String?
    let remaining: String?
    let used_percent: Double?
    let resets_at_ms: Double?
    let expires_at_ms: Double?
}
