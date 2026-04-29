import Foundation

enum CurrencyFormatter {
    static func string(for amountInMinorUnits: Int, currencyCode: String) -> String {
        if currencyCode.uppercased() == "USDT" {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2

            let amount = Decimal(amountInMinorUnits) / 100
            let numberText = formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
            return "USDT \(numberText)"
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode

        let amount = Decimal(amountInMinorUnits) / 100
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }
}
