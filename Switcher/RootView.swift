import SwiftUI

struct RootView: View {
    var onboarding: LaunchOptions.Onboarding = .stored

    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var hasFinishedOnboarding = false

    var body: some View {
        ZStack {
            if onboarding.showsList(hasSeenOnboarding: hasSeenOnboarding, finishedThisLaunch: hasFinishedOnboarding) {
                ContentView()
                    .tracksCurrentDate()
                    .transition(.opacity)
            } else {
                OnboardingView {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        hasFinishedOnboarding = true
                        if onboarding.persistsCompletion {
                            hasSeenOnboarding = true
                        }
                    }
                }
                .transition(.opacity)
            }
        }
    }
}
