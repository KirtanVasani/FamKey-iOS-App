import Foundation

/// Checks and cleans what people type for a phone number, and turns it into the international
/// format Firebase needs (+919876543210).
enum PhoneNumber {
    /// The family is in India, so +91 is filled in. It can be changed on the sign-in screen.
    static let defaultCountryCode = "+91"
    static let codeLength = 6

    /// How long a mobile number is in a country, and what it may start with.
    struct Rule: Equatable {
        let lengths: ClosedRange<Int>
        /// Allowed first digits, or nil when any digit is fine.
        let firstDigits: Set<Character>?
        let startsWithHint: String?
    }

    /// India's mobile numbers are exactly 10 digits and start with 6, 7, 8 or 9. For other countries
    /// only the international limit is checked (at most 15 digits including the country code).
    static func rule(countryCode: String) -> Rule {
        let country = digits(countryCode)
        if country == "91" {
            return Rule(lengths: 10...10, firstDigits: ["6", "7", "8", "9"], startsWithHint: "6, 7, 8 or 9")
        }
        return Rule(lengths: 6...max(6, 15 - country.count), firstDigits: nil, startsWithHint: nil)
    }

    // MARK: Cleaning input as it's typed

    /// "+", then up to 3 digits, never starting with 0.
    static func cleanCountryCode(_ text: String) -> String {
        var country = digits(text)
        while country.hasPrefix("0") { country.removeFirst() }
        return "+" + country.prefix(3)
    }

    /// Digits only, at most the country's length. Handles pasted numbers that include the country
    /// code ("+91 98765 43210") or the leading 0 people dial at home ("098765 43210").
    static func cleanNumber(_ text: String, countryCode: String) -> String {
        let country = digits(countryCode)
        let maxLength = rule(countryCode: countryCode).lengths.upperBound
        var local = digits(text)
        // Only a whole pasted number (country code + full number) loses its prefix; an extra digit
        // typed on the end is simply cut off.
        if !country.isEmpty, local.count == country.count + maxLength, local.hasPrefix(country) {
            local.removeFirst(country.count)
        }
        while local.hasPrefix("0") { local.removeFirst() }
        return String(local.prefix(maxLength))
    }

    // MARK: Checking

    /// "+91" and "98765 43210" → "+919876543210". Nil unless it's a complete, valid number.
    static func international(countryCode: String, number: String) -> String? {
        let country = digits(countryCode)
        let local = cleanNumber(number, countryCode: countryCode)
        guard (1...3).contains(country.count), !country.hasPrefix("0") else { return nil }
        let rule = rule(countryCode: countryCode)
        guard rule.lengths.contains(local.count) else { return nil }
        if let first = local.first, let allowed = rule.firstDigits, !allowed.contains(first) { return nil }
        return "+" + country + local
    }

    /// What's wrong, to show under the field. Nil while the field is empty or the number is fine.
    static func problem(countryCode: String, number: String) -> String? {
        let country = digits(countryCode)
        if country.isEmpty { return "Enter a country code, like +91." }
        let local = cleanNumber(number, countryCode: countryCode)
        guard let first = local.first else { return nil }
        let rule = rule(countryCode: countryCode)
        if let allowed = rule.firstDigits, !allowed.contains(first), let hint = rule.startsWithHint {
            return "Mobile numbers here start with \(hint)."
        }
        return nil
    }

    /// "7 of 10 digits" while typing; nil once it's long enough or for countries without a fixed length.
    static func progress(countryCode: String, number: String) -> String? {
        let rule = rule(countryCode: countryCode)
        let count = cleanNumber(number, countryCode: countryCode).count
        guard rule.lengths.lowerBound == rule.lengths.upperBound, count < rule.lengths.lowerBound else { return nil }
        return "\(count) of \(rule.lengths.lowerBound) digits"
    }

    // MARK: Codes

    /// Keeps only digits and stops at the code's length, so pasted or autofilled codes still fit.
    static func cleanCode(_ text: String, length: Int = codeLength) -> String {
        String(text.filter(\.isNumber).prefix(length))
    }

    /// "+919876543210" → "+91 9876543210", so the country code stands apart from the number.
    static func displayed(_ international: String) -> String {
        guard international.hasPrefix("+") else { return international }
        let digits = String(international.dropFirst())
        guard digits.count > 4, digits.allSatisfy({ ("0"..."9").contains($0) }) else { return international }
        let length = countryCodeLength(of: digits)
        return "+" + digits.prefix(length) + " " + digits.dropFirst(length)
    }

    /// Country codes never share a start with each other: 1 and 7 are one digit, these two-digit ones are two, the rest three.
    private static func countryCodeLength(of digits: String) -> Int {
        let twoDigit: Set<String> = [
            "20", "27", "30", "31", "32", "33", "34", "36", "39", "40", "41", "43", "44", "45", "46", "47", "48", "49",
            "51", "52", "53", "54", "55", "56", "57", "58", "60", "61", "62", "63", "64", "65", "66",
            "81", "82", "84", "86", "90", "91", "92", "93", "94", "95", "98",
        ]
        if digits.hasPrefix("1") || digits.hasPrefix("7") { return 1 }
        return twoDigit.contains(String(digits.prefix(2))) ? 2 : 3
    }

    /// "+919876543210" → "number ending 3210", so a screen never shows the whole number.
    static func masked(_ international: String) -> String {
        let digits = international.filter(\.isNumber)
        guard digits.count > 4 else { return international }
        return "number ending " + digits.suffix(4)
    }

    private static func digits(_ text: String) -> String {
        // Only 0-9: `isNumber` would also let through other scripts' digits and fractions.
        String(text.filter { ("0"..."9").contains($0) })
    }
}
