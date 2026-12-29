import Foundation
import Testing
@testable import CodingPlanMonitorCore

@Suite struct StepProviderTests {
    private let fixedNow = Date(timeIntervalSince1970: 1_798_259_529)

    private func makeProvider(_ client: StubHTTPClient) -> StepProvider {
        let now = fixedNow
        return StepProvider(apiKey: "test-key", httpClient: client, now: { now })
    }

    @Test func parsesCreditBucketResponse() async throws {
        let data = try loadFixture("stepfun_usage")
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: data))
        let quota = try await makeProvider(client).fetchQuota()

        #expect(quota.providerID == "stepfun")
        #expect(quota.planName == "Token-Max-月付")
        #expect(quota.status == .normal)
        #expect(quota.dimensions.count == 1)

        let dim = try #require(quota.dimensions.first)
        #expect(dim.id == "stepfun.subscription")
        #expect(dim.name == "Step Plan 额度")
        #expect(dim.kind == .monthly)
        #expect(dim.unit == "credits")
        #expect(abs((dim.total ?? -1) - 20_000_000_000) < 0.001)
        #expect(abs((dim.remaining ?? -1) - 15_454_210_043) < 0.001)
        #expect(abs((dim.used ?? -1) - 4_545_789_957) < 0.001)
        #expect(abs((dim.usedPercent ?? -1) - 22.728949785) < 0.0001)
        #expect(abs((dim.remainingPercent ?? -1) - 77.271050215) < 0.0001)
        #expect(dim.resetAt == nil)
        #expect(dim.expiresAt == Date(timeIntervalSince1970: 1_800_179_139))

        let request = try #require(client.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(request.url?.absoluteString == "https://api.stepfun.com/step_plan/v1/usage")
    }

    @Test func allowedFalseIsUnavailable() async throws {
        let json = #"{"quota":{"state":"known","allowed":false,"reason":"no_subscription","credit_buckets":[]}}"#
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data(json.utf8)))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected unavailable")
        } catch let error as ProviderError {
            #expect(error.status == .unavailable)
            #expect(error.kind == .businessError)
        }
    }

    @Test func emptyCreditBucketsIsInvalidResponse() async throws {
        let json = #"{"quota":{"state":"known","allowed":true,"credit_buckets":[]}}"#
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data(json.utf8)))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected invalid response")
        } catch let error as ProviderError {
            #expect(error.status == .unavailable)
            #expect(error.kind == .invalidResponse)
        }
    }

    @Test func http401MapsToAuthenticationFailed() async throws {
        let body = Data(#"{"error":{"message":"Incorrect API key provided","type":"invalid_api_key"}}"#.utf8)
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 401, data: body))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected auth failure")
        } catch let error as ProviderError {
            #expect(error.status == .authenticationFailed)
        }
    }

    @Test func malformedJSONMapsToUnavailable() async throws {
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data("oops".utf8)))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected unavailable")
        } catch let error as ProviderError {
            #expect(error.status == .unavailable)
        }
    }
}
