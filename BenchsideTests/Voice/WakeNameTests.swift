import Testing

@testable import Benchside

struct WakeNameTests {
    @Test(arguments: [
        ("Hey Erlen how much amp", "how much amp"), ("hey er len, how much 100x amp", "how much 100x amp"),
        ("Hey Arlen yes", "yes"), ("Okay Erlin what is 5 mL", "what is 5 mL"),
        ("so then I said hey Erlen same again", "same again"),
        ("hey erlen how much hey erlen same again", "same again"),
        ("Hey Erlen", ""), ("Hey, Erlen!", ""),
    ])
    func hearsTheName(heard: String, command: String) {
        #expect(WakeName.command(in: heard) == command)
    }

    @Test(arguments: [
        "", "hey", "Erlen", "put it in the Erlenmeyer", "hey there", "hey Aaron", "hey Ellen how much amp",
        "hey, wash the Erlenmeyer", "how much amp for 10 mL",
    ])
    func ignoresOtherTalk(heard: String) {
        #expect(WakeName.command(in: heard) == nil)
    }
}
