import Foundation
import SwiftData

/// A free-form note. Notes help pick quotes and reading suggestions that apply to the user.
@Model
final class NoteItem {
    var text: String
    var createdAt: Date

    init(text: String, createdAt: Date = .now) {
        self.text = text
        self.createdAt = createdAt
    }
}
