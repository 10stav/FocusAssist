import SwiftUI
import SwiftData

/// A suggested quote.
struct QuotePick: Identifiable {
    let quote: Quote
    var id: String { quote.id }
}

struct ForYouView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \NoteItem.createdAt, order: .reverse) private var notes: [NoteItem]
    @Query(filter: #Predicate<TaskItem> { $0.isDone == false }) private var tasks: [TaskItem]
    @Query private var favorites: [FavoriteQuote]

    @State private var picks: [QuotePick] = []
    @State private var books: [BookSuggestion] = []
    @State private var isLoading = false
    @State private var errorText: String?

    var body: some View {
        List {
            Section {
                Text("Based on your notes and open tasks.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    Task { await load() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
            }

            if isLoading {
                Section { ProgressView().frame(maxWidth: .infinity) }
            }

            if !picks.isEmpty {
                Section("Quotes") {
                    ForEach(picks) { pick in
                        quoteRow(pick)
                    }
                }
            }

            if !books.isEmpty {
                Section("Reading") {
                    ForEach(books) { book in
                        bookRow(book)
                    }
                }
            }

            if let errorText {
                Section { Text(errorText).foregroundStyle(.red) }
            }
        }
        .task { await load() }
    }

    // MARK: - Rows

    private func quoteRow(_ pick: QuotePick) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("“\(pick.quote.text)”")
                Text("— \(pick.quote.author)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                toggleFavorite(pick.quote)
            } label: {
                Image(systemName: isFavorite(pick.quote) ? "heart.fill" : "heart")
            }
            .buttonStyle(.borderless)
        }
    }

    @ViewBuilder
    private func bookRow(_ book: BookSuggestion) -> some View {
        let row = HStack(spacing: 12) {
            AsyncImage(url: book.coverURL) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Image(systemName: "book.closed")
                    .foregroundStyle(.secondary)
            }
            .frame(width: 44, height: 64)

            VStack(alignment: .leading, spacing: 2) {
                Text(book.title).lineLimit(2)
                Text(book.author).font(.caption).foregroundStyle(.secondary)
            }
        }
        if let url = book.pageURL {
            Link(destination: url) { row }
        } else {
            row
        }
    }

    // MARK: - Data

    private func load() async {
        isLoading = true
        errorText = nil

        let context = QuoteContext.make(notes: notes.map { $0.text },
                                        tasks: tasks.map { $0.title },
                                        favorites: favorites)
        let candidates = await QuotePool.shared.candidates(context: context, count: 3)
        picks = candidates.map { QuotePick(quote: $0) }

        do {
            let texts = notes.prefix(3).map { $0.text } + tasks.prefix(3).map { $0.title }
            books = try await OpenLibraryService().search(OpenLibraryService.query(from: texts))
        } catch {
            errorText = "Couldn't load reading suggestions."
        }
        isLoading = false
    }

    private func isFavorite(_ quote: Quote) -> Bool {
        favorites.contains { $0.text == quote.text }
    }

    private func toggleFavorite(_ quote: Quote) {
        if let existing = favorites.first(where: { $0.text == quote.text }) {
            modelContext.delete(existing)
        } else {
            modelContext.insert(FavoriteQuote(text: quote.text, author: quote.author))
        }
    }
}
