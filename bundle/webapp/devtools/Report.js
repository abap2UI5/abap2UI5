// The developer tools' bug report - the whole session state as one blob.
//
// Split out of devtools/DeveloperTools.js, and rebuilt on the tab
// registry: the export used to carry a hand-written list of sections in
// its own order, with its own titles, which is how it came to name
// sections ("ROUNDTRIP HISTORY", "PREVIOUS REQUEST") that match no tab -
// its own truncation hint told the reader to open a tab that does not
// exist. Now devtools/Tabs.js decides what is exported and what a
// section is called, and this module only assembles and ships it.
//
// Pasting a report into a GitHub issue is the last step of most bug
// reports, so the Markdown form is the primary product here, not an
// afterthought: each section becomes a collapsed <details> block so a
// long report stays readable in a comment, and the code fences keep XML
// and JSON from being eaten by the markdown renderer.
//
// A report is about ONE component context (core/Context.js) - the one
// whose tools are open - so the builders take it first and hand it to the
// tab registry, which renders that context's state.
sap.ui.define(
  [
    "z2ui5/core/Lib",
    "z2ui5/devtools/Format",
    "z2ui5/devtools/History",
    "z2ui5/devtools/Tabs",
  ],
  (Lib, Format, History, Tabs) => {
    "use strict";

    // Max characters per section; long ones are truncated so the export
    // popup's TextArea still renders.
    const MAX_SECTION = 100000;

    // Where the running app's ABAP class source is placed among the tab
    // sections. High up because it is usually the most useful context
    // when sharing an error - a reader can see the class that produced
    // it - but after the log and the history, which say what happened.
    const ABAP_SOURCE_ORDER = 55;
    const ABAP_SOURCE_TITLE = "ABAP SOURCE";

    // What an export must not carry verbatim. The report is made to be
    // pasted into a public GitHub issue, and it held the session's
    // sap-contextid (the Environment section) and the last request body
    // and response model - every value typed in the last roundtrip, a
    // password bound with _bind( ) included. The live JSON tabs keep them;
    // the export masks the context id and the value of every JSON key that
    // names a secret. A key, not a control: the report sees the model and
    // the body as text, and a name is what it can judge. The tabs that are
    // not JSON (Bindings, Journey, Model Diff) already mask at render time
    // with the same test, Format.isSecretName - one test, not a copy here.
    // A section that is a JSON document goes through the walk itself
    // (redactJson); the pattern is what is left for text with JSON in it.
    const { isSecretName, maskSecrets, secretValues, MASK } = Format;

    // A section that IS a JSON document - the request, the response, a
    // slot's model - is masked as the value it is, by the walk every other
    // tab masks with (Format.maskSecrets): below a secret name a structure
    // goes field by field and a table of scalars entry by entry, and a
    // secret handed on as an event argument goes with it. The pattern
    // below cannot follow that - it sees the name in front of a brace and
    // the fields behind it under names of their own, so
    // "S_LOGIN_PASSWORD": { "VALUE": "hunter2" } left with the report.
    // null for a text that is no JSON object or array.
    function redactJson(text) {
      const trimmed = text.trim();
      if (!/^[{[]/.test(trimmed)) return null;
      let value;
      try {
        value = JSON.parse(trimmed);
      } catch {
        return null;
      }
      if (value === null || typeof value !== "object") return null;
      return Format.toJson(maskSecrets(value, { values: secretValues(value) }));
    }

    function redactForExport(text) {
      const json = redactJson(String(text));
      if (json !== null) return json;
      return String(text)
        .replace(/^(\s*sap-contextid\s+)(\S.*)$/gim, (_m, lead, value) =>
          value === "-" ? lead + value : lead + MASK,
        )
        .replace(
          /"([^"\\]{1,120})"(\s*:\s*)("(?:[^"\\]|\\.)*"|-?\d[\d.eE+-]*)/g,
          // the value goes along as a string or a number: a name that is
          // a secret only for a string (S_TOKEN) leaves a number alone
          (match, key, colon, raw) =>
            isSecretName(
              key,
              raw.charAt(0) === '"' ? raw.slice(1, -1) : Number(raw),
            )
              ? `"${key}"${colon}"${MASK}"`
              : match,
        );
    }

    // Assemble the plain-text report: every exported tab, in the
    // registry's export order, plus the ABAP class source that was
    // fetched asynchronously and passed in (empty when unavailable).
    function buildExport(ctx, abapSource) {
      const sections = [];
      const push = (title, content) => {
        if (!content) return;
        let body = String(content);
        if (body.length > MAX_SECTION) {
          // The hint names the SECTION, not a tab: a section title is what
          // Tabs.exportTitle produces, and for a View & Data sub-view that
          // is "POPUP MODEL" or "VIEW BINDINGS" - a slot plus an aspect,
          // which no tab is called. Pointing at the tools is enough; the
          // reader is looking at the section it names.
          body =
            `${body.slice(0, MAX_SECTION)}\n\n... [truncated ` +
            `${body.length - MAX_SECTION} more characters - the developer ` +
            `tools show the full ${title} content]`;
        }
        sections.push(`===== ${title} =====\n${body}`);
      };

      const entries = Tabs.exportTabs(ctx).map((tab) => ({
        order: tab.exportOrder,
        title: Tabs.exportTitle(tab),
        // Tabs.render is itself guarded, so one throwing source can never
        // blank the report. Masked - the class source below is not
        body: redactForExport(Tabs.render(ctx, tab.key)),
      }));
      if (abapSource) {
        entries.push({
          order: ABAP_SOURCE_ORDER,
          title: ABAP_SOURCE_TITLE,
          body: abapSource,
        });
      }
      entries.sort((a, b) => a.order - b.order);
      for (const entry of entries) push(entry.title, entry.body);

      return sections.join("\n\n") || "(nothing to export)";
    }

    // A code fence longer than every backtick run in `body`: a fence closes
    // at the first line of at least as many backticks, so a body carrying
    // ``` of its own - a Markdown text in the model, an ABAP string template
    // of three backticks, a log line quoting one - ended the block there and
    // the rest of the report rendered as Markdown. CommonMark's rule: the
    // fence is at least three, and one longer than the longest run inside.
    function codeFence(body) {
      let longest = 0;
      for (const run of String(body).match(/`+/g) || []) {
        if (run.length > longest) longest = run.length;
      }
      return "`".repeat(Math.max(3, longest + 1));
    }

    // The same content as a GitHub-ready issue body. `plain` is the text
    // buildExport produced - handed in by the export popup, which already
    // holds it, so the second build (every tab rendered again, the prettifier
    // over every slot's XML, the formatted model) does not run a second
    // time for the same string. The one-click path builds it here.
    function buildMarkdown(
      ctx,
      abapSource,
      plain = buildExport(ctx, abapSource),
    ) {
      const blocks = plain.split(/^===== (.+) =====$/m);
      // split() yields [preamble, title, body, title, body, ...]
      const out = ["## abap2UI5 - Developer Tools export", ""];
      for (let i = 1; i < blocks.length; i += 2) {
        const title = blocks[i];
        const body = (blocks[i + 1] || "").trim();
        if (!body) continue;
        // The environment block is what a reader needs first, so it is
        // the one section that is not collapsed.
        const open = title === "ENVIRONMENT" ? " open" : "";
        const lang = title.includes("SOURCE") ? "abap" : "text";
        const fence = codeFence(body);
        out.push(`<details${open}>`);
        out.push(`<summary>${title}</summary>`);
        out.push("");
        out.push(`${fence}${lang}`);
        out.push(body);
        out.push(fence);
        out.push("");
        out.push("</details>");
        out.push("");
      }
      return out.join("\n");
    }

    // Stable, sortable file name stem for the generated downloads.
    function exportFileName(appName, extension) {
      const stamp = new Date().toISOString().replace(/[:.]/g, "-");
      return `${appName || "abap2ui5"}_${stamp}.${extension}`;
    }

    // Hand a generated text file to the browser. A copy to the clipboard
    // is fine for a short report, but a full export with payloads
    // belongs in a file that can be attached to an issue.
    function downloadText(fileName, content, mimeType) {
      try {
        const blob = new Blob([content], {
          type: `${mimeType || "text/plain"};charset=utf-8`,
        });
        const url = URL.createObjectURL(blob);
        const anchor = document.createElement("a");
        anchor.href = url;
        anchor.download = fileName;
        document.body.appendChild(anchor);
        anchor.click();
        // Release the object url once the download has been handed over -
        // not on the next tick: Firefox and Safari open the blob
        // asynchronously, and a URL revoked at 0 ms aborted a large export
        // (the history with payloads, up to 2 MB) into an empty or failed
        // download with nothing logged. The delay FileSaver.js uses.
        setTimeout(() => {
          URL.revokeObjectURL(url);
          anchor.remove();
        }, 40000);
      } catch (e) {
        Lib.logError("DevTools Report: download failed", e);
      }
    }

    // Say "Copied" on the button that was pressed and put its label back.
    // A copy that leaves no trace looks like a copy that did not happen.
    // Exported because the dialog's own Copy button needs the same feedback
    // (DeveloperTools.onCopyTab) - it had a second copy of these six lines.
    // A second press inside the 1.5 s read "Copied" as the label and put
    // it back for good - the real label and the pending timer are kept per
    // button, so the last press restores the label once.
    const confirmState = new WeakMap();
    function confirmOnButton(oButton, label = "Copied") {
      let state = confirmState.get(oButton);
      if (state) {
        clearTimeout(state.timer);
      } else {
        state = { original: oButton.getText(), timer: null };
        confirmState.set(oButton, state);
      }
      oButton.setText(label);
      state.timer = setTimeout(() => {
        confirmState.delete(oButton);
        if (!Lib.isDestroyed(oButton)) oButton.setText(state.original);
      }, 1500);
    }

    // Copy `text` and say on the button what happened. "Copied" only when
    // the clipboard said so (Lib.copyToClipboard resolves true): the three
    // Copy buttons said it regardless, over a clipboard the browser had
    // refused (no user activation left after an await) - the same lie
    // copyMarkdown below stopped telling. Nothing to copy is a failure
    // too: an empty clipboard confirmed as "Copied" reads as a copy that
    // worked. Resolves with whether the text was copied; never rejects.
    async function copyWithFeedback(oButton, text) {
      let copied = false;
      if (text) {
        try {
          copied = (await Lib.copyToClipboard(text)) === true;
        } catch (e) {
          Lib.logError("DevTools Report: copy failed", e);
        }
      }
      if (Lib.isDestroyed(oButton)) return copied;
      let label = "Copied";
      if (!text) label = "Nothing to copy";
      else if (!copied) label = "Copy failed";
      confirmOnButton(oButton, label);
      return copied;
    }

    // Show the whole export in a stretched popup: a read-through TextArea
    // for the eye, and the three ways it leaves the browser - one copy and
    // two downloads.
    function openDialog(ctx, appName, abapSource) {
      const text = buildExport(ctx, abapSource);
      sap.ui.require(
        ["sap/m/Dialog", "sap/m/TextArea", "sap/m/Button"],
        (Dialog, TextArea, Button) => {
          const area = new TextArea({
            editable: true,
            width: "100%",
            rows: 25,
            growing: false,
          });
          // Set the value explicitly (not only via the constructor) so a
          // large payload is applied reliably after the control exists.
          area.setValue(text);
          const dialog = new Dialog({
            title: "abap2UI5 - Developer Tools Export",
            stretch: true,
            content: [area],
            // The `buttons` aggregation, not beginButton/endButton: UI5
            // ignores those two as soon as `buttons` is filled.
            buttons: [
              // One copy, of the text that is shown. The Markdown form is
              // not offered here a second time: it is what Report a Bug in
              // the footer of the tools puts on the clipboard, and two
              // buttons for one clipboard was the question "which one do I
              // want" on every export.
              new Button({
                text: "Copy",
                type: "Emphasized",
                // Confirm on the button itself: this dialog is modal, so
                // a MessageToast behind it would be invisible.
                // The area's value, not the text it was seeded with: the
                // area is editable on purpose (a developer cuts a secret or
                // the noise out before sending), and the edit is what has
                // to leave - as onExportJourney does it.
                press: (oEvent) =>
                  copyWithFeedback(oEvent.getSource(), area.getValue()),
              }),
              // Two files, because they answer different questions: the
              // report is what a human reads, the history JSON is what
              // makes a bug reproducible (it carries the recorded
              // request/response bodies when payload recording was on).
              new Button({
                text: "Download Report",
                press: () =>
                  downloadText(exportFileName(appName, "txt"), area.getValue()),
              }),
              new Button({
                text: "Download History (JSON)",
                press: () =>
                  downloadText(
                    exportFileName(appName, "json"),
                    History.exportJson(ctx),
                    "application/json",
                  ),
              }),
              new Button({
                text: "Close",
                press: () => dialog.close(),
              }),
            ],
            afterClose: () => dialog.destroy(),
          });
          dialog.open();
        },
      );
    }

    // Where a copied report goes: the bug report form of the framework's
    // repository (.github/ISSUE_TEMPLATE/bug_report.yml). An issue form
    // takes its fields as query parameters by their id, so the one that
    // says where the report on the clipboard belongs is filled in. The
    // report itself does NOT travel in the URL:
    // with the app's class source it is far beyond what a URL carries, and
    // nothing of the session leaves the browser before the developer has
    // read the form and pressed its submit button.
    const ISSUE_FORM = "https://github.com/abap2UI5/abap2UI5/issues/new";
    function issueUrl() {
      const fields = [
        ["template", "bug_report.yml"],
        ["context", "Paste the copied report here (Ctrl+V / Cmd+V)."],
      ];
      const query = fields
        .map(([key, value]) => `${key}=${encodeURIComponent(value)}`)
        .join("&");
      return `${ISSUE_FORM}?${query}`;
    }

    // What copyMarkdown answers when the report IS on the clipboard - a
    // constant, so the footer button can tell that answer from the others
    // and open the issue form only then
    const COPIED =
      "Bug report copied as Markdown - paste it into the issue form on GitHub (Additional context).";

    // The one-click path of the dialog's "Report a Bug" footer button
    // (DeveloperTools.onReportBug): the finished issue body on the
    // clipboard, without going through the export popup first.
    // Resolves with a short result message for the caller to show - the
    // one the clipboard's own answer allows: "copied" said regardless used
    // to stand over a clipboard the browser had refused.
    async function copyMarkdown(ctx, abapSource) {
      try {
        const copied = await Lib.copyToClipboard(
          buildMarkdown(ctx, abapSource),
        );
        if (copied === false) {
          return "The browser did not allow the copy - press again.";
        }
        return COPIED;
      } catch (e) {
        Lib.logError("DevTools Report: markdown export failed", e);
        return `Could not build the report: ${e?.message || e}`;
      }
    }

    return {
      COPIED,
      buildExport,
      buildMarkdown,
      confirmOnButton,
      copyMarkdown,
      copyWithFeedback,
      issueUrl,
      redactForExport,
      downloadText,
      exportFileName,
      openDialog,
    };
  },
);
