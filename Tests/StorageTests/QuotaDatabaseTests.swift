import Foundation
import Testing
@testable import CodingPlanMonitorCore

private func snapshot(
    provider: String,
    at: Date,
    dimensions: [QuotaDimension]
) -> ProviderQuota {
    ProviderQuota(providerID: provider, planName: "pro", dimensions: dimensions,
                  fetchedAt: at, status: .normal, message: nil, rawPayload: Data("{}".utf8))
}

private func dimension(
    id: String,
    remaining: Double,
    total: Double = 100,
    at: Date = Date(timeIntervalSince1970: 1_798_259_529)
) -> QuotaDimension {
    QuotaDimension(id: id, name: "5 小时窗口", kind: .fiveHour, unit: "credits",
                   total: total, used: total - remaining, remaining: remaining,
                   remainingPercent: remaining / total * 100, usedPercent: (total - remaining) / total * 100,
                   resetAt: at.addingTimeInterval(3600))
}

@Suite struct QuotaDatabaseTests {
    @Test func insertStoresRequiredHistoryFields() throws {
        let db = try QuotaDatabase(path: ":memory:")
        let when = Date(timeIntervalSince1970: 1_798_259_529)
        let quota = snapshot(provider: "glm", at: when, dimensions: [dimension(id: "glm.five_hour", remaining: 80)])

        let id = try db.insert(snapshot: quota)
        #expect(id > 0)
        #expect(try db.snapshotCount() == 1)

        let points = try db.history()
        #expect(points.count == 1)
        let point = try #require(points.first)
        #expect(point.providerID == "glm")
        #expect(point.dimensionID == "glm.five_hour")
        #expect(point.total == 100)
        #expect(point.remaining == 80)
        #expect(point.remainingPercent == 80)
        #expect(point.capturedAt == when)
        #expect(point.resetAt == when.addingTimeInterval(3600))
    }

    @Test func historyFiltersByProviderAndDimension() throws {
        let db = try QuotaDatabase(path: ":memory:")
        try db.insert(snapshot: snapshot(provider: "glm", at: Date(timeIntervalSince1970: 1),
                                         dimensions: [dimension(id: "glm.five_hour", remaining: 80),
                                                      dimension(id: "glm.weekly", remaining: 60)]))
        try db.insert(snapshot: snapshot(provider: "minimax", at: Date(timeIntervalSince1970: 2),
                                         dimensions: [dimension(id: "minimax.five_hour", remaining: 90)]))

        #expect(try db.history(providerID: "glm").count == 2)
        #expect(try db.history(dimensionID: "glm.weekly").count == 1)
        #expect(try db.history(providerID: "minimax").first?.providerID == "minimax")
    }

    @Test func dataSurvivesReopenAndCanBeDeleted() throws {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("cpm-test-\(UUID().uuidString).sqlite3").path
        defer { try? FileManager.default.removeItem(atPath: path) }

        var db: QuotaDatabase? = try QuotaDatabase(path: path)
        try db?.insert(snapshot: snapshot(provider: "glm", at: Date(timeIntervalSince1970: 1),
                                          dimensions: [dimension(id: "glm.five_hour", remaining: 50)]))
        db = nil

        let reopened = try QuotaDatabase(path: path)
        #expect(try reopened.snapshotCount() == 1)
        try reopened.deleteAll()
        #expect(try reopened.snapshotCount() == 0)
    }

    @Test func repositoryRecordAllWritesAllSnapshots() throws {
        let repo = QuotaRepository(database: try QuotaDatabase(path: ":memory:"))
        let ids = try repo.recordAll([
            snapshot(provider: "glm", at: Date(timeIntervalSince1970: 1),
                     dimensions: [dimension(id: "glm.five_hour", remaining: 50)]),
            snapshot(provider: "minimax", at: Date(timeIntervalSince1970: 2),
                     dimensions: [dimension(id: "minimax.five_hour", remaining: 70)]),
        ])
        #expect(ids.count == 2)
        #expect(try repo.snapshotCount() == 2)
        #expect(try repo.history().count == 2)
    }
}
