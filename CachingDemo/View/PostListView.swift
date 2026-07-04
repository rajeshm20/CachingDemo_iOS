//
//  PostListView.swift
//  CachingDemo
//

import SwiftUI

struct PostListView: View {
    @StateObject private var viewModel = PostListViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                policyPicker
                statusBar
                Divider()
                content
            }
            .navigationTitle("JSONPlaceholder Posts")
            .task { await viewModel.load() }
            .refreshable { await viewModel.forceRefresh() }
        }
    }

    private var policyPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("Cache Policy", selection: $viewModel.policy) {
                ForEach(CachePolicy.allCases) { policy in
                    Text(policy.rawValue).tag(policy)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: viewModel.policy) { _, _ in
                Task { await viewModel.load() }
            }

            Text(viewModel.policy.explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding([.horizontal, .top])
    }

    private var statusBar: some View {
        HStack {
            SourceBadge(source: viewModel.lastSource)
            Spacer()
            if let duration = viewModel.lastLoadDuration {
                Text(String(format: "%.0f ms", duration * 1000))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.posts.isEmpty {
            Spacer()
            ProgressView("Loading…")
            Spacer()
        } else if let error = viewModel.errorMessage, viewModel.posts.isEmpty {
            Spacer()
            VStack(spacing: 8) {
                Image(systemName: "wifi.slash").font(.largeTitle).foregroundStyle(.secondary)
                Text(error).font(.callout).multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            .padding()
            Spacer()
        } else {
            List(viewModel.posts) { post in
                NavigationLink(value: post) {
                    PostRow(post: post, user: viewModel.user(for: post))
                }
            }
            .listStyle(.plain)
            .navigationDestination(for: Post.self) { post in
                PostDetailView(post: post, policy: viewModel.policy)
            }
        }
    }
}

private struct PostRow: View {
    let post: Post
    let user: User?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let user {
                CachedAsyncImage(url: user.avatarURL)
                    .frame(width: 44, height: 44)
                    .clipShape(Circle())
            } else {
                Circle().fill(.quaternary).frame(width: 44, height: 44)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(post.title.capitalized)
                    .font(.headline)
                    .lineLimit(2)
                if let user {
                    Text(user.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct SourceBadge: View {
    let source: CacheSource

    private var color: Color {
        switch source {
        case .memory: return .green
        case .disk: return .blue
        case .network: return .orange
        case .miss: return .gray
        }
    }

    private var icon: String {
        switch source {
        case .memory: return "bolt.fill"
        case .disk: return "internaldrive.fill"
        case .network: return "cloud.fill"
        case .miss: return "questionmark.circle"
        }
    }

    var body: some View {
        Label("Served from \(source.rawValue)", systemImage: icon)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }
}

#Preview {
    PostListView()
}
