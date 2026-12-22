import Testing

@testable import Benchside

@Suite struct NumberTests {
    private func read(_ text: String) -> (value: Double, used: Int, total: Int)? {
        let tokens = Tokenizer.tokens(in: text)
        return NumberReader.read(tokens, at: 0).map { ($0.value, $0.end, tokens.count) }
    }

    @Test(arguments: [
        ("five", 5), ("fifteen", 15), ("ninety-five", 95), ("ninety five point five", 95.5),
        ("point five", 0.5), ("point oh five", 0.05), ("zero point zero five", 0.05),
        ("one point two five", 1.25), ("point twenty five", 0.25), ("a hundred", 100), ("hundred", 100),
        ("one hundred and fifty", 150), ("two hundred fifty", 250), ("fifteen hundred", 1500),
        ("thirteen thousand", 13_000), ("one thousand two hundred", 1200), ("one point five million", 1.5e6),
        ("two and a half", 2.5), ("one fifty", 150), ("two twenty five", 225), ("minus twenty", -20),
        ("10", 10), ("95.5", 95.5), ("13,000", 13_000), ("-80", -80), ("1e5", 1e5), ("10^5", 1e5),
        ("10^-5", 1e-5), ("10 to the minus 5", 1e-5), ("ten to the fifth", 1e5), ("13k", 13_000),
        ("1.5 million", 1.5e6), (".5", 0.5),
    ])
    func readsTheWholePhrase(text: String, value: Double) throws {
        let number = try #require(read(text))
        #expect(close(number.value, value), "\(number.value)")
        #expect(number.used == number.total)
    }

    /// Two numbers side by side must stay two numbers.
    @Test(arguments: [("ninety five fifteen", 95), ("sixty thirty", 60), ("thirty, seventy-two", 30), ("five, ten", 5)])
    func doesNotRunNumbersTogether(text: String, value: Double) throws {
        let number = try #require(read(text))
        #expect(number.value == value)
        #expect(number.used < number.total)
    }

    @Test(arguments: ["to", "for", "a", "and", "won", "", "mikes"]) func otherWordsAreNotNumbers(text: String) {
        #expect(read(text) == nil)
    }

    @Test func colloquialNumbersAreFlagged() {
        #expect(NumberReader.read(Tokenizer.tokens(in: "one fifty"), at: 0)?.isColloquial == true)
        #expect(NumberReader.read(Tokenizer.tokens(in: "one hundred fifty"), at: 0)?.isColloquial == false)
    }

    @Test func splitsRunTogetherUnits() {
        #expect(Tokenizer.tokens(in: "10mL").map(\.text) == ["10", "mL"])
        #expect(Tokenizer.tokens(in: "50µg/mL").map(\.text) == ["50", "µg", "/", "mL"])
        #expect(Tokenizer.tokens(in: "OD600 T4").map(\.text) == ["OD600", "T4"])
        #expect(Tokenizer.tokens(in: "1:4").map(\.kind) == [.ratio(1, 4)])
    }
}
