/// Reduces text to lowercase letters and digits, so that "X-gal", "x gal" and "xgal" match.
/// Greek letters that appear in lab terms are spelled out.
func normalizedKey(_ text: String) -> String {
    var key = ""
    for character in text.lowercased() {
        switch character {
        case "α": key += "alpha"
        case "β": key += "beta"
        case "\u{00B5}", "\u{03BC}": key += "u"  // Unicode has two micro signs.
        default:
            if character.isLetter || character.isNumber {
                key.append(character)
            }
        }
    }
    return key
}
