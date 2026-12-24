import AVFAudio
import CoreLocation
import CryptoKit
import Flutter
import Foundation
import UIKit
import UserNotifications

#if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
import ActivityKit
import AlarmKit
import SwiftUI
#endif

@MainActor
final class ReminderAlarms: NSObject, UNUserNotificationCenterDelegate, CLLocationManagerDelegate {
  private let center = UNUserNotificationCenter.current()
  private var operation: Task<Void, Never>?
  private var prunedExpiredSounds = false
  private var locationManager: CLLocationManager?
  private var locationContinuation: CheckedContinuation<Bool, Never>?

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nudgilo/alarms", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "getPermissions" {
      Task {
        result(await currentPermissionsMap())
      }
      return
    }
    if call.method == "openAppSettings" {
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
      return
    }
    if call.method == "requestPermission" {
      let args = call.arguments as? [String: Any]
      let key = args?["permission"] as? String ?? ""
      Task {
        result(await requestSinglePermission(key))
      }
      return
    }
    guard call.method == "schedule" || call.method == "cancel" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: Any],
          let identifier = args["id"] as? String, let id = UUID(uuidString: identifier) else {
      result(FlutterError(code: "invalid_alarm", message: "A valid reminder ID is required.", details: nil))
      return
    }

    let preceding = operation
    operation = Task {
      await preceding?.value
      do {
        if call.method == "cancel" {
          try cancel(id: id)
          result(nil)
        } else {
          let scheduled = try await schedule(id: id, args: args)
          result(scheduled)
        }
      } catch {
        result(FlutterError(code: "alarm_unavailable", message: error.localizedDescription, details: nil))
      }
    }
  }

  private func schedule(id: UUID, args: [String: Any]) async throws -> Bool {
    guard let atMillis = args["atMillis"] as? NSNumber,
          let title = args["title"] as? String,
          let spokenText = args["spokenText"] as? String else {
      throw SchedulingError.invalid
    }
    let date = Date(timeIntervalSince1970: atMillis.doubleValue / 1000)
    guard date > Date() else { throw SchedulingError.expired }
    let voice = args["voice"] as? Bool ?? true
    let requestPermissions = args["requestPermissions"] as? Bool ?? false
    let scheduleMode = args["schedule"] as? String ?? "once"
    let nudgeHour = args["nudgeHour"] as? Int
    let nudgeMinute = args["nudgeMinute"] as? Int
    let identifier = notificationID(id)
    let allIdentifiers = notificationIDs(id)
    let systemAlarm = (scheduleMode == "once" && voice)
      ? await alarmAuthorized(requestPermissions: requestPermissions)
      : false

    if !systemAlarm {
      try await requireNotifications(requestPermissions: requestPermissions)
    }
    var sound: String?
    if voice {
      sound = await prepareSound(id: id, date: date, text: spokenText)
      if sound == nil {
        let shortAnnouncement = "Reminder: \(String(title.prefix(100)))"
        if shortAnnouncement != spokenText {
          sound = await prepareSound(id: id, date: date, text: shortAnnouncement)
        }
      }
      if sound == nil {
        NSLog("Nudgilo could not generate speech for a scheduled reminder. Using the default alert sound.")
      }
    }
    guard date > Date() else { throw SchedulingError.expired }

    if scheduleMode == "once" {
      if systemAlarm, await scheduleSystemAlarm(id: id, date: date, title: title, sound: sound) {
        center.removePendingNotificationRequests(withIdentifiers: allIdentifiers)
        return sound != nil
      }
      if systemAlarm {
        try await requireNotifications(requestPermissions: requestPermissions)
      }
    }
    try cancelSystemAlarm(id)
    center.removePendingNotificationRequests(withIdentifiers: allIdentifiers)

    let content = UNMutableNotificationContent()
    content.title = title
    content.body = voice ? spokenText : "Your reminder is due."
    content.sound = sound.map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default

    if scheduleMode == "once" {
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
      let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
      try await center.add(request)
    } else {
      let cal = Calendar.current
      let fallback = cal.dateComponents([.hour, .minute], from: date)
      let hour = nudgeHour ?? fallback.hour ?? 9
      let minute = nudgeMinute ?? fallback.minute ?? 0
      let appleWeekdays: [Int]
      switch scheduleMode {
      case "weekdays":
        appleWeekdays = [2, 3, 4, 5, 6]
      case "weekends":
        appleWeekdays = [7, 1]
      case "allDays":
        appleWeekdays = []
      case "custom":
        // Convert ISO weekdays (Monday = 1) to Apple weekdays (Sunday = 1).
        appleWeekdays = (args["daysOfWeek"] as? [Int] ?? []).map { $0 % 7 + 1 }
        guard !appleWeekdays.isEmpty else { throw SchedulingError.invalid }
      default:
        appleWeekdays = []
      }
      if appleWeekdays.isEmpty {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try await center.add(request)
      } else {
        for weekday in appleWeekdays {
          var components = DateComponents()
          components.hour = hour
          components.minute = minute
          components.weekday = weekday
          let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
          let request = UNNotificationRequest(identifier: "\(identifier)-d\(weekday)", content: content, trigger: trigger)
          try await center.add(request)
        }
      }
    }
    let settings = await center.notificationSettings()
    return !voice || (sound != nil && settings.soundSetting == .enabled)
  }

  private func cancel(id: UUID) throws {
    try cancelSystemAlarm(id)
    let identifier = notificationID(id)
    let allIdentifiers = notificationIDs(id)
    center.removePendingNotificationRequests(withIdentifiers: allIdentifiers)
    center.removeDeliveredNotifications(withIdentifiers: allIdentifiers)
    let manager = FileManager.default
    if let sounds = try? soundDirectory(),
       let files = try? manager.contentsOfDirectory(at: sounds, includingPropertiesForKeys: nil) {
      for file in files where file.lastPathComponent.hasPrefix("\(identifier)-") {
        try? manager.removeItem(at: file)
      }
    }
  }

  private func currentPermissionsMap() async -> [String: Bool] {
    let notifSettings = await center.notificationSettings()
    let notifGranted = notifSettings.authorizationStatus == .authorized ||
      notifSettings.authorizationStatus == .provisional ||
      notifSettings.authorizationStatus == .ephemeral
    let alarmGranted = await alarmAuthorized(requestPermissions: false)
    let micGranted = AVAudioSession.sharedInstance().recordPermission == .granted
    let locStatus = CLLocationManager().authorizationStatus
    let locGranted = locStatus == .authorizedWhenInUse || locStatus == .authorizedAlways
    let backgroundVoiceGranted = VoiceWakeManager.shared.hasPermissions() && VoiceWakeStore.isEnabled
    return [
      "notifications": notifGranted,
      "exactAlarms": alarmGranted || notifGranted,
      "microphone": micGranted,
      "backgroundVoice": backgroundVoiceGranted,
      "location": locGranted,
    ]
  }

  private func requestSinglePermission(_ key: String) async -> Bool {
    switch key {
    case "notifications":
      let settings = await center.notificationSettings()
      if settings.authorizationStatus == .notDetermined {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
      } else if settings.authorizationStatus == .denied,
                let url = URL(string: UIApplication.openSettingsURLString) {
        _ = await UIApplication.shared.open(url)
      }
      return await currentPermissionsMap()["notifications"] ?? false
    case "exactAlarms":
      let granted = await alarmAuthorized(requestPermissions: true)
      if granted { return true }
      return await requestSinglePermission("notifications")
    case "microphone":
      let session = AVAudioSession.sharedInstance()
      if session.recordPermission == .undetermined {
        return await withCheckedContinuation { continuation in
          session.requestRecordPermission { allowed in
            continuation.resume(returning: allowed)
          }
        }
      }
      if session.recordPermission == .denied,
         let url = URL(string: UIApplication.openSettingsURLString) {
        _ = await UIApplication.shared.open(url)
      }
      return session.recordPermission == .granted
    case "backgroundVoice":
      let granted = await VoiceWakeManager.shared.requestPermissions()
      if granted {
        VoiceWakeStore.isEnabled = true
        VoiceWakeManager.shared.start()
        return true
      }
      if let url = URL(string: UIApplication.openSettingsURLString) {
        _ = await UIApplication.shared.open(url)
      }
      return false
    case "location":
      let manager = CLLocationManager()
      let status = manager.authorizationStatus
      if status == .notDetermined {
        return await withCheckedContinuation { continuation in
          locationContinuation = continuation
          locationManager = manager
          manager.delegate = self
          manager.requestWhenInUseAuthorization()
        }
      }
      if status == .denied || status == .restricted,
         let url = URL(string: UIApplication.openSettingsURLString) {
        _ = await UIApplication.shared.open(url)
      }
      return status == .authorizedWhenInUse || status == .authorizedAlways
    default:
      return false
    }
  }

  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    let status = manager.authorizationStatus
    guard status != .notDetermined else { return }
    let granted = status == .authorizedWhenInUse || status == .authorizedAlways
    Task { @MainActor in
      locationContinuation?.resume(returning: granted)
      locationContinuation = nil
      locationManager = nil
    }
  }

  private func notificationID(_ id: UUID) -> String {
    "nudgilo-\(id.uuidString)"
  }

  private func notificationIDs(_ id: UUID) -> [String] {
    let base = notificationID(id)
    return [base] + (1...7).map { "\(base)-d\($0)" }
      + VoiceWakeStore.notificationIDs(id.uuidString.lowercased())
  }

  private func requireNotifications(requestPermissions: Bool) async throws {
    var settings = await center.notificationSettings()
    if settings.authorizationStatus == .notDetermined && requestPermissions {
      _ = try await center.requestAuthorization(options: [.alert, .sound])
      settings = await center.notificationSettings()
    }
    switch settings.authorizationStatus {
    case .authorized, .provisional, .ephemeral:
      return
    default:
      throw SchedulingError.permission
    }
  }

  private func alarmAuthorized(requestPermissions: Bool) async -> Bool {
    #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
    if #available(iOS 26.1, *) {
      let manager = AlarmManager.shared
      if manager.authorizationState == .notDetermined && requestPermissions {
        return (try? await manager.requestAuthorization()) == .authorized
      }
      return manager.authorizationState == .authorized
    }
    #endif
    return false
  }

  private func scheduleSystemAlarm(id: UUID, date: Date, title: String, sound: String?) async -> Bool {
    #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
    if #available(iOS 26.1, *) {
      let manager = AlarmManager.shared
      do {
        let cacheKey = "spoken-sound.\(notificationID(id))"
        if let existing = try manager.alarms.first(where: { $0.id == id }) {
          if case .fixed(let existingDate) = existing.schedule,
             abs(existingDate.timeIntervalSince(date)) < 1,
             UserDefaults.standard.string(forKey: cacheKey) == (sound ?? "") {
            return true
          }
          try removeSystemAlarm(existing, using: manager)
        }

        let label = LocalizedStringResource(stringLiteral: title)
        let alert = AlarmPresentation.Alert(title: label)
        let attributes = AlarmAttributes<ReminderAlarmMetadata>(
          presentation: AlarmPresentation(alert: alert),
          tintColor: .purple
        )
        let nativeSound = sound.map { AlertConfiguration.AlertSound.named($0) } ?? .default
        let configuration = AlarmManager.AlarmConfiguration.alarm(
          schedule: .fixed(date), attributes: attributes, sound: nativeSound
        )
        _ = try await manager.schedule(id: id, configuration: configuration)
        UserDefaults.standard.set(sound ?? "", forKey: cacheKey)
        return true
      } catch {
        NSLog("Nudgilo could not schedule an AlarmKit alarm: %@", error.localizedDescription)
      }
    }
    #endif
    return false
  }

  private func cancelSystemAlarm(_ id: UUID) throws {
    #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
    if #available(iOS 26.1, *) {
      let manager = AlarmManager.shared
      let cacheKey = "spoken-sound.\(notificationID(id))"
      if manager.authorizationState == .authorized {
        do {
          if let alarm = try manager.alarms.first(where: { $0.id == id }) {
            try removeSystemAlarm(alarm, using: manager)
          }
        } catch {
          if UserDefaults.standard.object(forKey: cacheKey) != nil { throw error }
        }
      }
      UserDefaults.standard.removeObject(forKey: cacheKey)
    }
    #endif
  }

  #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
  @available(iOS 26.1, *)
  private func removeSystemAlarm(_ alarm: Alarm, using manager: AlarmManager) throws {
    if alarm.state == .alerting {
      try manager.stop(id: alarm.id)
    } else {
      try manager.cancel(id: alarm.id)
    }
  }
  #endif

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list, .sound])
  }

  private func soundDirectory() throws -> URL {
    let library = try FileManager.default.url(
      for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: true
    )
    let sounds = library.appendingPathComponent("Sounds", isDirectory: true)
    try FileManager.default.createDirectory(at: sounds, withIntermediateDirectories: true)
    return sounds
  }

  private func prepareSound(id: UUID, date: Date, text: String) async -> String? {
    let hash = SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    let filename = "\(notificationID(id))-v2-\(hash).caf"
    let manager = FileManager.default
    guard let directory = try? soundDirectory() else { return nil }
    let destination = directory.appendingPathComponent(filename)
    let attributes: [FileAttributeKey: Any] = [
      .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication,
      .modificationDate: date,
    ]
    if manager.fileExists(atPath: destination.path) {
      try? manager.setAttributes(attributes, ofItemAtPath: destination.path)
      pruneExpiredSounds(in: directory)
      return filename
    }

    pruneExpiredSounds(in: directory)
    let staging = manager.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
    defer { try? manager.removeItem(at: staging) }
    guard await SpeechSoundRenderer(url: staging).render(text) else { return nil }
    do {
      try manager.setAttributes(attributes, ofItemAtPath: staging.path)
      try manager.moveItem(at: staging, to: destination)
      return filename
    } catch {
      NSLog("Nudgilo could not store a spoken alarm sound: %@", error.localizedDescription)
      return nil
    }
  }

  private func pruneExpiredSounds(in directory: URL) {
    guard !prunedExpiredSounds else { return }
    prunedExpiredSounds = true
    let manager = FileManager.default
    let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
    guard let files = try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys) else {
      return
    }
    let yesterday = Date().addingTimeInterval(-86_400)
    for file in files where file.lastPathComponent.hasPrefix("nudgilo-") {
      if let values = try? file.resourceValues(forKeys: Set(keys)),
         values.isRegularFile == true, let date = values.contentModificationDate, date < yesterday {
        try? manager.removeItem(at: file)
      }
    }
  }

}

private enum SchedulingError: LocalizedError {
  case invalid, expired, permission

  var errorDescription: String? {
    switch self {
    case .invalid: return "The reminder needs a date, a title, and an alert message."
    case .expired: return "The alert time has already arrived. Choose a later time."
    case .permission: return "Allow alarms or notifications for Nudgilo in Settings to schedule this alert."
    }
  }
}

#if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
@available(iOS 26.1, *)
private struct ReminderAlarmMetadata: AlarmMetadata {}
#endif

private final class AlarmSoundWriter {
  private enum SoundError: Error { case tooLong }
  private let file: AVAudioFile
  private let limit: AVAudioFramePosition

  init(url: URL, format: AVAudioFormat) throws {
    limit = AVAudioFramePosition(format.sampleRate * 29)
    file = try AVAudioFile(
      forWriting: url,
      settings: [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: format.sampleRate,
        AVNumberOfChannelsKey: format.channelCount,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ],
      commonFormat: format.commonFormat,
      interleaved: format.isInterleaved
    )
  }

  var hasAudio: Bool { file.framePosition > 0 }
  func append(_ buffer: AVAudioPCMBuffer) throws {
    guard file.framePosition + AVAudioFramePosition(buffer.frameLength) <= limit else {
      throw SoundError.tooLong
    }
    try file.write(from: buffer)
  }
}

@MainActor
final class SpeechSoundRenderer {
  private let url: URL
  private let synthesizer = AVSpeechSynthesizer()
  private var writer: AlarmSoundWriter?
  private var completion: CheckedContinuation<Bool, Never>?
  private var deadline: Task<Void, Never>?

  init(url: URL) {
    self.url = url
  }

  func render(_ text: String) async -> Bool {
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
    let rendered = await withCheckedContinuation { continuation in
      completion = continuation
      deadline = Task { [weak self] in
        do {
          try await Task.sleep(nanoseconds: 8_000_000_000)
          self?.finish(success: false)
        } catch {}
      }

      let utterance = AVSpeechUtterance(string: text)
      utterance.rate = text.count > 160 ? 0.54 : AVSpeechUtteranceDefaultSpeechRate
      if text.unicodeScalars.contains(where: { (0x0900...0x097F).contains($0.value) }) {
        utterance.voice = AVSpeechSynthesisVoice(language: "hi-IN")
      }
      synthesizer.usesApplicationAudioSession = false
      synthesizer.write(utterance, toBufferCallback: { [weak self] buffer in
        guard let pcm = buffer as? AVAudioPCMBuffer else { return }
        if pcm.frameLength <= 1 {
          DispatchQueue.main.async {
            guard let self else { return }
            self.finish(success: self.writer?.hasAudio ?? false)
          }
          return
        }
        // The synthesizer owns the callback buffer. Copy its samples before
        // returning so the main queue writes bytes that cannot be reused.
        guard let samples = Self.copySamples(pcm) else {
          DispatchQueue.main.async { self?.finish(success: false) }
          return
        }
        DispatchQueue.main.async { self?.consume(samples) }
      })
    }
    withExtendedLifetime(self) {}
    return rendered
  }

  private nonisolated static func copySamples(_ source: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
    guard let copy = AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: source.frameLength) else {
      return nil
    }
    copy.frameLength = source.frameLength
    let input = UnsafeMutableAudioBufferListPointer(source.mutableAudioBufferList)
    let output = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
    guard input.count == output.count else { return nil }
    for index in input.indices {
      let size = Int(input[index].mDataByteSize)
      guard size <= Int(output[index].mDataByteSize),
            let from = input[index].mData,
            let to = output[index].mData else { return nil }
      to.copyMemory(from: from, byteCount: size)
    }
    return copy
  }

  private func consume(_ buffer: AVAudioPCMBuffer) {
    guard completion != nil else { return }
    do {
      if writer == nil { writer = try AlarmSoundWriter(url: url, format: buffer.format) }
      try writer?.append(buffer)
    } catch {
      finish(success: false)
    }
  }

  private func finish(success: Bool) {
    guard let completion else { return }
    self.completion = nil
    deadline?.cancel()
    writer = nil
    if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
    completion.resume(returning: success)
  }
}
