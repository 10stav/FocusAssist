import Foundation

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
