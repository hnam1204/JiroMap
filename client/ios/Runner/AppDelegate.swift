import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    
    // Bảo hiểm tuyệt đối: Khởi tạo UIWindow và FlutterViewController nếu UIKit không load từ Storyboard
    if self.window == nil {
      let controller = FlutterViewController()
      let win = UIWindow(frame: UIScreen.main.bounds)
      win.rootViewController = controller
      win.makeKeyAndVisible()
      self.window = win
    }
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
