import Foundation
import Testing

@testable import Benchside

struct ReleaseTests {
    /// The number is written in the project and in the list. This is what keeps them the same.
    @Test func theAppIsTheNewestVersionInTheList() {
        #expect(AppFacts.version == Release.current.version)
        #expect(AppFacts.build.flatMap { Int($0) } != nil)
    }

    @Test func versionsGoUpAndDatesNeverGoBack() throws {
        for (newer, older) in zip(Release.all, Release.all.dropFirst()) {
            #expect(try #require(VersionNumber(older.version)) < #require(VersionNumber(newer.version)))
            #expect(try #require(older.day) <= #require(newer.day))
        }
    }

    @Test func everyChangeIsInExactlyOneVersion() {
        let listed = Release.all.flatMap(\.news)
        #expect(listed.count == News.allCases.count)
        #expect(Set(listed) == Set(News.allCases))
        #expect(!Release.all.contains { $0.news.isEmpty })
    }

    /// 1.0 is the first version in the App Store, and nothing before it is.
    @Test func onlyVersionOneAndLaterAreMain() throws {
        let one = try #require(VersionNumber("1.0"))
        for release in Release.all {
            #expect(try #require(VersionNumber(release.version)) >= one || release.stage != .main)
        }
    }

    @Test func numbersAreComparedAsNumbers() throws {
        let nine = try #require(VersionNumber("0.9")), ten = try #require(VersionNumber("0.10"))
        #expect(nine < ten)
        #expect(try #require(VersionNumber("0.5")) < #require(VersionNumber("0.5.1")))
        #expect(ten.description == "0.10")
        for text in ["", "1", "1.", "0.5.1.2", "0.x", "-1.0"] { #expect(VersionNumber(text) == nil, "\(text)") }
    }
}
