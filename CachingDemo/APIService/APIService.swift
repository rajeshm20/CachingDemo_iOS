//
//  APIService.swift
//  CachingDemo
//
//  Talks to https://jsonplaceholder.typicode.com and routes every request through
//  CacheManager according to whichever CachePolicy the UI has selected.
//
//  There's actually a THIRD cache tier at play here too, below our own: URLCache,
//  configured on the URLSession below, which caches raw HTTP responses according
//  to the server's Cache-Control headers. It's a nice illustration that caching
//  in an app is usually a stack of layers, not a single mechanism.
//

import Foundation

enum NetworkError: Error, LocalizedError {
    case badStatus(Int)
    case decoding(Error)

    var errorDescription: String? {
        switch self {
        case .badStatus(let code): return "Server returned status \(code)."
        case .decoding(let error): return "Failed to decode response: \(error.localizedDescription)"
        }
    }
}

actor APIService {
    static let shared = APIService()

    private let session: URLSession
    private let cache = CacheManager.shared

    /// How long an entry is considered fresh for the "Cache First" / "Network First" strategies.
    /// Kept short (30s) purely so you can watch entries expire live in the demo without waiting around.
    private let ttl: TimeInterval = 30

    private init() {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 10 * 1024 * 1024,
                                    diskCapacity: 50 * 1024 * 1024,
                                    directory: nil)
        config.requestCachePolicy = .useProtocolCachePolicy
        session = URLSession(configuration: config)
    }

    // MARK: - Public API

    func fetchPosts(policy: CachePolicy) async throws -> (value: [Post], source: CacheSource) {
        try await fetch(key: "posts", url: endpoint("posts"), policy: policy)
    }

    func fetchPost(id: Int, policy: CachePolicy) async throws -> (value: Post, source: CacheSource) {
        try await fetch(key: "post_\(id)", url: endpoint("posts/\(id)"), policy: policy)
    }

    func fetchUsers(policy: CachePolicy) async throws -> (value: [User], source: CacheSource) {
        try await fetch(key: "users", url: endpoint("users"), policy: policy)
    }

    func fetchUser(id: Int, policy: CachePolicy) async throws -> (value: User, source: CacheSource) {
        try await fetch(key: "user_\(id)", url: endpoint("users/\(id)"), policy: policy)
    }

    // MARK: - Strategy dispatch

    private func fetch<T: Codable>(key: String, url: URL, policy: CachePolicy) async throws -> (value: T, source: CacheSource) {
        switch policy {

        case .networkOnly:
            let value: T = try await request(url)
            try? await cache.store(value, forKey: key)
            await recordFetch()
            return (value, .network)

        case .cacheFirst:
            let cached = await cache.value(T.self, forKey: key, maxAge: ttl)
                if let value = await cached.value {
                return (value, cached.source)
            }
            let value: T = try await request(url)
            try? await cache.store(value, forKey: key)
            await recordFetch()
            return (value, .network)

        case .networkFirst:
            do {
                let value: T = try await request(url)
                try? await cache.store(value, forKey: key)
                await recordFetch()
                return (value, .network)
            } catch {
                // Offline-support fallback: accept any cached copy regardless of age.
                let cached = await cache.value(T.self, forKey: key, maxAge: .greatestFiniteMagnitude)
                if let value = await cached.value {
                    return (value, cached.source)
                }
                throw error
            }

        case .staleWhileRevalidate:
            if let stale: T = await cache.staleValue(T.self, forKey: key) {
                // Fire-and-forget background refresh; the UI already has data to show.
                Task { [cache] in
                    if let fresh: T = try? await self.request(url) {
                        try? await cache.store(fresh, forKey: key)
                        await self.recordFetch()
                    }
                }
                return (stale, .disk)
            }
            let value: T = try await request(url)
            try? await cache.store(value, forKey: key)
            await recordFetch()
            return (value, .network)
        }
    }

    // MARK: - Networking primitive

    private func request<T: Codable>(_ url: URL) async throws -> T {
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NetworkError.badStatus(http.statusCode)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw NetworkError.decoding(error)
        }
    }

    private func recordFetch() async {
        await cache.recordNetworkFetch()
    }

    private func endpoint(_ path: String) -> URL {
        URL(string: "https://jsonplaceholder.typicode.com/\(path)")!
    }
}
