import SwiftUI
import UIKit

/// A person's photo in a circle, or their initials when they haven't added one.
struct MemberAvatar: View {
    let member: Member
    var size: CGFloat = 36
    var tint: Color = Palette.accentText
    var fill: Color = Color(hex: 0x1F3A2B)

    var body: some View {
        if let data = member.photo, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            InitialsAvatar(name: member.displayName, size: size, tint: tint, fill: fill)
        }
    }
}

#if DEBUG
#Preview {
    HStack(spacing: 12) {
        MemberAvatar(member: DemoData.mom, size: 60)
        MemberAvatar(member: DemoData.uncle, size: 44, tint: Palette.amber, fill: Palette.amberSoft)
    }
    .padding()
    .screenBackground()
}
#endif
