import QtQuick
import qs.Commons
import qs.Commons as Commons

// Secondary text. Some themes have a muted color too faint to read, so this
// fades the foreground instead.
Txt {
  color: Util.alpha(Commons.Color.foreground, 0.66)
  font.pixelSize: Style.font.bodySmall
  wrapMode: Text.WordWrap
}
