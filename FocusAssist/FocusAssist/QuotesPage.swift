// This file (QuotesPage) is the Quotes tab: the Saved and For you screens, the "About the author" sheet, and FavoriteQuote, the class whose objects are the quotes the user saved by tapping the heart button next to a quote. The quotes shown come from QuotePool, the books from OpenLibraryService, and the author bios from WikipediaService (all in APICalls.swift).

import Foundation
import SwiftData
import SwiftUI

// Shown when the user taps the Quotes tab (RootView, FocusAssistApp.swift). It has a Saved / For you switch at the top; `mode` holds which one is selected (Saved at first), and the page below the switch shows SavedQuotesView or ForYouView accordingly.
struct QuotesView: View {
    // The two choices of the switch at the top of QuotesView; the raw text is the label shown on the switch.
    enum Mode: String, CaseIterable, Identifiable {
        case saved = "Saved"
        case forYou = "For you"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .saved

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mode", selection: $mode) {
                    ForEach(Mode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                switch mode {
                case .saved:
                    SavedQuotesView()
                case .forYou:
                    ForYouView()
                }
            }
            .navigationTitle("Quotes")
        }
    }
}

// Shown under the switch when "Saved" is selected. @Query loads every FavoriteQuote (newest first), which are the quotes the user saved by tapping the heart button on the session screen (SessionView.toggleFavorite, FocusPage.swift) or in For you (ForYouView.toggleFavorite, below). The search bar filters them by quote text or author. Tapping a quote opens the "About the author" sheet (AuthorBioView, below), unless the author is "Unknown". Swiping a quote deletes it. When nothing is saved the "No saved quotes" message is drawn over the list.
struct SavedQuotesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FavoriteQuote.savedAt, order: .reverse) private var favorites: [FavoriteQuote]
    @State private var searchText = ""
    @State private var bioTarget: AuthorSheet?

    // The saved quotes whose text or author contains what the user typed in the search bar (ignoring capital letters), or all of them when the search bar is empty. delete(at:) uses this same list so the right quote is deleted while searching.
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

// Wraps one Quote (APICalls.swift) returned by QuotePool.shared.candidates so ForYouView can keep it in its `picks` list and draw it as a row; its `id` is the quote's own id.
/// A suggested quote.
struct QuotePick: Identifiable {
    let quote: Quote
    var id: String { quote.id }
}

// Shown under the switch when "For you" is selected. load() (below) runs when this screen appears (.task) and whenever the user taps Refresh; it fills `picks` (3 quotes) and `books` (up to 5 books), which are drawn under the "Quotes" and "Reading" headings. A spinner shows while `isLoading` is true, and `errorText` is shown in red at the bottom if the books couldn't be loaded. It reads the user's notes, open tasks and saved quotes with @Query, and load() passes them to QuoteContext.make and OpenLibraryService.query(from:) (both in APICalls.swift) as described in the comment above load().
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

    // Draws one suggested quote with its author and a heart button; tapping the heart saves or un-saves the quote through toggleFavorite(_:).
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

    // Draws one suggested book: its cover (downloaded by AsyncImage from book.coverURL, or a book icon until it loads or if there is none), its title and its author. If the book has a page address (pageURL), the whole row is a Link that opens the book's Open Library page.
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

    // Runs when the For you screen appears and when Refresh is tapped. First it builds a QuoteContext (APICalls.swift) from the notes, open tasks and saved quotes, and asks QuotePool.shared.candidates (APICalls.swift) for the 3 highest-scoring quotes in its pool (QuotePool.score gives a quote 2 points for each word it shares with the notes and open tasks and 1 point if its author is one the user has saved a quote from), which become `picks`; that call doesn't throw an error, so if no quotes could be downloaded or loaded from the saved batch, `picks` is just empty and the Quotes section isn't drawn. Then it asks OpenLibraryService().search (APICalls.swift), with a search made from the 3 newest notes and 3 first open tasks by OpenLibraryService.query(from:), for books, which become `books`. If that request throws an error, errorText is set to "Couldn't load reading suggestions." and the red text at the bottom of the list displays it.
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

    // True if a saved quote with the same text already exists (decides whether the heart is filled).
    private func isFavorite(_ quote: Quote) -> Bool {
        favorites.contains { $0.text == quote.text }
    }

    // Runs when the heart is tapped. If this quote is already saved it deletes the saved FavoriteQuote, otherwise it saves a new one with the quote's text and author.
    private func toggleFavorite(_ quote: Quote) {
        if let existing = favorites.first(where: { $0.text == quote.text }) {
            modelContext.delete(existing)
        } else {
            modelContext.insert(FavoriteQuote(text: quote.text, author: quote.author))
        }
    }
}

// Setting `bioTarget` to an AuthorSheet is what makes the "About the author" sheet (AuthorBioView, below) appear, and setting it back to nil closes it. It is set when the user taps a saved quote in SavedQuotesView (above) and when they tap the "About <author>" button under the quote on the session screen (SessionView, FocusPage.swift).
/// Wrapper so a plain name can drive `.sheet(item:)`.
struct AuthorSheet: Identifiable {
    let name: String
    var id: String { name }
}

// The "About the author" sheet (a panel that slides up over the page). When it appears, .task runs load(), and until that finishes `isLoading` is true so a spinner shows. Afterwards, if `bio` was found it shows the author's photo, name, intro text and a "Read more on Wikipedia" link; if not, it shows the "No bio found" message. The Done button closes the sheet.
struct AuthorBioView: View {
    let author: String
    @Environment(\.dismiss) private var dismiss
    @State private var bio: AuthorBio?
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if isLoading {
                        ProgressView().frame(maxWidth: .infinity)
                    } else if let bio {
                        if let imageURL = bio.imageURL {
                            AsyncImage(url: imageURL) { image in
                                image.resizable().scaledToFit()
                            } placeholder: {
                                ProgressView()
                            }
                            .frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        Text(bio.name).font(.title2.bold())
                        Text(bio.summary)
                        if let page = bio.pageURL {
                            Link("Read more on Wikipedia", destination: page)
                        }
                    } else {
                        ContentUnavailableView("No bio found",
                                               systemImage: "person.crop.circle.badge.questionmark",
                                               description: Text("Wikipedia has no page for \(author)."))
                    }
                }
                .padding()
            }
            .navigationTitle(author)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await load() }
        }
    }

    // Asks WikipediaService().fetchBio(for:) (APICalls.swift) for the author's Wikipedia summary and stores it in `bio`. `try?` means that if the request throws an error, the error is thrown away and `bio` is nil, which is what makes the sheet show "No bio found". Then it sets isLoading to false so the spinner goes away.
    private func load() async {
        bio = try? await WikipediaService().fetchBio(for: author)
        isLoading = false
    }
}

// One object of this class is one quote the user saved by tapping its heart button. @Model tells SwiftData to store objects of this class in the on-device database (created by .modelContainer in FocusAssistApp.swift). Tapping the heart runs SessionView.toggleFavorite (FocusPage.swift) or ForYouView.toggleFavorite (above), which creates one and saves it with modelContext.insert(...), or removes it with modelContext.delete(...) if that quote was already saved; swiping it away in SavedQuotesView also deletes it. `savedAt` is what the saved list is sorted by. The Focus tab's Saved quote card (QuoteCard, FocusPage.swift) shows the newest one, and QuoteContext.make (APICalls.swift) reads their authors so quotes by the same authors rank higher.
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
