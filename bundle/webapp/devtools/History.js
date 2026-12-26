// The roundtrip history as TEXT - what the developer tools show of the
// records devtools/Recorder.js collects: the History table, the model diff
// and the view diff of the two last responses, and the history download.
//
// A module of its own, in the devtools bundle: the recorder has to run
// from the first roundtrip on - a history is only worth anything if it was
// collected before the problem - so it rides in the frontend bundle every
// page loads. What it collected is read only once the tools are open, and
// reading it is most of the code: this module, devtools/Format.js and
// devtools/Diff.js stay out of the page until then (DEVTOOLS_EAGER in
// tools/app2abap/trans2abap.js). Until 2026-12 the three were part of every
// page load.
//
// Per component context like the recorder: every function takes the
// context first and reads that context's records.
sap.ui.define(
  ["z2ui5/devtools/Diff", "z2ui5/devtools/Format", "z2ui5/devtools/Recorder"],
  (Diff, Format, Recorder) => {
    "use strict";

    const {
      formatBytes,
      renderValue,
      isSecretName,
      maskSecrets,
      secretValues,
    } = Format;
    const { collectDiff, diffLines, MAX_DIFF_ENTRIES, MAX_DIFF_LINES } = Diff;
    const {
      getRecords,
      isRecordingPayloads,
      displayedXml,
      withoutPayloads,
      payloadBytes,
      MAX_RECORDS,
      PAYLOAD_BUDGET_BYTES,
    } = Recorder;

    // Longest value rendered inline in the model diff.
    const MAX_DIFF_VALUE_CHARS = 120;

    // ------------------------------------------------------------------
    // Text rendering for the developer tools tabs. Plain text rather than a
    // control tree: it drops straight into the existing CodeEditor and into
    // the Export blob, so one implementation serves both.
    // ------------------------------------------------------------------

    function pad(value, width, right) {
      const text = value === null || value === undefined ? "-" : String(value);
      if (text.length >= width) return text;
      const fill = " ".repeat(width - text.length);
      return right ? fill + text : text + fill;
    }

    function formatMs(ms) {
      return ms === null || ms === undefined ? "-" : `${ms} ms`;
    }

    // Short form of a draft id: the ids are 32-character UUIDs and only the
    // tail is needed to tell two of them apart in a list.
    function shortId(id) {
      if (!id) return "-";
      return id.length > 8 ? `..${id.slice(-6)}` : id;
    }

    // The app navigation as OBSERVED in this session. The real draft chain
    // (id_prev / id_prev_app_stack) lives in the backend and never reaches
    // the browser, but every app switch is visible here: the response names
    // its app, so a change between two consecutive records is a navigation.
    // Answers "how did I get here" and, with the draft ids, why
    // nav_app_leave( ) returns where it does.
    function navigationLines(list) {
      const hops = [];
      let previous = null;
      for (const record of list) {
        if (!record.app || record.app === previous) continue;
        hops.push({
          seq: record.seq,
          from: previous,
          to: record.app,
          event: record.event,
          draft: record.idReceived,
        });
        previous = record.app;
      }
      if (hops.length < 2) return [];
      const out = ["App navigation observed this session"];
      for (const hop of hops) {
        out.push(
          `  #${String(hop.seq).padEnd(4)}` +
            `${hop.from ? `${hop.from} -> ` : "start "}${hop.to}` +
            `${hop.event ? `   via ${hop.event}` : ""}` +
            `   draft ${shortId(hop.draft)}`,
        );
      }
      out.push("");
      return out;
    }

    // Aggregate the recorded roundtrips into the handful of numbers that
    // answer "is this app slow, and where". A per-row table alone does not:
    // spotting that the average backend time is fine but ONE event is a
    // second means reading 50 rows by eye.
    function summaryLines(list) {
      const timed = list.filter((r) => r.backendMs !== null);
      if (!timed.length) return [];
      const out = ["Summary"];
      const backend = timed.map((r) => r.backendMs);
      const avg = Math.round(
        backend.reduce((a, b) => a + b, 0) / backend.length,
      );
      const slowest = timed.reduce((a, b) =>
        b.backendMs > a.backendMs ? b : a,
      );
      out.push(
        `  Backend: avg ${avg} ms over ${timed.length} roundtrip(s),` +
          ` slowest #${slowest.seq} ${slowest.event || "(start)"}` +
          ` at ${slowest.backendMs} ms`,
      );
      const sized = list.filter((r) => r.respBytes !== null);
      if (sized.length) {
        const biggest = sized.reduce((a, b) =>
          b.respBytes > a.respBytes ? b : a,
        );
        const total = sized.reduce((sum, r) => sum + r.respBytes, 0);
        out.push(
          `  Response: ${formatBytes(total)} total,` +
            ` largest #${biggest.seq} ${biggest.event || "(start)"}` +
            ` at ${formatBytes(biggest.respBytes)}`,
        );
      }
      const failed = list.filter((r) => !r.rendered).length;
      if (failed) {
        out.push(`  ${failed} roundtrip(s) never reached the render phase.`);
      }
      return out;
    }

    function formatHistory(ctx) {
      const list = getRecords(ctx);
      const lines = [];
      lines.push(
        `Roundtrip history - ${list.length} of max ${MAX_RECORDS} records`,
      );
      const recording = isRecordingPayloads();
      lines.push(
        `Payload recording: ${recording ? "ON" : "OFF"}` +
          ` (retained ${formatBytes(payloadBytes(ctx))} of ` +
          `${formatBytes(PAYLOAD_BUDGET_BYTES)} budget)`,
      );
      if (!recording) {
        lines.push(
          `Switch "Record Payloads" on to keep request/response bodies and` +
            ` enable the Model Diff and View Diff tabs.`,
        );
      }
      lines.push("");
      if (!list.length) {
        lines.push("(no roundtrip recorded yet)");
        return lines.join("\n");
      }

      lines.push(
        pad("#", 5) +
          pad("TIME", 14) +
          pad("EVENT", 22) +
          pad("TOTAL", 10, true) +
          pad("BACKEND", 10, true) +
          pad("RENDER", 10, true) +
          pad("REQ", 10, true) +
          pad("RESP", 10, true) +
          "  " +
          pad("DRAFT", 10) +
          pad("ACT", 8) +
          "PAYLOAD",
      );
      lines.push("-".repeat(118));

      for (const record of list) {
        // ISO timestamp -> "HH:MM:SS.mmm", the part that matters when
        // correlating with a backend trace.
        const time = record.ts.slice(11, 23);
        const actions = `${record.viewCount}/${record.actionCount}`;
        let payload = "-";
        if (record.request || record.response) payload = "kept";
        else if (record.payloadEvicted) payload = "evicted";
        lines.push(
          pad(record.previousLoad ? `${record.seq}*` : record.seq, 5) +
            pad(time, 14) +
            pad(
              record.rendered ? record.event || "(start)" : "(no render)",
              22,
            ) +
            pad(formatMs(record.totalMs), 10, true) +
            pad(formatMs(record.backendMs), 10, true) +
            pad(formatMs(record.renderMs), 10, true) +
            pad(formatBytes(record.reqBytes), 10, true) +
            pad(formatBytes(record.respBytes), 10, true) +
            "  " +
            pad(shortId(record.idReceived), 10) +
            pad(actions, 8) +
            payload,
        );
      }

      lines.push("");
      lines.push(...navigationLines(list));
      lines.push(...summaryLines(list));
      lines.push("");
      lines.push(
        "TOTAL = request start to rendered, BACKEND = network + ABAP," +
          " RENDER = response end to rendered.",
      );
      lines.push(
        "ACT = slots changed / actions queued. A '(no render)' row is a" +
          " roundtrip that never reached the render phase",
      );
      // The second half of that sentence, kept next to its first half: the
      // optional '*' note below used to be pushed between the two, so the
      // footnote read as a fragment on exactly the sessions that survived a
      // reload.
      lines.push(
        "(error response, aborted request, or a parallel request whose" +
          " result was discarded as stale).",
      );
      if (list.some((record) => record.previousLoad)) {
        lines.push(
          "A '*' after the number marks a roundtrip of the PREVIOUS page" +
            " load, carried across the reload.",
        );
      }
      return lines.join("\n");
    }

    // ------------------------------------------------------------------
    // View XML diff between the two most recent responses that rebuilt a
    // slot. The model diff answers "what data changed"; this answers "why
    // does the layout look different", which is the other half. Both
    // walks are devtools/Diff.js's; this module picks the two inputs and
    // renders the result.
    // ------------------------------------------------------------------

    // The two most recent records whose response rebuilt `slotKey`.
    function lastTwoViews(ctx, slotKey) {
      // from the newest record backwards, stopping at the second hit - the
      // whole history used to be mapped and filtered to keep two entries
      const records = getRecords(ctx);
      const withView = [];
      for (let i = records.length - 1; i >= 0 && withView.length < 2; i--) {
        const xml = displayedXml(records[i].response, slotKey);
        if (xml) withView.unshift({ record: records[i], xml });
      }
      return withView.length < 2 ? null : withView;
    }

    function formatViewDiff(ctx) {
      if (!isRecordingPayloads()) {
        return (
          "View diff needs payload recording.\n\n" +
          'Switch "Record Payloads" on in the Roundtrips action bar, then' +
          " trigger at least two roundtrips that rebuild the view - the diff\n" +
          "compares the view XML of the two most recently recorded rebuilds."
        );
      }
      // Only MAIN: it is the slot a roundtrip normally rebuilds, and a
      // popup/popover diff would compare two different dialogs more often
      // than two versions of one.
      const pair = lastTwoViews(ctx, "MAIN");
      if (!pair) {
        return (
          "Not enough recorded view rebuilds yet - the diff needs two.\n\n" +
          "Only a response that actually rebuilt the MAIN view counts; a\n" +
          "roundtrip that only pushed the model does not."
        );
      }
      const [previous, current] = pair;
      const out = [
        `View XML diff: roundtrip #${previous.record.seq}` +
          ` (${previous.record.event || "(start)"}) ->` +
          ` #${current.record.seq} (${current.record.event || "(start)"})`,
        "",
      ];
      const before = prettifyForDiff(previous.xml);
      const after = prettifyForDiff(current.xml);
      const changes = diffLines(before, after);
      if (isCutForDiff(before) || isCutForDiff(after)) {
        out.push(`(only the first ${MAX_DIFF_LINES} lines were compared)`);
        out.push("");
      }
      if (!changes.length) {
        out.push("(the two rebuilds produced identical view XML)");
        return out.join("\n");
      }
      out.push(
        `${changes.length}${changes.length >= MAX_DIFF_ENTRIES ? "+" : ""} changed line(s):`,
      );
      out.push("");
      for (const change of changes) {
        out.push(
          `  ${change.type} ${String(change.number).padStart(5)}  ` +
            `${change.line.trim()}`,
        );
      }
      if (changes.length >= MAX_DIFF_ENTRIES) {
        out.push("");
        out.push(`(stopped after ${MAX_DIFF_ENTRIES} changes)`);
      }
      return out.join("\n");
    }

    // The backend sends a view as one long line, which would make every diff
    // a single "everything changed". Break it at tag boundaries so the walk
    // has lines to anchor on. Deliberately not the dialog's prettifyXml:
    // this must not depend on a DOM.
    function prettifyForDiff(xml) {
      return xml.replace(/></g, ">\n<");
    }

    // Whether diffLines leaves the end of this text out.
    function isCutForDiff(text) {
      return text.split("\n").length > MAX_DIFF_LINES;
    }

    // ------------------------------------------------------------------
    // Model diff between the two most recent recorded responses.
    // ------------------------------------------------------------------

    // The two most recent records whose response carries a MODEL. A
    // response without one changed nothing bound, or says what it changed in
    // a MODEL_PATCH (lastPatch), so it is no state to compare: counted in,
    // the diff reported the whole previous model as removed after a
    // roundtrip that changed nothing.
    function lastTwoResponses(ctx) {
      const withPayload = getRecords(ctx).filter(
        (record) => record.response?.MODEL !== undefined,
      );
      if (withPayload.length < 2) return null;
      return withPayload.slice(-2);
    }

    // The most recent model change, if it came as a MODEL_PATCH: the
    // response then says itself what changed, and an older pair of whole
    // models would be shown as if it were the current one.
    function lastPatch(ctx) {
      const last = getRecords(ctx)
        .filter(
          (record) =>
            record.response?.MODEL !== undefined ||
            record.response?.MODEL_PATCH !== undefined,
        )
        .pop();
      return last?.response.MODEL_PATCH === undefined ? null : last;
    }

    // The attributes and table cells of one MODEL_PATCH. Only the value
    // after it: the response does not carry the one before.
    function formatModelPatch(record) {
      const { SET, CELLS } = record.response.MODEL_PATCH || {};
      const changes = Object.entries(SET || {}).map(([name, value]) => [
        `/${name}`,
        value,
      ]);
      for (const [name, delta] of Object.entries(CELLS || {})) {
        for (const [row, column, value] of delta?.SET || []) {
          changes.push([`/${name}/${row}/${column}`, value]);
        }
      }
      const capped = changes.length > MAX_DIFF_ENTRIES;
      const out = [
        `Model changes sent by roundtrip #${record.seq}` +
          ` (${record.event || "(start)"})`,
        "",
        "The response carried only what changed (MODEL_PATCH):",
        "",
      ];
      for (const [path, value] of changes.slice(0, MAX_DIFF_ENTRIES)) {
        const shown = maskSecrets(value, { secret: isSecretName(path, value) });
        out.push(`~ ${path}`);
        out.push(`    after:  ${renderValue(shown, MAX_DIFF_VALUE_CHARS)}`);
      }
      if (capped) {
        out.push("");
        out.push(
          `(stopped after ${MAX_DIFF_ENTRIES} of ${changes.length} changes)`,
        );
      }
      return out.join("\n");
    }

    function formatModelDiff(ctx) {
      if (!isRecordingPayloads()) {
        return (
          "Model diff needs payload recording.\n\n" +
          'Switch "Record Payloads" on in the Roundtrips action bar, then' +
          " trigger at least two roundtrips - the diff compares the MODEL of\n" +
          "the two most recently recorded responses."
        );
      }
      const patched = lastPatch(ctx);
      if (patched) return formatModelPatch(patched);
      const pair = lastTwoResponses(ctx);
      if (!pair) {
        return (
          "Not enough recorded responses yet - the diff needs two.\n\n" +
          "Trigger another roundtrip and reopen this tab."
        );
      }
      const [previous, current] = pair;
      const out = collectDiff(
        previous.response?.MODEL,
        current.response?.MODEL,
      );

      const header = [
        `Model diff: roundtrip #${previous.seq} (${previous.event || "(start)"})` +
          ` -> #${current.seq} (${current.event || "(start)"})`,
        "",
      ];
      if (!out.length) {
        header.push("(the two responses carry an identical MODEL)");
        return header.join("\n");
      }
      header.push(
        `${out.length}${out.length >= MAX_DIFF_ENTRIES ? "+" : ""}` +
          ` differing path(s):`,
      );
      header.push("");
      for (const entry of out) {
        const path = entry.path || "/";
        // Diffed on the raw models - a changed password IS a change - and
        // masked where it is shown: a path through a secret-named key
        // (/S_LOGIN/PASSWORD) masks the value, an added structure masks
        // its secret fields (Format.maskSecrets). The value goes along:
        // a name that is a secret only for a string (S_TOKEN) is judged
        // on what the path holds before and after
        const show = (value) =>
          renderValue(
            maskSecrets(value, { secret: isSecretName(path, value) }),
            MAX_DIFF_VALUE_CHARS,
          );
        if (entry.type === "added") {
          header.push(`+ ${path}`);
          header.push(`    ${show(entry.after)}`);
        } else if (entry.type === "removed") {
          header.push(`- ${path}`);
          header.push(`    ${show(entry.before)}`);
        } else {
          header.push(`~ ${path}`);
          header.push(`    before: ${show(entry.before)}`);
          header.push(`    after:  ${show(entry.after)}`);
        }
      }
      if (out.length >= MAX_DIFF_ENTRIES) {
        header.push("");
        header.push(`(stopped after ${MAX_DIFF_ENTRIES} differences)`);
      }
      return header.join("\n");
    }

    // The recorded history as JSON, for download. With payload recording on
    // this carries the actual request/response bodies, which is what makes a
    // bug reproducible for someone who cannot click through the app - the
    // shareable half of "record and replay". Replaying it back INTO a system
    // is deliberately not offered: the recorded requests reference draft ids
    // that only exist in the session that produced them, and re-sending them
    // would drive real backend state.
    //
    // The file is made to be attached to an issue, so it carries no secret:
    // every value below a secret-named key is masked, and so is every
    // string equal to one of those values in the event arguments - an
    // event argument (T_EVENT_ARG) is positional and has no name, but a
    // password handed to the event is the value the model holds under one.
    // Elsewhere in the record only a distinctive one is (Format.maskSecrets:
    // a short or numeric secret masked every equal plant or option).
    function maskRecord(record) {
      const values = secretValues([record.request, record.response]);
      return maskSecrets(record, { values });
    }

    function exportJson(ctx) {
      const records = getRecords(ctx).map(maskRecord);
      const payload = {
        exportedAt: new Date().toISOString(),
        payloadsRecorded: isRecordingPayloads(),
        records,
      };
      try {
        return JSON.stringify(payload, null, 2);
      } catch {
        // A payload that cannot be serialized must not lose the whole
        // export - fall back to the metadata, which is always plain data.
        const metaOnly = records.map(withoutPayloads);
        return JSON.stringify({ ...payload, records: metaOnly }, null, 2);
      }
    }

    return {
      formatHistory,
      formatModelDiff,
      formatViewDiff,
      exportJson,
    };
  },
);
