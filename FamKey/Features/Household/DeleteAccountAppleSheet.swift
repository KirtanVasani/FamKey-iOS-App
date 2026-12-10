import SwiftUI

/// Asks someone signed in with Apple to sign in once more, which confirms it's really them deleting the account.
struct DeleteAccountAppleSheet: View {
    let onCredential: (AppleCredential) -> Void
    let onError: (Error) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.pillQuiet)
            }
            IconTile(systemImage: "person.crop.circle.badge.xmark", tint: Palette.destructive, fill: Palette.warningSoft, size: 52)
            Text("Confirm with Apple")
                .font(.title2.weight(.bold))
                .foregroundStyle(Palette.text)
            Text("Sign in with Apple once more to confirm. Your account is then deleted straight away.")
                .font(.subheadline)
                .foregroundStyle(Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            AppleSignInButton(label: .continue, onCredential: onCredential, onError: onError)
        }
        .padding(20)
        .screenBackground()
        .presentationDetents([.medium])
        .presentationBackground(Palette.sheet)
    }
}

#if DEBUG
#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            DeleteAccountAppleSheet(onCredential: { _ in }, onError: { _ in })
        }
        .preferredColorScheme(.dark)
}
#endif
