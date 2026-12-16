import SwiftUI

/// Email and password, with Sign In / Create Account and a free password-reset email.
struct EmailSignInSheet: View {
    @Bindable var viewModel: EmailSignInViewModel

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    private enum Field { case email, password }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    IconTile(systemImage: "envelope.fill", tint: Palette.accent, fill: Palette.accentSoft, size: 52)
                    Text(viewModel.title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Palette.text)
                        .padding(.top, 16)
                        .accessibilityAddTraits(.isHeader)
                    Text(viewModel.message)
                        .font(.subheadline)
                        .foregroundStyle(Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)

                    if viewModel.allowsSignIn {
                        Picker("Account", selection: $viewModel.mode) {
                            ForEach(EmailSignInViewModel.Mode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.top, 20)
                    }

                    fields

                    if let error = viewModel.errorMessage {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(Palette.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 12)
                    }
                    if let info = viewModel.infoMessage {
                        Label(info, systemImage: "envelope.badge.fill")
                            .font(.footnote)
                            .foregroundStyle(Palette.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 12)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .safeAreaInset(edge: .bottom) { submitButton }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .toolbarBackground(Palette.sheet, for: .navigationBar)
        }
        .tint(Palette.accent)
        .presentationBackground(Palette.sheet)
        .interactiveDismissDisabled(viewModel.isWorking)
        .onChange(of: viewModel.isFinished) { _, finished in
            if finished { dismiss() }
        }
        .onAppear { focusedField = .email }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("", text: $viewModel.email, prompt: Text("Email").foregroundStyle(Palette.textFaint))
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .focused($focusedField, equals: .email)
                .onSubmit { focusedField = .password }
                .fieldStyle()
            if let problem = viewModel.emailProblem {
                hint(problem, isProblem: true)
            }

            SecureField("", text: $viewModel.password, prompt: Text("Password").foregroundStyle(Palette.textFaint))
                .textContentType(viewModel.mode == .create ? .newPassword : .password)
                .submitLabel(.go)
                .focused($focusedField, equals: .password)
                .onSubmit { Task { await viewModel.submit() } }
                .fieldStyle()
            if let password = viewModel.passwordHint {
                hint(password.text, isProblem: password.isProblem)
            }

            if viewModel.mode == .signIn {
                Button("Forgot password?") { Task { await viewModel.resetPassword() } }
                    .buttonStyle(.pillQuiet)
                    .disabled(viewModel.isWorking)
                    .padding(.top, 4)
            }
        }
        .padding(.top, 20)
    }

    private func hint(_ text: String, isProblem: Bool) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(isProblem ? Palette.destructive : Palette.textMuted)
            .accessibilityLabel(isProblem ? "Problem: \(text)" : text)
    }

    private var submitButton: some View {
        Button {
            focusedField = nil
            Task { await viewModel.submit() }
        } label: {
            ZStack {
                Text(viewModel.submitLabel).opacity(viewModel.isWorking ? 0 : 1)
                if viewModel.isWorking { ProgressView().tint(Palette.onAccent) }
            }
        }
        .buttonStyle(.primary)
        .disabled(!viewModel.canSubmit)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Palette.sheet.ignoresSafeArea())
    }
}

private extension View {
    func fieldStyle() -> some View {
        self
            .font(.body)
            .foregroundStyle(Palette.text)
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .card(radius: 14, stroke: Palette.lineStrong)
    }
}

#if DEBUG
#Preview("Sign in") {
    Text("Behind")
        .sheet(isPresented: .constant(true)) {
            EmailSignInSheet(viewModel: EmailSignInViewModel(accounts: PreviewAccounts()) { _, _, _ in })
        }
}

#Preview("Add to account") {
    Text("Behind")
        .sheet(isPresented: .constant(true)) {
            EmailSignInSheet(viewModel: EmailSignInViewModel(accounts: PreviewAccounts(), allowsSignIn: false) { _, _, _ in })
        }
}
#endif
