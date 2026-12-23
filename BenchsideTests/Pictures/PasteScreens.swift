import SwiftUI

@testable import Benchside

/// Pasting a list and checking it. Every name and number is made up.
extension PictureScreen {
    static let pasting: [PictureScreen] = [
        PictureScreen(name: "paste-list") { world in PasteListView(job: .stocks(world.stocks, book: world.locations)) },
        checking("paste-stocks", bottles) { .stocks($0.stocks, book: $0.locations) },
        checking("paste-stocks-ready", "Name\tConcentration\tLocation\nExample A\t50 mg/mL\tFreezer 2\nExample B\t10X\tFreezer 2") {
            .stocks($0.stocks, book: $0.locations)
        },
        checking("paste-kits", "- Third kit\n  - Buffer A\n  - Columns\n- Example kit") { .kits($0.lab, book: $0.locations) },
        checking("paste-locations", "- Freezer 9\n  - Drawer 1\n    - Box 1\n    - Box 2") { .locations($0.locations) },
        checking("paste-low", "- [ ] Foil\n- [x] Agarose\n- [ ] Gloves") { .low($0.lab) },
        PictureScreen(name: "kit-full") { _ in
            KitEditor(draft: KitDraft(ReagentKit(name: "Example kit", contents: ["Buffer A", "Columns"], note: "Catalog no.: EX-1")))
        },
    ]

    private static let bottles = """
        Name\tConcentration\tLocation\tMade\tSupplier\tNotes
        Example A\t50\tFreezer 2\t03/04/2026\tExample Co\tkeep dark
        Example B\t10%\tFreezer 9\t05/06/2026\t\t
        Example C\t\tFreezer 2\t\t\told tube
        Example D\t10X\t\t\t\t
        """

    private static func checking(_ name: String, _ text: String, _ job: @escaping @MainActor @Sendable (PictureWorld) -> PasteJob) -> PictureScreen {
        PictureScreen(name: name) { world in
            let job = job(world)
            return Pushed { PasteCheckView(job: job, sheet: PasteSheet(text, kind: job.kind)) { _ in } }
        }
    }
}
