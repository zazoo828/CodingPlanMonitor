import Foundation
import Testing
@testable import CodingPlanMonitorCore

@Suite struct MiniMaxProviderTests {
    private let fixedNow = Date(timeIntervalSince1970: 1_798_259_529)

    private func makeProvider(_ client: StubHTTPClient) -> MiniMaxProvider {
        let now = fixedNow
        return MiniMaxProvider(apiKey: "test-key", region: .china, httpClient: client, now: { now })
    }

    @Test func parsesPercentageWindowsFromOfficialMPlanResponse() async throws {
        let data = try loadFixture("minimax_remains_percent")
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: data))
        let quota = try await makeProvider(client).fetchQuota()

        #expect(quota.providerID == "minimax")
        #expect(quota.planName == "M Plan")
        #expect(quota.status == .normal)
        #expect(quota.dimensions.count == 2)

        let five = try #require(quota.dimensions.first { $0.kind == .fiveHour })
        #expect(five.id == "minimax.five_hour")
        #expect(abs((five.usedPercent ?? -1) - 0) < 0.001)
        #expect(abs((five.remainingPercent ?? -1) - 100) < 0.001)
        #expect(five.resetAt == Date(timeIntervalSince1970: 1_798_276_927.004))
        // The official M Plan API has no absolute counts: never invent them.
        #expect(five.total == nil)
        #expect(five.used == nil)
        #expect(five.remaining == nil)

        let weekly = try #require(quota.dimensions.first { $0.kind == .weekly })
        #expect(weekly.id == "minimax.weekly")
        #expect(abs((weekly.usedPercent ?? -1) - 26) < 0.001)
        #expect(abs((weekly.remainingPercent ?? -1) - 74) < 0.001)
        #expect(weekly.resetAt == Date(timeIntervalSince1970: 1_798_689_829.175))

        let request = try #require(client.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(request.url?.absoluteString ==
                "https://api.minimax.cn/backend/account/token_plan/remains_percent")
    }

    @Test func weeklyStatusThreeIsHidden() async throws {
        let data = try modifiedFixture("minimax_remains_percent",
                                       replacing: "\"current_weekly_status\": 1",
                                       with: "\"current_weekly_status\": 3")
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: data))
        let quota = try await makeProvider(client).fetchQuota()

        #expect(quota.dimensions.count == 1)
        #expect(quota.dimensions.first?.kind == .fiveHour)
    }

    @Test func weeklyStatusTwoIsTreatedAsExhausted() async throws {
        let data = try modifiedFixture("minimax_remains_percent",
                                       replacing: "\"current_weekly_status\": 1",
                                       with: "\"current_weekly_status\": 2")
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: data))
        let quota = try await makeProvider(client).fetchQuota()
        let weekly = try #require(quota.dimensions.first { $0.kind == .weekly })
        #expect(abs((weekly.usedPercent ?? -1) - 100) < 0.001)
        #expect(abs((weekly.remainingPercent ?? -1) - 0) < 0.001)
    }

    @Test func businessError1016MapsToAuthenticationFailed() async throws {
        let body = Data(#"{"base_resp":{"status_code":1016,"status_msg":"invalid api key"}}"#.utf8)
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: body))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected auth failure")
        } catch let error as ProviderError {
            #expect(error.status == .authenticationFailed)
        }
    }

    @Test func legacyRemainingPercentFieldsAreUsedAsFallback() async throws {
        let json = """
        {"base_resp":{"status_code":0},"model_remains":[{"model_name":"general",
          "current_interval_remaining_percent":99,
          "current_weekly_remaining_percent":73,
          "current_interval_status":1,"current_weekly_status":1}]}
        """
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data(json.utf8)))
        let quota = try await makeProvider(client).fetchQuota()
        let five = try #require(quota.dimensions.first { $0.kind == .fiveHour })
        #expect(abs((five.remainingPercent ?? -1) - 99) < 0.001)
        #expect(abs((five.usedPercent ?? -1) - 1) < 0.001)
    }

    @Test func missingGeneralPoolIsUnavailable() async throws {
        let json = #"{"base_resp":{"status_code":0},"model_remains":[{"model_name":"video"}]}"#
        let client = StubHTTPClient(response: HTTPResponse(statusCode: 200, data: Data(json.utf8)))
        do {
            _ = try await makeProvider(client).fetchQuota()
            Issue.record("expected invalid response")
        } catch let error as ProviderError {
            #expect(error.status == .unavailable)
            #expect(error.kind == .invalidResponse)
        }
    }
}
