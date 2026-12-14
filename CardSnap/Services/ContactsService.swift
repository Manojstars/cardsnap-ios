import Foundation
import Contacts

enum ContactsError: LocalizedError {
    case accessDenied
    case accessRestricted
    case saveFailed(String)
    var errorDescription: String? {
        switch self {
        case .accessDenied: return "Contacts access is off. Turn it on in Settings → CardSnap → Contacts, then save again. Your scan is kept in History."
        case .accessRestricted: return "Contacts access is restricted on this device. Your scan is kept in History and can be shared as a vCard."
        case .saveFailed(let why): return "The contact could not be saved (\(why)). Your scan is kept in History — try again, or share it as a vCard."
        }
    }
}

struct DuplicateMatch: Identifiable {
    var id: String { identifier }
    var identifier: String
    var displayName: String
    var reason: String // "Same phone number" / "Same email" / "Same name and company"
}

enum ContactsService {
    private static let store = CNContactStore()

    static func requestAccess() async throws {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized:
            return
        case .denied:
            throw ContactsError.accessDenied
        case .restricted:
            throw ContactsError.accessRestricted
        case .notDetermined:
            let granted = try await store.requestAccess(for: .contacts)
            if !granted { throw ContactsError.accessDenied }
        @unknown default:
            // Future statuses (e.g. limited access on newer iOS): ask the system.
            let granted = try await store.requestAccess(for: .contacts)
            if !granted { throw ContactsError.accessDenied }
        }
    }

    static func findDuplicates(for card: ParsedCard) async throws -> [DuplicateMatch] {
        try await requestAccess()
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor
        ]
        var matches: [DuplicateMatch] = []
        var seen = Set<String>()

        func add(_ contacts: [CNContact], reason: String) {
            for c in contacts where seen.insert(c.identifier).inserted {
                let name = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                matches.append(DuplicateMatch(identifier: c.identifier,
                                              displayName: name.isEmpty ? c.organizationName : name,
                                              reason: reason))
            }
        }

        for phone in card.phones {
            let key = CardParser.phoneKey(phone)
            guard key.count == 10 else { continue }
            let predicate = CNContact.predicateForContacts(matching: CNPhoneNumber(stringValue: key))
            add((try? store.unifiedContacts(matching: predicate, keysToFetch: keys)) ?? [], reason: "Same phone number")
        }
        for email in card.emails {
            let predicate = CNContact.predicateForContacts(matchingEmailAddress: email)
            add((try? store.unifiedContacts(matching: predicate, keysToFetch: keys)) ?? [], reason: "Same email")
        }
        if matches.isEmpty, !card.fullName.isEmpty {
            let predicate = CNContact.predicateForContacts(matchingName: card.fullName)
            let found = (try? store.unifiedContacts(matching: predicate, keysToFetch: keys)) ?? []
            let sameCompany = found.filter {
                card.company.isEmpty || $0.organizationName.lowercased() == card.company.lowercased()
            }
            add(sameCompany, reason: "Same name and company")
        }
        return matches
    }

    /// Saves a new contact. Returns the new contact identifier.
    @discardableResult
    static func save(card: ParsedCard) async throws -> String {
        try await requestAccess()
        let contact = makeMutableContact(from: card)
        let request = CNSaveRequest()
        request.add(contact, toContainerWithIdentifier: nil)
        do { try store.execute(request) } catch { throw ContactsError.saveFailed(error.localizedDescription) }
        return contact.identifier
    }

    /// Merges scanned fields into an existing contact (adds missing phones/emails, fills blanks).
    static func update(identifier: String, with card: ParsedCard) async throws {
        try await requestAccess()
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor, CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactJobTitleKey as CNKeyDescriptor, CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor, CNContactEmailAddressesKey as CNKeyDescriptor,
            CNContactUrlAddressesKey as CNKeyDescriptor, CNContactPostalAddressesKey as CNKeyDescriptor
        ]
        let existing = try store.unifiedContact(withIdentifier: identifier, keysToFetch: keys)
        guard let mutable = existing.mutableCopy() as? CNMutableContact else {
            throw ContactsError.saveFailed("contact could not be edited")
        }
        if mutable.jobTitle.isEmpty { mutable.jobTitle = card.jobTitle }
        if mutable.organizationName.isEmpty { mutable.organizationName = card.company }
        let existingPhoneKeys = Set(mutable.phoneNumbers.map { CardParser.phoneKey($0.value.stringValue) })
        for phone in card.phones where !existingPhoneKeys.contains(CardParser.phoneKey(phone)) {
            mutable.phoneNumbers.append(CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: phone)))
        }
        let existingEmails = Set(mutable.emailAddresses.map { ($0.value as String).lowercased() })
        for email in card.emails where !existingEmails.contains(email.lowercased()) {
            mutable.emailAddresses.append(CNLabeledValue(label: CNLabelWork, value: email as NSString))
        }
        let request = CNSaveRequest()
        request.update(mutable)
        do { try store.execute(request) } catch { throw ContactsError.saveFailed(error.localizedDescription) }
    }

    static func makeMutableContact(from card: ParsedCard) -> CNMutableContact {
        let contact = CNMutableContact()
        contact.givenName = card.firstName
        contact.familyName = card.lastName
        contact.jobTitle = card.jobTitle
        contact.organizationName = card.company
        contact.phoneNumbers = card.phones.map {
            CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: $0))
        }
        contact.emailAddresses = card.emails.map {
            CNLabeledValue(label: CNLabelWork, value: $0 as NSString)
        }
        var urls = card.websites.map { CNLabeledValue(label: CNLabelWork, value: $0 as NSString) }
        if !card.linkedin.isEmpty {
            urls.append(CNLabeledValue(label: "LinkedIn", value: card.linkedin as NSString))
        }
        contact.urlAddresses = urls
        if !card.address.isEmpty {
            let postal = CNMutablePostalAddress()
            postal.street = card.address
            contact.postalAddresses = [CNLabeledValue(label: CNLabelWork, value: postal)]
        }
        // Notes are intentionally NOT written to CNContact: CNContactNoteKey needs an
        // Apple-approved entitlement. Notes/met-at/GSTIN live in app history + exports.
        return contact
    }
}
