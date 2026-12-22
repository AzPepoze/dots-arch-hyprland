import QtQuick

QtObject {
    property string type: "text"
    property string text: ""
    property string streamedText: ""
    property bool streaming: false
    property real created: 0
    property real completed: 0
    property string id: ""
    property string name: ""
    property string status: ""
    property var input: ({})
    property var output: []
    property var calls: []
    property string error: ""
}
