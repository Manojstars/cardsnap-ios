import Foundation
import Contacts

enum ExportService {

    static func vCardData(for card: ParsedCard) -> Data {
        let contact = ContactsService.makeMutableContact(from: card)
        return (try? CNContactVCardSerialization.data(with: [contact])) ?? Data()
    }

    /// CSV shaped for MY-CRM / HubSpot-style contact import.
    static func csv(for cards: [ParsedCard]) -> String {
        let header = "First Name,Last Name,Job Title,Company,Phone,Email,Website,LinkedIn,Address,GSTIN,Met At,Notes,Scanned Date"
        var rows = [header]
        let formatter = ISO8601DateFormatter()
        for card in cards {
            let fields = [
                card.firstName, card.lastName, card.jobTitle, card.company,
                card.phones.joined(separator: " / "), card.emails.joined(separator: " / "),
                card.websites.joined(separator: " / "), card.linkedin, card.address,
                card.gstin, card.metAt, card.notes, formatter.string(from: card.scannedAt)
            ]
            rows.append(fields.map(escape).joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    private static func escape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    static func whatsappURL(for phone: String, message: String) -> URL? {
        let digits = phone.filter(\.isNumber)
        guard digits.count >= 10 else { return nil }
        let encoded = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "https://wa.me/\(digits)?text=\(encoded)")
    }
}
