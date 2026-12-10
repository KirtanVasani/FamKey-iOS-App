import SwiftUI

/// Your name, your Apple ID sign-in, admin tools and leaving the family. Opened from your avatar.
struct ProfileView: View {
    @Bindable var viewModel: HouseholdViewModel
    let services: AppServices

    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingLeave = false
    @State private var isConfirmingDelete = false
    @State private var isConfirmingWithApple = false
    @FocusState private var isNameFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    nameSection
                    if viewModel.showsAccountSection {
                        accountSection
                    }
                    if viewModel.isAdmin {
                        householdSection
                    }
                    leaveSection
                    if viewModel.showsAccountSection {
                        deleteSection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.background, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .task { await viewModel.loadAccount() }
            .confirmationDialog(
                "Leave \(viewModel.household.name)?",
                isPresented: $isConfirmingLeave,
                titleVisibility: .visible
            ) {
                Button("Leave Family", role: .destructive) {
                    Task { await viewModel.leave() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You'll need the invite code to join again.")
            }
            .confirmationDialog(
                "Delete your FamKey account?",
                isPresented: $isConfirmingDelete,
                titleVisibility: .visible
            ) {
                Button("Delete Account", role: .destructive) {
                    if viewModel.deletionNeedsApple {
                        isConfirmingWithApple = true
                    } else {
                        Task { await viewModel.deleteAccount(apple: nil) }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(Self.deleteMessage)
            }
            .sheet(isPresented: $isConfirmingWithApple) {
                DeleteAccountAppleSheet(
                    onCredential: { credential in
                        isConfirmingWithApple = false
                        Task { await viewModel.deleteAccount(apple: credential) }
                    },
                    onError: { error in
                        isConfirmingWithApple = false
                        viewModel.appleSignInFailed(error)
                    }
                )
            }
            .overlay {
                if viewModel.isDeletingAccount {
                    ProgressView("Deleting account…")
                        .padding(24)
                        .card()
                }
            }
            .alert(
                viewModel.alert?.title ?? "",
                isPresented: Binding(get: { viewModel.alert != nil }, set: { if !$0 { viewModel.alert = nil } }),
                presenting: viewModel.alert
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { alert in
                Text(alert.message)
            }
        }
        .tint(Palette.accent)
    }

    private var header: some View {
        HStack(spacing: 14) {
            InitialsAvatar(name: viewModel.member.displayName, size: 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.member.displayName)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Palette.text)
                Text("\(viewModel.isAdmin ? "Admin" : "Member") · \(viewModel.household.name)")
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted)
            }
        }
        .padding(.vertical, 8)
    }

    private var nameSection: some View {
        group(title: "Your name", footer: "Shown to your family when you take a car or hold a key.") {
            HStack {
                TextField("Your name", text: $viewModel.displayName)
                    .textContentType(.givenName)
                    .submitLabel(.done)
                    .focused($isNameFocused)
                    .onSubmit { Task { await viewModel.saveName() } }
                    .foregroundStyle(Palette.text)
                if viewModel.canSaveName {
                    Button("Save") {
                        isNameFocused = false
                        Task { await viewModel.saveName() }
                    }
                    .buttonStyle(.pill)
                }
            }
            .frame(minHeight: 50)
        }
    }

    private var accountSection: some View {
        group(
            title: "Account",
            footer: viewModel.isSignedInWithApple == true
                ? "If you reinstall FamKey or get a new iPhone, sign in with the same Apple ID to come back to this family."
                : "Sign in so you can get back into this family after reinstalling FamKey or changing phones."
        ) {
            switch viewModel.isSignedInWithApple {
            case .some(true):
                Label("Signed in with Apple", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Palette.text)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            case .some(false):
                AppleSignInButton(
                    label: .continue,
                    onCredential: { credential in Task { await viewModel.signInWithApple(credential) } },
                    onError: { viewModel.appleSignInFailed($0) }
                )
                .padding(.vertical, 12)
            case .none:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
        }
    }

    private var householdSection: some View {
        group(title: "Household", footer: "Add, edit and remove cars and their keys.") {
            NavigationLink {
                ManageCarsView(viewModel: ManageCarsViewModel(
                    householdID: viewModel.household.id,
                    member: viewModel.member,
                    services: services
                ))
            } label: {
                HStack {
                    Label("Manage cars", systemImage: "car.2.fill")
                        .foregroundStyle(Palette.text)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.textFaint)
                }
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var leaveSection: some View {
        group(
            title: "Leave",
            footer: services.mode.isShared ? nil : "Firebase isn't set up yet, so data is stored on this iPhone only."
        ) {
            Button {
                isConfirmingLeave = true
            } label: {
                Text("Leave family")
                    .fontWeight(.medium)
                    .foregroundStyle(Palette.destructive)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    static let deleteMessage = "This removes your name, your bookings and your sign-in from FamKey. If you're the last person in the family, its cars, keys and history are deleted too. This can't be undone."

    private var deleteSection: some View {
        group(title: "Account deletion", footer: "Return any car you're using and leave your keys on a hook first.") {
            Button {
                isConfirmingDelete = true
            } label: {
                Text("Delete account")
                    .fontWeight(.medium)
                    .foregroundStyle(Palette.destructive)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isDeletingAccount)
        }
    }

    private func group<Content: View>(title: String, footer: String?, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title)
            content()
                .padding(.horizontal, 16)
                .card()
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 8)
    }
}

#if DEBUG
#Preview("Admin") {
    ProfileView(viewModel: PreviewSupport.householdViewModel(member: DemoData.dad), services: PreviewSupport.services())
}

#Preview("Member") {
    ProfileView(viewModel: PreviewSupport.householdViewModel(member: DemoData.mom), services: PreviewSupport.services())
}
#endif
