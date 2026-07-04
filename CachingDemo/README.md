# CachingDemo

A SwiftUI app demonstrating layered caching strategies against the [JSONPlaceholder](https://jsonplaceholder.typicode.com) API.

> **Note on the source article:** the Medium post you linked is a member-only story — I could only access the intro anecdote (PM watches the same product screen reload twice), not the actual code. So this project implements the standard, interview-relevant caching strategies a senior iOS engineer is expected to know, rather than transcribing content I couldn't read. If you can paste the article's code sections in, I'll happily reconcile this against it.

## Setup

1. In Xcode: **File → New → Project → iOS → App**
2. Name it `CachingDemo`, interface **SwiftUI**, minimum deployment target **iOS 17** (uses the two-parameter `onChange` API).
3. Delete the generated `ContentView.swift` / `CachingDemoApp.swift`.
4. Drag all files from `CachingDemo/` in this folder into the project (check "Copy items if needed").
5. Build & run on a simulator with network access — no API key needed, JSONPlaceholder is free/public.

## What it demonstrates

| File | Layer | Purpose |
|---|---|---|
| `CacheManager.swift` | Memory (`NSCache`) + Disk (JSON files) | Generic, thread-safe two-tier cache built as a Swift `actor`. TTL-based expiry, hit/miss stats, disk usage tracking. |
| `CachedAsyncImage.swift` | Memory + Disk, for images | Same two-tier idea applied to `UIImage` data, since SwiftUI's built-in `AsyncImage` re-fetches on every re-render. |
| `APIService.swift` | HTTP (`URLCache`) + orchestration | Configures `URLSession` with its own `URLCache` (a 3rd, protocol-level cache tier), and routes every request through one of four `CachePolicy` strategies. |
| `CachePolicy.swift` | — | The four strategies, explained inline so the UI can show *why* each one behaves the way it does. |

### The four strategies (switch between them live on the Posts tab)

- **Cache First** — check memory → disk → network, in that order; only pays network cost on a true miss or expiry (TTL = 30s in this demo, kept short so you can watch it expire).
- **Network First** — always tries the network for freshness; falls back to any cached copy if the network fails (offline support).
- **Stale-While-Revalidate** — returns cached data instantly (even if expired) for the snappiest possible UI, then silently refreshes in the background.
- **No Cache (Baseline)** — every load is a fresh network call, reproducing the exact problem from the article's opening story so you can feel the contrast.

### How to see it in action

1. Open the **Posts** tab, leave the default "Cache First" policy selected, let it load (badge shows **Network**, orange).
2. Tap into any post — badge shows **Network** again on first visit.
3. Go back and tap the *same* post again — badge flips to **Memory** (green) and load time drops to single-digit milliseconds. This is the exact scenario from the article's PM anecdote, fixed.
4. Switch to **No Cache (Baseline)** and repeat step 3 — badge stays **Network** every time, load time stays high. This is the "before" state.
5. Check the **Cache Stats** tab to see memory/disk/network hit counts accumulate, the overall hit rate, and on-disk cache size. "Clear all caches" resets everything.

## Project structure

```
CachingDemo/
├── CachingDemoApp.swift      # @main entry point
├── RootTabView.swift         # TabView: Posts + Cache Stats
├── Models.swift               # Post, User Codable models
├── CachePolicy.swift          # The 4 strategies + explanations
├── CacheManager.swift         # Core memory+disk actor cache
├── CachedAsyncImage.swift     # Image-specific cache + view
├── APIService.swift           # Network layer + strategy dispatch
├── PostListViewModel.swift    # MVVM view model for the list screen
├── PostListView.swift         # Post list + policy picker + badges
├── PostDetailView.swift       # Detail screen (the "tap twice" demo)
└── CacheStatsView.swift       # Debug panel: hit rate, disk size, clear
```
