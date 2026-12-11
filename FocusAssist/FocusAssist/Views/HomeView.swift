import SwiftUI
import SwiftData

struct HomeView: View {
    @State private var vm = SessionViewModel()
    @State private var selectedTitle = ""
    @State private var showEditor = false
    @AppStorage("defaultMinutes") private var defaultMinutes = 25
    @AppStorage(DashboardModule.storageKey) private var modulesRaw = DashboardModule.defaultRaw

    @Query(filter: #Predicate<TaskItem> { $0.isDone == false },
           sort: \TaskItem.createdAt)
    private var openTasks: [TaskItem]
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]
    @Query(sort: \FavoriteQuote.savedAt, order: .reverse) private var favorites: [FavoriteQuote]

    private var modules: [DashboardModule] { DashboardModule.parse(modulesRaw) }
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    timerCard

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(modules) { module in
                            card(for: module)
                        }
                    }
                }
                .padding(24)
            }
            .navigationTitle("FocusAssist")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showEditor = true
                    } label: {
                        Label("Customize", systemImage: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showEditor) {
                DashboardEditorView()
            }
            .task { _ = await NotificationService.requestAuthorization() }
            .onChange(of: defaultMinutes) { _, new in vm.totalSeconds = new * 60 }
            .onChange(of: selectedTitle) { _, new in
                vm.taskTitle = new.isEmpty ? nil : new
            }
        }
    }

    // MARK: - Timer card

    private var minutesBinding: Binding<Int> {
        Binding(get: { vm.totalSeconds / 60 },
                set: { vm.totalSeconds = $0 * 60 + vm.totalSeconds % 60 })
    }

    private var secondsBinding: Binding<Int> {
        Binding(get: { vm.totalSeconds % 60 },
                set: { vm.totalSeconds = (vm.totalSeconds / 60) * 60 + $0 })
    }

    private var timerCard: some View {
        VStack(spacing: 20) {
            Image(systemName: "hourglass")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
                .symbolEffect(.pulse)

            Text(SessionViewModel.format(vm.totalSeconds))
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())

            HStack(spacing: 0) {
                Picker("Minutes", selection: minutesBinding) {
                    ForEach(0...180, id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()
                Picker("Seconds", selection: secondsBinding) {
                    ForEach(0..<60, id: \.self) { Text("\($0) sec").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()
            }
            .frame(height: 110)

            if !openTasks.isEmpty {
                Picker("Task", selection: $selectedTitle) {
                    Text("No task").tag("")
                    ForEach(openTasks) { task in
                        Text(task.title).tag(task.title)
                    }
                }
                .pickerStyle(.menu)
            }

            NavigationLink {
                SessionView(vm: vm)
            } label: {
                Label("Start session", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .disabled(vm.totalSeconds < 1)
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
    }

    // MARK: - Dashboard cards

    @ViewBuilder
    private func card(for module: DashboardModule) -> some View {
        switch module {
        case .today:
            StatCard(title: module.title,
                     value: "\(FocusStats.minutesToday(sessions)) min",
                     icon: module.icon)
        case .streak:
            StatCard(title: module.title,
                     value: "\(FocusStats.streak(sessions)) days",
                     icon: module.icon)
        case .week:
            StatCard(title: module.title,
                     value: "\(FocusStats.minutesThisWeek(sessions)) min",
                     icon: module.icon)
        case .tasks:
            StatCard(title: module.title,
                     value: "\(openTasks.count)",
                     icon: module.icon,
                     subtitle: openTasks.first?.title)
        case .quote:
            QuoteCard(quote: favorites.first)
        }
    }
}
