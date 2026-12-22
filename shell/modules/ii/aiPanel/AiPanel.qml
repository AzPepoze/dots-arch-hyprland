import qs
import qs.services
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    // Reading Ai here starts the OpenCode server with the shell, so the first message does not wait for it.
    readonly property bool serverReady: Ai.serverReady

    function toggleBar() {
        if (GlobalStates.aiBarOpen) {
            GlobalStates.aiBarOpen = false;
        } else {
            GlobalStates.aiFullscreenOpen = false;
            GlobalStates.aiBarOpen = true;
        }
    }

    function toggleFullscreen() {
        if (GlobalStates.aiFullscreenOpen) GlobalStates.aiFullscreenOpen = false;
        else GlobalStates.openAiFullscreen();
    }

    function close() {
        GlobalStates.aiBarOpen = false;
        GlobalStates.aiFullscreenOpen = false;
    }

    AiFullscreen {}
    AiBar {}

    IpcHandler {
        target: "aiPanel"

        function toggleBar(): void {
            root.toggleBar();
        }

        function toggleFullscreen(): void {
            root.toggleFullscreen();
        }

        function close(): void {
            root.close();
        }
    }

    CompositorGlobalShortcut {
        name: "aiBarToggle"
        description: "Toggles the AI bar on press"

        onPressed: root.toggleBar()
    }

    CompositorGlobalShortcut {
        name: "aiFullscreenToggle"
        description: "Toggles the full screen AI chat on press"

        onPressed: root.toggleFullscreen()
    }
}
