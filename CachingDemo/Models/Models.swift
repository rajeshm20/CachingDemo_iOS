    //
    //  Models.swift
    //  CachingDemo
    //
    //  Codable models mapped to the JSONPlaceholder API (jsonplaceholder.typicode.com)
    //

import Foundation

nonisolated struct Post: Codable, Identifiable, Hashable {
    let id: Int
    let userId: Int
    let title: String
    let body: String
}

nonisolated struct User: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let username: String
    let email: String
    let address: Address
    let company: Company

    struct Address: Codable, Hashable {
        let street: String
        let suite: String
        let city: String
        let zipcode: String
    }

    struct Company: Codable, Hashable {
        let name: String
        let catchPhrase: String
    }

        /// Deterministic, license-free avatar so we have something worth
        /// caching to disk to demonstrate image caching further down the pipeline.
    var avatarURL: URL {
        URL(string: "https://i.pravatar.cc/150?u=\(id)")!
    }
}
