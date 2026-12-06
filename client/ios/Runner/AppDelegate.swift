import CoreHaptics
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var hapticEngine: Any?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    }
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "jiromap/map_ornaments",
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        if call.method == "hideAttribution" {
          self?.hideMapLibreOrnaments(in: application)
          result(true)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

      let hapticChannel = FlutterMethodChannel(
        name: "jiromap/core_haptics",
        binaryMessenger: controller.binaryMessenger
      )
      hapticChannel.setMethodCallHandler { [weak self] call, result in
        if call.method == "playPattern",
           let args = call.arguments as? [String: Any],
           let pattern = args["pattern"] as? String {
          let played = self?.playCoreHaptic(pattern: pattern) ?? false
          result(played)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func playCoreHaptic(pattern: String) -> Bool {
    guard #available(iOS 13.0, *) else { return false }
    guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }

    do {
      let engine: CHHapticEngine
      if let existing = hapticEngine as? CHHapticEngine {
        engine = existing
      } else {
        engine = try CHHapticEngine()
        engine.resetHandler = { [weak self] in
          try? (self?.hapticEngine as? CHHapticEngine)?.start()
        }
        engine.stoppedHandler = { _ in }
        hapticEngine = engine
      }
      try engine.start()

      let events: [CHHapticEvent]
      switch pattern {
      case "ping":
        events = [
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.72),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.92),
            ],
            relativeTime: 0
          ),
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.95),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0),
            ],
            relativeTime: 0.065
          ),
        ]
      case "snap":
        events = [
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.52),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.88),
            ],
            relativeTime: 0
          ),
        ]
      case "heartbeat":
        events = [
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.62),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.45),
            ],
            relativeTime: 0
          ),
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.58),
            ],
            relativeTime: 0.14
          ),
        ]
      case "nudge_bump":
        events = [
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8),
            ],
            relativeTime: 0
          ),
          CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.95),
            ],
            relativeTime: 0.09,
            duration: 0.16
          ),
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0),
            ],
            relativeTime: 0.29
          ),
        ]
      default:
        return false
      }

      let chPattern = try CHHapticPattern(events: events, parameters: [])
      let player = try engine.makePlayer(with: chPattern)
      try player.start(atTime: 0)
      return true
    } catch {
      return false
    }
  }

  private func hideMapLibreOrnaments(in application: UIApplication) {
    guard let mapClass: AnyClass = NSClassFromString("MLNMapView") else { return }
    let attributionSel = NSSelectorFromString("attributionButton")
    let logoSel = NSSelectorFromString("logoView")

    func walk(_ view: UIView) {
      if view.isKind(of: mapClass) {
        if view.responds(to: attributionSel),
           let btn = view.perform(attributionSel)?.takeUnretainedValue() as? UIControl {
          btn.isHidden = true
          btn.alpha = 0
          btn.isUserInteractionEnabled = false
          btn.removeTarget(nil, action: nil, for: .allEvents)
        }
        if view.responds(to: logoSel),
           let logo = view.perform(logoSel)?.takeUnretainedValue() as? UIView {
          logo.isHidden = true
          logo.alpha = 0
          logo.isUserInteractionEnabled = false
        }
      }
      for subview in view.subviews {
        walk(subview)
      }
    }

    DispatchQueue.main.async {
      if #available(iOS 13.0, *) {
        for scene in application.connectedScenes {
          if let windowScene = scene as? UIWindowScene {
            for win in windowScene.windows {
              walk(win)
            }
          }
        }
      } else if let rootView = self.window?.rootViewController?.view {
        walk(rootView)
      }
    }
  }
}
