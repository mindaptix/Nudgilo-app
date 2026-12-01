import AVFAudio
import CryptoKit
import Flutter
import Foundation
import UserNotifications

#if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
import ActivityKit
import AlarmKit
import SwiftUI
#endif

@MainActor
final class ReminderAlarms: NSObject, UNUserNotificationCenterDelegate {
  private let center = UNUserNotificationCenter.current()
  private var operation: Task<Void, Never>?
  private var prunedExpiredSounds = false

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nudgilo/alarms", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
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
    let identifier = notificationID(id)
    let systemAlarm = voice ? await alarmAuthorized(requestPermissions: requestPermissions) : false

    if !systemAlarm {
      try await requireNotifications(requestPermissions: requestPermissions)
    }
    let audio = (args["audio"] as? FlutterStandardTypedData)?.data
    let sound = voice ? await prepareSound(id: id, date: date, text: spokenText, audio: audio) : nil
    guard date > Date() else { throw SchedulingError.expired }

    if systemAlarm, await scheduleSystemAlarm(id: id, date: date, title: title, sound: sound) {
      center.removePendingNotificationRequests(withIdentifiers: [identifier])
      return sound != nil
    }
    if systemAlarm {
      try await requireNotifications(requestPermissions: requestPermissions)
    }
    try cancelSystemAlarm(id)
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = voice ? spokenText : "Your reminder is due."
    content.sound = sound.map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
    let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    try await center.add(request)
    let settings = await center.notificationSettings()
    return !voice || (sound != nil && settings.soundSetting == .enabled)
  }

  private func cancel(id: UUID) throws {
    try cancelSystemAlarm(id)
    let identifier = notificationID(id)
    center.removePendingNotificationRequests(withIdentifiers: [identifier])
    center.removeDeliveredNotifications(withIdentifiers: [identifier])
    let manager = FileManager.default
    if let sounds = try? soundDirectory(),
       let files = try? manager.contentsOfDirectory(at: sounds, includingPropertiesForKeys: nil) {
      for file in files where file.lastPathComponent.hasPrefix("\(identifier)-") {
        try? manager.removeItem(at: file)
      }
    }
  }

  private func notificationID(_ id: UUID) -> String {
    "nudgilo-\(id.uuidString)"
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

  private func prepareSound(id: UUID, date: Date, text: String, audio: Data?) async -> String? {
    let hash = SHA256.hash(data: Data(text.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    let filename = "\(notificationID(id))-\(hash).caf"
    let generatedFilename = "\(notificationID(id))-\(hash)-generated.caf"
    let manager = FileManager.default
    guard let directory = try? soundDirectory() else { return nil }
    let destination = directory.appendingPathComponent(filename)
    let attributes: [FileAttributeKey: Any] = [
      .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication,
      .modificationDate: date,
    ]
    let generatedDestination = directory.appendingPathComponent(generatedFilename)
    if manager.fileExists(atPath: generatedDestination.path) {
      try? manager.setAttributes(attributes, ofItemAtPath: generatedDestination.path)
      pruneExpiredSounds(in: directory)
      return generatedFilename
    }
    if audio == nil && manager.fileExists(atPath: destination.path) {
      try? manager.setAttributes(attributes, ofItemAtPath: destination.path)
      pruneExpiredSounds(in: directory)
      return filename
    }

    pruneExpiredSounds(in: directory)
    let staging = manager.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
    defer { try? manager.removeItem(at: staging) }
    var prepared = false
    if let audio, !audio.isEmpty {
      prepared = (try? Self.convertMP3(audio, to: staging)) ?? false
    }
    let target = prepared ? generatedDestination : destination
    if !prepared && manager.fileExists(atPath: destination.path) {
      try? manager.setAttributes(attributes, ofItemAtPath: destination.path)
      return filename
    }
    if !prepared {
      try? manager.removeItem(at: staging)
      prepared = await SpeechSoundRenderer(url: staging).render(text)
    }
    guard prepared else { return nil }
    do {
      try manager.setAttributes(attributes, ofItemAtPath: staging.path)
      try manager.moveItem(at: staging, to: target)
      return target.lastPathComponent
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

  private static func convertMP3(_ bytes: Data, to destination: URL) throws -> Bool {
    let input = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).mp3")
    defer { try? FileManager.default.removeItem(at: input) }
    try bytes.write(to: input)
    let file = try AVAudioFile(forReading: input)
    let writer = try AlarmSoundWriter(url: destination, format: file.processingFormat)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096) else {
      return false
    }
    while true {
      try file.read(into: buffer)
      if buffer.frameLength == 0 { break }
      try writer.append(buffer)
    }
    return writer.hasAudio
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
        DispatchQueue.main.async { self?.consume(buffer) }
      })
    }
    withExtendedLifetime(self) {}
    return rendered
  }

  private func consume(_ audio: AVAudioBuffer) {
    guard completion != nil, let buffer = audio as? AVAudioPCMBuffer else { return }
    if buffer.frameLength <= 1 {
      finish(success: writer?.hasAudio ?? false)
      return
    }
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
