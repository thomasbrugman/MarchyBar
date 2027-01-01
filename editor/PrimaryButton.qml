import QtQuick
import qs.Commons
import qs.Commons as Commons

// The one thing to do next. At most one is on screen.
Btn {
  foreground: Commons.Color.background
  horizontalPadding: Style.spacing.controlPaddingX + Style.space(6)
  color: hot || activeFocus ? Qt.lighter(Commons.Color.accent, 1.12) : Commons.Color.accent
}
