// This file (APICalls) is where we access the 3 APIs used in this repository (zenquotes, wikipedia, openlibrary), through http method GET which allows us to read and use data from these sources.

import Foundation

// If QuoteService.fetchRandom()(located a few lines down, downloads one random quote from zenquotes) fails, this enum supplies the error it throws: whichever one of its three cases applies, and only that one.
enum QuoteError: Error { case badResponse, decoding, rateLimited }


// When QuotePool (a class written at the bottom this file, responsible for picking quotes relevant to user based on user's notes, open tasks, and favorite authors) needs quotes for its pooling->filteredbyrelevance pooling->final selecting process, this struct downloads an unfiltered/random batch from zenquotes. This happens when a session starts or the "For you" view loads and the pool has fewer than 3 quotes (QuotePool.next() and QuotePool.candidates()). the way this struct does this: fetchPool() downloads a large batch for the pool, and fetchRandom() is a backup last try that downloads one random quote only for when fetchpool() for some reason had an error retrieving the batch, leaving the pool empty. Each hands its result back to QuotePool, and throws a QuoteError (above) if the download fails.

struct QuoteService {
    func fetchRandom() async throws -> Quote {
        let url = URL(string: "https://zenquotes.io/api/random")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 6     // give up instead of spinning for a minute
        print("[API] \(request.httpMethod!) \(url)")
        // shows in console for screenshot

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw QuoteError.badResponse }
        print("[API] Response: \(String(data: data, encoding: .utf8) ?? "")")       // raw JSON for screenshot

        guard let quote = try JSONDecoder().decode([Quote].self, from: data).first else {
            throw QuoteError.decoding
        }
        // ZenQuotes answers a rate-limited request with a fake quote from this author.
        if quote.a == "zenquotes.io" { throw QuoteError.rateLimited }
        return quote
    }

    /// A batch of quotes (ZenQuotes /api/quotes) used as the personalized pool.
    func fetchPool() async throws -> [Quote] {
        let url = URL(string: "https://zenquotes.io/api/quotes")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 6
        print("[API] \(request.httpMethod!) \(url)")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw QuoteError.badResponse }

        let quotes = try JSONDecoder().decode([Quote].self, from: data)
        // ZenQuotes answers a rate-limited request with a single "quote" from this author.
        return quotes.filter { $0.a != "zenquotes.io" }
    }
}

// When the "About the author" sheet (AuthorBioView, in QuotesPage.swift) appears, which happens when the user taps "About <author>" under the quote on the session screen or taps a saved quote in the Saved list, this struct looks the author up on Wikipedia: fetchBio(for:) sends a GET request for the author's page summary (name with spaces swapped for underscores, no API key), decodes the reply's title, intro text, photo and page link into an AuthorBio, and hands it back to AuthorBioView.load(), which displays it. If the request fails (a bad address, a reply that isn't "200 OK", or a reply it can't read), it throws an error that AuthorBioView.load() discards, so the sheet shows "No bio found" instead.
struct WikipediaService {
    private struct Summary: Decodable {
        struct Thumbnail: Decodable { let source: String }
        struct ContentURLs: Decodable {
            struct Page: Decodable { let page: String }
            let desktop: Page
        }
        let title: String
        let extract: String?
        let thumbnail: Thumbnail?
        let content_urls: ContentURLs?
    }

    func fetchBio(for author: String) async throws -> AuthorBio {
        let title = author
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " ", with: "_")
        guard let encoded = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(encoded)") else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("FocusAssist/1.0 (student project)", forHTTPHeaderField: "User-Agent")
        print("[API] \(request.httpMethod!) \(url)")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }

        let summary = try JSONDecoder().decode(Summary.self, from: data)
        return AuthorBio(name: summary.title,
                         summary: summary.extract ?? "",
                         imageURL: summary.thumbnail.flatMap { URL(string: $0.source) },
                         pageURL: summary.content_urls.flatMap { URL(string: $0.desktop.page) })
    }
}


// When the "For you" view (ForYouView, in QuotesPage.swift) loads or the user taps Refresh, this struct finds book suggestions: query(from:) turns the user's 3 newest notes and first 3 open tasks into a short search phrase (the first 4 different words longer than 4 letters, or "focus attention" if there are none), and search(_:limit:) sends a GET request to Open Library's search (no API key) for up to 5 books, decoding each result into a BookSuggestion (title, first author, cover, page link). It hands the list back to ForYouView.load(), which shows it under "Reading". If the request fails (a bad address, a reply that isn't "200 OK", or a reply it can't read), it throws an error that ForYouView.load() catches and shows as "Couldn't load reading suggestions."

struct OpenLibraryService {
    private struct SearchResponse: Decodable {
        struct Doc: Decodable {
            let key: String
            let title: String
            let author_name: [String]?
            let cover_i: Int?
        }
        let docs: [Doc]
    }

    func search(_ query: String, limit: Int = 5) async throws -> [BookSuggestion] {
        var components = URLComponents(string: "https://openlibrary.org/search.json")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "fields", value: "key,title,author_name,cover_i")
        ]
        guard let url = components.url else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("FocusAssist/1.0 (student project)", forHTTPHeaderField: "User-Agent")
        print("[API] \(request.httpMethod!) \(url)")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }

        let decoded = try JSONDecoder().decode(SearchResponse.self, from: data)
        return decoded.docs.map {
            BookSuggestion(title: $0.title,
                           author: $0.author_name?.first ?? "Unknown",
                           coverID: $0.cover_i,
                           key: $0.key)
        }
    }

    /// Builds a short search query from the user's notes and tasks.
    static func query(from texts: [String]) -> String {
        let words = texts.joined(separator: " ").lowercased()
            .split { !$0.isLetter }
            .map(String.init)
            .filter { $0.count > 4 }
        var seen = Set<String>()
        let unique = words.filter { seen.insert($0).inserted }
        let picked = unique.prefix(4)
        return picked.isEmpty ? "focus attention" : picked.joined(separator: " ")
    }
}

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



// This QuotePool class ranks a batch of quotes by how well each matches the user's notes, open tasks and favorite authors, and picks the best. It gets the batch that it performs these operations on from QuoteService.fetchPool() (APICalls.swift(this file, near top)), which downloads a batch of quotes that have nothing to do with the user.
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

struct Quote: Codable, Identifiable {
    let q: String   // quote text
    let a: String   // author
    var id: String { q }
    var text: String { q }
    var author: String { a }
}

/// Short author bio from the Wikipedia REST API.
struct AuthorBio {
    let name: String
    let summary: String
    let imageURL: URL?
    let pageURL: URL?
}

/// One result from the Open Library search API.
struct BookSuggestion: Identifiable {
    let title: String
    let author: String
    let coverID: Int?
    let key: String

    var id: String { key }

    var coverURL: URL? {
        guard let coverID else { return nil }
        return URL(string: "https://covers.openlibrary.org/b/id/\(coverID)-M.jpg")
    }

    var pageURL: URL? {
        URL(string: "https://openlibrary.org\(key)")
    }
}
