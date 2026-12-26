import AppTrackingTransparency
import Flutter
@preconcurrency import GoogleMobileAds
import UIKit
import UserMessagingPlatform

/// Keeps one interstitial ready. Dart decides when to show it.
@MainActor
final class InterstitialAds: NSObject, FullScreenContentDelegate {
  private static let adUnitID = "ca-app-pub-4351068927060345/9218469604"
  // Google's public test unit. Real ads must never be clicked in testing.
  private static let testAdUnitID = "ca-app-pub-3940256099942544/4411468910"
  // Loaded interstitials expire after an hour.
  private static let maxAge: TimeInterval = 55 * 60

  private var unitID = testAdUnitID
  private var prepared = false
  private var started = false
  private var loading = false
  private var ad: InterstitialAd?
  private var loadedAt = Date.distantPast

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nudgilo/ads", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "prepare":
        let args = call.arguments as? [String: Any]
        self?.prepare(testAds: args?["testAds"] as? Bool ?? true)
        result(nil)
      case "showInterstitial":
        result(self?.show() ?? false)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Collects consent where it is required, then loads the first ad.
  private func prepare(testAds: Bool) {
    guard !prepared else { return }
    prepared = true
    unitID = testAds ? Self.testAdUnitID : Self.adUnitID
    Task {
      await waitUntilActive()
      do {
        try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
        try await ConsentForm.loadAndPresentIfRequired(from: rootViewController)
      } catch {
        NSLog("Nudgilo ads: consent failed: \(error.localizedDescription)")
      }
      guard ConsentInformation.shared.canRequestAds else { return }
      // Apple shows this prompt once, and only while the app is active.
      // Ads still work, without the advertising ID, if the person declines.
      if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
        await waitUntilActive()
        _ = await ATTrackingManager.requestTrackingAuthorization()
      }
      // Ads must not take the audio session from "Hey Nudgilo" listening.
      MobileAds.shared.audioVideoManager.isAudioSessionApplicationManaged = true
      _ = await MobileAds.shared.start()
      started = true
      await load()
    }
  }

  /// Shows the ad if one is ready and nothing more important is on screen.
  private func show() -> Bool {
    // A system prompt or another app makes this app inactive.
    guard started, UIApplication.shared.applicationState == .active,
          let controller = rootViewController,
          controller.presentedViewController == nil else { return false }
    let current = ad
    ad = nil
    guard let current, Date().timeIntervalSince(loadedAt) < Self.maxAge else {
      Task { await load() }
      return false
    }
    // The SDK holds its delegate weakly; AppDelegate keeps this object alive.
    current.fullScreenContentDelegate = self
    current.present(from: controller)
    return true
  }

  private func load() async {
    guard !loading, ad == nil else { return }
    loading = true
    defer { loading = false }
    do {
      ad = try await InterstitialAd.load(with: unitID, request: Request())
      loadedAt = Date()
    } catch {
      // The next saved reminder tries again.
      NSLog("Nudgilo ads: interstitial did not load: \(error.localizedDescription)")
    }
  }

  private func waitUntilActive() async {
    while UIApplication.shared.applicationState != .active {
      try? await Task.sleep(nanoseconds: 500_000_000)
    }
  }

  private var rootViewController: UIViewController? {
    UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow }
      .first?.rootViewController
  }

  func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
    Task { await load() }
  }

  func ad(
    _ ad: FullScreenPresentingAd,
    didFailToPresentFullScreenContentWithError error: Error
  ) {
    NSLog("Nudgilo ads: interstitial did not show: \(error.localizedDescription)")
    Task { await load() }
  }
}
