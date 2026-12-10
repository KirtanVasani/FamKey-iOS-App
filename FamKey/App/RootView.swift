import SwiftUI

/// Shows onboarding until the person belongs to a family, then the main tabs.
struct RootView: View {
    let services: AppServices
    let session: SessionStore

    var body: some View {
        content
            // FamKey uses one dark look, as approved in the design.
            .preferredColorScheme(.dark)
            .tint(Palette.accent)
    }

    @ViewBuilder
    private var content: some View {
        if let member = session.member, let household = session.household {
            MainTabView(services: services, session: session, member: member, household: household)
                .id(member.id)
        } else {
            OnboardingView(viewModel: OnboardingViewModel(services: services, session: session))
        }
    }
}
