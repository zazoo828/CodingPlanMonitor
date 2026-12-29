import Foundation
import SQLite3

public enum QuotaDatabaseError: Error, Equatable, CustomStringConvertible {
    case open(String)
    case exec(String)
    case prepare(String)

    public var description: String {
        switch self {
        case .open(let message): return "QuotaDatabase open: \(message)"
        case .exec(let message): return "QuotaDatabase exec: \(message)"
        case .prepare(let message): return "QuotaDatabase prepare: \(message)"
        }
    }
}

/// A point of quota history loaded from SQLite.
public struct QuotaHistoryPoint: Identifiable, Equatable, Sendable {
    public let id: Int64
    public let providerID: String
    public let dimensionID: String
    public let name: String
    public let kind: String?
    public let capturedAt: Date
    public let total: Double?
    public let used: Double?
    public let remaining: Double?
    public let remainingPercent: Double?
    public let usedPercent: Double?
    public let resetAt: Date?

    public init(id: Int64, providerID: String, dimensionID: String, name: String, kind: String?,
                capturedAt: Date, total: Double?, used: Double?, remaining: Double?,
                remainingPercent: Double?, usedPercent: Double?, resetAt: Date?) {
        self.id = id
        self.providerID = providerID
        self.dimensionID = dimensionID
        self.name = name
        self.kind = kind
        self.capturedAt = capturedAt
        self.total = total
        self.used = used
        self.remaining = remaining
        self.remainingPercent = remainingPercent
        self.usedPercent = usedPercent
        self.resetAt = resetAt
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// SQLite-backed quota history store (see spec §7: provider, dimension, total, remaining,
/// usage percent, captured time, reset time).
public final class QuotaDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSLock()
    public let path: String

    public init(path: String) throws {
        self.path = path
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(path, &handle, flags, nil) != SQLITE_OK {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "unable to open"
            if let handle { sqlite3_close(handle) }
            throw QuotaDatabaseError.open(message)
        }
        self.db = handle
        try migrate()
    }

    public convenience init(url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try self.init(path: url.path)
    }

    public static func defaultDatabaseURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("CodingPlanMonitor/quota.sqlite3")
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    private func migrate() throws {
        try exec("""
        CREATE TABLE IF NOT EXISTS quota_snapshots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            provider_id TEXT NOT NULL,
            plan_name TEXT,
            fetched_at REAL NOT NULL,
            status TEXT NOT NULL,
            message TEXT,
            raw_json TEXT
        );
        CREATE TABLE IF NOT EXISTS quota_dimensions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            snapshot_id INTEGER NOT NULL REFERENCES quota_snapshots(id) ON DELETE CASCADE,
            dimension_id TEXT NOT NULL,
            name TEXT NOT NULL,
            kind TEXT,
            unit TEXT,
            total REAL,
            used REAL,
            remaining REAL,
            used_percent REAL,
            remaining_percent REAL,
            reset_at REAL,
            expires_at REAL
        );
        CREATE INDEX IF NOT EXISTS idx_dimensions_dim_time
            ON quota_dimensions(dimension_id, snapshot_id);
        CREATE INDEX IF NOT EXISTS idx_snapshots_provider_time
            ON quota_snapshots(provider_id, fetched_at);
        """)
    }

    private func exec(_ sql: String) throws {
        var error: UnsafeMutablePointer<CChar>?
        let rc = sql.withCString { sqlite3_exec(db, $0, nil, nil, &error) }
        if rc != SQLITE_OK {
            let message = error.map { String(cString: $0) } ?? "sqlite3 error \(rc)"
            if let error { sqlite3_free(error) }
            throw QuotaDatabaseError.exec(message)
        }
    }

    /// Insert one snapshot + all its dimensions; returns the snapshot row id.
    @discardableResult
    public func insert(snapshot: ProviderQuota) throws -> Int64 {
        lock.lock()
        defer { lock.unlock() }

        try exec("BEGIN IMMEDIATE")
        do {
            var stmt: OpaquePointer?
            let sql = """
            INSERT INTO quota_snapshots(provider_id, plan_name, fetched_at, status, message, raw_json)
            VALUES (?, ?, ?, ?, ?, ?)
            """
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                throw QuotaDatabaseError.prepare(errorMessage())
            }
            defer { sqlite3_finalize(stmt) }

            bindText(stmt, 1, snapshot.providerID)
            bindText(stmt, 2, snapshot.planName)
            sqlite3_bind_double(stmt, 3, snapshot.fetchedAt.timeIntervalSince1970)
            bindText(stmt, 4, snapshot.status.rawValue)
            bindText(stmt, 5, snapshot.message)
            bindText(stmt, 6, snapshot.rawText)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw QuotaDatabaseError.exec(errorMessage())
            }
            let snapshotID = sqlite3_last_insert_rowid(db)

            for dimension in snapshot.dimensions {
                try insertDimension(snapshotID: snapshotID, dimension: dimension)
            }
            try exec("COMMIT")
            return snapshotID
        } catch {
            try? exec("ROLLBACK")
            throw error
        }
    }

    private func insertDimension(snapshotID: Int64, dimension: QuotaDimension) throws {
        let sql = """
        INSERT INTO quota_dimensions(
            snapshot_id, dimension_id, name, kind, unit, total, used, remaining,
            used_percent, remaining_percent, reset_at, expires_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw QuotaDatabaseError.prepare(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_int64(stmt, 1, snapshotID)
        bindText(stmt, 2, dimension.id)
        bindText(stmt, 3, dimension.name)
        bindText(stmt, 4, dimension.kind?.rawValue)
        bindText(stmt, 5, dimension.unit)
        bindDouble(stmt, 6, dimension.total)
        bindDouble(stmt, 7, dimension.used)
        bindDouble(stmt, 8, dimension.remaining)
        bindDouble(stmt, 9, dimension.usedPercent)
        bindDouble(stmt, 10, dimension.remainingPercent)
        bindDate(stmt, 11, dimension.resetAt)
        bindDate(stmt, 12, dimension.expiresAt)

        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw QuotaDatabaseError.exec(errorMessage())
        }
    }

    /// History points, oldest first (suitable for charting).
    public func history(providerID: String? = nil, dimensionID: String? = nil,
                        limit: Int = 1000) throws -> [QuotaHistoryPoint] {
        lock.lock()
        defer { lock.unlock() }

        var sql = """
        SELECT d.id, s.provider_id, d.dimension_id, d.name, d.kind, s.fetched_at,
               d.total, d.used, d.remaining, d.remaining_percent, d.used_percent, d.reset_at
        FROM quota_dimensions d JOIN quota_snapshots s ON s.id = d.snapshot_id
        WHERE 1 = 1
        """
        var binds: [String] = []
        if let providerID {
            sql += " AND s.provider_id = ?"
            binds.append(providerID)
        }
        if let dimensionID {
            sql += " AND d.dimension_id = ?"
            binds.append(dimensionID)
        }
        sql += " ORDER BY s.fetched_at ASC, d.id ASC LIMIT ?"

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw QuotaDatabaseError.prepare(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        for (i, value) in binds.enumerated() {
            bindText(stmt, Int32(i + 1), value)
        }
        sqlite3_bind_int(stmt, Int32(binds.count + 1), Int32(limit))

        var points: [QuotaHistoryPoint] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let id = sqlite3_column_int64(stmt, 0)
            let provider = columnText(stmt, 1) ?? ""
            let dimID = columnText(stmt, 2) ?? ""
            let name = columnText(stmt, 3) ?? ""
            let kind = columnText(stmt, 4)
            let capturedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 5))
            points.append(QuotaHistoryPoint(
                id: id,
                providerID: provider,
                dimensionID: dimID,
                name: name,
                kind: kind,
                capturedAt: capturedAt,
                total: columnDouble(stmt, 6),
                used: columnDouble(stmt, 7),
                remaining: columnDouble(stmt, 8),
                remainingPercent: columnDouble(stmt, 9),
                usedPercent: columnDouble(stmt, 10),
                resetAt: columnDate(stmt, 11)
            ))
        }
        return points
    }

    public func snapshotCount() throws -> Int {
        lock.lock()
        defer { lock.unlock() }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM quota_snapshots", -1, &stmt, nil) == SQLITE_OK else {
            throw QuotaDatabaseError.prepare(errorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int64(stmt, 0)) : 0
    }

    public func deleteAll() throws {
        lock.lock()
        defer { lock.unlock() }
        try exec("DELETE FROM quota_dimensions; DELETE FROM quota_snapshots;")
    }

    // MARK: - SQLite helpers

    private func errorMessage() -> String {
        db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown sqlite error"
    }

    private func bindText(_ stmt: OpaquePointer?, _ index: Int32, _ value: String?) {
        if let value {
            _ = value.withCString { sqlite3_bind_text(stmt, index, $0, -1, sqliteTransient) }
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private func bindDouble(_ stmt: OpaquePointer?, _ index: Int32, _ value: Double?) {
        if let value { sqlite3_bind_double(stmt, index, value) }
        else { sqlite3_bind_null(stmt, index) }
    }

    private func bindDate(_ stmt: OpaquePointer?, _ index: Int32, _ value: Date?) {
        bindDouble(stmt, index, value?.timeIntervalSince1970)
    }

    private func columnText(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL,
              let pointer = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: pointer)
    }

    private func columnDouble(_ stmt: OpaquePointer?, _ index: Int32) -> Double? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(stmt, index)
    }

    private func columnDate(_ stmt: OpaquePointer?, _ index: Int32) -> Date? {
        columnDouble(stmt, index).map(Date.init(timeIntervalSince1970:))
    }
}
