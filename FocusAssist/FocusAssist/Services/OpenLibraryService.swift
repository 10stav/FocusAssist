import Foundation

/// Public Open Library search API (no key): GET /search.json?q=...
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
