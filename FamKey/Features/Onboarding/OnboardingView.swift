import SwiftUI

/// First launch: your name, then join a family with a code or create one.
struct OnboardingView: View {
    @State private var viewModel: OnboardingViewModel
    @FocusState private var focusedField: Field?

    private enum Field { case name, code, family }

    init(viewModel: OnboardingViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.step {
                case .signIn: signInStep
                case .details: detailsForm
                }
            }
            .task { await viewModel.checkExistingAccount() }
            .alert(
                viewModel.alert?.title ?? "",
                isPresented: Binding(
                    get: { viewModel.alert != nil },
                    set: { if !$0 { viewModel.alert = nil } }
                ),
                presenting: viewModel.alert
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { alert in
                Text(alert.message)
            }
        }
    }

    private var logo: some View {
        HStack(spacing: 10) {
            Image(systemName: "key.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 40, height: 40)
                .background(Palette.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            Text("FamKey")
                .font(.title3.weight(.bold))
                .foregroundStyle(Palette.text)
        }
    }

    private var signInStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            logo
            (Text("Where's the key?\n") + Text("Answered.").foregroundStyle(Palette.accent))
                .font(.system(size: 38, weight: .bold))
                .foregroundStyle(Palette.text)
                .padding(.top, 44)
                .accessibilityAddTraits(.isHeader)
            Text("One shared screen for the family's cars. See who has which car and where every key is, without a single phone call.")
                .font(.body)
                .foregroundStyle(Palette.textMuted)
                .padding(.top, 14)
            OnboardingPreview()
                .padding(.top, 32)
            Spacer(minLength: 24)
            VStack(spacing: 14) {
                if viewModel.isWorking {
                    ProgressView()
                        .tint(Palette.accent)
                        .frame(height: 50)
                } else {
                    AppleSignInButton(
                        onCredential: { credential in Task { await viewModel.signInWithApple(credential) } },
                        onError: { viewModel.appleSignInFailed($0) }
                    )
                }
                Text("Your Apple ID keeps your place in the family if you reinstall FamKey or get a new iPhone. Free for families, no ads.")
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted)
                    .multilineTextAlignment(.center)
                if viewModel.canSkipAppleSignIn {
                    Button("Skip (emulator only)") { viewModel.skipAppleSignIn() }
                        .font(.subheadline)
                        .foregroundStyle(Palette.textMuted)
                        .frame(minHeight: 44)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .screenBackground()
    }

    private var detailsForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                logo
                Text(viewModel.mode == .join ? "Join your family" : "Start your family")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(Palette.text)
                    .padding(.top, 28)
                    .accessibilityAddTraits(.isHeader)
                Text(viewModel.mode == .join
                     ? "Ask whoever set up FamKey for the 6-letter invite code. It's on their Family tab."
                     : "You'll be the admin. Add the cars, then share the invite code with the family.")
                    .font(.body)
                    .foregroundStyle(Palette.textMuted)
                    .padding(.top, 10)

                Picker("Family", selection: $viewModel.mode) {
                    ForEach(OnboardingViewModel.Mode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.top, 24)

                field(title: "What does the family call you?") {
                    TextField("", text: $viewModel.displayName, prompt: Text("e.g. Kabir").foregroundStyle(Palette.textFaint))
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.next)
                        .focused($focusedField, equals: .name)
                        .onSubmit { focusedField = viewModel.mode == .join ? .code : .family }
                }

                switch viewModel.mode {
                case .join:
                    field(
                        title: "Invite code",
                        footer: viewModel.showsDemoHint ? "To explore with sample cars, use DEMO42." : nil
                    ) {
                        TextField("", text: $viewModel.inviteCode, prompt: Text("6 letters").foregroundStyle(Palette.textFaint))
                            .font(.system(.title2, design: .monospaced).weight(.semibold))
                            .tracking(4)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .submitLabel(.go)
                            .focused($focusedField, equals: .code)
                            .onSubmit { Task { await viewModel.submit() } }
                    }
                case .create:
                    field(title: "Family name") {
                        TextField("", text: $viewModel.householdName, prompt: Text("e.g. Home garage").foregroundStyle(Palette.textFaint))
                            .textInputAutocapitalization(.words)
                            .submitLabel(.go)
                            .focused($focusedField, equals: .family)
                            .onSubmit { Task { await viewModel.submit() } }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .safeAreaInset(edge: .bottom) {
            Button {
                focusedField = nil
                Task { await viewModel.submit() }
            } label: {
                ZStack {
                    Text(viewModel.mode == .join ? "Join family" : "Create family").opacity(viewModel.isWorking ? 0 : 1)
                    if viewModel.isWorking { ProgressView().tint(Palette.onAccent) }
                }
            }
            .buttonStyle(.primary)
            .disabled(!viewModel.canContinue)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(Palette.background.ignoresSafeArea())
        }
    }

    private func field<Content: View>(title: String, footer: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.textMuted)
            content()
                .foregroundStyle(Palette.text)
                .padding(.horizontal, 16)
                .frame(minHeight: 54)
                .card(radius: 14, stroke: Palette.lineStrong)
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(Palette.textMuted)
            }
        }
        .padding(.top, 22)
    }
}

#if DEBUG
#Preview("Details (on-device)") {
    OnboardingView(viewModel: OnboardingViewModel(
        services: PreviewSupport.services(),
        session: SessionStore(defaults: UserDefaults(suiteName: "preview") ?? .standard)
    ))
}

#Preview("Sign in with Apple") {
    var services = PreviewSupport.services()
    services.mode = .firebase
    return OnboardingView(viewModel: OnboardingViewModel(
        services: services,
        session: SessionStore(defaults: UserDefaults(suiteName: "preview") ?? .standard)
    ))
}
#endif
