import UIKit
import Flutter

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      FocusRestrictionPlugin.register(with: controller.binaryMessenger, viewController: controller)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
