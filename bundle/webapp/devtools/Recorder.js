// Roundtrip recorder of the developer tools.
//
// SELF-CONTAINED BY DESIGN: this module is the ONLY place that knows how
// roundtrip history is collected. It observes the framework from the
// outside - through the public callback arrays (Lib.registerCallback) and
// the browser's Resource Timing API - and never asks the framework to
// carry anything for it. Server.js, View1.controller.js, Context.js and
// Lib.js contain no recorder code and no recorder-shaped hooks; the whole
// feature can be deleted by removing this file and its tab entries in
// devtools/Tabs.js - devtools/DevTools.js is what
// installs it, and that is the framework's only entry point here.
//
// Two tiers, because they cost very different amounts:
//
//  TIER 1 - metadata, always on. One small record per roundtrip: timing,
//    byte sizes, event name, draft id, action counts. A record is a handful
//    of numbers and short strings, and MAX_RECORDS caps the ring - the
//    whole history stays in the tens of kilobytes, the same order of
//    magnitude the error log (Lib.MAX_ERRORS) already keeps.
//
//  TIER 2 - payloads, opt-in. The request body and the response object of
//    each roundtrip. These are the expensive part: a model with a few
//    thousand table rows is megabytes of parsed objects, so retaining 50 of
//    them is not something a production session may pay for silently. Off
//    unless the developer switches it on (sessionStorage, so it survives a
//    reload), and capped by a BYTE BUDGET rather than a record count - a
//    "last 20 roundtrips" limit is meaningless when one entry weighs 8 MB.
//
// Why payloads can be kept as plain REFERENCES (no structuredClone):
// actions/Slots.js hands the response's MODEL object straight to
// JSONModel.setData(), so the live model data IS response.MODEL and the
// binding mutates it in place. That only lasts until the NEXT
// roundtrip calls setData() with the new response's MODEL - from that
// moment the old object is unbound and frozen. A MODEL_PATCH response does
// not call it with a new object: it writes into the live one (Slots), so
// the last recorded MODEL also shows what the patches after it changed.
// Retention is the only cost; there is no copying.
//
// PER COMPONENT CONTEXT (core/Context.js): a roundtrip belongs to the
// component that made it, so the history is one per context and every
// function takes the context first. install(ctx) creates the record on
// `ctx.devtools.recorder` (see recorderOf for its fields) and registers
// the render hook on THAT context's callback array; uninstall(ctx) takes
// exactly that down and leaves a second context's recorder untouched. Two
// things stay page-wide on purpose: the Tier 2 opt-in flag (sessionStorage
// - a setting, not data) and the reload carry-over (one sessionStorage
// key, consumed by whichever context installs first after the reload).
sap.ui.define(["z2ui5/core/Lib", "z2ui5/devtools/Persist"], (Lib, Persist) => {
  "use strict";

  // Tier 1 ring size. 50 records of metadata are far below the error log's
  // footprint and cover a long debugging session.
  const MAX_RECORDS = 50;

  // Tier 2 ceiling, in bytes of measured payload (see recordBytes below).
  // Oldest payloads are dropped first; their metadata records survive, so
  // the history stays complete and only the deep content thins out.
  const PAYLOAD_BUDGET_BYTES = 2 * 1024 * 1024;

  // sessionStorage key of the Tier 2 opt-in. sessionStorage (not local)
  // so the switch survives a reload but not the tab - a developer cannot
  // leave payload recording on for a colleague by accident.
  const PAYLOAD_FLAG_KEY = "z2ui5.devtools.recordPayloads";

  // sessionStorage key of the metadata carried across a page reload, and
  // how many records travel. When an app dies and the user reloads, the
  // evidence is exactly what a fresh page throws away - so the METADATA
  // (never the payloads, which is what makes this affordable) is written
  // on pagehide and read back on install, flagged as a previous load.
  const RELOAD_KEY = "z2ui5.devtools.history";
  const RELOAD_MAX_RECORDS = 30;

  // A network observation is paired with the render that followed it only
  // if the render came after the response ended. Roundtrips whose entry is
  // older than this (and never got a render) are flushed as "no render" -
  // an error response, an abort, or a superseded parallel request.
  const UNPAIRED_FLUSH_MS = 5000;

  // Backend messages are kept as TIER 1 metadata, not as payloads: the
  // text of a toast or message box is a short string, and "what did the
  // app tell the user three roundtrips ago" is exactly the kind of
  // question the history exists for. Capped so a pathological message
  // cannot grow a record without bound.
  const MAX_MESSAGE_CHARS = 500;

  // Start marks of the requests a render was paired with, page-wide: the
  // browser's Resource Timing names no component. A second component on the
  // same endpoint observes the requests of the first, and a recorder
  // installed after a re-launch in the launchpad gets the ones of the app
  // before replayed (`buffered`) - each of them read as a roundtrip that
  // "never rendered", and pushed real records out of the ring.
  const renderedStarts = new Set();

  // The per-context record, `ctx.devtools.recorder` - null until
  // install(ctx) created it, null again after uninstall(ctx):
  //   records           the history, oldest first (see the entry shape
  //                     below)
  //   nextSeq           running number handed to the next record. Not
  //                     records.length: the ring drops old entries, and
  //                     the numbers must stay stable across evictions
  //   unpaired          network observations not yet paired with a
  //                     render, oldest first. Filled by the
  //                     PerformanceObserver and the synchronous sweep,
  //                     drained by onAfterRendering. Each:
  //                     { start, end, bytes }
  //   lastEntryStart    high-water mark of consumed Resource Timing
  //                     entries. The observer and the sweep both feed
  //                     `unpaired`, so the same entry must not be taken
  //                     twice; entries arrive in chronological order from
  //                     both sources, which makes a single startTime
  //                     watermark enough
  //   payloadBytes      sum of reqBytes + respBytes over the records
  //                     that still hold payloads. The measured sizes
  //                     double as the budget accounting - no separate
  //                     estimation pass is needed
  //   observer          the PerformanceObserver, null where unavailable
  //   afterRenderingHook  the onAfterRendering callback registered on
  //                     the context's state
  //   onPageHide        the window pagehide listener (persist)
  function recorderOf(ctx) {
    return ctx?.devtools?.recorder || null;
  }

  function createRecorder() {
    return {
      records: [],
      nextSeq: 1,
      unpaired: [],
      lastEntryStart: -1,
      payloadBytes: 0,
      observer: null,
      afterRenderingHook: null,
      onPageHide: null,
    };
  }

  // Each entry of `records`:
  //   seq          running number, 1-based
  //   ts           wall-clock ISO timestamp of the render
  //   event        the EVENT name the request carried ("" for app start)
  //   idSent       draft id sent with the request
  //   idReceived   draft id the response returned
  //   app          app class name the response named
  //   reqBytes     serialized request size, null when not measured
  //   respBytes    decoded response size, null when Resource Timing is absent
  //   backendMs    request start -> response end (network + ABAP)
  //   renderMs     response end -> rendered, null when unpaired
  //   totalMs      request start -> rendered
  //   viewCount    slots the response changed (the entries of its VIEWS)
  //   actionCount  follow-up actions it queued (the entries of its ACTIONS)
  //   rendered     false for a roundtrip that never reached the render phase
  //   request / response   Tier 2 payload references, null when not kept
  //   respPayloadBytes  the kept response measured here, for the budget
  //                only, when respBytes is unknown (measureResponse);
  //                never persisted or exported

  // Absolute form of the backend endpoint, so it can be compared against
  // the absolute names Resource Timing reports. Recomputed per call: the
  // url is set by the shell controller and may not exist yet at install
  // time. Returns "" when unknown or unparsable.
  function backendUrl(ctx) {
    const url = ctx?.state?.url;
    if (!url) return "";
    try {
      return new URL(url, window.location.href).href;
    } catch {
      return "";
    }
  }

  // A performance-timeline mark (what Resource Timing reports) as a
  // wall-clock ISO timestamp, so a record built from an observation can
  // carry the time of the request instead of the time it was written.
  function wallClockIso(mark) {
    const origin =
      typeof performance !== "undefined" ? performance.timeOrigin : undefined;
    if (typeof origin === "number" && typeof mark === "number") {
      return new Date(origin + mark).toISOString();
    }
    return new Date().toISOString();
  }

  function now() {
    return typeof performance !== "undefined" && performance.now
      ? performance.now()
      : 0;
  }

  // Accept one Resource Timing entry as a roundtrip observation. Entries
  // older than the watermark were already taken (the observer and the sweep
  // overlap on purpose - see lastEntryStart).
  function acceptEntry(rec, entry) {
    if (!entry || entry.startTime <= rec.lastEntryStart) return;
    rec.lastEntryStart = entry.startTime;
    rec.unpaired.push({
      start: entry.startTime,
      end: entry.responseEnd || entry.startTime,
      // decodedBodySize is the uncompressed payload - the number that
      // answers "is this response too big", which transferSize (compressed,
      // 0 from cache) does not. 0 means "not exposed", reported as null.
      bytes: entry.decodedBodySize || null,
    });
  }

  // Pull any Resource Timing entries for the backend endpoint that the
  // observer has not delivered yet. The observer's callback is queued as a
  // task and may well run AFTER the render it belongs to, so the render
  // path sweeps synchronously first and ordering stops mattering.
  //
  // The sweep alone would not be enough: once the browser's resource buffer
  // is full it silently drops NEW entries, which a long-running SPA reaches.
  // PerformanceObserver delivery is not bound by that buffer - but it is
  // asynchronous, so in that state the render ran before its own entry
  // arrived, found nothing to pair with and was recorded without timing,
  // and the entry, arriving after it, was flushed later as a roundtrip
  // that "never rendered" - a failure that did not happen. So the sweep
  // also takes what the observer holds but has not delivered yet
  // (takeRecords, synchronous): together they cover the ordering and the
  // overflow case on the render path itself.
  function sweepEntries(ctx, rec) {
    const url = backendUrl(ctx);
    if (!url) return;
    const fresh = [];
    try {
      for (const entry of rec.observer?.takeRecords?.() || []) {
        if (entry.name === url && entry.startTime > rec.lastEntryStart) {
          fresh.push(entry);
        }
      }
    } catch {
      // an observer that cannot hand over - the buffer below still can
    }
    sweepBuffer(url, rec, fresh);
    // both sources overlap on purpose: oldest first, and acceptEntry's
    // watermark takes an entry the other source also had only once
    fresh.sort((a, b) => a.startTime - b.startTime);
    for (const entry of fresh) acceptEntry(rec, entry);
  }

  // The resource buffer's entries for the endpoint newer than the
  // watermark, appended to `fresh`.
  function sweepBuffer(url, rec, fresh) {
    if (typeof performance === "undefined" || !performance.getEntriesByName) {
      return;
    }
    let entries;
    try {
      entries = performance.getEntriesByName(url, "resource");
    } catch {
      return;
    }
    // backwards, stopping at the watermark: getEntriesByName returns the
    // browser's WHOLE buffer for this url (chronological), and after N
    // roundtrips the loop was N accept calls per roundtrip for at most a
    // handful of new entries at the tail
    for (let i = entries.length - 1; i >= 0; i -= 1) {
      if (entries[i].startTime <= rec.lastEntryStart) break;
      fresh.push(entries[i]);
    }
  }

  // Take the network observation belonging to a render that happened at
  // `tRendered`: the newest one that finished before it. Everything older
  // than that never rendered - those are flushed as their own records so a
  // failed or superseded roundtrip stays visible in the history.
  function takeNetworkFor(rec, tRendered) {
    const unpaired = rec.unpaired;
    let index = -1;
    for (let i = unpaired.length - 1; i >= 0; i--) {
      if (
        unpaired[i].end <= tRendered &&
        !renderedStarts.has(unpaired[i].start)
      ) {
        index = i;
        break;
      }
    }
    if (index === -1) return null;
    const stale = unpaired.slice(0, index);
    const match = unpaired[index];
    rec.unpaired = unpaired.slice(index + 1);
    renderedStarts.add(match.start);
    for (const entry of stale) pushUnrendered(rec, entry);
    return match;
  }

  // Flush network observations that never got a render and are old enough
  // that none is coming. Called from the render path and when the history
  // is read, so a failing roundtrip shows up without needing a next one.
  function flushStaleUnpaired(rec) {
    if (!rec.unpaired.length) return;
    const cutoff = now() - UNPAIRED_FLUSH_MS;
    const stale = rec.unpaired.filter((entry) => entry.end < cutoff);
    if (!stale.length) return;
    rec.unpaired = rec.unpaired.filter((entry) => entry.end >= cutoff);
    for (const entry of stale) pushUnrendered(rec, entry);
  }

  // A roundtrip observed on the wire that never reached the render phase:
  // an error response, an aborted request, or a parallel request whose
  // result was discarded as stale. Worth a record of its own - these are
  // exactly the roundtrips a developer is looking for.
  function pushUnrendered(rec, entry) {
    // it did render - in another component (see renderedStarts)
    if (renderedStarts.has(entry.start)) return;
    pushRecord(rec, {
      // the time the REQUEST went out, not the time of this flush: the
      // flush runs on the next render or when the history is read, at
      // least UNPAIRED_FLUSH_MS later, so the failed roundtrip used to show
      // a timestamp seconds late and sat below roundtrips that happened
      // after it. Resource Timing marks are relative to the page's time
      // origin; without one (an old browser, a test double) the flush time
      // stays the best available
      ts: wallClockIso(entry.start),
      event: "",
      idSent: "",
      idReceived: "",
      app: "",
      reqBytes: null,
      respBytes: entry.bytes,
      backendMs: Math.round(entry.end - entry.start),
      renderMs: null,
      totalMs: null,
      viewCount: 0,
      actionCount: 0,
      messages: [],
      rendered: false,
      request: null,
      response: null,
    });
    // ... and in its place in time: the flush appends, but the roundtrip
    // happened before the records written since. seq stays the arrival
    // order - it is the stable number the diff views refer to
    rec.records.sort((a, b) => (a.ts < b.ts ? -1 : a.ts > b.ts ? 1 : 0));
  }

  // Pull the user-visible backend messages out of a response's app action
  // list. message_toast_display / message_box_display write the call
  // bare - ["MESSAGE_TOAST"|"MESSAGE_BOX", <method>, <text>, ...] - and a
  // follow_up_action( control_global ) writes the same call behind a
  // "CONTROL_GLOBAL" (see core/actions/ControlCall.js). Only the second
  // form used to be read, so the messages of the two client methods
  // every app uses never reached the Log tab or the history. The legacy
  // raw-string entries in ACTIONS carry no structured message and are
  // skipped.
  function extractMessages(response) {
    const custom = response?.S_FRONT?.ACTIONS;
    if (!Array.isArray(custom)) return [];
    const out = [];
    for (const item of custom) {
      if (!Array.isArray(item)) continue;
      const call = item[0] === "CONTROL_GLOBAL" ? item.slice(1) : item;
      const target = call[0];
      if (target !== "MESSAGE_TOAST" && target !== "MESSAGE_BOX") continue;
      let text = typeof call[2] === "string" ? call[2] : "";
      if (text.length > MAX_MESSAGE_CHARS) {
        text = `${text.slice(0, MAX_MESSAGE_CHARS)}...`;
      }
      out.push({ target, method: call[1] || "", text });
    }
    return out;
  }

  // Measured weight of a record's retained payloads. A response Resource
  // Timing could not size (respBytes null) counts with the size
  // measureResponse took of it instead; only what could not be measured at
  // all counts as 0 - the budget then errs towards keeping more, which is
  // the harmless direction for a diagnostic buffer.
  function recordBytes(record) {
    if (!record.request && !record.response) return 0;
    const resp = record.respBytes ?? record.respPayloadBytes;
    return (record.reqBytes || 0) + (resp || 0);
  }

  // Drop payloads from the oldest records until the retained set fits the
  // budget. The records themselves stay - the history keeps showing that
  // roundtrip 3 took 900 ms and sent 4 MB, only its content is gone.
  function enforcePayloadBudget(rec) {
    for (const record of rec.records) {
      if (rec.payloadBytes <= PAYLOAD_BUDGET_BYTES) return;
      if (!record.request && !record.response) continue;
      rec.payloadBytes -= recordBytes(record);
      record.request = null;
      record.response = null;
      record.payloadEvicted = true;
    }
  }

  function pushRecord(rec, record) {
    record.seq = rec.nextSeq++;
    rec.records.push(record);
    rec.payloadBytes += recordBytes(record);
    while (rec.records.length > MAX_RECORDS) {
      const dropped = rec.records.shift();
      rec.payloadBytes -= recordBytes(dropped);
    }
    enforcePayloadBudget(rec);
  }

  // True when the developer switched Tier 2 on (the guarded read is
  // devtools/Persist.js's - a diagnostic tool must never be the thing
  // that breaks the app).
  function isRecordingPayloads() {
    return Persist.readFlag(PAYLOAD_FLAG_KEY);
  }

  // The flag is page-wide (a setting); what is dropped on switching it
  // off is the history of the context whose dialog switched it.
  function setRecordingPayloads(ctx, enabled) {
    Persist.writeFlag(PAYLOAD_FLAG_KEY, enabled);
    if (!enabled) dropAllPayloads(recorderOf(ctx));
  }

  function dropAllPayloads(rec) {
    if (!rec) return;
    for (const record of rec.records) {
      record.request = null;
      record.response = null;
    }
    rec.payloadBytes = 0;
  }

  // Serialized size of the request body. Server.readHttp parks a lazy
  // measure of the body it sent on shared state (lastRequestBytes, a
  // function - Lib.lazyByteLength): the count is taken on the first call,
  // here in the render phase, so the request's own way out does not pay
  // for it, and the body is not serialized a second time. The stringify
  // below is only the fallback for a body that never went through
  // readHttp: the body is usually a small delta, but buildDeltaFromPaths
  // falls back to a WHOLE attribute for non-cell paths, and
  // re-serializing a multi-MB table once per roundtrip in the render
  // phase - with payload recording off - was the recorder's one
  // measurable standing cost.
  function measureRequest(ctx, oBody) {
    if (!oBody) return null;
    const known = ctx.state.lastRequestBytes;
    if (typeof known === "function") return known();
    if (typeof known === "number") return known;
    try {
      return Lib.byteLength(JSON.stringify({ value: oBody }));
    } catch {
      return null;
    }
  }

  // Size of a kept response that Resource Timing could not size: no entry
  // paired with the render, or a cross-origin backend without
  // Timing-Allow-Origin, which reports a decodedBodySize of 0 (read as
  // unknown). Without it such a response counted as 0 bytes against
  // PAYLOAD_BUDGET_BYTES and a history of large responses was never
  // evicted. Paid only with payload recording on, and only where the
  // browser had no number - the re-serialization is close to the
  // decoded body, which is all a budget needs.
  function measureResponse(response) {
    if (!response) return null;
    try {
      return Lib.byteLength(JSON.stringify(response));
    } catch {
      return null;
    }
  }

  // Completes one roundtrip: called once the response has been processed
  // and its view is rendered (the onAfterRendering callback array, which
  // View1._processAfterRendering runs at the end of every roundtrip -
  // including the app start and Back/Forward route restores, which never
  // pass through eB and therefore have no other observable entry point).
  function onAfterRendering(ctx) {
    try {
      const rec = recorderOf(ctx);
      if (!rec) return;
      const state = ctx.state;
      const tRendered = now();
      sweepEntries(ctx, rec);
      const net = takeNetworkFor(rec, tRendered);
      const response = state.responseData;
      const sFront = response?.S_FRONT;
      const keepPayloads = isRecordingPayloads();
      const reqBytes = measureRequest(ctx, state.oBody);
      const respBytes = net?.bytes ?? null;

      pushRecord(rec, {
        ts: new Date().toISOString(),
        event: state.oBody?.S_FRONT?.EVENT || "",
        idSent: state.oBody?.S_FRONT?.ID || "",
        idReceived: sFront?.ID || "",
        app: sFront?.APP || "",
        reqBytes: reqBytes,
        respBytes,
        respPayloadBytes:
          keepPayloads && respBytes === null ? measureResponse(response) : null,
        backendMs: net ? Math.round(net.end - net.start) : null,
        renderMs: net ? Math.round(tRendered - net.end) : null,
        totalMs: net ? Math.round(tRendered - net.start) : null,
        // the slots the response changed, and the actions it queued
        viewCount: Object.keys(sFront?.VIEWS || {}).length,
        actionCount: sFront?.ACTIONS?.length || 0,
        // Tier 1 on purpose - see MAX_MESSAGE_CHARS.
        messages: extractMessages(response),
        rendered: true,
        // Plain references, never clones - see the module header for why
        // that is safe and why it costs nothing but retention.
        request: keepPayloads ? state.oBody : null,
        response: keepPayloads ? response : null,
      });
      flushStaleUnpaired(rec);
    } catch (e) {
      // The recorder is a diagnostic aid; it may never take the app down.
      Lib.logError("DevTools Recorder: onAfterRendering failed", e);
    }
  }

  // A record without its payload references - what survives a reload and
  // what the export falls back to. Same key order as the record itself.
  function withoutPayloads(record) {
    const copy = { ...record };
    delete copy.request;
    delete copy.response;
    delete copy.respPayloadBytes;
    return copy;
  }

  // Write the metadata of the newest records away for the next page load.
  // Payload references are dropped on purpose: they are the expensive part
  // and would not survive serialization usefully anyway.
  function persist(rec) {
    const slim = rec.records.slice(-RELOAD_MAX_RECORDS).map((record) => ({
      ...withoutPayloads(record),
      previousLoad: true,
    }));
    Persist.saveList(RELOAD_KEY, slim);
  }

  // Adopt what the previous page load left behind, oldest first, so the
  // history reads as one timeline across the reload.
  function restore(rec) {
    const stored = Persist.takeList(RELOAD_KEY);
    if (!stored.length) return;
    rec.records = stored.slice(-RELOAD_MAX_RECORDS);
    // Continue the numbering after the restored ones so the two halves
    // of the timeline cannot collide.
    rec.nextSeq = (rec.records[rec.records.length - 1]?.seq || 0) + 1;
  }

  function install(ctx) {
    if (!ctx?.devtools || recorderOf(ctx)) return;
    const rec = createRecorder();
    ctx.devtools.recorder = rec;
    restore(rec);
    rec.afterRenderingHook = () => onAfterRendering(ctx);
    Lib.registerCallback(ctx, "onAfterRendering", rec.afterRenderingHook);

    // "pagehide", not "beforeunload" - same reasoning as Component.js: it
    // is the event that fires reliably, iOS Safari included. A browser
    // killed outright loses the history, which is the accepted limit here.
    // Not for a user the exit hides the error details from
    // (state.errorDetailsHidden): the history names every app class and
    // draft id of the session, and the tools that show it do not open
    // for that user (devtools/DevTools.js) - so it is not kept either.
    rec.onPageHide = () => {
      if (ctx.state?.errorDetailsHidden === true) return;
      // a roundtrip that never rendered becomes a record only later (see
      // sweepEntries) - and the one that failed right before the reload is
      // what the carry-over is for
      try {
        sweepEntries(ctx, rec);
        for (const entry of rec.unpaired.splice(0)) pushUnrendered(rec, entry);
      } catch (e) {
        Lib.logError("DevTools Recorder: flushing on pagehide failed", e);
      }
      persist(rec);
    };
    window.addEventListener("pagehide", rec.onPageHide);

    if (typeof PerformanceObserver === "undefined") return;
    try {
      rec.observer = new PerformanceObserver((list) => {
        const url = backendUrl(ctx);
        if (!url) return;
        for (const entry of list.getEntries()) {
          if (entry.name === url) acceptEntry(rec, entry);
        }
      });
      // buffered: entries recorded before this observer existed (the app
      // start roundtrip fires before Component.init finishes) are replayed.
      rec.observer.observe({ type: "resource", buffered: true });
    } catch {
      // No resource observation available - the history still records
      // every roundtrip, only without timing and response sizes.
      rec.observer = null;
    }
  }

  function uninstall(ctx) {
    const rec = recorderOf(ctx);
    if (!rec) return;
    ctx.devtools.recorder = null;
    Lib.unregisterCallback(ctx, "onAfterRendering", rec.afterRenderingHook);
    rec.afterRenderingHook = null;
    if (rec.onPageHide) {
      window.removeEventListener("pagehide", rec.onPageHide);
      rec.onPageHide = null;
    }
    if (rec.observer) {
      try {
        rec.observer.disconnect();
      } catch {
        // already gone
      }
      rec.observer = null;
    }
  }

  // The history of a context, oldest first - [] for a context whose
  // recorder is not installed.
  function getRecords(ctx) {
    const rec = recorderOf(ctx);
    if (!rec) return [];
    flushStaleUnpaired(rec);
    return rec.records;
  }

  // What the payloads still held weigh, in bytes - the budget's own
  // accounting (see payloadBytes on the record), 0 without a recorder.
  function payloadBytes(ctx) {
    return recorderOf(ctx)?.payloadBytes || 0;
  }

  // The XML a response displayed into `slotKey`, or "" when it rebuilt no
  // such slot: "MAIN": { "XML": "<View/>" } in its VIEWS section.
  function displayedXml(response, slotKey) {
    const xml = response?.S_FRONT?.VIEWS?.[slotKey]?.XML;
    return typeof xml === "string" ? xml : "";
  }

  return {
    install,
    uninstall,
    getRecords,
    isRecordingPayloads,
    setRecordingPayloads,
    // the two response readers devtools/Journey.js builds its steps
    // from - one reading of the wire, not two
    extractMessages,
    displayedXml,
    // what devtools/History.js renders the records with
    withoutPayloads,
    payloadBytes,
    MAX_RECORDS,
    PAYLOAD_BUDGET_BYTES,
    // exposed for the unit specs
    _internals: { MAX_RECORDS, PAYLOAD_BUDGET_BYTES, PAYLOAD_FLAG_KEY },
  };
});
