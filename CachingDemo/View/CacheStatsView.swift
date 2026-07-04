//
//  CacheStatsView.swift
//  CachingDemo
//
//  A debug panel making the invisible visible: how many lookups hit memory vs.
//  disk vs. the network, and how big the on-disk cache has grown.
//

import SwiftUI
import Combine

struct CacheStatsView: View {
    @State private var stats = CacheStats()
    @State private var diskBytes: Int64 = 0
    @State private var refreshTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            List {
                Section("Lookup Breakdown") {
                    StatRow(label: "Memory hits", value: stats.memoryHits, color: .green)
                    StatRow(label: "Disk hits", value: stats.diskHits, color: .blue)
                    StatRow(label: "Network fetches", value: stats.networkFetches, color: .orange)
                    StatRow(label: "Misses", value: stats.misses, color: .gray)
                }

                Section("Efficiency") {
                    HStack {
                        Text("Cache hit rate")
                        Spacer()
                        Text(String(format: "%.0f%%", stats.hitRate * 100))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    HStack {
                        Text("Disk cache size")
                        Spacer()
                        Text(formattedBytes(diskBytes))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                Section {
                    Button(role: .destructive) {
                        Task {
                            await CacheManager.shared.clearAll()
                            await ImageCache.shared.clearAll()
                            await refresh()
                        }
                    } label: {
                        Label("Clear all caches", systemImage: "trash")
                    }
                }

                Section("Why this matters") {
                    Text("Every green (Memory) or blue (Disk) hit here is a network request the user's data plan and battery never had to pay for. Switch the policy on the Posts tab and watch how these numbers respond.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Cache Stats")
            .task { await refresh() }
            .onReceive(refreshTimer) { _ in Task { await refresh() } }
        }
    }

    private func refresh() async {
        stats = await CacheManager.shared.currentStats()
        diskBytes = await CacheManager.shared.diskUsageBytes()
    }

    private func formattedBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private struct StatRow: View {
    let label: String
    let value: Int
    let color: Color

    var body: some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
            Spacer()
            Text("\(value)").monospacedDigit().foregroundStyle(.secondary)
        }
    }
}

#Preview {
    CacheStatsView()
}
