import Foundation
import Vision
import UIKit

enum OCRError: LocalizedError {
    case noTextFound
    case imageUnreadable
    var errorDescription: String? {
        switch self {
        case .noTextFound: return "We could not read any text on this card. Try better light, hold the phone flat above the card, and retake."
        case .imageUnreadable: return "That photo could not be opened. Pick another photo or scan the card again."
        }
    }
}

/// Guards a checked continuation against double-resume (Vision can report via both
/// the completion handler and a thrown perform error).
private final class ResumeOnce<T> {
    private var continuation: CheckedContinuation<T, Error>?
    private let lock = NSLock()
    init(_ continuation: CheckedContinuation<T, Error>) { self.continuation = continuation }
    func resume(returning value: T) {
        lock.lock(); defer { lock.unlock() }
        continuation?.resume(returning: value); continuation = nil
    }
    func resume(throwing error: Error) {
        lock.lock(); defer { lock.unlock() }
        continuation?.resume(throwing: error); continuation = nil
    }
}

enum OCRService {
    /// Runs barcode (QR/vCard) detection first — a printed vCard QR beats OCR every time —
    /// then accurate text recognition. All on-device; no image leaves the phone.
    static func recognize(image: UIImage) async throws -> ParsedCard {
        guard let cgImage = image.cgImage else { throw OCRError.imageUnreadable }

        if let payload = try? await detectQRCode(cgImage: cgImage),
           let fromQR = CardParser.parseVCard(payload) {
            return fromQR
        }

        let lines = try await recognizeText(cgImage: cgImage)
        guard !lines.isEmpty else { throw OCRError.noTextFound }
        return CardParser.parse(lines: lines)
    }

    private static func detectQRCode(cgImage: CGImage) async throws -> String? {
        try await withCheckedThrowingContinuation { continuation in
            let once = ResumeOnce(continuation)
            let request = VNDetectBarcodesRequest { request, error in
                if let error { once.resume(throwing: error); return }
                let payload = (request.results as? [VNBarcodeObservation])?
                    .first(where: { $0.symbology == .qr })?
                    .payloadStringValue
                once.resume(returning: payload)
            }
            request.symbologies = [.qr]
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do { try handler.perform([request]) } catch { once.resume(throwing: error) }
        }
    }

    private static func recognizeText(cgImage: CGImage) async throws -> [OCRLine] {
        try await withCheckedThrowingContinuation { continuation in
            let once = ResumeOnce(continuation)
            let request = VNRecognizeTextRequest { request, error in
                if let error { once.resume(throwing: error); return }
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations.compactMap { obs -> OCRLine? in
                    guard let top = obs.topCandidates(1).first else { return nil }
                    return OCRLine(
                        text: top.string,
                        height: Double(obs.boundingBox.height),
                        y: Double(obs.boundingBox.origin.y),
                        confidence: Double(top.confidence)
                    )
                }
                // Top of card first (Vision origin is bottom-left).
                once.resume(returning: lines.sorted { $0.y > $1.y })
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["en-US"]
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do { try handler.perform([request]) } catch { once.resume(throwing: error) }
        }
    }
}
