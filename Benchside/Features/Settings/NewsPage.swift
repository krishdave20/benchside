import SwiftUI

/// One change worth telling people about. `Release` says which version it came with.
enum News: String, CaseIterable, Identifiable {
    case talking, planned, stepHelp, shelf, howto, connected, takeItOut, hearsMe, naturalVoice, readyMade, tapErlen, choosing, pausing, filling, dumping, reminding, hearsYou, outside, samples, passing, writeUp, speaking, backup, toolbox, yours, fun, following, filing, ahead, kits, boxes, calendars, loading, bottles, leaving, topics, book, meetings, again, pipettes, planning, hearing, versions, dressing, account, label, deleting, locations, protocols, voice, settings, sessions, stocks

    var id: String { rawValue }
}

/// Every version, newest first, with its stage and what came with it.
struct NewsPage: View {
    var body: some View {
        SettingsScroll(title: "settings.news") {
            ForEach(Release.all) { release in
                VStack(alignment: .leading, spacing: 14) {
                    header(release)
                    RuledRows(items: release.news) { entry in
                        SettingsText(title: Copy.text("news.\(entry.rawValue)"), text: Copy.text("news.\(entry.rawValue).body"))
                    }
                }
            }
            SettingsSection(title: "release.stages") {
                RuledRows(items: ReleaseStage.allCases.map(StageRow.init)) { row in
                    SettingsText(title: Copy.text("release.\(row.id)"), text: Copy.text("release.\(row.id).body"))
                }
            }
        }
    }

    private func header(_ release: Release) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // Side by side if they fit, and stacked if the text is large.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { name(release) }
                VStack(alignment: .leading, spacing: 8) { name(release) }
            }
            Text(details(release)).font(.subheadline).monospacedDigit().foregroundStyle(Look.faintInk)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func name(_ release: Release) -> some View {
        Text(Copy.text("about.version", release.version)).font(Look.title(.title)).monospacedDigit().fixedSize()
        StageStamp(stage: release.stage)
    }

    /// The build number is known only for the version that is running.
    private func details(_ release: Release) -> String {
        let day = release.day?.formatted(date: .long, time: .omitted)
        let build = release == .current ? AppFacts.build.map { Copy.text("release.build", $0) } : nil
        return [day, build].compactMap(\.self).joined(separator: ", ")
    }
}

private struct StageRow: Identifiable {
    let stage: ReleaseStage
    var id: String { stage.rawValue }
}

/// The stage, inked on like a rubber stamp.
struct StageStamp: View {
    let stage: ReleaseStage

    var body: some View {
        Text(Copy.text("release.\(stage.rawValue)"))
            .font(.system(.subheadline, design: .rounded, weight: .heavy))
            .foregroundStyle(Look.accent)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .overlay { SketchBox(corner: 8).stroke(Look.accent, lineWidth: 2) }
            .rotationEffect(.degrees(-3))
    }
}
