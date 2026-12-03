import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let screenshotChannelName = "app_store_screenshot"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: screenshotChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "initialScene" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(Self.initialScreenshotScene())
    }
  }

  private static func initialScreenshotScene() -> String? {
    if let scene = ProcessInfo.processInfo.environment["APP_STORE_SCREENSHOT_SCENE"]?
      .trimmingCharacters(in: .whitespacesAndNewlines), !scene.isEmpty {
      return scene
    }

    let arguments = ProcessInfo.processInfo.arguments
    guard let flagIndex = arguments.firstIndex(of: "--app-store-screenshot-scene") else {
      return nil
    }
    let valueIndex = flagIndex + 1
    guard valueIndex < arguments.count else { return nil }
    let scene = arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines)
    return scene.isEmpty ? nil : scene
  }
}
