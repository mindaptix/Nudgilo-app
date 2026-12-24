import AVFAudio
import Flutter
import Foundation
import Speech
import UIKit
import UserNotifications

enum VoiceWakeStore {
  static let enabledKey = "flutter.backgroundVoiceEnabled"
  static let installIdKey = "flutter.installation_id"
  static let parseURL = URL(string: "https://clock.mindaptix.com/api/v1/voice/parse")!

  static var isEnabled: Bool {
    get { UserDefaults.standard.bool(forKey: enabledKey) }
    set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
  }

  static func createReminder(from command: String) async -> (titles: [String], clarification: String?) {
    var request = URLRequest(url: parseURL)
    request.httpMethod = "POST"
    request.timeoutInterval = 30
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    let payload: [String: Any] = [
      "command": command,
      "timeZone": TimeZone.current.identifier,
      "supportsRepeat": true,
    ]
    guard let body = try? JSONSerialization.data(withJSONObject: payload) else {
      return ([], "Could not prepare voice command.")
    }
    request.httpBody = body

    do {
      let (data, response) = try await URLSession.shared.data(for: request)
      guard let http = response as? HTTPURLResponse, http.statusCode < 400,
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        return ([], "Could not reach Nudgilo server.")
      }

      if let clarification = json["clarification"] as? String,
         !clarification.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return ([], clarification)
      }

      guard let rawReminders = json["reminders"] as? [[String: Any]], !rawReminders.isEmpty else {
        return ([], "Please say the task and time again.")
      }

      let titles = saveLocallyAndSchedule(rawReminders)
      return (titles, nil)
    } catch {
      return ([], "Could not reach Nudgilo server.")
    }
  }

  private static func saveLocallyAndSchedule(_ rawReminders: [[String: Any]]) -> [String] {
    let defaults = UserDefaults.standard
    let installId: String
    if let existing = defaults.string(forKey: installIdKey), !existing.isEmpty {
      installId = existing
    } else {
      let generated = UUID().uuidString.lowercased()
      defaults.set(generated, forKey: installIdKey)
      installId = generated
    }

    let storageKey = "flutter.reminders:\(installId)"
    var existingList: [[String: Any]] = []
    if let existingRaw = defaults.string(forKey: storageKey),
       let existingData = existingRaw.data(using: .utf8),
       let decoded = try? JSONSerialization.jsonObject(with: existingData) as? [[String: Any]] {
      existingList = decoded
    }

    var newEntries: [[String: Any]] = []
    var titles: [String] = []
    let isoFormatter = ISO8601DateFormatter()
    isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let fallbackIso = ISO8601DateFormatter()

    for entry in rawReminders {
      guard let title = entry["title"] as? String,
            let eventAtIso = entry["eventAt"] as? String else {
        continue
      }
      let id = UUID().uuidString.lowercased()
      let leadMinutes = entry["leadMinutes"] as? Int ?? 10
      let schedule = entry["schedule"] as? String ?? "once"
      let daysOfWeek = entry["daysOfWeek"] as? [Int] ?? []
      let rawSpoken = (entry["spokenText"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
      let spokenText = (rawSpoken?.isEmpty == false) ? rawSpoken! : title
      let itemLabels = entry["items"] as? [String] ?? []
      let itemObjects = itemLabels
        .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        .map { ["label": $0, "checked": false] as [String: Any] }

      let stored: [String: Any] = [
        "id": id,
        "title": title,
        "category": entry["category"] as? String ?? "personal",
        "eventAt": eventAtIso,
        "leadMinutes": leadMinutes,
        "alertStyle": "voiceAlarm",
        "schedule": schedule,
        "daysOfWeek": daysOfWeek,
        "source": "voice",
        "status": "upcoming",
        "spokenText": spokenText,
        "leaveTrigger": false,
        "syncTo": [String](),
        "items": itemObjects,
      ]
      newEntries.append(stored)
      titles.append(title)

      if let eventDate = isoFormatter.date(from: eventAtIso) ?? fallbackIso.date(from: eventAtIso) {
        let nudgeDate = eventDate.addingTimeInterval(TimeInterval(-leadMinutes * 60))
        if nudgeDate > Date() {
          // An alert before midnight belongs to the day before its event.
          let sameDay = Calendar.current.isDate(nudgeDate, inSameDayAs: eventDate)
          let alertDays = sameDay ? daysOfWeek : daysOfWeek.map { $0 == 1 ? 7 : $0 - 1 }
          scheduleLocalNotification(
            id: id, title: title, body: spokenText, at: nudgeDate, repeatingOn: alertDays
          )
        }
      }
    }

    let combined = newEntries + existingList
    if let data = try? JSONSerialization.data(withJSONObject: combined),
       let jsonString = String(data: data, encoding: .utf8) {
      defaults.set(jsonString, forKey: storageKey)
    }

    return titles
  }

  /// Every notification ID this store can use for a reminder.
  static func notificationIDs(_ id: String) -> [String] {
    ["nudgilo.\(id)"] + (1...7).map { "nudgilo.\(id)-d\($0)" }
  }

  private static func scheduleLocalNotification(
    id: String, title: String, body: String, at date: Date, repeatingOn isoWeekdays: [Int]
  ) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    if !isoWeekdays.isEmpty {
      for isoWeekday in isoWeekdays {
        var weekly = Calendar.current.dateComponents([.hour, .minute], from: date)
        weekly.weekday = isoWeekday % 7 + 1
        let trigger = UNCalendarNotificationTrigger(dateMatching: weekly, repeats: true)
        UNUserNotificationCenter.current().add(
          UNNotificationRequest(
            identifier: "nudgilo.\(id)-d\(isoWeekday)", content: content, trigger: trigger
          )
        )
      }
      return
    }
    let components = Calendar.current.dateComponents(
      [.year, .month, .day, .hour, .minute, .second],
      from: date
    )
    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
    let request = UNNotificationRequest(identifier: "nudgilo.\(id)", content: content, trigger: trigger)
    UNUserNotificationCenter.current().add(request)
  }
}

@MainActor
final class VoiceWakeManager: NSObject, AVSpeechSynthesizerDelegate {
  static let shared = VoiceWakeManager()

  private var channel: FlutterMethodChannel?
  private let speechRecognizer = SFSpeechRecognizer()
  private let audioEngine = AVAudioEngine()
  private let synthesizer = AVSpeechSynthesizer()
  private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
  private var recognitionTask: SFSpeechRecognitionTask?

  private(set) var isRunning = false
  private var isSpeaking = false
  private var awaitingCommand = false
  private var awaitingDeadline = Date.distantPast
  private var lastHandledText = ""
  private var lastHandledAt = Date.distantPast
  private var restartWorkItem: DispatchWorkItem?

  private let wakeRegex = try! NSRegularExpression(
    pattern: #"(?:hey|hej|he|ey|ok|okay|hi|a)[\s,.:;!?-]+(?:n[aeiouy]*[dgjz]+(?:[\s-]*[aeiouy]*l[a-z]*)|nudgilo's)\b[\s,.:;!?-]*"#,
    options: [.caseInsensitive]
  )

  private override init() {
    super.init()
    synthesizer.delegate = self
  }

  func register(with messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "nudgilo/voice_wake", binaryMessenger: messenger)
    channel = ch
    ch.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    if VoiceWakeStore.isEnabled && hasPermissions() {
      start()
    }
  }

  func notifyReminderCreated() {
    channel?.invokeMethod("onVoiceReminderCreated", arguments: nil)
  }

  private func debugLog(_ message: String) {
    print("[VoiceWake] \(message)")
    channel?.invokeMethod("onVoiceWakeDebug", arguments: message)
  }

  func hasPermissions() -> Bool {
    AVAudioSession.sharedInstance().recordPermission == .granted &&
      SFSpeechRecognizer.authorizationStatus() == .authorized
  }

  func requestPermissions() async -> Bool {
    let micGranted = await withCheckedContinuation { continuation in
      let session = AVAudioSession.sharedInstance()
      if session.recordPermission == .granted {
        continuation.resume(returning: true)
      } else if session.recordPermission == .undetermined {
        session.requestRecordPermission { allowed in
          continuation.resume(returning: allowed)
        }
      } else {
        continuation.resume(returning: false)
      }
    }
    guard micGranted else { return false }

    let speechGranted = await withCheckedContinuation { continuation in
      let status = SFSpeechRecognizer.authorizationStatus()
      if status == .authorized {
        continuation.resume(returning: true)
      } else if status == .notDetermined {
        SFSpeechRecognizer.requestAuthorization { newStatus in
          continuation.resume(returning: newStatus == .authorized)
        }
      } else {
        continuation.resume(returning: false)
      }
    }
    return speechGranted
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "start":
      Task {
        let granted = await requestPermissions()
        if granted {
          VoiceWakeStore.isEnabled = true
          start()
          result(true)
        } else {
          result(false)
        }
      }
    case "stop":
      VoiceWakeStore.isEnabled = false
      stop()
      result(true)
    case "pause":
      stop()
      result(true)
    case "resume":
      if VoiceWakeStore.isEnabled && hasPermissions() {
        start()
      }
      result(true)
    case "isRunning":
      result(isRunning)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func start() {
    guard !isRunning, hasPermissions(), speechRecognizer?.isAvailable == true else { return }
    isRunning = true
    startRecognitionSession()
  }

  func stop() {
    isRunning = false
    restartWorkItem?.cancel()
    restartWorkItem = nil
    stopRecognitionSession()
  }

  private func stopRecognitionSession() {
    recognitionTask?.cancel()
    recognitionTask = nil
    recognitionRequest?.endAudio()
    recognitionRequest = nil
    if audioEngine.isRunning {
      audioEngine.stop()
      audioEngine.inputNode.removeTap(onBus: 0)
    }
  }

  private func startRecognitionSession() {
    guard isRunning, !isSpeaking else { return }
    stopRecognitionSession()

    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playAndRecord,
        mode: .measurement,
        options: [.mixWithOthers, .defaultToSpeaker, .allowBluetooth]
      )
      try session.setActive(true, options: .notifyOthersOnDeactivation)

      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      recognitionRequest = request

      let inputNode = audioEngine.inputNode
      let format = inputNode.outputFormat(forBus: 0)
      inputNode.removeTap(onBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
        request.append(buffer)
      }

      audioEngine.prepare()
      try audioEngine.start()

      recognitionTask = speechRecognizer?.recognitionTask(with: request) { [weak self] result, error in
        Task { @MainActor [weak self] in
          guard let self, self.isRunning else { return }
          if let result {
            let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
            if result.isFinal {
              self.handleTranscript(text)
              self.scheduleRestart(delay: 0.3)
              return
            }
          }
          if error != nil {
            self.scheduleRestart(delay: 0.8)
          }
        }
      }
    } catch {
      scheduleRestart(delay: 1.5)
    }
  }

  private func scheduleRestart(delay: TimeInterval) {
    restartWorkItem?.cancel()
    guard isRunning, !isSpeaking else { return }
    let work = DispatchWorkItem { [weak self] in
      self?.startRecognitionSession()
    }
    restartWorkItem = work
    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
  }

  private func handleTranscript(_ raw: String) {
    guard !raw.isEmpty else { return }
    let now = Date()
    if raw.caseInsensitiveCompare(lastHandledText) == .orderedSame,
       now.timeIntervalSince(lastHandledAt) < 3.0 {
      return
    }

    if awaitingCommand && now <= awaitingDeadline {
      awaitingCommand = false
      lastHandledText = raw
      lastHandledAt = now
      let command = stripWakePhrase(from: raw)
      processCommand(command.isEmpty ? raw : command)
      return
    }

    let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
    guard let match = wakeRegex.firstMatch(in: raw, options: [], range: range),
          let matchRange = Range(match.range, in: raw) else {
      debugLog("Transcript (no wake match): \(raw)")
      return
    }
    lastHandledText = raw
    lastHandledAt = now
    let command = String(raw[matchRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    if command.isEmpty {
      debugLog("Wake word matched! Waiting for follow-up command...")
      awaitingCommand = true
      awaitingDeadline = now.addingTimeInterval(12)
      speak("I'm listening.")
      return
    }
    debugLog("Wake word matched! Command: \"\(command)\"")
    processCommand(command)
  }

  private func stripWakePhrase(from text: String) -> String {
    let range = NSRange(text.startIndex..<text.endIndex, in: text)
    return wakeRegex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func processCommand(_ command: String) {
    Task {
      let result = await VoiceWakeStore.createReminder(from: command)
      if let clarification = result.clarification {
        awaitingCommand = true
        awaitingDeadline = Date().addingTimeInterval(12)
        speak(clarification)
        return
      }
      notifyReminderCreated()
      let summary = result.titles.joined(separator: ", ")
      postConfirmationNotification(title: "Reminder set", body: summary)
      speak("Got it. I've set \(summary).")
    }
  }

  private func postConfirmationNotification(title: String, body: String) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    let request = UNNotificationRequest(
      identifier: "nudgilo.voice.\(UUID().uuidString)",
      content: content,
      trigger: nil
    )
    UNUserNotificationCenter.current().add(request)
  }

  private func speak(_ text: String) {
    stopRecognitionSession()
    isSpeaking = true
    let utterance = AVSpeechUtterance(string: text)
    synthesizer.speak(utterance)
  }

  nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    Task { @MainActor [weak self] in
      guard let self else { return }
      self.isSpeaking = false
      self.scheduleRestart(delay: 0.25)
    }
  }
}
