import SwiftUI
import PhotosUI

struct HomeView: View {
    @EnvironmentObject private var history: HistoryStore
    @State private var showingScanner = false
    @State private var photoItem: PhotosPickerItem?
    @State private var processingStep: String?
    @State private var reviewCard: ParsedCard?
    @State private var reviewPhoto: UIImage?
    @State private var errorMessage: String?
    @State private var searchText = ""
    @AppStorage("keepPhoto") private var keepPhoto = true

    private var filtered: [ParsedCard] {
        guard !searchText.isEmpty else { return history.cards }
        let q = searchText.lowercased()
        return history.cards.filter {
            $0.fullName.lowercased().contains(q) || $0.company.lowercased().contains(q)
                || $0.emails.contains { $0.contains(q) }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DS.paper.ignoresSafeArea()
                if let processingStep {
                    ProcessingView(step: processingStep)
                } else if history.cards.isEmpty {
                    emptyState
                } else {
                    historyList
                }
            }
            .navigationTitle("CardSnap")
            .searchable(text: $searchText, prompt: "Search name, company, email")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { SettingsView() } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .bottomBar) {
                    Button { showingScanner = true } label: {
                        Label("Scan a card", systemImage: "doc.viewfinder")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .sheet(isPresented: $showingScanner) {
                DocumentScannerView { image in
                    showingScanner = false
                    if let image { Task { await process(image: image) } }
                }
                .ignoresSafeArea()
            }
            .sheet(item: $reviewCard) { card in
                ReviewView(card: card, photo: reviewPhoto) { saved in
                    history.add(saved, photo: reviewPhoto, keepPhoto: keepPhoto)
                    reviewCard = nil
                }
            }
            .alert("Scan problem", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        await process(image: image)
                    } else {
                        errorMessage = OCRError.imageUnreadable.localizedDescription
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "rectangle.on.rectangle.angled")
                .font(.system(size: 56)).foregroundStyle(DS.accent)
            Text("Turn a stack of cards into contacts")
                .font(.title2.bold()).foregroundStyle(DS.ink)
                .multilineTextAlignment(.center)
            Text("Scan a card. Check the fields. Save. CardSnap reads the card on your phone — no account, no upload, unlimited free scans.")
                .foregroundStyle(DS.muted).multilineTextAlignment(.center)
            Button { showingScanner = true } label: {
                Label("Scan your first card", systemImage: "camera.viewfinder")
            }
            .buttonStyle(PrimaryButtonStyle())
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label("Use a photo instead", systemImage: "photo.on.rectangle")
            }
            Button("Try a sample card") {
                reviewCard = SampleCard.make()
                reviewPhoto = nil
            }
            .font(.subheadline)
        }
        .padding(DS.spacing * 1.5)
    }

    private var historyList: some View {
        List {
            Section {
                ForEach(filtered) { card in
                    NavigationLink { HistoryDetailView(card: card) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(card.fullName.isEmpty ? "No name read" : card.fullName)
                                .font(.headline).foregroundStyle(DS.ink)
                            Text([card.jobTitle, card.company].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.subheadline).foregroundStyle(DS.muted)
                            if let phone = card.phones.first {
                                Text(phone).font(.caption).foregroundStyle(DS.muted)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    offsets.map { filtered[$0] }.forEach(history.delete)
                }
            } header: {
                Text("Scanned cards")
            } footer: {
                if !history.cards.isEmpty {
                    ShareLink(item: csvFileURL()) {
                        Label("Export all for CRM (CSV)", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func csvFileURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("cardsnap-contacts.csv")
        try? ExportService.csv(for: history.cards).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func process(image: UIImage) async {
        processingStep = "Reading text on the card…"
        do {
            let parsed = try await OCRService.recognize(image: image)
            processingStep = "Checking for duplicates…"
            reviewPhoto = image
            reviewCard = parsed
        } catch {
            errorMessage = error.localizedDescription
        }
        processingStep = nil
    }
}

enum SampleCard {
    static func make() -> ParsedCard {
        CardParser.parse(lines: [
            OCRLine(text: "Priya Sharma", height: 0.09, y: 0.82, confidence: 0.97),
            OCRLine(text: "Senior Sales Manager", height: 0.04, y: 0.74, confidence: 0.95),
            OCRLine(text: "BrightPath Technologies Pvt Ltd", height: 0.05, y: 0.66, confidence: 0.93),
            OCRLine(text: "+91 98200 12345", height: 0.04, y: 0.40, confidence: 0.98),
            OCRLine(text: "priya.sharma@brightpath.in", height: 0.04, y: 0.33, confidence: 0.97),
            OCRLine(text: "www.brightpath.in", height: 0.04, y: 0.26, confidence: 0.94),
            OCRLine(text: "14 MG Road, Bengaluru 560001", height: 0.035, y: 0.18, confidence: 0.90)
        ])
    }
}
