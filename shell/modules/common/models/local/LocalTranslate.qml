pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.utils
import qs.services

LocalApi {
    id: root

    function translateStrings(strings: list<string>) {
        root.resetState();
        root.state = LocalApi.State.Processing;
        const targetLang = Translation.languageCode.split(/[_.@-]/)[0];
        const payload = StringUtils.shellSingleQuoteEscape(JSON.stringify(strings));
        multiproc.runSequence([
            [
                "bash", "-c",
                `printf '%s' '${payload}' | bash '${StringUtils.shellSingleQuoteEscape(Directories.translateLinesScriptPath)}' '${targetLang}'`
            ],
            (out) => root.handleOutput(out, data => ({ translations: data.map(t => ({ translatedText: t })) }))
        ]);
    }

    MultiTurnProcess {
        id: multiproc
    }
}
