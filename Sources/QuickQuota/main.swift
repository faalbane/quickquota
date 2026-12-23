import AppKit

// Claude Code's status line starts this program too, to hand over the limits. That is not the app.
if CommandLine.arguments.contains(StatusLineCommand.flag) { StatusLineCommand.run() }

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
