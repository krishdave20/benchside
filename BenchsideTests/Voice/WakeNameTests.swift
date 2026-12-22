import Testing

@testable import Benchside

struct WakeNameTests {
    @Test(arguments: [
        ("Hey Benchside how much amp", "how much amp"), ("hey bench side, how much 100x amp", "how much 100x amp"),
        ("Hey bench-side yes", "yes"), ("Okay beach side what is 5 mL", "what is 5 mL"),
        ("so then I said hey Benchside same again", "same again"),
        ("hey benchside how much hey benchside same again", "same again"),
        ("Hey Benchside", ""), ("Hey, Benchside!", ""),
    ])
    func hearsTheName(heard: String, command: String) {
        #expect(WakeName.command(in: heard) == command)
    }

    @Test(arguments: [
        "", "hey", "Benchside", "leave it at the bench side", "hey there", "hey bench", "hey Ben side with me",
        "hey, the plate is on the bench side", "how much amp for 10 mL",
    ])
    func ignoresOtherTalk(heard: String) {
        #expect(WakeName.command(in: heard) == nil)
    }
}
