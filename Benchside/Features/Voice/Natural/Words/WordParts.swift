/// Taking words apart: endings, beginnings, and the small words that need no guessing.
enum WordParts {
    enum Ending { case plural, past, ongoing }

    static let everyday: Set = [
        "is", "it", "be", "as", "am", "at", "us", "he", "do", "go", "so", "no", "or", "on", "in", "if", "an", "me", "my",
        "we", "up",
        "by", "to", "of", "add", "all", "and", "are", "but", "can", "did", "for", "not", "now", "out", "the", "you", "who",
        "was",
    ]

    /// What a word may be with its ending taken off. The spelling decides which of them exist.
    static func stems(of word: String) -> [(Ending, [String])] {
        func drop(_ count: Int, _ added: String = "") -> String { word.dropLast(count) + added }
        func isDoubled(_ count: Int) -> Bool {
            let end = word.dropLast(count).suffix(2)
            return end.count == 2 && end.first == end.last && !"aeiou".contains(end.first ?? "a")
        }
        if word.hasSuffix("'s") { return [(.plural, [drop(2)])] }
        if word.hasSuffix("ies") { return [(.plural, [drop(1), drop(3, "y")])] }
        if word.hasSuffix("es") { return [(.plural, [drop(1), drop(2)])] }
        if word.hasSuffix("s"), !word.hasSuffix("ss") { return [(.plural, [drop(1)])] }
        if word.hasSuffix("ied") { return [(.past, [drop(1), drop(3, "y")])] }
        if word.hasSuffix("ed") { return [(.past, [drop(1), drop(2)] + (isDoubled(2) ? [drop(3)] : []))] }
        if word.hasSuffix("ing"), word.count > 4 {
            return [(.ongoing, [drop(3), drop(3, "e")] + (isDoubled(3) ? [drop(4)] : []))]
        }
        return []
    }

    static let ends: [(String, american: String, british: String)] = [
        ("ers", "əɹz", "əz"), ("er", "əɹ", "ə"), ("ly", "li", "li"), ("ness", "nəs", "nəs"), ("less", "ləs", "ləs"),
        ("able", "əbəl", "əbəl"), ("ful", "fəl", "fəl"),
    ]

    static let starts: [(String, american: String, british: String)] = [
        ("re", "ɹˌi", "ɹˌiː"), ("un", "ˌʌn", "ˌʌn"), ("pre", "pɹˌi", "pɹˌiː"), ("non", "nˌɑn", "nˌɒn"), ("sub", "sˌʌb", "sˌʌb"),
        ("de", "dˌi", "dˌiː"), ("co", "kˌO", "kˌQ"), ("dis", "dˌɪs", "dˌɪs"), ("mis", "mˌɪs", "mˌɪs"),
        ("anti", "ˌænti", "ˌanti"),
        ("multi", "mˌʌlti", "mˌʌlti"), ("micro", "mˌIkɹO", "mˌIkɹQ"), ("nano", "nˌænO", "nˌanQ"), ("mini", "mˌɪni", "mˌɪni"),
        ("ultra", "ˌʌltɹə", "ˌʌltɹə"), ("inter", "ˌɪntəɹ", "ˌɪntə"), ("super", "sˌupəɹ", "sˌuːpə"), ("over", "ˌOvəɹ", "ˌQvə"),
        ("under", "ˌʌndəɹ", "ˌʌndə"), ("auto", "ˌɔɾO", "ˌɔːtQ"), ("bio", "bˌIO", "bˌIQ"), ("photo", "fˌOɾO", "fˌQtQ"),
        ("thermo", "θˌɜɹmO", "θˌɜːmQ"), ("cryo", "kɹˌIO", "kɹˌIQ"), ("immuno", "ˌɪmjənO", "ˌɪmjʊnQ"),
        ("electro", "əlˌɛktɹO", "ɪlˌɛktɹQ"),
    ]

    static func start(_ word: String, _ accent: SpokenAccent) -> String? {
        starts.first { $0.0 == word }.map { accent == .british ? $0.british : $0.american }
    }
}
