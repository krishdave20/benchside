import SwiftUI

/// How protocols behave while they are followed: the timers, and how early to get things ready.
struct StepsPage: View {
    var body: some View {
        SettingsScroll(title: "settings.steps") {
            SettingsSection(title: "steps.timers") { StepTimerSwitch().sketchCard() }
            SettingsSection(title: "steps.ready") { ReadyLeadRows().sketchCard() }
        }
    }
}
