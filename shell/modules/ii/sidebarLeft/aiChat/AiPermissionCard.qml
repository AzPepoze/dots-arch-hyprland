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

    function dayBefore(date) {
        return new Date(date.getFullYear(), date.getMonth(), date.getDate() - 1);
    }

    // An all-day end is the day after the last day, so the last day is one day earlier.
    function allDayWhen(startValue, endValue) {
        const first = root.parseDate(startValue);
        const last = root.dayBefore(root.parseDate(endValue));
        if (!root.isValidDate(first) || !root.isValidDate(last)) return `${root.textOf(startValue)} – ${root.textOf(endValue)}`;
        if (first.toDateString() === last.toDateString()) return root.dayText(first);
        return `${root.dayText(first)} – ${root.dayText(last)}`;
    }

    function currentWhen(current) {
        if (current.allDay === true) return root.allDayWhen(current.start, current.end);
        return root.eventWhen(current.start, current.end);
    }

    function summaryOf(current) {
        return root.textOr(current.summary, Translation.tr("(no title)"));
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
        const m = root.metadata;
        const c = m.current ?? {};
        const task = root.findTask();
        const lookupTitle = task ? root.textOr(task.summary, Translation.tr("(no title)")) : Translation.tr("Unknown task");
        const lookupList = task ? root.textOf(task.list) : "";
        return {
            heading: Translation.tr("Mark task as done?"),
            title: root.textOr(c.summary, lookupTitle),
            detail: root.textOr(c.list, lookupList)
        };
    }

    function eventUpdateCard() {
        const m = root.metadata;
        const c = m.current ?? {};
        const lines = [Translation.tr("Now: %1").arg(root.currentWhen(c))];
        if (m.summary !== undefined) lines.push(Translation.tr("New title: %1").arg(root.textOf(m.summary)));
        if (m.start !== undefined) lines.push(Translation.tr("New time: %1").arg(root.eventWhen(m.start, m.end)));
        return {
            heading: Translation.tr("Change event?"),
            title: root.summaryOf(c),
            detail: lines.join("\n")
        };
    }

    function eventDeleteCard() {
        const c = root.metadata.current ?? {};
        return {
            heading: Translation.tr("Delete event?"),
            title: root.summaryOf(c),
            detail: root.currentWhen(c)
        };
    }

    function dueChangeText(due) {
        if (root.textOf(due).length === 0) return Translation.tr("Remove due day");
        return Translation.tr("New due day: %1").arg(root.dayOrRaw(due));
    }

    function doneChangeText(done) {
        if (done === true) return Translation.tr("Mark as done");
        return Translation.tr("Mark as not done");
    }

    function taskUpdateCard() {
        const m = root.metadata;
        const c = m.current ?? {};
        const lines = [];
        if (m.summary !== undefined) lines.push(Translation.tr("New title: %1").arg(root.textOf(m.summary)));
        if (m.due !== undefined) lines.push(root.dueChangeText(m.due));
        if (m.done !== undefined) lines.push(root.doneChangeText(m.done));
        return {
            heading: Translation.tr("Change task?"),
            title: root.summaryOf(c),
            detail: lines.join("\n")
        };
    }

    function taskDeleteCard() {
        const c = root.metadata.current ?? {};
        const lines = [];
        if (root.textOf(c.due).length > 0) lines.push(Translation.tr("Due %1").arg(root.dayOrRaw(c.due)));
        lines.push(root.textOf(c.list));
        return {
            heading: Translation.tr("Delete task?"),
            title: root.summaryOf(c),
            detail: lines.filter(line => line.length > 0).join("\n")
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
            calendar_update_event: root.eventUpdateCard,
            calendar_delete_event: root.eventDeleteCard,
            tasks_add: root.taskAddCard,
            tasks_update: root.taskUpdateCard,
            tasks_delete: root.taskDeleteCard,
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
