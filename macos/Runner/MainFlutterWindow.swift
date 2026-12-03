import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // für das eigene Teilen-Fenster (lib/views/widgets/teilen_dialog.dart)
    FlutterMethodChannel(name: "pd/teilen", binaryMessenger: flutterViewController.engine.binaryMessenger)
      .setMethodCallHandler { call, result in
        guard let werte = call.arguments as? [String: Any], let pfad = werte["pfad"] as? String else {
          result(false)
          return
        }
        let datei = URL(fileURLWithPath: pfad)
        switch call.method {
        case "mail":
          guard let dienst = NSSharingService(named: .composeEmail), dienst.canPerform(withItems: [datei]) else {
            result(false)
            return
          }
          dienst.subject = werte["betreff"] as? String
          dienst.perform(withItems: [datei])
          result(true)
        case "kopieren":
          NSPasteboard.general.clearContents()
          result(NSPasteboard.general.writeObjects([datei as NSURL]))
        default:
          result(FlutterMethodNotImplemented)
        }
      }

    super.awakeFromNib()
  }
}
