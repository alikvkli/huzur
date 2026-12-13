import Darwin
import Foundation

public struct DhikrHistoryEntry: Codable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public fileprivate(set) var count: Int
}

public struct DhikrHistoryDay: Identifiable, Sendable {
    public var id: Date { date }
    public let date: Date
    public let entries: [DhikrHistoryEntry]
    public var total: Int { entries.reduce(0) { $0 + $1.count } }
}

private typealias DhikrHistoryRecords = [DayKey: [UUID: DhikrHistoryEntry]]

public struct DhikrHistory: Sendable {
    public let calendar: Calendar
    public var today: Int { day(on: now).total }
    /// The total for the retained local days.
    public var total: Int {
        records.values.joined().reduce(0) { $0 + $1.value.count }
    }

    public var thisWeek: Int {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return today }
        let count = (calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: now)).day ?? 0) + 1
        return lastDays(count).reduce(0) { $0 + $1.total }
    }

    /// A current streak can end yesterday while today is still in progress.
    public var streak: Int {
        let days = lastDays(DhikrHistoryStore.retentionDays).reversed()
        return days.dropFirst(today == 0 ? 1 : 0).prefix { $0.total > 0 }.count
    }

    private let records: DhikrHistoryRecords
    private let now: Date

    fileprivate init(records: DhikrHistoryRecords, now: Date, calendar: Calendar) {
        self.records = records
        self.now = now
        self.calendar = calendar
    }

    /// Oldest to newest, including days without a count.
    public func lastDays(_ count: Int) -> [DhikrHistoryDay] {
        let length = min(max(0, count), DhikrHistoryStore.retentionDays)
        return (0..<length).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: now).map(day(on:))
        }
    }

    private func day(on date: Date) -> DhikrHistoryDay {
        let entries = records[DayKey(date: date, timeZone: calendar.timeZone), default: [:]]
        return DhikrHistoryDay(date: calendar.startOfDay(for: date), entries: Array(entries.values))
    }
}

public struct DhikrHistoryStore: Sendable {
    public static let retentionDays = 365
    private let directory: URL

    public init() {
        let fileManager = FileManager.default
        let base = fileManager.containerURL(forSecurityApplicationGroupIdentifier: SettingsStore.appGroup)
            ?? URL.applicationSupportDirectory
        self.init(directory: base.appendingPathComponent("DhikrHistory", isDirectory: true))
    }

    public init(directory: URL) {
        self.directory = directory
    }

    public func load(now: Date = .now, calendar: Calendar = .autoupdatingCurrent) throws -> DhikrHistory {
        let calendar = Self.civilCalendar(using: calendar)
        return try withLock {
            var records = try read()
            if prune(&records, now: now, calendar: calendar) { try write(records) }
            return DhikrHistory(records: records, now: now, calendar: calendar)
        }
    }

    public func clear() throws {
        try withLock {
            do {
                try FileManager.default.removeItem(at: recordsURL)
            } catch CocoaError.fileNoSuchFile {
                return
            }
        }
    }

    func record(_ dhikr: Dhikr, at date: Date, calendar: Calendar) throws {
        let calendar = Self.civilCalendar(using: calendar)
        try withLock {
            var records = try read()
            let key = DayKey(date: date, timeZone: calendar.timeZone)
            let existing = records[key]?[dhikr.id]?.count ?? 0
            records[key, default: [:]][dhikr.id] = DhikrHistoryEntry(
                id: dhikr.id, name: dhikr.name, count: existing + 1
            )
            prune(&records, now: date, calendar: calendar)
            try write(records)
        }
    }

    private static func civilCalendar(using calendar: Calendar) -> Calendar {
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = calendar.timeZone
        civil.firstWeekday = calendar.firstWeekday
        civil.minimumDaysInFirstWeek = calendar.minimumDaysInFirstWeek
        return civil
    }

    @discardableResult
    private func prune(_ records: inout DhikrHistoryRecords, now: Date, calendar: Calendar) -> Bool {
        guard let oldest = calendar.date(byAdding: .day, value: 1 - Self.retentionDays, to: now) else {
            return false
        }
        let cutoff = DayKey(date: oldest, timeZone: calendar.timeZone)
        let expired = records.keys.filter { $0 < cutoff }
        for day in expired { records.removeValue(forKey: day) }
        return !expired.isEmpty
    }

    private var recordsURL: URL { directory.appendingPathComponent("history.v1.json") }

    private func read() throws -> DhikrHistoryRecords {
        do {
            return try JSONDecoder().decode(DhikrHistoryRecords.self, from: Data(contentsOf: recordsURL))
        } catch CocoaError.fileReadNoSuchFile {
            return [:]
        }
    }

    private func write(_ records: DhikrHistoryRecords) throws {
        try JSONEncoder().encode(records).write(to: recordsURL, options: .atomic)
    }

    /// The app and widget both write. Keep a separate lock file so an atomic replacement
    /// of the records file does not change the inode on which the processes synchronize.
    private func withLock<T>(_ body: () throws -> T) throws -> T {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var deviceDirectory = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try deviceDirectory.setResourceValues(values)
        }
        let lockFile = directory.appendingPathComponent("history.lock")
        let descriptor = open(lockFile.path, O_CREAT | O_RDWR | O_CLOEXEC, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(descriptor) }
        while flock(descriptor, LOCK_EX) != 0 {
            guard errno == EINTR else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        }
        return try body()
    }
}
