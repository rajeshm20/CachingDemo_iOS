//
//  CachePolicy.swift
//  CachingDemo
//
//  The four strategies the demo exercises. Each screen in the app lets you
//  pick one so you can *see* the behavioral difference, not just read about it.
//

import Foundation

enum CachePolicy: String, CaseIterable, Identifiable {
    /// Return cached data if present and unexpired; only hit the network on a miss.
    case cacheFirst = "Cache First"

    /// Always hit the network; fall back to cache only if the network fails
    /// (offline support). Successful responses refresh the cache.
    case networkFirst = "Network First"

    /// Return cache immediately (even if stale) for a snappy UI, then silently
    /// refresh from the network in the background and update the UI when it lands.
    case staleWhileRevalidate = "Stale-While-Revalidate"

    /// Ignore the cache entirely — every call is a fresh network round trip.
    /// Included so you can toggle it and *feel* the difference in latency.
    case networkOnly = "No Cache (Baseline)"

    var id: String { rawValue }

    var explanation: String {
        switch self {
        case .cacheFirst:
            return "Checks memory, then disk, then network. Fast after the first load; can show stale data until it expires."
        case .networkFirst:
            return "Always tries the network first for freshness; falls back to cache if the network fails."
        case .staleWhileRevalidate:
            return "Shows cached data instantly, then quietly refreshes in the background — best perceived performance."
        case .networkOnly:
            return "No caching at all. Every screen load pays the full network cost, like the app in the article before it had a caching layer."
        }
    }
}
