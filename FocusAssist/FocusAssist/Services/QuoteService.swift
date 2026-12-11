import Foundation

enum QuoteError: Error { case badResponse, decoding, rateLimited }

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
