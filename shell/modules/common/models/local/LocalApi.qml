pragma ComponentBehavior: Bound
import QtQuick
import ".."

NestableObject {
    id: root

    // Same values and order as GCloudApi.State, so the overlay can compare either model's state.
    enum State {
        Done, Preparing, Processing, Error
    }

    signal finished()
    signal error(message: string)
    property string errorMessage: ""
    property var outputData
    property var state: LocalApi.State.Done

    function resetState() {
        root.state = LocalApi.State.Done;
        root.errorMessage = "";
        root.outputData = undefined;
    }

    function fail(message: string) {
        root.state = LocalApi.State.Error;
        root.errorMessage = message;
        root.error(message);
    }

    // Shape the data before announcing it, so listeners never see the raw form.
    function handleOutput(out: string, shape: var): bool {
        try {
            const parsed = JSON.parse(out);
            root.outputData = shape ? shape(parsed) : parsed;
        } catch (e) {
            root.fail("Local OCR or translation returned no data");
            return false;
        }
        root.state = LocalApi.State.Done;
        root.finished();
        return true;
    }
}
