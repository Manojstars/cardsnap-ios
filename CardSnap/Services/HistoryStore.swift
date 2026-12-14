import Foundation
import UIKit

/// Local history: JSON file + card photos in the app sandbox. Nothing leaves the device.
@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var cards: [ParsedCard] = []

    private var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CardSnapHistory", isDirectory: true)
    }
    private var indexURL: URL { directory.appendingPathComponent("history.json") }

    init() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([ParsedCard].self, from: data) else { return }
        cards = decoded.sorted { $0.scannedAt > $1.scannedAt }
    }

    func add(_ card: ParsedCard, photo: UIImage?, keepPhoto: Bool) {
        var stored = card
        if keepPhoto, let photo, let jpeg = photo.jpegData(compressionQuality: 0.8) {
            let name = "\(card.id.uuidString).jpg"
            try? jpeg.write(to: directory.appendingPathComponent(name))
            stored.photoFileName = name
        }
        cards.insert(stored, at: 0)
        persist()
    }

    func update(_ card: ParsedCard) {
        guard let index = cards.firstIndex(where: { $0.id == card.id }) else { return }
        cards[index] = card
        persist()
    }

    func delete(_ card: ParsedCard) {
        if let name = card.photoFileName {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
        cards.removeAll { $0.id == card.id }
        persist()
    }

    func deleteAll() {
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        cards = []
        persist()
    }

    func photo(for card: ParsedCard) -> UIImage? {
        guard let name = card.photoFileName,
              let data = try? Data(contentsOf: directory.appendingPathComponent(name)) else { return nil }
        return UIImage(data: data)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(cards) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}
