// Print the on-screen app windows: window id, owner pid, owner app name,
// bounds. Used by CI to see what name macOS shows for the running game.
import CoreGraphics
import Foundation

let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
for w in windows where (w[kCGWindowLayer as String] as? Int) == 0 {
    let id = w[kCGWindowNumber as String] as? Int ?? 0
    let pid = w[kCGWindowOwnerPID as String] as? Int ?? 0
    let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
    let b = w[kCGWindowBounds as String] as? [String: Double] ?? [:]
    print("\(id)\t\(pid)\t\(owner)\t\(Int(b["Width"] ?? 0))x\(Int(b["Height"] ?? 0))")
}
