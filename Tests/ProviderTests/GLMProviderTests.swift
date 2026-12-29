import Foundation
import Testing
@testable import CodingPlanMonitorCore

@Suite struct GLMProviderTests {
    private let fixedNow = Date(timeIntervalSince1970: 1_798_259_529)

    private func makeProvider(_ client: StubHTTPClient) -> GLMProvider {
        let now = fixedNow
        return GLMProvider(apiKey: "test-key", httpClient: client, now: { now })
    }

    @Test func parsesCreditLimitResponseIntoFiveHourAndWeeklyDimensions() async throws {
        let data = try loadFixture("glm_quota_response")
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: data))
        let quota = try await makeProvider(client).fetchQuota()

        #expect(quota.providerID == "glm")
        #expect(quota.planName == "pro")
        #expect(quota.status == .normal)
        #expect(quota.dimensions.count == 2)
        #expect(quota.fetchedAt == fixedNow)
        #expect(quota.rawPayload == data)

        let five = try #require(quota.dimensions.first { $0.kind == .fiveHour })
        #expect(five.id == "glm.five_hour")
        #expect(five.name == "5 小时窗口")
        #expect(five.unit == "credits")
        #expect(abs((five.total ?? -1) - 12000) < 0.001)
        #expect(abs((five.used ?? -1) - 273) < 0.001)
        #expect(abs((five.remaining ?? -1) - 11726) < 0.001)
        #expect(abs((five.usedPercent ?? -1) - 2) < 0.001)
        #expect(abs((five.remainingPercent ?? -1) - 98) < 0.001)
        #expect(five.resetAt == Date(timeIntervalSince1970: 1_798_273_720.537))

        let weekly = try #require(quota.dimensions.first { $0.kind == .weekly })
        #expect(weekly.id == "glm.weekly")
        #expect(weekly.name == "周窗口")
        #expect(abs((weekly.total ?? -1) - 60000) < 0.001)
        #expect(abs((weekly.remaining ?? -1) - 53467) < 0.001)
        #expect(abs((weekly.usedPercent ?? -1) - 10) < 0.001)
        #expect(weekly.resetAt == Date(timeIntervalSince1970: 1_798_773_676.984))
    }

    @Test func requestUsesRawAuthorizationHeaderNotBearer() async throws {
        let data = try loadFixture("glm_quota_response")
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: data))
        _ = try await makeProvider(client).fetchQuota()

        let request = try #require(client.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "test-key")
        #expect(request.value(forHTTPHeaderField: "Authorization") != "Bearer test-key")
        #expect(request.url?.absoluteString == "https://open.bigmodel.cn/api/monitor/usage/quota/limit")
        #expect(request.httpMethod == "GET")
    }

    @Test func unitAndNumberClassifyWindowsEvenWhenResetOrderIsMisleading() async throws {
        let json = """
        {"success":true,"code":200,"data":{"level":"pro","limits":[
          {"type":"CREDIT_LIMIT","unit":6,"number":1,"usage":100,"currentValue":10,"remaining":90,"percentage":10,"nextResetTime":1798000000000},
          {"type":"CREDIT_LIMIT","unit":3,"number":5,"usage":100,"currentValue":1,"remaining":99,"percentage":1,"nextResetTime":1799000000000}
        ]}}
        """
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data(json.utf8)))
        let quota = try await makeProvider(client).fetchQuota()

        let weekly = try #require(quota.dimensions.first { $0.kind == .weekly })
        let five = try #require(quota.dimensions.first { $0.kind == .fiveHour })
        #expect(abs((weekly.usedPercent ?? -1) - 10) < 0.001)  // unit 6 came first in JSON
        #expect(abs((five.usedPercent ?? -1) - 1) < 0.001)
    }

    @Test func http401MapsToAuthenticationFailed() async throws {
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 401, data: Data()))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected auth failure")
        } catch let error as ProviderError {
            #expect(error.status == .authenticationFailed)
            #expect(error.isRetryable == false)
        }
    }

    @Test func businessCode1000MapsToAuthenticationFailed() async throws {
        let body = Data(#"{"code":1000,"msg":"身份验证失败。","success":false}"#.utf8)
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: body))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected auth failure")
        } catch let error as ProviderError {
            #expect(error.status == .authenticationFailed)
            #expect(error.kind == .unauthorized)
        }
    }

    @Test func malformedJSONMapsToUnavailable() async throws {
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data("not json".utf8)))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected unavailable")
        } catch let error as ProviderError {
            #expect(error.status == .unavailable)
            #expect(error.kind == .invalidResponse)
        }
    }

    @Test func timeoutIsRetryableAndUnavailable() async throws {
        let client = StubHTTPClient(error: URLError(.timedOut))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected timeout")
        } catch let error as ProviderError {
            #expect(error.kind == .timeout)
            #expect(error.status == .unavailable)
            #expect(error.isRetryable)
        }
    }

    @Test func http500IsRetryable() async throws {
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 503, data: Data()))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected http error")
        } catch let error as ProviderError {
            #expect(error.status == .unavailable)
            #expect(error.isRetryable)
        }
    }
}
