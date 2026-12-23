import Foundation
import Testing

@testable import Benchside

@Suite struct DayEntryReaderTests {
    private static let pcr = DayEntryReader.Name(id: UUID(), name: "PCR")
    private static let prep = DayEntryReader.Name(id: UUID(), name: "Miniprep")
    private static let gel = DayEntryReader.Name(id: UUID(), name: "Gel electrophoresis")
    private static let gelCut = DayEntryReader.Name(id: UUID(), name: "Gel extraction")

    /// At 10:00.
    private func read(
        _ text: String, saved: [DayEntryReader.Name] = [pcr, prep, gel], planned: [DayEntryReader.Name] = [],
        meetings: [(id: String, title: String)] = [], now: Int = 600
    ) -> [DayEntry] {
        DayEntryReader(saved: saved, planned: planned, meetings: meetings, now: now).read(text).entries
    }

    @Test func theFourWaysPeopleWriteALine() throws {
        let all = read("miniprep\nPCR at 2\nemail PI 20 min\ngel after PCR")
        try #require(all.count == 4)
        #expect(all.map(\.what) == [.saved(Self.prep.id), .saved(Self.pcr.id), .task, .saved(Self.gel.id)])
        #expect(all[1].minute == 14 * 60)
        #expect(all[2].words == "email PI" && all[2].length == 20)
        #expect(all[3].after == .line(1) && all[3].minute == nil)
        #expect(all.allSatisfy { $0.doubts.isEmpty })
    }

    @Test(arguments: [
        ("PCR at 2", 840), ("PCR at 11", 660), ("PCR at 14:30", 870), ("PCR @ 2pm", 840), ("2:15 pm PCR", 855), ("14:00 PCR", 840),
        ("PCR at noon", 720), ("PCR at two", 840), ("PCR in 20 min", 620), ("PCR\t3:00 PM", 900), ("PCR at 5.30", 1050),
    ])
    func times(_ line: String, _ minute: Int) throws {
        let entry = try #require(read(line).first)
        #expect(entry.minute == minute && entry.what == .saved(Self.pcr.id) && entry.doubts.isEmpty)
    }

    @Test(arguments: [
        ("Email 1.5 h", 90), ("Email 1 h 30 min", 90), ("Email 1h30", 90), ("Email for 45 minutes", 45), ("Email 20m", 20),
        ("Email, half an hour", 30), ("Email twenty minutes", 20), ("Email 2 to 3 pm", 60), ("Email from 10:30 to 11:15", 45),
    ])
    func lengths(_ line: String, _ length: Int) throws {
        let entry = try #require(read(line).first)
        #expect(entry.length == length && entry.words == "Email")
    }

    /// None of these numbers is a time.
    @Test(arguments: [
        "Leave plates at 4 °C", "Leave plates at 4 C", "Set gel at 100 V", "Make antibody 1:50", "1:50 dilution of antibody",
        "Dilute at 1:10", "Pour 2 gels", "Wash 3 x 5 min", "Check cells every 20 min", "Spin at 12 g", "Order 20 mL tubes", "Set oven at 37",
        "Look after the plants",
    ])
    func whatIsNotATimeStaysInTheWords(_ line: String) throws {
        let entry = try #require(read(line).first)
        #expect(entry.words == line)
        #expect(entry.minute == nil && entry.length == nil && entry.after == nil && entry.doubts.isEmpty && entry.what == .task)
    }

    @Test func aTimeThatIsOverIsSaidAndNotMoved() throws {
        let entry = try #require(read("PCR at 2", now: 15 * 60).first)
        #expect(entry.minute == nil && entry.doubts == [.over(14 * 60)])
        #expect(read("PCR tomorrow at 9", now: 15 * 60).first?.minute == 9 * 60)
        #expect(read("PCR tomorrow at 9", now: 15 * 60).first?.isTomorrow == true)
        #expect(read("PCR tomorrow at 2", now: 15 * 60).first?.minute == 14 * 60)
    }

    @Test func aNameThatFitsTwoIsAskedAbout() {
        #expect(read("gel", saved: [Self.gel, Self.gelCut]).first?.what == .unsure([Self.gel.id, Self.gelCut.id]))
        #expect(read("gel ext", saved: [Self.gel, Self.gelCut]).first?.what == .saved(Self.gelCut.id))
        #expect(read("PCR for plate 2").first?.what == .unsure([Self.pcr.id]))
        #expect(read("email Sam about PCR").first?.what == .task)
        #expect(read("run the mini prep").first?.what == .saved(Self.prep.id))
    }

    @Test func aLengthForAProtocolIsNotUsedInSilence() {
        let entry = read("PCR 2 h").first
        #expect(entry?.length == nil && entry?.doubts == [.lengthUnused(120)])
    }

    @Test func afterCanMeanLunchAMeetingOrSomethingPlanned() {
        #expect(read("gel after lunch").first?.after == .lunch)
        #expect(read("gel after lab meeting", meetings: [("m", "Lab meeting")]).first?.after == .meeting("m"))
        #expect(read("gel after miniprep", planned: [Self.prep]).first?.after == .planned(Self.prep.id))
        #expect(read("gel after PCR\nPCR after miniprep\nminiprep").map(\.after) == [.line(1), .line(2), nil])
    }

    @Test func aPastedListLosesItsBoxesAndHeadings() {
        let reading = DayEntryReader(saved: [Self.pcr], now: 600).read("## Today\n- [ ] PCR\n- [x] Order tips\n2. Label tubes")
        #expect(reading.entries.map(\.words) == ["PCR", "Label tubes"])
        #expect(reading.leftOut == ["Today", "Order tips"])
        #expect(read("  \n ").isEmpty)
    }
}
