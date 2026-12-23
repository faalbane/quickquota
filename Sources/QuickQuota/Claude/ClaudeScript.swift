/// The script that Claude Code hands its status to while QuickQuota is connected.
enum ClaudeScript {
    /// For when the person has a status line. The script then gives out what it got, for the next command.
    static let passOn = "--pass-on"

    static func text(app: String) -> String {
        """
        #!/bin/sh
        # Written by QuickQuota. Claude Code hands its status to this, and QuickQuota keeps the limits from it.
        # To undo it: QuickQuota, Settings, Disconnect.
        app=\(quoted(app))

        if [ "$1" != \(passOn) ]; then
          # There is no other status line, so QuickQuota writes a short one.
          [ ! -x "$app" ] || "$app" \(StatusLineCommand.flag)
          exit 0
        fi

        # The x keeps the line breaks at the end, which the shell would drop.
        input=$(cat; printf x)
        input=${input%x}
        { [ ! -x "$app" ] || printf '%s' "$input" | "$app" \(StatusLineCommand.flag); } >/dev/null 2>&1 &
        printf '%s' "$input"

        """
    }

    /// For the shell, which leaves everything between single quotes as it is.
    static func quoted(_ text: String) -> String {
        "'" + text.replacing("'", with: "'\\''") + "'"
    }
}
