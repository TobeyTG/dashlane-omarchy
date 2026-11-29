import QtQuick
import QtQuick.Layouts

// First login (email + device code) and 2FA-at-every-login accounts still need dcli's terminal prompt.
Rectangle {
  radius: 12; color: Theme.bg2
  onVisibleChanged: if (visible) Qt.callLater(pw.forceActiveFocus)
  ColumnLayout { anchors.centerIn: parent; width: Math.min(parent.width - 48, 360); spacing: 14
    Text { text: "󰌾"; color: Theme.accent; font.family: Theme.font; font.pixelSize: 40; Layout.alignment: Qt.AlignHCenter }
    Rectangle { Layout.fillWidth: true; height: 44; radius: 10; color: Theme.bg
      border.width: 1; border.color: Vault.unlockError ? Theme.red : pw.activeFocus ? Theme.accent : Theme.bg3
      TextInput { id: pw; anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; verticalAlignment: TextInput.AlignVCenter
        echoMode: TextInput.Password; passwordCharacter: "•"; color: Theme.fg; font.family: Theme.font; font.pixelSize: 15
        enabled: !Vault.unlocking; focus: true; clip: true
        Text { anchors.verticalCenter: parent.verticalCenter; text: Vault.unlocking ? "Unlocking…" : "Master password"; visible: !pw.text; color: Theme.fg2; font: pw.font }
        Keys.onReturnPressed: { Vault.unlock(text); text = "" }
        Keys.onEnterPressed: { Vault.unlock(text); text = "" }
        Keys.onEscapePressed: Qt.quit() } }
    Text { visible: !!Vault.unlockError; text: Vault.unlockError; color: Theme.red; font.family: Theme.font; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter }
    Text { Layout.alignment: Qt.AlignHCenter; color: link.hovered ? Theme.accent : Theme.fg2; font.family: Theme.font; font.pixelSize: 12; font.underline: link.hovered
      text: Vault.loggingIn ? "Waiting for login…" : "Log in via terminal"
      HoverHandler { id: link; cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: Vault.startLogin() } }
  }
}
