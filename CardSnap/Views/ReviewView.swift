import SwiftUI

struct ReviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State var card: ParsedCard
    var photo: UIImage?
    var onSaved: (ParsedCard) -> Void

    @State private var duplicates: [DuplicateMatch] = []
    @State private var showingDuplicates = false
    @State private var saving = false
    @State private var errorMessage: String?
    @State private var savedCard: ParsedCard?
    @State private var followUpTomorrow = false

    var body: some View {
        NavigationStack {
            Form {
                if let photo {
                    Section {
                        Image(uiImage: photo)
                            .resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: DS.radius))
                            .listRowInsets(EdgeInsets())
                    }
                }
                Section("Person") {
                    field("First name", text: $card.firstName, confidence: card.confidence["name"])
                    field("Last name", text: $card.lastName)
                    field("Job title", text: $card.jobTitle, confidence: card.confidence["jobTitle"])
                    field("Company", text: $card.company, confidence: card.confidence["company"])
                }
                Section("Contact") {
                    ForEach(Array(card.phones.enumerated()), id: \.offset) { index, _ in
                        field(index == 0 ? "Phone" : "Phone \(index + 1)",
                              text: $card.phones[index], confidence: card.confidence["phone"])
                            .keyboardType(.phonePad)
                    }
                    Button("Add phone") { card.phones.append("") }
                    ForEach(Array(card.emails.enumerated()), id: \.offset) { index, _ in
                        field(index == 0 ? "Email" : "Email \(index + 1)",
                              text: $card.emails[index], confidence: card.confidence["email"])
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                    }
                    Button("Add email") { card.emails.append("") }
                    ForEach(Array(card.websites.enumerated()), id: \.offset) { index, _ in
                        field("Website", text: $card.websites[index])
                            .keyboardType(.URL).textInputAutocapitalization(.never)
                    }
                    field("Address", text: $card.address)
                    if !card.gstin.isEmpty { field("GSTIN", text: $card.gstin) }
                }
                Section("Follow-up") {
                    field("Met at (event, place)", text: $card.metAt)
                    field("Notes", text: $card.notes)
                    Toggle("Remind me to follow up tomorrow", isOn: $followUpTomorrow)
                }
                Section {
                    DisclosureGroup("Text we read from the card") {
                        Text(card.rawText.isEmpty ? "No text read." : card.rawText)
                            .font(.caption.monospaced()).foregroundStyle(DS.muted)
                    }
                }
            }
            .navigationTitle("Check and save")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button { Task { await save() } } label: {
                        if saving { ProgressView() } else { Text("Save contact") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!card.isSaveable || saving)
                }
            }
            .alert("Possible duplicate", isPresented: $showingDuplicates) {
                if let first = duplicates.first {
                    Button("Update \(first.displayName)") { Task { await saveUpdating(first) } }
                }
                Button("Save as new contact") { Task { await saveNew() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(duplicates.map { "\($0.displayName) — \($0.reason.lowercased())" }.joined(separator: "\n"))
            }
            .alert("Could not save", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorMessage ?? "") }
            .sheet(item: $savedCard) { saved in
                SuccessView(card: saved) {
                    savedCard = nil
                    onSaved(saved)
                }
            }
        }
    }

    private func field(_ label: String, text: Binding<String>, confidence: FieldConfidence? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label).font(.caption).foregroundStyle(DS.muted)
                ConfidenceBadge(confidence: confidence)
            }
            TextField(label, text: text)
        }
    }

    private func cleaned() -> ParsedCard {
        var c = card
        c.phones = c.phones.map { CardParser.normalizePhone($0) }.filter { $0.filter(\.isNumber).count >= 7 }
        c.emails = c.emails.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }.filter { $0.contains("@") }
        c.websites = c.websites.filter { !$0.isEmpty }
        return c
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let candidate = cleaned()
        do {
            let found = try await ContactsService.findDuplicates(for: candidate)
            if found.isEmpty {
                try await performSaveNew(candidate)
            } else {
                duplicates = found
                showingDuplicates = true
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveNew() async {
        saving = true
        defer { saving = false }
        do { try await performSaveNew(cleaned()) } catch { errorMessage = error.localizedDescription }
    }

    private func performSaveNew(_ candidate: ParsedCard) async throws {
        var toSave = candidate
        toSave.savedContactIdentifier = try await ContactsService.save(card: candidate)
        if followUpTomorrow { await FollowUpReminder.schedule(for: toSave) }
        savedCard = toSave
    }

    private func saveUpdating(_ match: DuplicateMatch) async {
        saving = true
        defer { saving = false }
        do {
            var toSave = cleaned()
            try await ContactsService.update(identifier: match.identifier, with: toSave)
            toSave.savedContactIdentifier = match.identifier
            if followUpTomorrow { await FollowUpReminder.schedule(for: toSave) }
            savedCard = toSave
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
