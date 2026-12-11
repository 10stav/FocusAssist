import SwiftUI
import SwiftData

struct SavedQuotesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FavoriteQuote.savedAt, order: .reverse) private var favorites: [FavoriteQuote]
    @State private var searchText = ""
    @State private var bioTarget: AuthorSheet?

    private var filtered: [FavoriteQuote] {
        guard !searchText.isEmpty else { return favorites }
        return favorites.filter {
            $0.text.localizedCaseInsensitiveContains(searchText)
            || $0.author.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        List {
            ForEach(filtered) { fav in
                Button {
                    if fav.author != "Unknown" {
                        bioTarget = AuthorSheet(name: fav.author)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("“\(fav.text)”")
                        Text("— \(fav.author)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
            .onDelete(perform: delete)
        }
        .overlay {
            if favorites.isEmpty {
                ContentUnavailableView("No saved quotes",
                                       systemImage: "heart",
                                       description: Text("Tap the heart on a quote during a session to save it."))
            }
        }
        .searchable(text: $searchText)
        .sheet(item: $bioTarget) { target in
            AuthorBioView(author: target.name)
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filtered[index])
        }
    }
}
