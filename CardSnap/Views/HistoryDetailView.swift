import SwiftUI

struct HistoryDetailView: View {
    @EnvironmentObject private var history: HistoryStore
    @Environment(\.dismiss) private var dismiss
    var card: ParsedCard

    var body: some View {
        Form {
            if let photo = history.photo(for: card) {
                Section {
                    Image(uiImage: photo).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: DS.radius))
                        .listRowInsets(EdgeInsets())
                }
            }
            Section("Contact") {
                row("Name", card.fullName)
                row("Job title", card.jobTitle)
                row("Company", card.company)
                ForEach(card.phones, id: \.self) { row("Phone", $0) }
                ForEach(card.emails, id: \.self) { row("Email", $0) }
                ForEach(card.websites, id: \.self) { row("Website", $0) }
                row("Address", card.address)
                row("GSTIN", card.gstin)
                row("Met at", card.metAt)
                row("Notes", card.notes)
            }
            Section {
                ShareLink(item: vCardFileURL()) {
                    Label("Share vCard", systemImage: "square.and.arrow.up")
                }
                Button(role: .destructive) {
                    history.delete(card)
                    dismiss()
                } label: {
                    Label("Delete from history", systemImage: "trash")
                }
            } footer: {
                Text("Deleting removes the scan and photo from CardSnap history. The contact saved in Apple Contacts stays.")
            }
        }
        .navigationTitle(card.fullName.isEmpty ? "Card" : card.fullName)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(DS.muted)
            Spacer()
            Text(value.isEmpty ? "—" : value).multilineTextAlignment(.trailing)
        }
    }

    private func vCardFileURL() -> URL {
        let name = (card.fullName.isEmpty ? "contact" : card.fullName).replacingOccurrences(of: " ", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).vcf")
        try? ExportService.vCardData(for: card).write(to: url)
        return url
    }
}

struct SettingsView: View {
    @EnvironmentObject private var history: HistoryStore
    @AppStorage("keepPhoto") private var keepPhoto = true
    @State private var showingDeleteAll = false

    var body: some View {
        Form {
            Section("Scanning") {
                Toggle("Keep card photo in history", isOn: $keepPhoto)
                Text("Photos stay in CardSnap's private storage on this phone. Turn this off to keep only the text fields.")
                    .font(.caption).foregroundStyle(DS.muted)
            }
            Section("Privacy") {
                Text("CardSnap reads cards on your device. Scans, photos, and history are never uploaded. There is no account in this version, so there is nothing to delete on a server.")
                    .font(.subheadline)
                Link("Privacy policy", destination: URL(string: "https://manojstars.github.io/cardsnap/privacy.html")!)
                Link("Support", destination: URL(string: "mailto:krishnaformanu@gmail.com")!)
            }
            Section {
                Button(role: .destructive) { showingDeleteAll = true } label: {
                    Label("Delete all scan history", systemImage: "trash")
                }
            } footer: {
                Text("Contacts already saved to Apple Contacts are not removed.")
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Delete all scan history?", isPresented: $showingDeleteAll, titleVisibility: .visible) {
            Button("Delete all history", role: .destructive) { history.deleteAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes every scan and card photo stored in CardSnap. Contacts in Apple Contacts stay.")
        }
    }
}
