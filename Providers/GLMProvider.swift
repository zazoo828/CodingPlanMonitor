import Foundation

/// 智谱 GLM Coding Plan quota adapter.
///
/// Endpoint and field semantics come from Phase 1 research:
/// GET /api/monitor/usage/quota/limit, Authorization is the raw API key (no "Bearer ").
public struct GLMProvider: QuotaProvider {
    public let id = "glm"
    public let displayName = "智谱 GLM"

    public static let defaultEndpoint = URL(string: "https://open.bigmodel.cn/api/monitor/usage/quota/limit")!

    private let apiKey: String
    private let endpoint: URL
    private let httpClient: any HTTPClient
    private let now: @Sendable () -> Date

    public init(
        apiKey: String,
        endpoint: URL = GLMProvider.defaultEndpoint,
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
        // GLM expects the raw API key in Authorization (no "Bearer " prefix).
        request.setValue(apiKey, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("en-US,en", forHTTPHeaderField: "Accept-Language")

        let response: HTTPResponse
        do {
            response = try await httpClient.send(request)
        } catch {
            throw ProviderSupport.transportError(error, provider: displayName)
        }
        try ProviderSupport.validateHTTP(response, provider: displayName)

        let decoded: GLMResponse
        do {
            decoded = try JSONDecoder().decode(GLMResponse.self, from: response.data)
        } catch {
            throw ProviderError.unavailable("GLM: 响应不是合法 JSON", kind: .invalidResponse)
        }

        let succeeded = decoded.success ?? (decoded.code == 200)
        if !succeeded {
            if decoded.code == 1000 || decoded.code == 401 {
                throw ProviderError.authenticationFailed("GLM: \(decoded.msg ?? "身份验证失败")")
            }
            throw ProviderError.unavailable("GLM: \(decoded.msg ?? "unknown error")", kind: .businessError)
        }

        guard let data = decoded.data, let limits = data.limits, !limits.isEmpty else {
            throw ProviderError.unavailable("GLM: 响应缺少 data.limits", kind: .invalidResponse)
        }

        let dimensions = Self.makeDimensions(limits)
        guard !dimensions.isEmpty else {
            throw ProviderError.unavailable("GLM: 响应中没有可识别的额度维度", kind: .invalidResponse)
        }

        return ProviderQuota(
            providerID: id,
            planName: data.level,
            dimensions: dimensions,
            fetchedAt: now(),
            status: .normal,
            message: nil,
            rawPayload: response.data
        )
    }

    // MARK: - Parsing

    private static func makeDimensions(_ limits: [GLMLimit]) -> [QuotaDimension] {
        var dimensions: [QuotaDimension] = []
        var classifiedKinds = Set<QuotaDimensionKind>()
        var unclassified: [GLMLimit] = []
        var usedIDs = Set<String>()

        for limit in limits {
            let type = (limit.type ?? "").uppercased()
            guard type == "TOKENS_LIMIT" || type == "CREDIT_LIMIT" else { continue }
            if let (kind, name) = classify(limit) {
                let id = uniqueID("glm.\(kind.rawValue)", usedIDs: &usedIDs)
                usedIDs.insert(id)
                classifiedKinds.insert(kind)
                dimensions.append(makeDimension(limit: limit, id: id, name: name, kind: kind, type: type))
            } else {
                unclassified.append(limit)
            }
        }

        // Fallback for old plans without unit/number: fill missing slots in reset-time order.
        let leftover = unclassified.sorted { ($0.nextResetTime ?? 0) < ($1.nextResetTime ?? 0) }
        for limit in leftover {
            let kind: QuotaDimensionKind
            if !classifiedKinds.contains(.fiveHour) {
                kind = .fiveHour
            } else if !classifiedKinds.contains(.weekly) {
                kind = .weekly
            } else {
                kind = .other
            }
            let name = kind == .fiveHour ? "5 小时窗口" : (kind == .weekly ? "周窗口" : "额度")
            let id = uniqueID("glm.\(kind.rawValue)", usedIDs: &usedIDs)
            usedIDs.insert(id)
            classifiedKinds.insert(kind)
            dimensions.append(makeDimension(limit: limit, id: id, name: name, kind: kind,
                                            type: (limit.type ?? "").uppercased()))
        }
        return dimensions
    }

    private static func classify(_ limit: GLMLimit) -> (QuotaDimensionKind, String)? {
        if let unit = limit.unit {
            if unit == 3 { return (.fiveHour, "5 小时窗口") }
            if unit == 6 { return (.weekly, "周窗口") }
        }
        if let number = limit.number {
            if number == 5 { return (.fiveHour, "5 小时窗口") }
            if number == 1 { return (.weekly, "周窗口") }
        }
        return nil
    }

    private static func makeDimension(limit: GLMLimit, id: String, name: String,
                                      kind: QuotaDimensionKind, type: String) -> QuotaDimension {
        let usedPercent = limit.percentage.map(ProviderSupport.clampPercent)
        var remainingPercent = usedPercent.map { 100 - $0 }
        if remainingPercent == nil, let remaining = limit.remaining,
           let total = limit.usage, total > 0 {
            remainingPercent = remaining / total * 100
        }
        let unit: String? = type == "CREDIT_LIMIT" ? "credits" : (type == "TOKENS_LIMIT" ? "tokens" : nil)

        return QuotaDimension(
            id: id,
            name: name,
            kind: kind,
            unit: unit,
            total: limit.usage,
            used: limit.currentValue,
            remaining: limit.remaining,
            remainingPercent: remainingPercent,
            usedPercent: usedPercent,
            resetAt: ProviderSupport.dateFromMilliseconds(limit.nextResetTime)
        )
    }

    private static func uniqueID(_ base: String, usedIDs: inout Set<String>) -> String {
        if !usedIDs.contains(base) { return base }
        var i = 2
        while usedIDs.contains("\(base).\(i)") { i += 1 }
        return "\(base).\(i)"
    }
}

private struct GLMResponse: Decodable {
    let code: Int?
    let msg: String?
    let success: Bool?
    let data: GLMData?
}

private struct GLMData: Decodable {
    let level: String?
    let limits: [GLMLimit]?
}

private struct GLMLimit: Decodable {
    let type: String?
    let unit: Int?
    let number: Int?
    let usage: Double?
    let currentValue: Double?
    let remaining: Double?
    let percentage: Double?
    let nextResetTime: Double?
}
