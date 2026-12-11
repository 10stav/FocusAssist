import SwiftUI
import SwiftData

struct SessionView: View {
    @Bindable var vm: SessionViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var favorites: [FavoriteQuote]
    @State private var bioTarget: AuthorSheet?
    @AppStorage("strictMode") private var strictMode = true
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true

    private var progress: Double {
        let total = Double(vm.totalSeconds)
        return total > 0 ? Double(vm.remaining) / total : 0
    }

    var body: some View {
        Group {
            if vm.state == .completed {
                completionView
            } else {
                timerView
            }
        }
        .animation(.spring(duration: 0.5), value: vm.state)
        .padding(24)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)   // no switching tabs mid-session
        .toolbar {
            if vm.state == .running {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Give up", role: .destructive) {
                        vm.reset()
                        dismiss()
                    }
                }
            }
        }
        .onAppear { vm.start(context: modelContext, notify: notificationsEnabled) }
        .onDisappear { if vm.state == .running { vm.reset() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && strictMode && vm.state == .running {
                vm.reset()              // left the app → reset
                dismiss()
            } else if phase == .active {
                vm.refresh()
            }
        }
        .sensoryFeedback(.success, trigger: vm.state) { _, new in new == .completed }
        .sheet(item: $bioTarget) { target in
            AuthorBioView(author: target.name)
        }
    }

    // MARK: - Running

    private var timerView: some View {
        VStack(spacing: 32) {
            Text("Just you, the wall, and your work.")
                .font(.headline)
                .foregroundStyle(.secondary)

            if let title = vm.taskTitle {
                Label(title, systemImage: "checklist")
                    .font(.subheadline)
            }

            ZStack {
                Circle()
                    .stroke(.quaternary, lineWidth: 12)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: vm.remaining)
                Text(String(format: "%02d:%02d", vm.remaining / 60, vm.remaining % 60))
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.default, value: vm.remaining)
            }
            .frame(width: 260, height: 260)

            Group {
                if vm.isLoading {
                    ProgressView()
                } else if let q = vm.quote {
                    VStack(spacing: 8) {
                        Text("“\(q.text)”").italic().multilineTextAlignment(.center)
                        Text("— \(q.author)").font(.caption).foregroundStyle(.secondary)
                        HStack(spacing: 16) {
                            Button {
                                toggleFavorite(q)
                            } label: {
                                Image(systemName: isFavorite(q) ? "heart.fill" : "heart")
                                    .symbolEffect(.bounce, value: isFavorite(q))
                            }
                            if q.author != "Unknown" {
                                Button("About \(q.author)") {
                                    bioTarget = AuthorSheet(name: q.author)
                                }
                                .font(.caption)
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if let error = vm.errorMessage {
                    VStack(spacing: 8) {
                        Label(error, systemImage: "wifi.exclamationmark")
                            .foregroundStyle(.red)
                        Button("Retry") { Task { await vm.loadQuote() } }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .animation(.easeOut(duration: 0.4), value: vm.quote?.q)
        }
    }

    // MARK: - Completed

    private var completionView: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 96))
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: vm.state)
                .transition(.scale.combined(with: .opacity))
            Text("Session complete")
                .font(.title.bold())
            Text("\(SessionViewModel.format(vm.totalSeconds)) focused")
                .foregroundStyle(.secondary)
            Button("Done") {
                vm.acknowledge()
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .padding(.top, 12)
        }
    }

    // MARK: - Favorites

    private func isFavorite(_ q: Quote) -> Bool {
        favorites.contains { $0.text == q.text }
    }

    private func toggleFavorite(_ q: Quote) {
        if let existing = favorites.first(where: { $0.text == q.text }) {
            modelContext.delete(existing)
        } else {
            modelContext.insert(FavoriteQuote(text: q.text, author: q.author))
        }
    }
}
