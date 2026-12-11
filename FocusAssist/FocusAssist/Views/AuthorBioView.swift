import SwiftUI

/// Wrapper so a plain name can drive `.sheet(item:)`.
struct AuthorSheet: Identifiable {
    let name: String
    var id: String { name }
}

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

    private func load() async {
        bio = try? await WikipediaService().fetchBio(for: author)
        isLoading = false
    }
}
