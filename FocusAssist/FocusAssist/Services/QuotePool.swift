import Foundation

/// What the app knows about the user, used to rank quotes.
struct QuoteContext {
    var keywords: Set<String> = []
    var favoriteAuthors: Set<String> = []

    static func make(notes: [String], tasks: [String], favorites: [FavoriteQuote]) -> QuoteContext {
        let text = (notes + tasks).joined(separator: " ").lowercased()
        let words = text.split { !$0.isLetter }.map(String.init).filter { $0.count > 3 }
        return QuoteContext(keywords: Set(words),
                            favoriteAuthors: Set(favorites.map { $0.author }))
    }
}

/// A pool of quotes that adjusts to the user: quotes that share words with the
/// user's notes and tasks, or come from authors they have favorited, rank higher.
@MainActor
final class QuotePool {
    static let shared = QuotePool()
    private var pool: [Quote] = []

    /// Takes the best-matching quote out of the pool.
    func next(context: QuoteContext) async throws -> Quote {
        if pool.count < 3 { await refill() }
        let scored = pool.map { ($0, score($0, context)) }
        guard let best = scored.max(by: { $0.1 < $1.1 }) else {
            return try await QuoteService().fetchRandom()
        }
        pool.removeAll { $0.id == best.0.id }
        return best.0
    }

    /// The top matches, without removing them from the pool.
    func candidates(context: QuoteContext, count: Int) async -> [Quote] {
        if pool.count < count { await refill() }
        let ranked = pool
            .map { ($0, score($0, context)) }
            .sorted { $0.1 > $1.1 }
            .prefix(count)
        return ranked.map { $0.0 }
    }

    /// Downloads a fresh batch. If the network is slow, down or rate limited,
    /// falls back to the last batch that was saved on the device.
    private func refill() async {
        if let fetched = try? await QuoteService().fetchPool(), !fetched.isEmpty {
            pool = fetched
            if let data = try? JSONEncoder().encode(fetched) {
                UserDefaults.standard.set(data, forKey: Self.cacheKey)
            }
        } else if pool.isEmpty,
                  let data = UserDefaults.standard.data(forKey: Self.cacheKey),
                  let saved = try? JSONDecoder().decode([Quote].self, from: data) {
            print("[API] quote pool unavailable, using saved pool")
            pool = saved
        }
    }

    private static let cacheKey = "quotePoolCache"

    private func score(_ quote: Quote, _ context: QuoteContext) -> Double {
        let words = Set(quote.q.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 3 })
        var total = Double(words.intersection(context.keywords).count) * 2
        if context.favoriteAuthors.contains(quote.a) { total += 1 }
        return total + Double.random(in: 0..<1)
    }
}
