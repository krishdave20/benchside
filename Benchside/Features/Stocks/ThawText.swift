/// Words for thaws. They count, and never judge.
struct ThawText {
    /// "Thawed 3 times, last on Dec 23, 2026". Nil for a bottle nobody counts.
    func line(_ stock: Stock, spoken: Bool = false) -> String? {
        guard let last = stock.lastThaw else { return nil }
        let day = StockText().day(last, spoken: spoken)
        return stock.thawCount == 1 ? Copy.text("thaw.count.one", day) : Copy.text("thaw.count.other", String(stock.thawCount), day)
    }

    /// "Your limit is 5." Once it is reached: "That's your limit of 5."
    func limit(_ stock: Stock) -> String? {
        stock.ownThawLimit.map { Copy.text(stock.isAtThawLimit ? "thaw.limit.reached" : "thaw.limit.set", String($0)) }
    }
}
