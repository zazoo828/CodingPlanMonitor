import Foundation

public enum MiniMaxRegion: String, Sendable, Equatable {
    case china
    case global

    var endpoint: URL {
        switch self {
        case .china:
            return URL(string: "https://api.minimax.cn/backend/account/token_plan/remains_percent")!
        case .global:
            return URL(string: "https://api.minimax.io/backend/account/token_plan/remains_percent")!
        }
    }
}

/// MiniMax M Plan quota adapter.
///
/// Uses the official M Plan "Query via API" endpoint: percentages only, 5-hour + weekly windows.
public struct MiniMaxProvider: QuotaProvider {
    public let id = "minimax"
    public let displayName = "MiniMax M Plan"

    private let apiKey: String
    private let endpoint: URL
    private let httpClient: any HTTPClient
    private let now: @Sendable () -> Date

    public init(
        apiKey: String,
        region: MiniMaxRegion = .china,
        endpoint: URL? = nil,
        httpClient: any HTTPClient = URLSessionHTTPClient(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.apiKey = apiKey
        self.endpoint = endpoint ?? region.endpoint
        self.httpClient = httpClient
        self.now = now
    }

    public func fetchQuota() async throws -> ProviderQuota {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let response: HTTPResponse
        do {
            response = try await httpClient.send(request)
        } catch {
            throw ProviderSupport.transportError(error, provider: displayName)
        }
        try ProviderSupport.validateHTTP(response, provider: displayName)

        let decoded: MiniMaxResponse
        do {
            decoded = try JSONDecoder().decode(MiniMaxResponse.self, from: response.data)
        } catch {
            throw ProviderError.unavailable("MiniMax: 响应不是合法 JSON", kind: .invalidResponse)
        }

        if let code = decoded.base_resp?.status_code, code != 0 {
            let message = decoded.base_resp?.status_msg ?? "unknown error"
            if code == 1016 || code == 1004 {
                throw ProviderError.authenticationFailed("MiniMax: \(message) (code \(code))")
            }
            throw ProviderError.unavailable("MiniMax: \(message) (code \(code))", kind: .businessError)
        }

        guard let remains = decoded.model_remains,
              let general = remains.first(where: { $0.model_name == "general" }) else {
            throw ProviderError.unavailable("MiniMax: 响应中缺少 model_name == general 的额度池",
                                            kind: .invalidResponse)
        }

        var dimensions: [QuotaDimension] = []

        if let dim = Self.makeWindowDimension(
            from: general,
            usedPercentString: general.current_interval_used_percent,
            remainingPercentValue: general.current_interval_remaining_percent,
            status: general.current_interval_status,
            resetAt: general.end_time,
            id: "minimax.five_hour",
            name: "5 小时窗口",
            kind: .fiveHour
        ) {
            dimensions.append(dim)
        }

        if let dim = Self.makeWindowDimension(
            from: general,
            usedPercentString: general.current_weekly_used_percent,
            remainingPercentValue: general.current_weekly_remaining_percent,
            status: general.current_weekly_status,
            resetAt: general.weekly_end_time,
            id: "minimax.weekly",
            name: "周窗口",
            kind: .weekly
        ) {
            dimensions.append(dim)
        }

        guard !dimensions.isEmpty else {
            throw ProviderError.unavailable("MiniMax: 响应中没有可展示的额度窗口", kind: .invalidResponse)
        }

        return ProviderQuota(
            providerID: id,
            planName: "M Plan",
            dimensions: dimensions,
            fetchedAt: now(),
            status: .normal,
            message: nil,
            rawPayload: response.data
        )
    }

    private static func makeWindowDimension(
        from remain: MiniMaxModelRemain,
        usedPercentString: String?,
        remainingPercentValue: Double?,
        status: Int?,
        resetAt: Double?,
        id: String,
        name: String,
        kind: QuotaDimensionKind
    ) -> QuotaDimension? {
        // current_*_status: 1 active, 2 exhausted, 3 no such limit (do not display).
        if status == 3 { return nil }

        let parsedUsed = ProviderSupport.parsePercentString(usedPercentString)
        let usedPercent: Double? = parsedUsed.map(ProviderSupport.clampPercent)
            ?? remainingPercentValue.map { ProviderSupport.clampPercent(100 - $0) }
        let isExhausted = status == 2

        guard let usedPercent else { return nil }
        let finalUsed = isExhausted ? 100 : usedPercent
        let remainingPercent = isExhausted ? 0 : ProviderSupport.clampPercent(100 - finalUsed)

        return QuotaDimension(
            id: id,
            name: name,
            kind: kind,
            unit: "percent",
            total: nil,          // the M Plan API only returns percentages
            used: nil,
            remaining: nil,
            remainingPercent: remainingPercent,
            usedPercent: finalUsed,
            resetAt: ProviderSupport.dateFromMilliseconds(resetAt)
        )
    }
}

private struct MiniMaxResponse: Decodable {
    let model_remains: [MiniMaxModelRemain]?
    let base_resp: MiniMaxBaseResp?
}

private struct MiniMaxBaseResp: Decodable {
    let status_code: Int?
    let status_msg: String?
}

private struct MiniMaxModelRemain: Decodable {
    let model_name: String?
    let end_time: Double?
    let weekly_end_time: Double?
    let current_interval_used_percent: String?
    let current_interval_total_percent: String?
    let current_interval_status: Int?
    let current_weekly_used_percent: String?
    let current_weekly_total_percent: String?
    let current_weekly_status: Int?
    // Present on the legacy /v1/token_plan/remains response (remaining semantics).
    let current_interval_remaining_percent: Double?
    let current_weekly_remaining_percent: Double?
}
