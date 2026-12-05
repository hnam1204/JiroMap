import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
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
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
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
