import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

StyledTextArea {
    id: root

    readonly property var note: Notes.list.length > 0 ? Notes.list[0] : null

    placeholderText: Translation.tr("Write a note...")
    wrapMode: TextEdit.Wrap
    text: root.note?.content ?? ""
    onTextChanged: {
        if (!root.activeFocus) return;
        if (root.note === null) Notes.addNote(root.text);
        else Notes.updateNote(root.note.id, root.text);
    }
}
