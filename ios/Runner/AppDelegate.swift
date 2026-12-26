import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let reminderAlarms = ReminderAlarms()
  private let interstitialAds = InterstitialAds()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = reminderAlarms
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    reminderAlarms.register(with: engineBridge.applicationRegistrar.messenger())
    interstitialAds.register(with: engineBridge.applicationRegistrar.messenger())
    VoiceWakeManager.shared.register(with: engineBridge.applicationRegistrar.messenger())
  }
}
