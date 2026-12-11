import Foundation

/// Short author bio from the Wikipedia REST API.
struct AuthorBio {
    let name: String
    let summary: String
    let imageURL: URL?
    let pageURL: URL?
}
