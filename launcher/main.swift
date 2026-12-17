// Arcade.app: open RetroArch with the built-in display in its 1:1 mode.
//
// macOS normally runs the MacBook Air panel in a scaled mode (for example 1710x1112, rendered
// at 3420x2224 and shrunk to the 2560x1664 panel). That resampling blurs CRT scanlines and
// breaks the phosphor mask. While RetroArch runs, this launcher switches the built-in display
// to 1280x832 HiDPI, which is exactly 2560x1664 pixels: one rendered pixel per panel pixel.
//
// The mode is applied with .forAppOnly, so macOS restores the user's mode as soon as this
// process ends for any reason (RetroArch quits, crash, force quit, logout). It is never saved.

import AppKit
import CoreGraphics

let retroArchBundleID = "com.libretro.dist.RetroArch"
let retroArchURL = URL(fileURLWithPath: "/Applications/RetroArch.app")
let target = (width: 1280, height: 832, pixelWidth: 2560, pixelHeight: 1664)

let logURL = FileManager.default.homeDirectoryForCurrentUser
  .appendingPathComponent("RetroArch-Library/logs/arcade-launcher.log")

func log(_ message: String) {
  let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
  if let handle = try? FileHandle(forWritingTo: logURL) {
    handle.seekToEndOfFile()
    handle.write(line.data(using: .utf8)!)
    try? handle.close()
  } else {
    try? FileManager.default.createDirectory(
      at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? line.write(to: logURL, atomically: true, encoding: .utf8)
  }
}

func builtinDisplay() -> CGDirectDisplayID? {
  var count: UInt32 = 0
  CGGetOnlineDisplayList(0, nil, &count)
  var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
  CGGetOnlineDisplayList(count, &ids, &count)
  return ids.first { CGDisplayIsBuiltin($0) != 0 }
}

func describe(_ mode: CGDisplayMode?) -> String {
  guard let m = mode else { return "unknown" }
  return "\(m.width)x\(m.height) (\(m.pixelWidth)x\(m.pixelHeight) pixels) @\(Int(m.refreshRate))Hz"
}

/// Switch the display to the 1:1 mode for the life of this process. Returns false if the
/// mode is not available or the switch fails; RetroArch still opens in that case.
func applyNativeMode(_ display: CGDirectDisplayID) -> Bool {
  let current = CGDisplayCopyDisplayMode(display)
  let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
  guard let modes = CGDisplayCopyAllDisplayModes(display, options) as? [CGDisplayMode] else {
    return false
  }
  let candidates = modes.filter {
    $0.width == target.width && $0.height == target.height
      && $0.pixelWidth == target.pixelWidth && $0.pixelHeight == target.pixelHeight
      && $0.isUsableForDesktopGUI()
  }
  // Prefer the refresh rate the display is using now.
  let rate = current?.refreshRate ?? 60
  guard let mode = candidates.min(by: { abs($0.refreshRate - rate) < abs($1.refreshRate - rate) })
  else {
    log("1:1 mode not available on this display; keeping \(describe(current))")
    return false
  }
  if let c = current, c.ioDisplayModeID == mode.ioDisplayModeID {
    log("display already in \(describe(mode))")
    return true
  }
  var config: CGDisplayConfigRef?
  guard CGBeginDisplayConfiguration(&config) == .success else { return false }
  CGConfigureDisplayWithDisplayMode(config, display, mode, nil)
  let result = CGCompleteDisplayConfiguration(config, .forAppOnly)
  guard result == .success else {
    log("mode switch failed (\(result.rawValue)); keeping \(describe(current))")
    return false
  }
  log("display \(describe(current)) -> \(describe(mode)) while RetroArch runs")
  return true
}

// RetroArch already open: just bring it to the front.
if let running = NSRunningApplication.runningApplications(withBundleIdentifier: retroArchBundleID).first {
  log("RetroArch already running; bringing it to the front")
  running.activate()
  exit(0)
}

guard FileManager.default.fileExists(atPath: retroArchURL.path) else {
  log("RetroArch.app not found in /Applications")
  exit(1)
}

if let display = builtinDisplay() {
  _ = applyNativeMode(display)
} else {
  log("no built-in display online (lid closed?); opening RetroArch without a mode switch")
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

let configuration = NSWorkspace.OpenConfiguration()
configuration.activates = true
configuration.createsNewApplicationInstance = false
// Arguments after the launcher's own are passed to RetroArch (used for tests and benchmarks:
// Arcade.app/Contents/MacOS/Arcade -L core.dylib game.zip --max-frames=600).
configuration.arguments = Array(CommandLine.arguments.dropFirst())

NSWorkspace.shared.openApplication(at: retroArchURL, configuration: configuration) { running, error in
  guard let running = running else {
    log("could not open RetroArch: \(error?.localizedDescription ?? "unknown error")")
    exit(1)
  }
  log("RetroArch started (pid \(running.processIdentifier)) \(configuration.arguments)")
  // Stay alive while RetroArch runs; ending this process restores the display mode.
  DispatchQueue.global().async {
    while !running.isTerminated { usleep(250_000) }
    log("RetroArch quit; display mode restored")
    exit(0)
  }
}

app.run()
