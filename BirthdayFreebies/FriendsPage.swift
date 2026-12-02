import SwiftUI
import UserNotifications

struct FriendsPage: View {
    @State private var friends = FriendBook.load()
    @State private var name = ""
    @State private var date = Date()

    var body: some View {
        Page {
            BackHeader(title: L.t("friends.title"))
            Panel {
                IconRow(title: L.t("friends.add"), symbol: "person.crop.circle.badge.plus", tone: .coral, heading: true) {}
                TextField(L.t("friends.name"), text: $name)
                    .fieldStyle().accessibilityIdentifier("friends.name")
                DatePicker(L.t("friends.date"), selection: $date, displayedComponents: .date)
                    .accessibilityIdentifier("friends.date")
                PrimaryButton(L.t("friends.save"), id: "friends.save", symbol: "checkmark") { add() }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                Text(L.t("friends.hint")).font(.caption).foregroundStyle(Palette.muted)
            }
            ForEach(FriendBook.sorted(friends, from: .now)) { friend in
                Panel {
                    IconRow(title: friend.name, detail: detail(friend), symbol: "gift", tone: .butter) {
                        Button { remove(friend) } label: {
                            Image(systemName: "trash").font(.subheadline)
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .foregroundStyle(Palette.muted)
                        .accessibilityLabel(L.t("friends.delete"))
                        .accessibilityIdentifier("friends.delete.\(friend.name)")
                    }
                }
                .accessibilityIdentifier("friends.row.\(friend.name)")
            }
        }
    }

    private func detail(_ friend: FriendBirthday) -> String {
        let next = friend.next(from: .now)
        let label = next.formatted(.dateTime.month().day())
        let days = friend.daysUntil(from: .now)
        return days == 0 ? L.f("friends.today", label) : L.f("friends.in", label, days)
    }

    private func add() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let calendar = Calendar.current
        friends.append(FriendBirthday(name: trimmed, month: calendar.component(.month, from: date),
                                      day: calendar.component(.day, from: date)))
        name = ""
        persist()
    }

    private func remove(_ friend: FriendBirthday) {
        friends.removeAll { $0.id == friend.id }
        persist()
    }

    private func persist() {
        FriendBook.save(friends)
        let list = friends
        Task { await FriendReminders.schedule(list) }
    }
}

enum FriendReminders {
    static let prefix = "bffriend."

    static func schedule(_ friends: [FriendBirthday]) async {
        guard !Launch.testing else { return }
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
        guard !friends.isEmpty else { return }
        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            status = await center.notificationSettings().authorizationStatus
        }
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        for friend in FriendBook.sorted(friends, from: .now).prefix(25) {
            let before = friend.dayBefore
            for (suffix, month, day, key) in [("b", before.month, before.day, "friends.notify.tomorrow"),
                                              ("d", friend.month, friend.day, "friends.notify.today")] {
                let content = UNMutableNotificationContent()
                content.title = L.f(key, friend.name)
                content.body = L.t("friends.notify.body")
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(month: month, day: day, hour: 9),
                                                            repeats: true)
                try? await center.add(UNNotificationRequest(identifier: prefix + friend.id.uuidString + suffix,
                                                            content: content, trigger: trigger))
            }
        }
    }
}
