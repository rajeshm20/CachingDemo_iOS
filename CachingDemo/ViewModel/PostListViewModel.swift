//
//  PostListViewModel.swift
//  CachingDemo
//

import Foundation
import SwiftUI
import Combine

@MainActor
final class PostListViewModel: ObservableObject {
    @Published var posts: [Post] = []
    @Published var users: [User] = []
    @Published var policy: CachePolicy = .cacheFirst
    @Published var lastSource: CacheSource = .miss
    @Published var isLoading = false
    @Published var lastLoadDuration: TimeInterval?
    @Published var errorMessage: String?

    func user(for post: Post) -> User? {
        users.first { $0.id == post.userId }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        let start = Date()
        do {
            async let postsResult = APIService.shared.fetchPosts(policy: policy)
            async let usersResult = APIService.shared.fetchUsers(policy: policy)
            let (postsValue, usersValue) = try await (postsResult, usersResult)
            posts = postsValue.value
            users = usersValue.value
            // Show whichever source served the (larger) posts payload as the headline result.
            lastSource = postsValue.source
        } catch {
            errorMessage = error.localizedDescription
        }
        lastLoadDuration = Date().timeIntervalSince(start)
        isLoading = false
    }

    /// Forces a true network round trip regardless of the selected policy —
    /// this is what a pull-to-refresh should always do.
    func forceRefresh() async {
        isLoading = true
        errorMessage = nil
        let start = Date()
        do {
            async let postsResult = APIService.shared.fetchPosts(policy: .networkOnly)
            async let usersResult = APIService.shared.fetchUsers(policy: .networkOnly)
            let (postsValue, usersValue) = try await (postsResult, usersResult)
            posts = postsValue.value
            users = usersValue.value
            lastSource = .network
        } catch {
            errorMessage = error.localizedDescription
        }
        lastLoadDuration = Date().timeIntervalSince(start)
        isLoading = false
    }
}
