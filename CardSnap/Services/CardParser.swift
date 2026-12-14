import Foundation

/// Pure-Swift business-card parser. No UIKit/Vision imports so it is unit-testable anywhere.
/// Input: OCR lines with layout hints. Output: structured fields + per-field confidence.
enum CardParser {

    static func parse(lines input: [OCRLine]) -> ParsedCard {
        var card = ParsedCard()
        let lines = input
            .map { OCRLine(text: clean($0.text), height: $0.height, y: $0.y, confidence: $0.confidence) }
            .filter { !$0.text.isEmpty }
        card.rawText = lines.map(\.text).joined(separator: "\n")
        let joined = lines.map(\.text).joined(separator: "\n")

        card.emails = unique(matches(in: joined, pattern: #"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#).map { $0.lowercased() })
        card.websites = unique(matches(in: joined, pattern: #"(?:https?://)?(?:www\.)[A-Za-z0-9.-]+\.[A-Za-z]{2,}(?:/[^\s]*)?"#)
            + matches(in: joined, pattern: #"https?://[A-Za-z0-9.-]+\.[A-Za-z]{2,}(?:/[^\s]*)?"#))
        if let li = card.websites.first(where: { $0.lowercased().contains("linkedin") }) {
            card.linkedin = li
            card.websites.removeAll { $0 == li }
        }
        card.gstin = matches(in: joined.uppercased(), pattern: #"\b[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]\b"#).first ?? ""
        card.phones = extractPhones(from: joined)
        card.address = extractAddress(lines: lines)

        // Lines already explained by email/phone/web/address are not name/company candidates.
        var consumed = Set<Int>()
        for (i, line) in lines.enumerated() {
            let t = line.text
            if card.emails.contains(where: { t.lowercased().contains($0) })
                || t.lowercased().contains("www.") || t.lowercased().contains("http")
                || (!card.gstin.isEmpty && t.uppercased().contains(card.gstin))
                || isMostlyPhone(t) || isAddressLine(t) {
                consumed.insert(i)
            }
        }

        let candidates = lines.enumerated().filter { !consumed.contains($0.offset) }.map(\.element)

        // Job title: keyword match wins.
        if let titleLine = candidates.first(where: { isTitleLine($0.text) }) {
            card.jobTitle = titleLine.text
            card.confidence["jobTitle"] = .medium
        }

        // Company: legal suffix / industry word / ALL-CAPS-ish line, else derive from email domain.
        if let companyLine = candidates.first(where: { isCompanyLine($0.text) && $0.text != card.jobTitle }) {
            card.company = companyLine.text
            card.confidence["company"] = .medium
        } else if let email = card.emails.first, let domain = email.split(separator: "@").last,
                  !freeMailDomains.contains(String(domain)) {
            card.company = String(domain).split(separator: ".").first.map { $0.capitalized } ?? ""
            card.confidence["company"] = .low
        }

        // Name: biggest, highest text that is not title/company and looks like a person name.
        let namePool = candidates.filter {
            $0.text != card.jobTitle && $0.text != card.company && looksLikeName($0.text)
        }
        let ranked = namePool.sorted { a, b in
            let scoreA = a.height * 2 + a.y
            let scoreB = b.height * 2 + b.y
            return scoreA > scoreB
        }
        if let nameLine = ranked.first {
            let parts = nameLine.text.split(separator: " ").map(String.init)
            if parts.count >= 2 {
                card.firstName = parts.dropLast().joined(separator: " ")
                card.lastName = parts.last ?? ""
            } else {
                card.firstName = nameLine.text
            }
            card.confidence["name"] = (nameLine.confidence > 0.8 && namePool.count == 1) ? .high : .medium
        }

        // If company still empty, take the topmost remaining candidate above the name.
        if card.company.isEmpty, let top = candidates.first(where: { $0.text != card.fullName && $0.text != card.jobTitle }) {
            card.company = top.text
            card.confidence["company"] = .low
        }

        card.confidence["phone"] = card.phones.isEmpty ? .low : .high
        card.confidence["email"] = card.emails.isEmpty ? .low : .high
        return card
    }

    /// Parse a vCard payload from a QR code printed on the card (higher accuracy than OCR).
    static func parseVCard(_ payload: String) -> ParsedCard? {
        guard payload.uppercased().contains("BEGIN:VCARD") else { return nil }
        var card = ParsedCard()
        card.rawText = payload
        for rawLine in payload.split(separator: "\n") {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            let upper = line.uppercased()
            let value = line.split(separator: ":", maxSplits: 1).last.map(String.init) ?? ""
            if upper.hasPrefix("FN") {
                // Structured N wins; FN only fills gaps, split into first/last.
                if card.firstName.isEmpty {
                    let words = value.split(separator: " ").map(String.init)
                    if words.count >= 2 {
                        card.firstName = words.dropLast().joined(separator: " ")
                        if card.lastName.isEmpty { card.lastName = words.last ?? "" }
                    } else {
                        card.firstName = value
                    }
                }
            }
            else if upper.hasPrefix("N;") || upper.hasPrefix("N:") {
                let parts = value.split(separator: ";").map(String.init)
                if parts.count >= 2 { card.lastName = parts[0]; card.firstName = parts[1] }
            }
            else if upper.hasPrefix("TITLE") { card.jobTitle = value }
            else if upper.hasPrefix("ORG") { card.company = value.replacingOccurrences(of: ";", with: " ") }
            else if upper.hasPrefix("TEL") { card.phones.append(value) }
            else if upper.hasPrefix("EMAIL") { card.emails.append(value.lowercased()) }
            else if upper.hasPrefix("URL") { card.websites.append(value) }
            else if upper.hasPrefix("ADR") { card.address = value.replacingOccurrences(of: ";", with: ", ") }
        }
        card.phones = unique(card.phones)
        card.emails = unique(card.emails)
        card.confidence = ["name": .high, "phone": .high, "email": .high, "company": .high]
        return card.isSaveable ? card : nil
    }

    // MARK: - Field extraction helpers

    static func extractPhones(from text: String) -> [String] {
        // Candidate runs of phone-ish characters, then validate digit counts.
        let candidates = matches(in: text, pattern: #"\+?\d[\d\s\-().]{6,}\d"#)
        var phones: [String] = []
        for raw in candidates {
            let digits = raw.filter(\.isNumber)
            guard digits.count >= 7, digits.count <= 15 else { continue }
            // Skip PIN codes / years / GSTIN fragments: a bare 6-digit run never reaches here,
            // and a 4-digit year alone is too short.
            phones.append(normalizePhone(raw))
        }
        return unique(phones)
    }

    static func normalizePhone(_ raw: String, defaultCountryCode: String = "+91") -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        var digits = trimmed.filter(\.isNumber)
        if trimmed.hasPrefix("+") { return "+" + digits }
        if digits.count == 10, let first = digits.first, "6789".contains(first) {
            return defaultCountryCode + " " + digits // Indian mobile
        }
        if digits.count == 11, digits.hasPrefix("0") { digits.removeFirst(); return defaultCountryCode + " " + digits }
        if digits.count == 12, digits.hasPrefix("91") { return "+" + digits }
        return trimmed
    }

    /// Last-10-digits key used for duplicate detection.
    static func phoneKey(_ phone: String) -> String {
        let digits = phone.filter(\.isNumber)
        return String(digits.suffix(10))
    }

    static func extractAddress(lines: [OCRLine]) -> String {
        let addressLines = lines.map(\.text).filter(isAddressLine)
        return addressLines.joined(separator: ", ")
    }

    static func isAddressLine(_ text: String) -> Bool {
        let lower = text.lowercased()
        let keywords = ["road", "street", "nagar", "layout", "floor", "block", "sector", "phase",
                        "bengaluru", "bangalore", "mumbai", "delhi", "chennai", "hyderabad", "pune",
                        "kolkata", "ahmedabad", "india", "ave", "blvd", "suite", "plot"]
        if keywords.contains(where: { lower.contains($0) }) { return true }
        // Indian PIN code: 6 digits, first not zero.
        return !matches(in: text, pattern: #"\b[1-9][0-9]{5}\b"#).isEmpty && text.count > 8
    }

    static func isMostlyPhone(_ text: String) -> Bool {
        let digits = text.filter(\.isNumber).count
        let letters = text.filter(\.isLetter).count
        return digits >= 7 && digits > letters * 2
    }

    static let titleKeywords = ["manager", "director", "founder", "co-founder", "ceo", "cto", "cfo", "coo",
        "engineer", "consultant", "head", "vp", "vice president", "sales", "marketing", "partner",
        "proprietor", "owner", "architect", "designer", "developer", "analyst", "executive", "officer",
        "president", "chairman", "principal", "lead", "specialist", "representative", "doctor", "dr."]

    static func isTitleLine(_ text: String) -> Bool {
        let lower = text.lowercased()
        return titleKeywords.contains { lower.contains($0) } && text.count < 60
    }

    static let companyMarkers = ["pvt", "ltd", "llc", "inc", "gmbh", "technologies", "technology",
        "solutions", "labs", "studio", "systems", "consulting", "enterprises", "industries",
        "services", "software", "digital", "group", "company", "&"]

    static func isCompanyLine(_ text: String) -> Bool {
        let lower = text.lowercased()
        return companyMarkers.contains { lower.contains($0) }
    }

    static func looksLikeName(_ text: String) -> Bool {
        let words = text.split(separator: " ")
        guard (1...4).contains(words.count), text.count >= 3, text.count <= 40 else { return false }
        guard text.allSatisfy({ $0.isLetter || $0 == " " || $0 == "." || $0 == "-" || $0 == "'" }) else { return false }
        let lower = text.lowercased()
        if titleKeywords.contains(where: { lower == $0 }) { return false }
        return words.allSatisfy { word in
            let w = String(word)
            return w.first?.isUppercase == true || w.count <= 2 // initials like "M."
        }
    }

    static let freeMailDomains: Set<String> = ["gmail.com", "yahoo.com", "yahoo.in", "hotmail.com",
        "outlook.com", "icloud.com", "rediffmail.com", "proton.me", "protonmail.com"]

    // MARK: - Utilities

    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func matches(in text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { m in
            Range(m.range, in: text).map { String(text[$0]) }
        }
    }

    static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { seen.insert($0).inserted }
    }
}
