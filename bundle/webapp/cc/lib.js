// The helpers only the custom controls of this folder use - the companion
// wiring (hookCallback, claimOnce), the late event (fireWhenIdle), the file
// read queue of the two upload controls, the token update of the two
// multi-inputs and the invisible renderer of the marker controls. They live
// in the controls bundle (?z2ui5-bundle=cc, see tools/app2abap/trans2abap.js),
// not in core/Lib.js, so a page whose views name no control does not carry
// them. Shared helpers of the whole frontend stay in core/Lib.js (rule 8).
//
// The module name is lower-case on purpose: it is no control, and nothing
// outside cc/ may name it (the generation refuses a dependency on a module of
// the controls bundle from outside it). It is not part of the public contract
// of rule 7, which covers the controls.
sap.ui.define(["z2ui5/core/Lib", "z2ui5/core/Context"], (Lib, Context) => {
  "use strict";

  // A companion control (MultiInputExt, UploadSetExt, ...) resolves its
  // target after EVERY render - the onAfterRendering hook it registers in
  // init() fires once per roundtrip - but may attach its handlers only
  // once, or every roundtrip would add another listener. Returns true
  // exactly once: the first render at which `target` actually resolved.
  // The claim is recorded in the control's own `checkInit` property (set
  // without invalidating, these controls render nothing).
  function claimOnce(owner, target) {
    if (!target || owner.getProperty("checkInit")) return false;
    owner.setProperty("checkInit", true, true);
    return true;
  }

  // Read a File object as a data URL and hand the result to onLoaded.
  // The callback is skipped when `owner` was destroyed while the
  // FileReader was busy; read errors are logged under `errorContext` and
  // reported to `onFailed` (readFilesInTurn's way of stepping over a file
  // that cannot be read - see there).
  function readFileAsDataURL(file, owner, onLoaded, errorContext, onFailed) {
    const reader = new FileReader();
    reader.onload = () => {
      if (Lib.isDestroyed(owner)) return;
      onLoaded(reader.result);
    };
    reader.onerror = () => {
      Lib.logError(`${errorContext}: FileReader failed`, reader.error);
      if (onFailed && !Lib.isDestroyed(owner)) onFailed();
    };
    reader.readAsDataURL(file);
  }

  // Read a set of picked files ONE AT A TIME, the next only once the
  // roundtrip the previous one started has landed. Both file controls
  // (cc/FileUploader, cc/UploadSetExt) carry ONE file in their bindable
  // properties and fire ONE event per file, so a multi-select that read
  // every file at once overwrote the properties before the busy guard
  // (View1.eB) had let the second event through - three files picked, one
  // arrived. They had a copy of this queue each, and the copies drifted.
  //
  // `onFile(file, result)` is all a control keeps: it writes its properties
  // and fires its event, and the queue takes it from there. A FAILED read
  // steps to the next file instead of stalling the queue - a single
  // NotReadableError used to leave `_reading` true forever, and every file
  // picked afterwards was queued and never read until the view was rebuilt.
  // The chain also ends when `owner` is destroyed, so a torn-down control
  // stops reading.
  // A file finished reading while ANOTHER roundtrip is in flight (a click,
  // a timer tick, a websocket item) is held until it has landed: its event
  // fired then hit the busy guard and was dropped, and the next file
  // overwrote the properties - the file never reached the backend. Same
  // wait as cc/Websocket's drain, one macrotask past the after-rendering
  // hooks, which run BEFORE View1 clears the busy flag.
  function readFilesInTurn(owner, errorContext, onFile) {
    const queue = [];
    let reading = false;
    let cancelWait = null;
    let deliverId = null;

    const deliver = (file, result) => {
      if (Lib.isDestroyed(owner)) {
        reading = false;
        return;
      }
      if (Context.of(owner)?.state.isBusy) {
        cancelWait = Lib.afterRoundtrip(owner, () => {
          cancelWait = null;
          deliverId = setTimeout(() => {
            deliverId = null;
            deliver(file, result);
          }, 0);
        });
        return;
      }
      // A listener can throw after starting a roundtrip. Let its error
      // surface, but still wait for that roundtrip and resume the queue.
      try {
        onFile(file, result);
      } finally {
        step();
      }
    };

    const step = () => {
      cancelWait = Lib.afterRoundtrip(owner, () => {
        cancelWait = null;
        readNext();
      });
    };

    const readNext = () => {
      const file = queue.shift();
      if (!file || Lib.isDestroyed(owner)) {
        reading = false;
        return;
      }
      reading = true;
      readFileAsDataURL(
        file,
        owner,
        (result) => deliver(file, result),
        errorContext,
        // the reader failed on THIS file - the rest of the selection is
        // still readable, and nothing started a roundtrip to wait for
        readNext,
      );
    };

    return {
      add(files) {
        for (const file of files) queue.push(file);
        if (!reading) readNext();
      },
      // for the control's exit( ): drop what is left and stop waiting
      cancel() {
        queue.length = 0;
        reading = false;
        if (cancelWait) {
          cancelWait();
          cancelWait = null;
        }
        if (deliverId !== null) {
          clearTimeout(deliverId);
          deliverId = null;
        }
      },
    };
  }

  // Shared tokenUpdate handling for the multi-input extensions: map the
  // added/removed UI5 tokens to plain objects and store them in the
  // control's addedTokens/removedTokens properties. Both lists are read
  // whatever `type` says: the event carries both in every release from
  // 1.71 on (the one that does not apply empty), and picking one by `type`
  // dropped the other half of an update that carried both, and read the
  // wrong list for any type other than "removed".
  function applyTokenUpdate(control, oEvent) {
    const toPlain = (list) =>
      Array.from(list || []).map((item) => ({
        KEY: item.getKey(),
        TEXT: item.getText(),
      }));
    // suppressed invalidation: both callers render nothing
    // (Lib.EMPTY_RENDERER), and the binding write the backend reads
    // happens either way
    control.setProperty(
      "addedTokens",
      toPlain(oEvent.getParameter("addedTokens")),
      true,
    );
    control.setProperty(
      "removedTokens",
      toPlain(oEvent.getParameter("removedTokens")),
      true,
    );
  }

  // The files of a selection that are not over `maxMegabytes` - 0, a
  // negative or a missing limit lets every file through. `onTooBig` is
  // called with each file left out (the control fires its event there); a
  // file object without a size counts as small enough. Shared by the
  // FileUploader and the UploadSetExt, which read a file into the model as
  // a data URL and send it in the roundtrip body.
  function withinFileSize(files, maxMegabytes, onTooBig) {
    const list = Array.from(files || []);
    const limit = Number(maxMegabytes) * 1024 * 1024;
    if (!(limit > 0)) return list;
    return list.filter((file) => {
      if (!(Number(file?.size) > limit)) return true;
      Lib.logError(
        `file '${file?.name ?? ""}' is over the limit of ${maxMegabytes} MB - not read`,
      );
      try {
        onTooBig?.(file);
      } catch (e) {
        Lib.logError("withinFileSize: the size handler failed", e);
      }
      return false;
    });
  }

  // The same wait for a CONTROL's event: `fire` (the control's own
  // fireXxx call) runs right away when no roundtrip is in flight, else
  // one macrotask after that roundtrip landed - asked again then, so a
  // roundtrip that started meanwhile is waited for too. For an event a
  // control fires at an arbitrary time after an async API answered (a
  // native scan, an Excel selection, a captured photo): fired straight
  // into a roundtrip in flight, eB dropped it on its busy guard. The
  // macrotask is the one Websocket._scheduleDrain explains - the
  // roundtrip-end hooks run before View1 clears the busy flag. `owner`
  // destroyed meanwhile gets nothing. Returns a function that cancels
  // the wait (for a newer value that replaces this one, or the exit).
  function fireWhenIdle(owner, fire) {
    let cancel = () => {};
    const attempt = () => {
      cancel = () => {};
      if (Lib.isDestroyed(owner)) return;
      if (Context.of(owner)?.state.isBusy) {
        cancel = Lib.afterRoundtrip(owner, () => {
          const id = setTimeout(attempt, 0);
          cancel = () => clearTimeout(id);
        });
        return;
      }
      fire();
    };
    attempt();
    return () => cancel();
  }

  // Render the invisible <span> placeholder shared by every marker custom
  // control (Tree, Geolocation, Storage, Websocket, NativeBridgeScan,
  // ExcelBridge): the
  // real work happens in onAfterRendering (see the module header), so the
  // renderer only needs a cheap hidden DOM anchor. apiVersion-2 renderer.
  function renderInvisibleSpan(oRm, oControl) {
    oRm.openStart("span", oControl);
    oRm.style("display", "none");
    oRm.openEnd();
    oRm.close("span");
  }

  // The init/exit pair every companion control repeats: register the bound
  // hook method as a callback of the owner's context and hand back the
  // unregister.
  //   init() { this._unhook = CcLib.hookCallback(this, "onAfterRendering", "setControl"); }
  //   exit() { this._unhook(); }
  // Called from init( ), where a control created under the owner scope
  // already resolves its context (Context.of) - and one that does not yet
  // (created by hand, parent chain not attached) registers on its first
  // onBeforeRendering instead, when the chain exists. The unhook covers
  // both: it drops the pending delegate, or the registration.
  function hookCallback(owner, callbackName, method) {
    const bound = owner[method].bind(owner);
    let ctx = Context.of(owner);
    if (ctx) {
      Lib.registerCallback(ctx, callbackName, bound);
      return () => Lib.unregisterCallback(ctx, callbackName, bound);
    }
    let delegate = {
      onBeforeRendering: () => {
        ctx = Context.of(owner);
        if (!ctx) return;
        owner.removeEventDelegate(delegate);
        delegate = null;
        Lib.registerCallback(ctx, callbackName, bound);
      },
    };
    if (typeof owner.addEventDelegate === "function") {
      owner.addEventDelegate(delegate);
    }
    return () => {
      if (delegate) {
        owner.removeEventDelegate?.(delegate);
        delegate = null;
      }
      if (ctx) Lib.unregisterCallback(ctx, callbackName, bound);
    };
  }

  return {
    claimOnce,
    readFileAsDataURL,
    readFilesInTurn,
    applyTokenUpdate,
    withinFileSize,
    fireWhenIdle,
    renderInvisibleSpan,
    hookCallback,
  };
});
