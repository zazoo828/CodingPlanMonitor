import Foundation

/// Shared helpers used by all provider adapters. No provider-specific logic lives here.
enum ProviderSupport {
    static func dateFromMilliseconds(_ value: Double?) -> Date? {
        guard let value, value > 0, value.isFinite else { return nil }
        return Date(timeIntervalSince1970: value / 1000)
    }

    /// Parse strings such as "0%", "26%" from the MiniMax response.
    static func parsePercentString(_ raw: String?) -> Double? {
        guard let raw else { return nil }
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "%", with: "")
        guard let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }

    static func clampPercent(_ value: Double) -> Double {
        max(0, min(100, value))
    }

    /// Validate HTTP status and map it to the unified failure taxonomy.
    static func validateHTTP(_ response: HTTPResponse, provider: String) throws {
        if (200..<300).contains(response.statusCode) { return }
        switch response.statusCode {
        case 401, 403:
            throw ProviderError.authenticationFailed("\(provider): HTTP \(response.statusCode) 认证失败")
        case 429:
            throw ProviderError.unavailable("\(provider): HTTP 429 请求过于频繁", kind: .rateLimited)
        case 500...599:
            throw ProviderError.unavailable("\(provider): HTTP \(response.statusCode) 服务端错误",
                                             kind: .httpStatus, isRetryable: true)
        default:
            throw ProviderError.unavailable("\(provider): HTTP \(response.statusCode)", kind: .httpStatus)
        }
    }

    /// Map URLSession/transport errors to ProviderError without leaking request details.
    static func transportError(_ error: Error, provider: String) -> ProviderError {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut:
                return ProviderError(kind: .timeout, status: .unavailable,
                                     message: "\(provider): 请求超时", isRetryable: true)
            default:
                return ProviderError(kind: .network, status: .unavailable,
                                     message: "\(provider): 网络错误 \(urlError.code.rawValue)",
                                     isRetryable: true)
            }
        }
        return ProviderError(kind: .network, status: .unavailable,
                             message: "\(provider): 网络错误", isRetryable: true)
    }
}
