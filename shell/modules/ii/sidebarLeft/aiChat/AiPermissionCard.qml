import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var request
    property int requestCount: 1
    property bool answerable: false
    readonly property int innerMargin: 12
    readonly property int answerDelay: 500 // a double click must not answer the next request
    readonly property var metadata: root.request.metadata ?? {}
    readonly property var card: root.cardFor(root.request.action)
    signal decided(string decision)

    implicitHeight: column.implicitHeight + 2 * root.innerMargin
    color: Appearance.colors.colLayer2
    radius: Appearance.rounding.normal

    Component.onCompleted: {
        if (root.request.action === "tasks_complete" && root.findTask() === null) CalendarSync.refreshTasks();
    }

    Timer {
        interval: root.answerDelay
        running: true
        onTriggered: root.answerable = true
    }

    // ============================
    // Helpers
    // ============================
    function textOf(value) {
        return String(value ?? "");
    }

    function textOr(value, fallback) {
        const text = root.textOf(value);
        return text.length > 0 ? text : fallback;
    }

    // Text without a zone is local time in the calendar script, so the same reading is used here.
    function localDateText(text) {
        if (/^\d{4}-\d{2}-\d{2}$/.test(text)) return `${text}T00:00:00`;
        return text.replace(" ", "T");
    }

    function parseDate(value) {
        return new Date(root.localDateText(root.textOf(value)));
    }

    function isValidDate(date) {
        return !isNaN(date.getTime());
    }

    function dayText(date) {
        return Qt.locale().toString(date, "ddd d MMM yyyy");
    }

    function timeText(date) {
        return Qt.locale().toString(date, Config.options?.time.format ?? "hh:mm");
    }

    function dayOrRaw(value) {
        const date = root.parseDate(value);
        return root.isValidDate(date) ? root.dayText(date) : root.textOf(value);
    }

    function eventWhen(startValue, endValue) {
        const start = root.parseDate(startValue);
        const end = root.parseDate(endValue);
        if (!root.isValidDate(start) || !root.isValidDate(end)) return `${root.textOf(startValue)} – ${root.textOf(endValue)}`;
        if (start.toDateString() === end.toDateString()) return `${root.dayText(start)}, ${root.timeText(start)}–${root.timeText(end)}`;
        return `${root.dayText(start)}, ${root.timeText(start)} – ${root.dayText(end)}, ${root.timeText(end)}`;
    }

    function formatValue(value) {
        return typeof value === "string" ? value : JSON.stringify(value);
    }

    function findTask() {
        const m = root.metadata;
        return CalendarSync.tasks.find(task => task.uid === m.uid && task.source_uid === m.source_uid) ?? null;
    }

    // ============================
    // Main logic
    // ============================
    function headingText() {
        if (root.requestCount <= 1) return root.card.heading;
        return `${root.card.heading}  ${Translation.tr("1 of %1").arg(root.requestCount)}`;
    }

    function eventCard() {
        const m = root.metadata;
        return {
            heading: Translation.tr("Add to calendar?"),
            title: root.textOr(m.summary, Translation.tr("(no title)")),
            detail: root.eventWhen(m.start, m.end)
        };
    }

    function taskAddCard() {
        const m = root.metadata;
        const due = root.textOf(m.due);
        return {
            heading: Translation.tr("Add task?"),
            title: root.textOr(m.summary, Translation.tr("(no title)")),
            detail: due.length > 0 ? Translation.tr("Due %1").arg(root.dayOrRaw(due)) : Translation.tr("No due day")
        };
    }

    function taskCompleteCard() {
        const task = root.findTask();
        return {
            heading: Translation.tr("Mark task as done?"),
            title: task ? root.textOr(task.summary, Translation.tr("(no title)")) : Translation.tr("Unknown task"),
            detail: task ? root.textOf(task.list) : ""
        };
    }

    function shellConfigCard() {
        const m = root.metadata;
        return {
            heading: Translation.tr("Change shell setting?"),
            title: root.textOr(m.key, Translation.tr("(no title)")),
            detail: Translation.tr("New value: %1").arg(root.textOf(m.value))
        };
    }

    function otherDetail() {
        const resources = (root.request.resources ?? []).join(", ");
        const entries = Object.keys(root.metadata).map(key => `${key}: ${root.formatValue(root.metadata[key])}`);
        return [resources, ...entries].filter(line => line.length > 0).join("\n");
    }

    function otherCard() {
        return {
            heading: Translation.tr("Allow this action?"),
            title: root.textOf(root.request.action),
            detail: root.otherDetail()
        };
    }

    function cardFor(action) {
        const builders = {
            calendar_add_event: root.eventCard,
            tasks_add: root.taskAddCard,
            tasks_complete: root.taskCompleteCard,
            set_shell_config: root.shellConfigCard
        };
        const build = builders[action] ?? root.otherCard;
        return build();
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: root.innerMargin
        spacing: 4

        StyledText {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            text: root.headingText()
        }

        StyledText {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.normal
            color: Appearance.colors.colOnLayer2
            text: root.card.title
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.card.detail.length > 0
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            text: root.card.detail
        }

        AiPermissionButtons {
            Layout.fillWidth: true
            enabled: root.answerable
            onDecided: decision => root.decided(decision)
        }
    }
}
