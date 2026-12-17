// m30-probe: log every button of the connected game controllers, as macOS's GameController
// framework reports them. RetroArch's "mfi" joypad driver reads the same framework, so each
// element name maps to a fixed RetroArch button index (see input/drivers_joypad/mfi_joypad.m).
//
//   swiftc -O -o build/m30-probe tools/m30-probe.swift && build/m30-probe [seconds] [log file]
//
// Maintainer tool for writing the controller profile. Prints one line per press and release.
import Foundation
import GameController

let seconds = CommandLine.arguments.count > 1 ? Double(CommandLine.arguments[1]) ?? 60 : 60
let logPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : nil
var logHandle: FileHandle? = nil
if let p = logPath {
  FileManager.default.createFile(atPath: p, contents: nil)
  logHandle = FileHandle(forWritingAtPath: p)
}
let start = Date()
func out(_ s: String) {
  let line = String(format: "%7.2f ", Date().timeIntervalSince(start)) + s
  print(line); fflush(stdout)
  logHandle?.write((line + "\n").data(using: .utf8)!)
}

func describe(_ c: GCController) {
  out("CONTROLLER vendorName=\(c.vendorName ?? "?") productCategory=\(c.productCategory) extended=\(c.extendedGamepad != nil)")
  let names = c.physicalInputProfile.elements.keys.sorted()
  out("ELEMENTS \(names.joined(separator: ", "))")
}

func watch(_ c: GCController) {
  describe(c)
  c.physicalInputProfile.buttons.forEach { name, button in
    button.pressedChangedHandler = { _, value, pressed in
      out("\(pressed ? "PRESS  " : "release") \(name) value=\(String(format: "%.2f", value))")
    }
  }
  c.physicalInputProfile.dpads.forEach { name, dpad in
    dpad.valueChangedHandler = { _, x, y in
      if x != 0 || y != 0 { out("DPAD    \(name) x=\(x) y=\(y)") }
    }
  }
  // Ask macOS to hand every button to this app (no Game Overlay on Home).
  c.physicalInputProfile.buttons.values.forEach { $0.preferredSystemGestureState = .disabled }
}

GCController.shouldMonitorBackgroundEvents = true
NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { n in
  if let c = n.object as? GCController { watch(c) }
}
NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { n in
  if let c = n.object as? GCController { out("DISCONNECTED \(c.vendorName ?? "?")") }
}
GCController.controllers().forEach(watch)
out("listening for \(Int(seconds)) s; controllers now: \(GCController.controllers().count)")
DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { out("done"); exit(0) }
RunLoop.main.run()
