import PhotosUI
import SwiftUI

/// Your name, your phone sign-in, admin tools and leaving the family. Opened from your avatar.
struct ProfileView: View {
    @Bindable var viewModel: HouseholdViewModel
    let services: AppServices

    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingLeave = false
    @State private var isConfirmingLogOut = false
    @State private var isChoosingPhoto = false
    @State private var isShowingLibrary = false
    @State private var isShowingCamera = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var isConfirmingDelete = false
    @State private var phoneSheet: PhoneSheet?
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
                    logOutSection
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
            .confirmationDialog("Profile photo", isPresented: $isChoosingPhoto, titleVisibility: .visible) {
                Button("Choose from Library") { isShowingLibrary = true }
                if CameraPicker.isAvailable {
                    Button("Take Photo") { isShowingCamera = true }
                }
                if viewModel.member.photo != nil {
                    Button("Remove Photo", role: .destructive) {
                        Task { await viewModel.setPhoto(nil) }
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .photosPicker(isPresented: $isShowingLibrary, selection: $libraryItem, matching: .images)
            .onChange(of: libraryItem) { _, item in
                guard let item else { return }
                libraryItem = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        await viewModel.setPhoto(image)
                    }
                }
            }
            .fullScreenCover(isPresented: $isShowingCamera) {
                CameraPicker { image in Task { await viewModel.setPhoto(image) } }
                    .ignoresSafeArea()
            }
            .confirmationDialog(
                "Log out of FamKey?",
                isPresented: $isConfirmingLogOut,
                titleVisibility: .visible
            ) {
                Button("Log Out", role: .destructive) {
                    Task { await viewModel.logOut() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(viewModel.logOutMessage)
            }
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
                    if viewModel.deletionNeedsCode, let confirmation = viewModel.makeDeletionConfirmation() {
                        phoneSheet = PhoneSheet(viewModel: confirmation, isDeletion: true)
                    } else {
                        Task { await viewModel.deleteAccount() }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(Self.deleteMessage)
            }
            .sheet(item: $phoneSheet) { sheet in
                if sheet.isDeletion {
                    PhoneSignInSheet(
                        viewModel: sheet.viewModel,
                        title: "Confirm it's you",
                        message: "To delete your account, enter the code we text you.",
                        verifyLabel: "Delete account",
                        isDestructive: true
                    )
                } else {
                    PhoneSignInSheet(viewModel: sheet.viewModel)
                }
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
            Button {
                isChoosingPhoto = true
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    MemberAvatar(member: viewModel.member, size: 72)
                        .overlay {
                            if viewModel.isSavingPhoto {
                                ProgressView()
                                    .frame(width: 72, height: 72)
                                    .background(.black.opacity(0.5), in: Circle())
                            }
                        }
                    Image(systemName: "camera.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Palette.onAccent)
                        .frame(width: 26, height: 26)
                        .background(Palette.accent, in: Circle())
                        .overlay(Circle().stroke(Palette.background, lineWidth: 2))
                }
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isSavingPhoto)
            .accessibilityLabel(viewModel.member.photo == nil ? "Add profile photo" : "Change profile photo")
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
        group(title: "Your name", footer: "Shown to your family when you take a vehicle or hold a key.") {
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
            footer: viewModel.isSignedIn == true
                ? "If you reinstall FamKey or get a new iPhone, sign in with this number to come back to this family."
                : "Add your phone number so you can get back into this family after reinstalling FamKey or changing phones."
        ) {
            switch viewModel.isSignedIn {
            case .some(true):
                Label(viewModel.phoneNumber.map(PhoneNumber.displayed) ?? "Signed in", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Palette.text)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            case .some(false):
                Button {
                    phoneSheet = PhoneSheet(viewModel: viewModel.makePhoneLink(), isDeletion: false)
                } label: {
                    Label("Add phone number", systemImage: "phone.fill")
                }
                .buttonStyle(.primary)
                .padding(.vertical, 12)
            case .none:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
        }
    }

    private var householdSection: some View {
        group(title: "Household", footer: "Add the places your family keeps keys, then each vehicle and its keys.") {
            NavigationLink {
                ManageCarsView(viewModel: ManageCarsViewModel(
                    householdID: viewModel.household.id,
                    member: viewModel.member,
                    services: services
                ))
            } label: {
                HStack {
                    Label("Vehicles & key places", systemImage: "car.2.fill")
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

    private var logOutSection: some View {
        group(title: "Session", footer: "Your family, vehicles and keys stay as they are.") {
            Button {
                isConfirmingLogOut = true
            } label: {
                Label("Log out", systemImage: "rectangle.portrait.and.arrow.right")
                    .fontWeight(.medium)
                    .foregroundStyle(Palette.text)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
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

    static let deleteMessage = "This removes your name, your reservations and your sign-in from FamKey. If you're the last person in the family, its vehicles, keys and history are deleted too. This can't be undone."

    private var deleteSection: some View {
        group(title: "Account deletion", footer: "Return anything you're using and leave your keys on a hook first.") {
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

/// Which phone sheet is open: adding a number, or confirming deletion.
private struct PhoneSheet: Identifiable {
    let viewModel: PhoneSignInViewModel
    let isDeletion: Bool
    var id: UUID { viewModel.id }
}

#if DEBUG
#Preview("Admin") {
    ProfileView(viewModel: PreviewSupport.householdViewModel(member: DemoData.dad), services: PreviewSupport.services())
}

#Preview("Member") {
    ProfileView(viewModel: PreviewSupport.householdViewModel(member: DemoData.mom), services: PreviewSupport.services())
}
#endif
