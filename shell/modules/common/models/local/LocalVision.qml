pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.utils

LocalApi {
    id: root

    function annotateImage(imageUri: string) {
        root.resetState();
        root.state = LocalApi.State.Processing;
        const imagePath = FileUtils.trimFileProtocol(imageUri);
        multiproc.runSequence([
            [
                "bash", "-c",
                `bash '${StringUtils.shellSingleQuoteEscape(Directories.ocrBoxesScriptPath)}' '${StringUtils.shellSingleQuoteEscape(imagePath)}'`
            ],
            (out) => root.handleOutput(out, data => data.map(p => ({ text: p.text, boundingBox: { vertices: p.vertices } })))
        ]);
    }

    MultiTurnProcess {
        id: multiproc
    }
}
