import SwiftUI

/// The Family tab: the invite code, and everyone in the family with what they're driving.
struct FamilyView: View {
    @Bindable var viewModel: HouseholdViewModel
    /// The car a member is driving right now, from the Garage's live data.
    var carDriven: (String) -> CarSummary? = { _ in nil }
    var onProfile: () -> Void = {}
    var startsObserving = true

    @State private var didCopyCode = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenHeader(title: "Family", subtitle: subtitle) {
                        Button(action: onProfile) {
                            InitialsAvatar(name: viewModel.member.displayName, size: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Profile and settings")
                    }
                    inviteCard
                    SectionLabel("Members")
                        .padding(.top, 4)
                    membersCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
        .task {
            guard startsObserving else { return }
            await viewModel.observe()
        }
        .sensoryFeedback(.success, trigger: didCopyCode)
    }

    private var subtitle: String {
        let count = viewModel.members.count
        guard count > 0 else { return viewModel.household.name }
        return "\(viewModel.household.name) · \(count) \(count == 1 ? "member" : "members")"
    }

    private var inviteCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Invite code")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.accentText)
            HStack(spacing: 12) {
                Text(viewModel.household.inviteCode)
                    .font(.system(.largeTitle, design: .monospaced).weight(.bold))
                    .foregroundStyle(Palette.text)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .textSelection(.enabled)
                    .accessibilityLabel("Invite code \(viewModel.household.inviteCode.map(String.init).joined(separator: " "))")
                Spacer(minLength: 8)
                Button {
                    UIPasteboard.general.string = viewModel.household.inviteCode
                    didCopyCode.toggle()
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.circle)
                .accessibilityLabel("Copy code")
                ShareLink(item: viewModel.inviteMessage) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.pill)
            }
            Text("Family members enter this code when they open FamKey for the first time.")
                .font(.footnote)
                .foregroundStyle(Palette.accentText)
        }
        .padding(18)
        .card(radius: 22, fill: Palette.accentSoft, stroke: Color(hex: 0x1E4630))
    }

    @ViewBuilder
    private var membersCard: some View {
        if viewModel.isLoading {
            ProgressView()
                .tint(Palette.accent)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else if let error = viewModel.loadError {
            NoticeBanner(tone: .warning, systemImage: "exclamationmark.triangle.fill", text: error)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(viewModel.members.enumerated()), id: \.element.id) { index, member in
                    if index > 0 { RowDivider() }
                    memberRow(member)
                }
            }
            .padding(.horizontal, 16)
            .card(radius: 20)
        }
    }

    private func memberRow(_ member: Member) -> some View {
        let car = carDriven(member.id)
        return HStack(spacing: 12) {
            InitialsAvatar(
                name: member.displayName,
                size: 42,
                tint: car == nil ? Palette.text : Palette.amber,
                fill: car == nil ? Palette.surfaceRaised : Palette.amberSoft
            )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(member.displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.text)
                    if member.id == viewModel.member.id {
                        Text("(you)")
                            .foregroundStyle(Palette.textMuted)
                    }
                }
                Text(car.map { "Driving the \($0.car.name)" } ?? "No car right now")
                    .font(.subheadline)
                    .foregroundStyle(car == nil ? Palette.textMuted : Palette.amber)
            }
            Spacer(minLength: 8)
            if member.isAdmin {
                Text("Admin")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.text.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.lineStrong))
            }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Admin") {
    FamilyView(viewModel: PreviewSupport.householdViewModel(member: DemoData.dad))
}

#Preview("Loading") {
    FamilyView(viewModel: PreviewSupport.householdViewModel(member: DemoData.mom), startsObserving: false)
}
#endif
