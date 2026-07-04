//
//  PostDetailView.swift
//  CachingDemo
//
//  This is the "tap the same product twice" moment from the article. Load this
//  screen, go back, and open it again — with anything but "No Cache" selected,
//  the second load should be near-instant and show a Memory/Disk badge instead
//  of Network.
//

import SwiftUI

struct PostDetailView: View {
    let post: Post
    let policy: CachePolicy

    @State private var detail: Post?
    @State private var user: User?
    @State private var source: CacheSource = .miss
    @State private var duration: TimeInterval?
    @State private var isLoading = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    SourceBadge(source: source)
                    Spacer()
                    if let duration {
                        Text(String(format: "%.0f ms", duration * 1000))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                if let user {
                    HStack(spacing: 12) {
                        CachedAsyncImage(url: user.avatarURL)
                            .frame(width: 56, height: 56)
                            .clipShape(Circle())
                        VStack(alignment: .leading) {
                            Text(user.name).font(.subheadline.weight(.semibold))
                            Text(user.company.catchPhrase)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .italic()
                        }
                    }
                }

                Text((detail ?? post).title.capitalized)
                    .font(.title2.weight(.bold))

                Text((detail ?? post).body)
                    .font(.body)
                    .foregroundStyle(.secondary)

                Button {
                    Task { await load(forceNetwork: true) }
                } label: {
                    Label("Force network refetch", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .disabled(isLoading)
            }
            .padding()
        }
        .navigationTitle("Post #\(post.id)")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load(forceNetwork: false) }
    }

    private func load(forceNetwork: Bool) async {
        isLoading = true
        let start = Date()
        let effectivePolicy: CachePolicy = forceNetwork ? .networkOnly : policy
        do {
            async let postResult = APIService.shared.fetchPost(id: post.id, policy: effectivePolicy)
            async let userResult = APIService.shared.fetchUser(id: post.userId, policy: effectivePolicy)
            let (p, u) = try await (postResult, userResult)
            detail = p.value
            user = u.value
            source = p.source
        } catch {
            // Detail screen keeps showing the summary `post` passed in from the list on failure.
        }
        duration = Date().timeIntervalSince(start)
        isLoading = false
    }
}

#Preview {
    NavigationStack {
        PostDetailView(post: Post(id: 1, userId: 1, title: "Sample post title", body: "Sample body text goes here."), policy: .cacheFirst)
    }
}
