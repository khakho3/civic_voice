import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // Screen privacy (Dec 22): iOS can't block screenshots, so with App Lock
  // on the app switcher shows a plain CivicVoice cover instead of the screen.
  private var appLockEnabled = false
  private var privacyCover: UIView?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let apiKey = Bundle.main.object(forInfoDictionaryKey: "GoogleMapsApiKey") as? String,
       !apiKey.isEmpty,
       apiKey != "$(GOOGLE_MAPS_API_KEY)" {
      GMSServices.provideAPIKey(apiKey)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(showPrivacyCover),
      name: UIApplication.willResignActiveNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(hidePrivacyCover),
      name: UIApplication.didBecomeActiveNotification, object: nil)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func keyWindow() -> UIWindow? {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
  }

  @objc private func showPrivacyCover() {
    guard appLockEnabled, privacyCover == nil, let window = keyWindow() else { return }
    let cover = UIView(frame: window.bounds)
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.backgroundColor = .systemBackground
    if let logo = UIImage(named: "LaunchImage") {
      let imageView = UIImageView(image: logo)
      imageView.contentMode = .scaleAspectFit
      imageView.center = CGPoint(x: cover.bounds.midX, y: cover.bounds.midY)
      imageView.autoresizingMask = [
        .flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin,
      ]
      cover.addSubview(imageView)
    }
    window.addSubview(cover)
    privacyCover = cover
  }

  @objc private func hidePrivacyCover() {
    privacyCover?.removeFromSuperview()
    privacyCover = nil
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CivicVoiceScreenPrivacy") {
      let channel = FlutterMethodChannel(
        name: "civic_voice/screen_privacy", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { [weak self] call, result in
        guard let value = call.arguments as? Bool else {
          result(FlutterError(code: "BAD_ARGUMENT", message: "Expected a boolean", details: nil))
          return
        }
        switch call.method {
        case "setAppLockEnabled":
          self?.appLockEnabled = value
          if !value { self?.hidePrivacyCover() }
          result(nil)
        case "setSecure":
          // Screenshots can't be blocked on iOS; nothing to do.
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CivicVoiceMapsConfig") {
      let channel = FlutterMethodChannel(name: "civic_voice/config", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "googleMapsRequestConfig" else {
          result(FlutterMethodNotImplemented)
          return
        }
        var config: [String: String] = [:]
        if let bundle = Bundle.main.bundleIdentifier {
          config["iosBundleIdentifier"] = bundle
        }
        if let key = Bundle.main.object(forInfoDictionaryKey: "GoogleMapsApiKey") as? String,
           !key.isEmpty, key != "$(GOOGLE_MAPS_API_KEY)" {
          config["apiKey"] = key
        }
        result(config)
      }
    }
  }
}
