import SwiftUI

struct QuotesView: View {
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
