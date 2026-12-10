import Foundation

/// Turns what people type into the international format Firebase needs, and checks SMS codes.
enum PhoneNumber {
    /// The family is in India, so +91 is filled in. It can be changed on the sign-in screen.
    static let defaultCountryCode = "+91"
    static let codeLength = 6

    /// "+91" and "98765 43210" → "+919876543210". Nil when it can't be a real number.
    static func international(countryCode: String, number: String) -> String? {
        let country = countryCode.filter(\.isNumber)
        var local = number.filter(\.isNumber)
        // People often type the leading 0 they dial at home.
        while local.hasPrefix("0") { local.removeFirst() }
        guard (1...3).contains(country.count), (6...12).contains(local.count) else { return nil }
        return "+" + country + local
    }

    /// Keeps only digits and stops at 6, so pasted or autofilled codes still fit.
    static func cleanCode(_ text: String) -> String {
        String(text.filter(\.isNumber).prefix(codeLength))
    }

    /// "+919876543210" → "number ending 3210", so a screen never shows the whole number.
    static func masked(_ international: String) -> String {
        let digits = international.filter(\.isNumber)
        guard digits.count > 4 else { return international }
        return "number ending " + digits.suffix(4)
    }
}
