pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root
    property string text: ""

    function snapshot(): string {
        return root.text;
    }
}
