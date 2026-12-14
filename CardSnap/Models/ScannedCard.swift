import Foundation

/// One recognized line of OCR text with layout hints from Vision.
struct OCRLine: Codable, Equatable {
    var text: String
    /// Normalized bounding box height (0...1). Bigger text is usually the name.
    var height: Double
    /// Normalized vertical position, 0 = bottom (Vision origin), 1 = top.
    var y: Double
    var confidence: Double
}

enum FieldConfidence: String, Codable {
    case high, medium, low
}

struct ParsedCard: Codable, Equatable, Identifiable {
    var id = UUID()
    var firstName: String = ""
    var lastName: String = ""
    var jobTitle: String = ""
    var company: String = ""
    var phones: [String] = []
    var emails: [String] = []
    var websites: [String] = []
    var address: String = ""
    var gstin: String = ""
    var linkedin: String = ""
    var notes: String = ""
    var metAt: String = ""
    var rawText: String = ""
    var confidence: [String: FieldConfidence] = [:]
    var scannedAt: Date = Date()
    /// File name (not path) of the card photo inside the app sandbox, if kept.
    var photoFileName: String?
    var savedContactIdentifier: String?

    var fullName: String {
        [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
    }
    var isSaveable: Bool {
        !fullName.isEmpty || !phones.isEmpty || !emails.isEmpty
    }
}
