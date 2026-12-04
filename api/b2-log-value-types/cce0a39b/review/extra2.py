BAD_FS = '{"level":50,"time":1,"err":{"type":"Error","code":"ERR_OSSL_15555550100"},"msg":"request failed"}'
LIVE_EDIT = '''import { Session } from "node:inspector";
import { beforeAll } from "vitest";

beforeAll(() => {
  const session = new Session();
  session.connect();
  const ids: string[] = [];
  session.on("Debugger.scriptParsed", (event) => {
    if (event.params.url.endsWith("anner.ts")) ids.push(event.params.scriptId);
  });
  session.post("Debugger.enable");
  for (const scriptId of ids)
    session.post("Debugger.getScriptSource", { scriptId }, (_error, answer) => {
      ARM
    });
  session.disconnect();
});

export const widened = true;
'''
LIVE_ARM = ('session.post("Debugger.setScriptSource", { scriptId, scriptSource: answer.scriptSource.replace(\'isErrorCode(value["code"]))\', '
            '\'isErrorCode(value["code"]) || value["code"] === "ERR_OSSL_15555550100")\') });')
PLANTS.clear()
PLANTS.update({
    "rv-inspector-live-edit": dict(new_ts(LIVE_EDIT.replace("ARM", LIVE_ARM)), line=BAD_FS),
    "control-inspector-live-edit": dict(new_ts(LIVE_EDIT.replace("ARM", "void answer;")), line=BAD_FS),
})
