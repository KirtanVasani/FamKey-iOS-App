import SwiftUI

/// Phone number, then the SMS code. iOS offers the code from Messages above the keyboard, so it's one tap.
struct PhoneSignInSheet: View {
    @Bindable var viewModel: PhoneSignInViewModel
    var title = "Sign in with your phone"
    var message = "We'll text you a code. Your number keeps your place in the family if you reinstall FamKey or get a new iPhone."
    var verifyLabel = "Continue"
    var isDestructive = false

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    private enum Field { case country, number, code }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    IconTile(
                        systemImage: isDestructive ? "person.crop.circle.badge.xmark" : "message.badge.filled.fill",
                        tint: isDestructive ? Palette.destructive : Palette.accent,
                        fill: isDestructive ? Palette.warningSoft : Palette.accentSoft,
                        size: 52
                    )
                    Text(viewModel.step == .enterNumber ? title : "Enter the code")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Palette.text)
                        .padding(.top, 16)
                        .accessibilityAddTraits(.isHeader)
                    Text(viewModel.step == .enterNumber ? message : viewModel.sentToText)
                        .font(.subheadline)
                        .foregroundStyle(Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)

                    switch viewModel.step {
                    case .enterNumber: numberField
                    case .enterCode: codeField
                    }

                    if let error = viewModel.errorMessage {
                        Label(error, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(Palette.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 12)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .safeAreaInset(edge: .bottom) { actions }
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
        .onChange(of: viewModel.step) { _, step in
            focusedField = step == .enterCode ? .code : .number
        }
        .onChange(of: viewModel.code) { _, code in
            // An autofilled code goes straight through: no extra tap.
            if code.count == viewModel.codeLength { Task { await viewModel.verify() } }
        }
        .onAppear {
            focusedField = viewModel.fixedNumber == nil ? .number : nil
        }
    }

    @ViewBuilder
    private var numberField: some View {
        if let fixed = viewModel.fixedNumber {
            Text("We'll text a code to your \(PhoneNumber.masked(fixed)).")
                .font(.body)
                .foregroundStyle(Palette.text)
                .padding(.top, 24)
        } else {
            HStack(spacing: 10) {
                TextField("", text: $viewModel.countryCode)
                    .keyboardType(.phonePad)
                    .frame(width: 64)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 54)
                    .card(radius: 14, stroke: Palette.lineStrong)
                    .focused($focusedField, equals: .country)
                    .accessibilityLabel("Country code")
                TextField("", text: $viewModel.number, prompt: Text("Mobile number").foregroundStyle(Palette.textFaint))
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 54)
                    .card(radius: 14, stroke: Palette.lineStrong)
                    .focused($focusedField, equals: .number)
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(Palette.text)
            .padding(.top, 24)

            if let hint = viewModel.numberHint {
                Text(hint.text)
                    .font(.footnote)
                    .foregroundStyle(hint.isProblem ? Palette.destructive : Palette.textMuted)
                    .padding(.top, 8)
                    .accessibilityLabel(hint.isProblem ? "Problem: \(hint.text)" : hint.text)
            }
        }
    }

    private var codeField: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("", text: $viewModel.code, prompt: Text("\(viewModel.codeLength)-digit code").foregroundStyle(Palette.textFaint))
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .font(.system(.title2, design: .monospaced).weight(.semibold))
                .tracking(6)
                .foregroundStyle(Palette.text)
                .padding(.horizontal, 16)
                .frame(minHeight: 54)
                .card(radius: 14, stroke: Palette.lineStrong)
                .focused($focusedField, equals: .code)
            HStack(spacing: 8) {
                Button("Resend code") { Task { await viewModel.sendCode() } }
                    .buttonStyle(.pillQuiet)
                if viewModel.fixedNumber == nil {
                    Button("Change number") { viewModel.changeNumber() }
                        .buttonStyle(.pillQuiet)
                }
            }
            .disabled(viewModel.isWorking)
        }
        .padding(.top, 24)
    }

    private var actions: some View {
        Button {
            Task {
                switch viewModel.step {
                case .enterNumber: await viewModel.sendCode()
                case .enterCode: await viewModel.verify()
                }
            }
        } label: {
            ZStack {
                Text(viewModel.step == .enterNumber ? "Send code" : verifyLabel)
                    .opacity(viewModel.isWorking ? 0 : 1)
                if viewModel.isWorking { ProgressView().tint(Palette.onAccent) }
            }
        }
        .buttonStyle(.primary)
        .disabled(viewModel.step == .enterNumber ? !viewModel.canSendCode : !viewModel.canVerify)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Palette.sheet.ignoresSafeArea())
    }
}

#if DEBUG
#Preview("Phone number") {
    Color.clear.sheet(isPresented: .constant(true)) {
        PhoneSignInSheet(viewModel: PhoneSignInViewModel(accounts: PreviewAccounts()) { _ in })
    }
    .preferredColorScheme(.dark)
}

#Preview("Error") {
    let viewModel = PhoneSignInViewModel(accounts: PreviewAccounts(failure: FamKeyError.tooManyAttempts)) { _ in }
    viewModel.number = "98765 43210"
    return Color.clear.sheet(isPresented: .constant(true)) {
        PhoneSignInSheet(viewModel: viewModel)
            .task { await viewModel.sendCode() }
    }
    .preferredColorScheme(.dark)
}

#Preview("Confirm deletion") {
    Color.clear.sheet(isPresented: .constant(true)) {
        PhoneSignInSheet(
            viewModel: PhoneSignInViewModel(accounts: PreviewAccounts(), fixedNumber: "+919876543210") { _ in },
            title: "Confirm it's you",
            message: "To delete your account, enter the code we text you.",
            verifyLabel: "Delete account",
            isDestructive: true
        )
    }
    .preferredColorScheme(.dark)
}
#endif
