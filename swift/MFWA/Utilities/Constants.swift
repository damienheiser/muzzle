import Foundation

enum Constants {
    static let appName = "mfwa"
    static let bundleIdentifier = "io.hedonistic.mfwa"
    static let version = "0.1.0"

    enum UI {
        static let sidebarMinWidth: CGFloat = 260
        static let sidebarMaxWidth: CGFloat = 320
        static let detailMinWidth: CGFloat = 800
        static let toastDuration: TimeInterval = 3.0
        static let outcomeGridMinWidth: CGFloat = 200
        static let outcomeGridMaxWidth: CGFloat = 280
    }

    enum Firewall {
        static let pfConfPath = "/etc/pf.conf"
        static let pfAnchorDir = "/etc/pf.anchors"
        static let mfwaAnchorName = "io.hedonistic.mfwa"
        static let alfPath = "/usr/libexec/ApplicationFirewall/socketfilterfw"
    }

    enum Daemon {
        static let proxyPort: UInt16 = 8_443
        static let apiPort: UInt16 = 9_876
        static let socketPath = "/tmp/mfwa.sock"
        static let pollInterval: TimeInterval = 2.0
    }

    enum ServiceDB {
        /// Path to the shared YAML service definitions relative to the app bundle
        static let servicesDir = "services"
    }
}
