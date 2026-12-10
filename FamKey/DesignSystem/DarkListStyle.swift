import SwiftUI

/// Puts system `List` and `Form` screens on FamKey's dark surfaces.
struct DarkListStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
            .toolbarBackground(Palette.background, for: .navigationBar)
            .environment(\.defaultMinListRowHeight, 50)
    }
}

extension View {
    func darkListStyle() -> some View {
        modifier(DarkListStyle())
    }
}
