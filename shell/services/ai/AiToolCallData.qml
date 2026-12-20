import QtQuick;

/**
 * One tool call requested by the model in a reply. status: "running" | "waiting" | "done" | "error".
 */
QtObject {
    property string id
    property string name
    property var args: ({})
    property string status: "running"
    property string output: ""
}
