import Foundation
import SwiftData

/// A quote the user hearted during a session, saved locally.
@Model
final class FavoriteQuote {
    var text: String
    var author: String
    var savedAt: Date

    init(text: String, author: String, savedAt: Date = .now) {
        self.text = text
        self.author = author
        self.savedAt = savedAt
    }
}
