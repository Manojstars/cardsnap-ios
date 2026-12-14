import SwiftUI
import UserNotifications

struct SuccessView: View {
    var card: ParsedCard
    var onDone: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56)).foregroundStyle(DS.success)
            Text("Saved to Contacts").font(.title2.bold()).foregroundStyle(DS.ink)
            Text([card.fullName, card.company].filter { !$0.isEmpty }.joined(separator: " · "))
                .foregroundStyle(DS.muted)

            VStack(spacing: 12) {
                if let phone = card.phones.first {
                    HStack(spacing: 12) {
                        actionButton("Call", "phone.fill") {
                            if let url = URL(string: "tel://\(phone.filter { $0.isNumber || $0 == "+" })") { openURL(url) }
                        }
                        actionButton("WhatsApp", "message.fill") {
                            let first = card.firstName.isEmpty ? "there" : card.firstName
                            if let url = ExportService.whatsappURL(for: phone, message: "Hi \(first), great meeting you. Sharing my details here so we stay in touch.") {
                                openURL(url)
                            }
                        }
                    }
                }
                if let email = card.emails.first {
                    actionButton("Send email", "envelope.fill") {
                        if let url = URL(string: "mailto:\(email)") { openURL(url) }
                    }
                }
                ShareLink(item: vCardFileURL()) {
                    Label("Share contact card (vCard)", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
            }

            Button("Scan next card") { onDone() }
                .buttonStyle(PrimaryButtonStyle())
            Button("Done") { onDone() }
        }
        .padding(DS.spacing * 1.5)
        .background(DS.paper)
    }

    private func actionButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    private func vCardFileURL() -> URL {
        let name = (card.fullName.isEmpty ? "contact" : card.fullName).replacingOccurrences(of: " ", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).vcf")
        try? ExportService.vCardData(for: card).write(to: url)
        return url
    }
}

enum FollowUpReminder {
    static func schedule(for card: ParsedCard) async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "Follow up with \(card.fullName.isEmpty ? "your new contact" : card.fullName)"
        content.body = card.metAt.isEmpty
            ? "You scanned their card yesterday. A short hello keeps the connection warm."
            : "You met at \(card.metAt). A short hello keeps the connection warm."
        content.sound = .default
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date().addingTimeInterval(24 * 3600))
        components.hour = 10
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: "followup-\(card.id.uuidString)", content: content, trigger: trigger)
        try? await center.add(request)
    }
}
