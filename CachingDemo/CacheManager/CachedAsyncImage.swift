//
//  CachedAsyncImage.swift
//  CachingDemo
//
//  SwiftUI's built-in AsyncImage re-downloads every time it's re-created (e.g. when
//  a List row scrolls off-screen and back on). This wraps it with the same
//  memory + disk two-tier strategy as CacheManager, but for raw image bytes/UIImage
//  rather than Codable JSON — a very common real-world caching need.
//

import SwiftUI
import UIKit

actor ImageCache {
    static let shared = ImageCache()

    private let memoryCache = NSCache<NSString, UIImage>()
    private let diskDirectory: URL

    private init() {
        memoryCache.countLimit = 100
        let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        diskDirectory = cachesDir.appendingPathComponent("CachingDemoImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDirectory, withIntermediateDirectories: true)
    }

    func image(for url: URL) async -> (image: UIImage?, source: CacheSource) {
        let key = url.absoluteString as NSString

        if let cached = memoryCache.object(forKey: key) {
            return (cached, .memory)
        }

        let fileURL = diskDirectory.appendingPathComponent(key.hash.description)
        if let data = try? Data(contentsOf: fileURL), let image = UIImage(data: data) {
            memoryCache.setObject(image, forKey: key)
            return (image, .disk)
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let image = UIImage(data: data) else { return (nil, .miss) }
            memoryCache.setObject(image, forKey: key)
            try? data.write(to: fileURL, options: .atomic)
            return (image, .network)
        } catch {
            return (nil, .miss)
        }
    }

    func clearAll() {
        memoryCache.removeAllObjects()
        if let files = try? FileManager.default.contentsOfDirectory(at: diskDirectory, includingPropertiesForKeys: nil) {
            for file in files { try? FileManager.default.removeItem(at: file) }
        }
    }
}

struct CachedAsyncImage: View {
    let url: URL
    @State private var uiImage: UIImage?
    @State private var source: CacheSource = .miss

    var body: some View {
        Group {
            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView()
            }
        }
        .task(id: url) {
            let result = await ImageCache.shared.image(for: url)
            uiImage = result.image
            source = result.source
        }
    }
}
