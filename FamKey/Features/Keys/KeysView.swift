import SwiftUI

/// Every key, grouped by where it is: each hook, then each person holding one.
struct KeysView: View {
    @Bindable var viewModel: HomeViewModel
    var onProfile: () -> Void = {}

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(title: "Keys", subtitle: subtitle) {
                        Button(action: onProfile) {
                            InitialsAvatar(name: viewModel.member.displayName, size: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Profile and settings")
                    }

                    if let error = viewModel.loadError, viewModel.summaries.isEmpty {
                        NoticeBanner(tone: .warning, systemImage: "wifi.exclamationmark", text: error)
                    } else if viewModel.isLoading {
                        ProgressView()
                            .tint(Palette.accent)
                            .frame(maxWidth: .infinity, minHeight: 200)
                    } else if groups.isEmpty {
                        Text("No keys yet. Keys appear here once an admin adds a car.")
                            .font(.subheadline)
                            .foregroundStyle(Palette.textMuted)
                            .padding(.top, 24)
                    } else {
                        ForEach(groups) { group in
                            KeyGroupCard(group: group)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var groups: [KeyGroup] { viewModel.keyGroups }

    private var subtitle: String {
        let keyCount = groups.reduce(0) { $0 + $1.items.count }
        let places = groups.filter { $0.kind == .place }.count
        return "\(keyCount) \(keyCount == 1 ? "key" : "keys") · \(places) \(places == 1 ? "place" : "places")"
    }
}

#if DEBUG
#Preview {
    KeysView(viewModel: PreviewSupport.loadedHomeViewModel())
}
#endif
