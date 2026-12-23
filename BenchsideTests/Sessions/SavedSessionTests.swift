import Foundation
import Testing

@testable import Benchside

/// A session as the first version of the app saved it. People have files like this on their phones,
/// so it has to keep opening. If this fails, change the code and never the text below.
@Suite struct SavedSessionTests {
    @Test func theFirstFormatStillOpens() throws {
        let session = try JSONDecoder().decode(Session.self, from: Data(Self.saved.utf8))
        #expect(session.isEnded)
        #expect(session.title == nil)
        #expect(session.entries.count == 6)
        #expect(session.entries[0].note?.text == "anneal at 58")
        #expect(session.entries[0].earlier.count == 1)
        // Saving it again changes nothing.
        let again = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(session))
        #expect(again == session)
    }

    private static let saved = #"""
        {"confirmedAt":800000500,"endedAt":800000600,"entries":[{"at":800000120,"content":{"note":{"_0":{"tags":["question"],
        "text":"anneal at 58"}}},"earlier":[{"content":{"note":{"_0":{"tags":[],"text":"anneal at 85"}}},
        "correctedAt":800000150}],"id":"00000000-0000-0000-0000-000000000002"},{"at":800000180,"content":{"calculation":{"_0":{"bottle":{"id":"00000000-0000-0000-0000-000000000006",
        "name":"Amp, door"},"reagent":"ampicillin","record":{"formula":"V1 = V2 × C2 / C1","inputs":[{"field":"stockConcentration",
        "isEstimate":false,"value":{"massConcentration":{"_0":{"baseValue":100}}}},{"field":"targetConcentration",
        "isEstimate":false,"value":{"massConcentration":{"_0":{"baseValue":0.1}}}},{"field":"finalVolume",
        "isEstimate":false,"value":{"volume":{"_0":{"baseValue":0.005}}}}],"kind":"dilution","results":[{"field":"stockVolume",
        "isEstimate":false,"value":{"volume":{"_0":{"baseValue":5e-06}}}},{"field":"diluentVolume","isEstimate":false,
        "value":{"volume":{"_0":{"baseValue":0.004995}}}}],"warnings":[]}}}},"earlier":[],"id":"00000000-0000-0000-0000-000000000003"},
        {"at":800000240,"content":{"timer":{"_0":{"kind":{"started":{"_0":{"stages":[{"repeats":35,"steps":[{"duration":{"baseValue":30},
        "name":"anneal","temperature":{"baseValue":58}}]}]}}},"name":"PCR","timer":"00000000-0000-0000-0000-000000000009"}}},
        "earlier":[],"id":"00000000-0000-0000-0000-000000000004"},{"at":800000300,"content":{"timer":{"_0":{"kind":{"stopped":{}},
        "name":"PCR","timer":"00000000-0000-0000-0000-000000000009"}}},"earlier":[],"id":"00000000-0000-0000-0000-000000000005"},
        {"at":800000360,"content":{"step":{"_0":{"protocolName":"Example","run":"00000000-0000-0000-0000-000000000008",
        "step":{"id":"00000000-0000-0000-0000-000000000007","isRepeat":false,"outcome":{"skipped":{"at":800000000,
        "reason":"no ice"}},"step":{"id":"00000000-0000-0000-0000-000000000007","name":"Step A","notes":""}}}}},
        "earlier":[],"id":"00000000-0000-0000-0000-000000000006"},{"at":800000420,"content":{"reading":{"_0":{"isEstimate":false,
        "label":"annealing temperature","value":{"temperature":{"_0":{"baseValue":58}}}}}},"earlier":[],
        "id":"00000000-0000-0000-0000-000000000007"}],"id":"00000000-0000-0000-0000-000000000001","startedAt":800000000}
        """#
}
