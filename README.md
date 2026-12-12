# FocusAssist

A phone-detox focus timer for iOS, built with Swift and SwiftUI for CPSC 411. Set a timer, sit with only a wall and your work, and if you leave the app the session resets.

## Features

- **Focus tab:** set a session length to the second with two wheels, optionally attach a task, and start. Below the timer is a dashboard of cards (Today, Streak, This week, Open tasks, Saved quote) that you can add, remove and reorder with Customize.
- **Session screen:** a circular countdown, a quote, a heart button to save the quote, and an "About the author" sheet with a bio from Wikipedia. The tab bar is hidden during a session.
- **Strict mode:** leaving the app resets the timer. It can be turned off in Settings.
- **Completion:** an animated completion screen, haptic feedback, and a local notification when a session ends.
- **Tasks tab:** add, check off and swipe to delete tasks. Notes live here too and are used to personalize quotes and reading suggestions.
- **History tab:** streak, total focused time, past sessions, and an interactive bar chart (Week or Month, touch a bar to see that day's minutes).
- **Quotes tab:** saved quotes (searchable) and a "For you" view with quotes and book suggestions matched to your notes and open tasks.
- **Settings tab:** default session length, Strict mode, notifications, and a System, Light or Dark theme.

## Architecture

SwiftUI with MVVM. No third-party packages, only Apple frameworks (SwiftUI, SwiftData, Charts, UserNotifications).

| File | What is in it |
| --- | --- |
| `FocusAssistApp.swift` | App entry point (`FocusAssistApp`) and the tab bar (`RootView`) |
| `FocusPage.swift` | Focus tab: `HomeView`, `SessionView`, `SessionViewModel` (runs the timer), `SessionState`, the dashboard cards (`StatCard`, `QuoteCard`, `DashboardEditorView`, `DashboardModule`, `FocusStats`) and `NotificationService` |
| `TasksPage.swift` | Tasks tab: `TasksView`, `NotesView`, and the SwiftData models `TaskItem` and `NoteItem` |
| `HistoryPage.swift` | History tab: `HistoryView` and the SwiftData model `FocusSession` |
| `QuotesPage.swift` | Quotes tab: `QuotesView`, `SavedQuotesView`, `ForYouView`, `AuthorBioView`, and the SwiftData model `FavoriteQuote` |
| `SettingsPage.swift` | Settings tab: `SettingsView` and the `AppearanceMode` enum |
| `APICalls.swift` | Network code: `QuoteService`, `QuotePool`, `WikipediaService`, `OpenLibraryService`, and the data types `Quote`, `AuthorBio`, `BookSuggestion`, `QuoteContext` |

## APIs

All three are public and need no API key.

| API | Request | Used for |
| --- | --- | --- |
| ZenQuotes | `GET https://zenquotes.io/api/random` and `GET https://zenquotes.io/api/quotes` | The quote shown in each session, and a pool of quotes to rank |
| Wikipedia REST | `GET https://en.wikipedia.org/api/rest_v1/page/summary/{title}` | The author's bio and photo |
| Open Library | `GET https://openlibrary.org/search.json?q=...` | Book suggestions on the For you tab |

- Replies are JSON and are decoded into Swift structs with `Codable`.
- Every request shows a loading spinner, and an error message if it fails. The session quote has a Retry button.
- ZenQuotes allows about 5 requests per 30 seconds. The app downloads a batch of quotes, saves it on the device, and falls back to the saved batch when the network is slow or rate limited. Requests time out after 6 seconds.
- Quotes are ranked by the words they share with your notes and open tasks. Book searches are built from the same words.

## Persistence

- **SwiftData** stores what the user creates: `FocusSession`, `TaskItem`, `NoteItem` and `FavoriteQuote`.
- **@AppStorage** (UserDefaults) stores settings: default length, Strict mode, notifications, theme and the dashboard layout.
- Everything stays on the device and survives closing and reopening the app.

## Setup

1. Clone the repo and open `FocusAssist/FocusAssist.xcodeproj` in Xcode.
2. Choose an iPhone simulator and press Run (⌘R).
3. Allow notifications when asked.

No keys, accounts or packages are needed.

## Known limitations

- Strict mode only detects leaving the app. Blocking other apps needs Apple's Screen Time (FamilyControls) entitlement, a paid developer account and a real iPhone, so it is not implemented.
- ZenQuotes is rate limited, so a quote can fail to load if many sessions are started quickly. The saved batch and the Retry button cover this.
- Quote matching is simple word overlap within the downloaded batch, so a matching quote only shows when the batch happens to contain one.
- Data stays on one device. There is no account or sync.
