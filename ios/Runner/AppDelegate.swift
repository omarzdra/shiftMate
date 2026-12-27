import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShiftMateReport") else { return }
    FlutterMethodChannel(name: "shiftmate/report", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard let content = call.arguments as? String,
              var host = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController else {
          result(FlutterError(code: "report", message: "Izvoz ni na voljo.", details: nil))
          return
        }
        while let modal = host.presentedViewController { host = modal }
        if call.method == "print" {
          let printer = UIPrintInteractionController.shared
          let info = UIPrintInfo(dictionary: nil)
          info.jobName = "ShiftMate-ure"
          info.orientation = .landscape
          printer.printInfo = info
          printer.printFormatter = UIMarkupTextPrintFormatter(markupText: content)
          printer.present(animated: true) { _, _, error in
            if let error = error { result(FlutterError(code: "print", message: error.localizedDescription, details: nil)) }
            else { result(nil) }
          }
        } else if call.method == "csv" {
          do {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent("ShiftMate-ure.csv")
            try content.write(to: url, atomically: true, encoding: .utf8)
            let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            share.popoverPresentationController?.sourceView = host.view
            share.popoverPresentationController?.sourceRect = host.view.bounds
            share.completionWithItemsHandler = { _, _, _, error in
              try? FileManager.default.removeItem(at: folder)
              if let error = error { result(FlutterError(code: "share", message: error.localizedDescription, details: nil)) }
              else { result(nil) }
            }
            host.present(share, animated: true)
          } catch { result(FlutterError(code: "write", message: error.localizedDescription, details: nil)) }
        } else { result(FlutterMethodNotImplemented) }
      }
  }
}
