import QtQuick

QtObject {
    property string id: ""
    property string role: "assistant"
    property string text: ""
    property var parts: []
    property real created: 0
    property real firstToken: 0
    property real completed: 0
    property var tokens: ({})
    property string error: ""
    property string attachedText: ""
    property int attachmentCount: 0
}
