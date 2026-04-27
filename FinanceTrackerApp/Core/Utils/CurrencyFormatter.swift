import Foundation

enum CurrencyFormatter {
    static func string(for amountInMinorUnits: Int, currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode

        let amount = Decimal(amountInMinorUnits) / 100
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }
}
