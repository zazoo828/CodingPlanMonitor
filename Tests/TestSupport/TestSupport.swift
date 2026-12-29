import Foundation
@testable import CodingPlanMonitorCore

enum TestSupportError: Error {
    case missingFixture(String)
}

final class StubHTTPClient: HTTPClient, @unchecked Sendable {
    var response: HTTPResponse?
    var error: Error?
    private(set) var requests: [URLRequest] = []

    init(response: HTTPResponse) {
        self.response = response
    }

    init(error: Error) {
        self.error = error
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        requests.append(request)
        if let error { throw error }
        guard let response else { throw URLError(.badServerResponse) }
        return response
    }
}

func loadFixture(_ name: String) throws -> Data {
    guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else {
        throw TestSupportError.missingFixture(name)
    }
    return try Data(contentsOf: url)
}

func modifiedFixture(_ name: String, replacing old: String, with new: String) throws -> Data {
    let text = String(data: try loadFixture(name), encoding: .utf8)!
    return Data(text.replacingOccurrences(of: old, with: new).utf8)
}
