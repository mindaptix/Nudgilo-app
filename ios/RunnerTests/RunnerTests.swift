import AVFAudio
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  @MainActor
  func testOfficeReminderCanRenderAPlayableAlarmSound() async throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
    defer { try? FileManager.default.removeItem(at: path) }

    let text = "You have to go to the office. Pick up your charger, earphones, and lunch."
    let rendered = await SpeechSoundRenderer(url: path).render(text)
    XCTAssertTrue(rendered)
    let audio = try AVAudioFile(forReading: path)
    let duration = Double(audio.length) / audio.fileFormat.sampleRate
    XCTAssertGreaterThan(duration, 1)
    XCTAssertLessThan(duration, 30)
  }
}
