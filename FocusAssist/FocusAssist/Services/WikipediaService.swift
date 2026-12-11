import Foundation

/// Public Wikipedia REST API (no key): GET /api/rest_v1/page/summary/{title}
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
