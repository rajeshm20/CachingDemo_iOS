//
//  CacheManager.swift
//  CachingDemo
//
//  A generic, thread-safe, two-tier cache:
//    Tier 1: NSCache in memory   -> fastest, evicted under memory pressure, gone on relaunch
//    Tier 2: JSON files on disk -> survives relaunch, evicted only by TTL or manual clear
//
//  Built as a Swift actor so every read/write is automatically serialized —
//  no locks, no race conditions, safe to call from any number of concurrent tasks.
//

import Foundation

enum CacheSource: String {
    case memory = "Memory"
    case disk = "Disk"
    case network = "Network"
    case miss = "Miss"
}

struct CacheResult<T> {
    let value: T?
    let source: CacheSource
    let isStale: Bool
}

nonisolated struct CacheStats {
    var memoryHits = 0
    var diskHits = 0
    var networkFetches = 0
    var misses = 0

    var totalLookups: Int { memoryHits + diskHits + networkFetches + misses }

    var hitRate: Double {
        let hits = memoryHits + diskHits
        guard totalLookups > 0 else { return 0 }
        return Double(hits) / Double(totalLookups)
    }
}

actor CacheManager {
    static let shared = CacheManager()

    /// NSCache handles eviction under memory pressure for us — that's its whole job.
    private let memoryCache = NSCache<NSString, CacheBox>()
    private let diskDirectory: URL
    private var stats = CacheStats()

    /// NSCache needs a class (not a struct) as its value type.
    private final class CacheBox {
        let payload: Data
        let timestamp: Date
        init(payload: Data, timestamp: Date) {
            self.payload = payload
            self.timestamp = timestamp
        }
    }

    /// What actually gets written to disk: the JSON payload plus when it was cached,
    /// so we can evaluate TTL expiry without touching file system metadata.
    private struct DiskEnvelope: Codable {
        let timestamp: Date
        let payload: Data
    }

    private init() {
        memoryCache.countLimit = 200
        memoryCache.totalCostLimit = 20 * 1024 * 1024 // 20 MB

        let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        diskDirectory = cachesDir.appendingPathComponent("CachingDemo", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Write

    func store<T: Codable>(_ value: T, forKey key: String) throws {
        let payload = try JSONEncoder().encode(value)
        let timestamp = Date()

        memoryCache.setObject(CacheBox(payload: payload, timestamp: timestamp), forKey: key as NSString, cost: payload.count)

        let envelope = DiskEnvelope(timestamp: timestamp, payload: payload)
        let envelopeData = try JSONEncoder().encode(envelope)
        try envelopeData.write(to: fileURL(for: key), options: .atomic)
    }

    // MARK: - Read

    /// Standard cache-aside lookup: respects `maxAge`. Expired entries are treated as a miss
    /// and evicted along the way.
    func value<T: Codable>(_ type: T.Type, forKey key: String, maxAge: TimeInterval) -> CacheResult<T> {
        let now = Date()

        if let box = memoryCache.object(forKey: key as NSString) {
            let age = now.timeIntervalSince(box.timestamp)
            if age <= maxAge, let decoded = try? JSONDecoder().decode(type, from: box.payload) {
                stats.memoryHits += 1
                return CacheResult(value: decoded, source: .memory, isStale: false)
            } else {
                memoryCache.removeObject(forKey: key as NSString)
            }
        }

        let url = fileURL(for: key)
        if let raw = try? Data(contentsOf: url),
           let envelope = try? JSONDecoder().decode(DiskEnvelope.self, from: raw) {
            let age = now.timeIntervalSince(envelope.timestamp)
            if age <= maxAge, let decoded = try? JSONDecoder().decode(type, from: envelope.payload) {
                // Promote back up to memory so the next read is Tier 1.
                memoryCache.setObject(CacheBox(payload: envelope.payload, timestamp: envelope.timestamp), forKey: key as NSString, cost: envelope.payload.count)
                stats.diskHits += 1
                return CacheResult(value: decoded, source: .disk, isStale: false)
            } else {
                try? FileManager.default.removeItem(at: url)
            }
        }

        stats.misses += 1
        return CacheResult(value: nil, source: .miss, isStale: false)
    }

    /// Ignores TTL entirely — used by the stale-while-revalidate strategy to serve
    /// whatever we have instantly while a fresh network fetch happens in parallel.
    func staleValue<T: Codable>(_ type: T.Type, forKey key: String) -> T? {
        if let box = memoryCache.object(forKey: key as NSString),
           let decoded = try? JSONDecoder().decode(type, from: box.payload) {
            return decoded
        }
        let url = fileURL(for: key)
        if let raw = try? Data(contentsOf: url),
           let envelope = try? JSONDecoder().decode(DiskEnvelope.self, from: raw),
           let decoded = try? JSONDecoder().decode(type, from: envelope.payload) {
            return decoded
        }
        return nil
    }

    // MARK: - Bookkeeping

    func recordNetworkFetch() {
        stats.networkFetches += 1
    }

    func currentStats() -> CacheStats {
        stats
    }

    func resetStats() {
        stats = CacheStats()
    }

    func diskUsageBytes() -> Int64 {
        guard let files = try? FileManager.default.contentsOfDirectory(at: diskDirectory, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        return files.reduce(Int64(0)) { total, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            return total + Int64(size)
        }
    }

    func clearAll() {
        memoryCache.removeAllObjects()
        if let files = try? FileManager.default.contentsOfDirectory(at: diskDirectory, includingPropertiesForKeys: nil) {
            for file in files {
                try? FileManager.default.removeItem(at: file)
            }
        }
        resetStats()
    }

    // MARK: - Private

    private func fileURL(for key: String) -> URL {
        // JSONPlaceholder-derived keys ("posts", "post_1", "user_3") are already
        // filesystem-safe; this guard just protects against anything unexpected.
        let safeName = key.replacingOccurrences(of: "/", with: "_")
        return diskDirectory.appendingPathComponent(safeName + ".json")
    }
}
