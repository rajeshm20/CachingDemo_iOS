//
//  RootTabView.swift
//  CachingDemo
//

import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            PostListView()
                .tabItem { Label("Posts", systemImage: "list.bullet") }

            CacheStatsView()
                .tabItem { Label("Cache Stats", systemImage: "chart.bar.fill") }
        }
    }
}

#Preview {
    RootTabView()
}
