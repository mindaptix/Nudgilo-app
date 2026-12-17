#if canImport(AppIntents)
import AppIntents
import Foundation

@available(iOS 16.0, *)
struct SetNudgiloReminderIntent: AppIntent {
  static var title: LocalizedStringResource = "Set Reminder with Nudgilo"
  static var description = IntentDescription("Creates a voice reminder in Nudgilo even when the app is closed.")
  static var openAppWhenRun: Bool = false

  @Parameter(title: "Reminder", requestValueDialog: IntentDialog("What would you like Nudgilo to remind you about?"))
  var command: String

  func perform() async throws -> some IntentResult & ProvidesDialog {
    let result = await VoiceWakeStore.createReminder(from: command)
    if let clarification = result.clarification {
      return .result(dialog: IntentDialog(stringLiteral: clarification))
    }
    let summary = result.titles.joined(separator: ", ")
    await MainActor.run {
      VoiceWakeManager.shared.notifyReminderCreated()
    }
    return .result(dialog: IntentDialog(stringLiteral: "Got it, I've set \(summary)."))
  }
}

@available(iOS 16.0, *)
struct NudgiloShortcutsProvider: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: SetNudgiloReminderIntent(),
      phrases: [
        "Set a reminder in \(.applicationName)",
        "Hey \(.applicationName)",
        "Remind me with \(.applicationName)",
      ],
      shortTitle: "Set Reminder",
      systemImageName: "mic.fill"
    )
  }
}
#endif
