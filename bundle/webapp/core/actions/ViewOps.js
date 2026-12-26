sap.ui.define(
  [
    "z2ui5/core/Lib",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/ScrollFocus",
    "z2ui5/core/actions/ControlCall",
  ],
  (Lib, ViewSlots, ScrollFocus, ControlCall) => {
    "use strict";

    // ------------------------------------------------------------------
    // Actions against the running VIEWS and their models: focus, scrolling,
    // element binding, model size limits, the OData model switch and backend
    // timers. Every handler reads the state of the calling controller's
    // context (oController.ctx, core/Context.js). ControlCall is here for
    // its boolean cast alone (START_TIMER's no-busy flag), borrowed the way
    // core/actions/BindingCall.js borrows it, so every action reads an ABAP
    // boolean the same way.
    // ------------------------------------------------------------------

    // Animation duration (ms) mapped to a "smooth" scroll request; 0 means an
    // instant jump. Shared by every scroll path in evScrollTo.
    const SMOOTH_SCROLL_MS = 300;

    // How long a START_TIMER tick waits while a click the previous tick
    // held back is about to go out (evStartTimer) - a short, rare window
    // between a response's follow-up actions and its queued events.
    const TICK_WAIT_MS = 50;

    function evSetSizeLimit(oController, args) {
      // Two call shapes:
      //   ["SET_SIZE_LIMIT", "<limit>", "<viewKey>"]   -> set the limit
      //   ["SET_SIZE_LIMIT", "<viewKey>"]              -> reset the limit
      const hasLimit = args[2] !== undefined && args[2] !== "";
      const viewKey = hasLimit ? args[2] : args[1];
      const limit = hasLimit ? Number(args[1]) : NaN;

      const isValidLimit = Number.isFinite(limit) && limit > 0;
      const limits = oController.ctx.state.viewSizeLimits;
      const next = isValidLimit ? limit : undefined;
      if (limits[viewKey] === next) return;

      // Keep every slot's preference for when the largest one is reset.
      // Refreshing a shared model while its maximum stays put needlessly
      // re-evaluates every binding in all three views.
      const before = Lib.effectiveSizeLimit(limits, viewKey);
      if (isValidLimit) limits[viewKey] = limit;
      else delete limits[viewKey];
      const effective = Lib.effectiveSizeLimit(limits, viewKey);
      if (before === effective) return;

      // MAIN and the two nested views share one root model via propagation, so
      // resolve the model through MAIN for those slots and apply the effective
      // (largest) limit across them; popup/popover keep their own model/limit.
      const modelKey = Lib.isRootModelSlot(viewKey) ? "MAIN" : viewKey;
      // the TRACKED framework model, not blindly the default one: in switch
      // mode the default slot holds the ODATA model and the app's bound
      // tables live in the JSON model under http> - setting the limit on
      // the wrong one made SET_SIZE_LIMIT a silent no-op there
      const view = ViewSlots.getView(oController.ctx, modelKey);
      const model = view
        ? (ViewSlots.trackedModel(view) ?? view.getModel())
        : undefined;
      if (model) {
        // 100 is the UI5 JSONModel default size limit.
        model.setSizeLimit(effective ?? 100);
        model.refresh(true);
      }
    }

    // Async because the client is loaded on first use (Lib.requireODataModel):
    // the promise is handed back through eF and awaited by the custom-action
    // runner, so an action queued behind this one in the same response still
    // finds the model in place.
    async function evSetODataModel(oController, args) {
      let oModel;
      // the view the action was sent for - the class loads on first use, and
      // a newer response may have put up another MAIN by then
      const oTarget = ViewSlots.getView(oController?.ctx, "MAIN");
      try {
        const ODataModel = await Lib.requireODataModel();
        // The component may have gone while the class loaded: its state is
        // rebuilt then (Context.destroy), and a client recorded in that
        // inventory has no teardown left to destroy it - with its $metadata
        // request, caches and queues. So none is built at all.
        if (!oController?.ctx?.alive) return;
        if (ViewSlots.getView(oController.ctx, "MAIN") !== oTarget) return;
        oModel = new ODataModel({
          serviceUrl: args[1],
          annotationURI: args[3] || "",
        });
        const oView = ViewSlots.getView(oController.ctx, "MAIN");
        if (oView) {
          const name = args[2] || undefined;
          // The client is created HERE, so the framework owes its destroy:
          // the app only names a service URL, it never hands us a model
          // object. Recorded in the one inventory of framework-created
          // OData clients (oController.ctx.state.odataClients), which is what the
          // next MAIN rebuild tears down - a NAMED client used to survive
          // the view it was set on, and the next re-issue then found
          // nothing to destroy and leaked a full client, $metadata request,
          // caches and queues included.
          const previous = oView.getModel(name);
          // Without a name the client takes the DEFAULT slot - where the
          // framework's tracked JSON model sits. Replaced there, it would
          // be gone: ViewSlots.trackedModel would find nothing, no delta
          // would go out, and the next push (updateModelIfRequired) would
          // put a fresh JSON model over this client. So it moves to the
          // named "http" model first, as a switch-mode MAIN display keeps
          // it (actions/Slots displayView) - trackedModel looks there too.
          if (!name && previous?._z2ui5Tracked) {
            oView.setModel(previous, "http");
          }
          oView.setModel(oModel, name);
          oController.ctx.state.odataClients.add(oModel);
          // ...and the one this replaces goes now, for the same reason -
          // but only when the framework created it too.
          if (
            previous !== oModel &&
            oController.ctx.state.odataClients.has(previous)
          ) {
            oController.ctx.state.odataClients.delete(previous);
            previous.destroy();
          }
        } else {
          // No view to attach to - release the model instead of leaking it.
          oModel.destroy();
        }
      } catch (e) {
        Lib.logError(`SET_ODATA_MODEL: failed for '${args[1]}'`, e);
        // setModel (or the model construction) threw after the model opened
        // its metadata request - release it so it does not leak, and drop it
        // from the inventory again so the next rebuild does not double-free.
        oController.ctx.state.odataClients.delete(oModel);
        oModel?.destroy?.();
      }
    }

    // BIND_ELEMENT: element-bind a whole view slot (popup / popover / main) to
    // a row of a registered table, so the fragment's relative bindings ({Name},
    // {ProductPicUrl}, ...) resolve against that row - the abap2UI5 equivalent of
    // oControl.bindElement(oCtx.getPath()). args = [_, slot, index, path]; the path
    // comes from client->_bind( table ) (braces already stripped server-side and
    // again here defensively), the slot from the follow_up_action view param.
    function evBindElement(oController, args) {
      const slot = args[1] || "MAIN";
      const view = ViewSlots.getView(oController.ctx, slot);
      if (!view) {
        Lib.logError(`BIND_ELEMENT: no view for slot '${slot}'`);
        return;
      }
      // the braces go, and so does the `$` of the `${ client->_bind( ) }`
      // spelling other actions take - the backend strips only the braces
      // and left `$/T_PRODUCTS`, which bound the view to nothing
      const path = String(args[3] ?? "")
        .replace(/[{}]/g, "")
        .replace(/^\$/, "");
      if (!path) {
        Lib.logError("BIND_ELEMENT: empty binding path");
        return;
      }
      // The row index must be one. An empty one - a handler that passed an
      // unset variable, a trailing argument the wire dropped - bound the
      // view to `<path>/` (the TABLE itself, so every relative binding of
      // the fragment resolved to nothing) and `abc` or `1.5` to a row that
      // cannot exist, silently both. The view keeps the binding it has.
      const index = String(args[2] ?? "");
      if (!/^\d+$/.test(index.trim())) {
        Lib.logError(
          `BIND_ELEMENT: '${args[2] ?? ""}' is no row index of '${path}' - the view is not rebound`,
        );
        return;
      }
      view.bindElement(`${path}/${index.trim()}`);
    }

    // The one timer slot every START_TIMER shares (see evStartTimer), and
    // what STOP_TIMER and the repeating timer's re-arm address.
    const TIMER_KEY = "START_TIMER";

    function evStartTimer(oController, args) {
      // Intentionally a single timer slot: args[0] is always the event
      // name "START_TIMER", so a new START_TIMER replaces the previous
      // one. At most one backend timer is pending at any time - this is
      // by design, not a bug.
      const timerKey = args[0];
      const callbackEvent = args[1];
      const delay = Number(args[2]) || 0;
      // args[3], optional: the tick's check_no_busy - an ABAP boolean, `X`
      // for abap_true (abap_false is a trailing empty argument, which never
      // reaches the wire), read with the cast every whitelisted call reads
      // one with. Without it a tick raises the global busy indicator like
      // any roundtrip, after UI5's default 1 s delay, so a poll whose
      // backend call takes longer flashes the full-screen overlay over a
      // screen nobody is waiting on. The flag goes where eB reads a
      // check_no_busy wire's: the options object behind the event name.
      // It suppresses the overlay and nothing else - the tick is still THE
      // roundtrip in flight. Every tick also carries `timer`: a click that
      // lands while it runs is held back and sent once its response is
      // applied, instead of dropped (View1.eB, state.oTickQueuedEvent), and
      // the backend may answer an unchanged tick with the draft it
      // continued (S_FRONT.TIMER).
      const noBusy = ControlCall.castArg("bool", args[3]);
      // args[4], optional: REPEAT - the same ABAP boolean. A repeating
      // timer is remembered on the state (timerRepeat) and armed again
      // with the same event, delay and no-busy flag once a response has
      // been applied (resumeRepeatTimer, called by View1 at the end of
      // _processAfterRendering) - the tick's own response and the
      // response of a user event alike, so a click in between no longer
      // ends the poll. Every START_TIMER decides it anew: a plain one
      // replaces a repeating one, which is how an app that never asks for
      // a repeat keeps exactly the one-shot timer it always had.
      const repeat = ControlCall.castArg("bool", args[4]);
      oController.ctx.state.timerRepeat = repeat
        ? {
            controller: oController,
            timerKey,
            event: callbackEvent,
            delay,
            noBusy,
          }
        : null;
      armTimer(oController, timerKey, callbackEvent, delay, noBusy);
    }

    // Put one tick into the slot. Shared by START_TIMER and the repeating
    // timer's re-arm, so both wait, defer and dispatch alike.
    function armTimer(oController, timerKey, callbackEvent, delay, noBusy) {
      const timers = oController.ctx.state.timers;
      // the app the tick belongs to - the one answering as it is armed. It
      // runs on the MAIN controller, and MAIN is the caller's while a popup
      // app answers: eB asks the app of the slot unless the event names
      // its own (ViewSlots.foreignApp), and without it the popup app's
      // poll would be taken for the caller's and not sent
      const app = oController.ctx.state.oResponse?.APP;
      const flags = app
        ? { noBusy, timer: true, app }
        : { noBusy, timer: true };
      Lib.cancelTimer(timers[timerKey]);
      const fire = () => {
        delete timers[timerKey];
        // nothing cancels a pending timer on app teardown - an FLP close or
        // re-launch leaves it armed, so it must not fire the old app's event
        // into the new session
        if (!Lib.isControllerAlive(oController)) return;
        // A roundtrip in flight (a Back/Forward restore, a hash-listener
        // event, a popup's own event): the tick waits for it. It used to
        // dispatch right away as a background event, and Server.readHttp
        // treats every new request as superseding - it ABORTED the fetch in
        // flight, whose response was then dropped as stale: the user's
        // action was lost without any feedback. Waiting in the same single
        // slot keeps the poll chain alive (the reason the tick must not
        // simply be swallowed by the busy guard) without taking the request
        // down with it. Event-driven, not a retry timer: a 50 ms poll used to
        // wake the main thread twenty times a second for the whole roundtrip
        // (a 3 s backend call cost ~60 wakeups); afterRoundtrip fires once,
        // when the response has rendered, and the tick then fires on the
        // next macrotask like the Websocket queue drains (cc/Websocket).
        // The slot holds the cancel function meanwhile, which is why every
        // cancel goes through Lib.cancelTimer.
        if (oController.ctx.state.isBusy) {
          const cancel = Lib.afterRoundtrip(oController, () => {
            timers[timerKey] = setTimeout(fire, 0);
          });
          if (!(timerKey in timers)) timers[timerKey] = cancel;
          return;
        }
        // A click the last tick held back goes before the next tick: it is
        // sent at the very end of that tick's response (View1.
        // _dispatchQueuedEvent), behind the follow-up actions that may have
        // armed this timer again. The tick waits the few moments in
        // between - its dispatch would push the click behind one more
        // poll - and then meets the click's roundtrip above. A click
        // dropped there (its view gone) clears the slot, and the tick goes.
        if (oController.ctx.state.oTickQueuedEvent) {
          timers[timerKey] = setTimeout(fire, TICK_WAIT_MS);
          return;
        }
        // dispatch: between the check above and the dispatch nothing can
        // start a roundtrip, and a tick that lands during one waits on
        // afterRoundtrip instead of being dropped. The tick's no-busy
        // argument rides as the wire's own flag (View1.eB, slot [1]), next
        // to the tick's own mark
        oController.eB([callbackEvent, flags]);
      };
      timers[timerKey] = setTimeout(fire, delay);
    }

    // ["STOP_TIMER"] - end the timer: the pending tick is cancelled and a
    // repeating timer is not armed again. Nothing to stop is no error - an
    // app may say it on every roundtrip that leaves its polling screen.
    function evStopTimer(oController) {
      const state = oController.ctx.state;
      state.timerRepeat = null;
      Lib.cancelTimer(state.timers[TIMER_KEY]);
      delete state.timers[TIMER_KEY];
    }

    // Arm the repeating timer again (state.timerRepeat, see evStartTimer)
    // once a response has been applied - View1._processAfterRendering calls
    // it last, after the follow-up actions and after the queued events
    // went out. Nothing is armed while a roundtrip is in flight again (a
    // click held back by the tick, a check_queue_last event, a parked hash
    // change were just dispatched): that roundtrip's own response arms it,
    // so no tick runs while a user event waits or is in flight. Nothing
    // either when the slot holds a tick already - the response armed one
    // itself (a START_TIMER among its follow-up actions) or a tick is
    // waiting for the roundtrip (afterRoundtrip in armTimer). The tick
    // goes through the controller that armed it, or the MAIN view's when
    // that one is gone (a popup closed, the MAIN view rebuilt); with no
    // live controller at all the timer ends. What ends it otherwise -
    // STOP_TIMER, a START_TIMER without the repeat flag, an app switch, a
    // Back/Forward restore, the error overlay, the component's exit - sets
    // the field to null (View1, core/Server, Context.destroy).
    function resumeRepeatTimer(ctx) {
      const state = ctx?.state;
      const repeat = state?.timerRepeat;
      if (!repeat) return;
      if (state.isBusy || repeat.timerKey in state.timers) return;
      if (!Lib.isControllerAlive(repeat.controller)) {
        const main = ViewSlots.getController(ctx, "MAIN");
        if (!Lib.isControllerAlive(main)) {
          state.timerRepeat = null;
          return;
        }
        repeat.controller = main;
      }
      armTimer(
        repeat.controller,
        repeat.timerKey,
        repeat.event,
        repeat.delay,
        repeat.noBusy,
      );
    }

    // The three handlers below resolve their target with ViewSlots.resolveById
    // (not byId "MAIN"): it searches every open slot first, so controls in a
    // popup/popover/nested view are found, and falls back to the global
    // registry, so a fully-qualified id resolves too - ids that come from a
    // UI5 Message (getControlIds()) or any event carry the view prefix.
    //
    // An id that resolves to nothing is REPORTED, like every sibling handler
    // in this module reports its own miss (BIND_ELEMENT). The three
    // used to return silently, which is the one failure an app cannot see
    // from the outside: a focus that does not move and a view that does not
    // scroll look exactly like a control that ignored the call.
    function resolveTarget(oController, action, id) {
      const oElement = ViewSlots.resolveById(oController?.ctx, id);
      if (!oElement) Lib.logError(`${action}: no control '${id}'`);
      return oElement;
    }

    function evSetFocus(oController, args) {
      const oElement = resolveTarget(oController, "SET_FOCUS", args[1]);
      if (!oElement) return;

      const applyFocus = () => {
        try {
          const info = oElement.getFocusInfo();
          // a selection that names no position (empty, or no number at
          // all) leaves the control's own - a NaN went to applyFocusInfo
          const start = Lib.toCaretIndex(args[2]);
          const end = Lib.toCaretIndex(args[3]);
          if (start !== null) info.selectionStart = start;
          if (end !== null) info.selectionEnd = end;
          oElement.applyFocusInfo(info);
          // Only a sap.m.InputBase reads selectionStart/-End out of the
          // focus info. A text field that is none does not: sap.m.SearchField
          // restores the `cursorPos` its own getFocusInfo( ) just read - 0 on
          // a field the view rebuilt - so the caret jumped to the front after
          // every search, whatever the app asked for. Place it on the field
          // itself, and only where the control left it somewhere else. An input type
          // without a text selection (number, date) reports no caret and is
          // left alone - setSelectionRange throws on it
          const from = start ?? end;
          const to = end ?? start;
          const field = oElement.getFocusDomRef?.();
          const caret = from === null ? null : Lib.readCaret(field);
          if (
            caret &&
            document.activeElement === field &&
            (caret.start !== from || caret.end !== to)
          ) {
            field.setSelectionRange(from, to);
          }
        } catch (e) {
          Lib.logError(`SET_FOCUS: failed for '${args[1]}'`, e);
        }
      };

      // The control may still be missing from the DOM when SET_FOCUS runs
      // together with a fresh view build. Apply now if it is rendered,
      // otherwise once it is. Keyed: one pending focus per control, so a
      // SET_FOCUS in every response of a poll-driven app does not stack a
      // delegate per tick on a control that never re-renders (Lib.onNextRendering)
      Lib.whenRendered(
        oElement,
        oController,
        () => {
          // whenRendered's own owner guard is isDestroyed( ), which cannot
          // answer for a CONTROLLER (no ManagedObject - see Lib.isControllerAlive):
          // a focus deferred to the control's next rendering must not move it
          // once the app that asked for it is gone, the way the retry below
          // and the anchor wait in ControlCall already ask
          if (!Lib.isControllerAlive(oController)) return;
          // An embedded app moves the focus only while the user works in it
          // (ScrollFocus.mayMoveFocus) - asked HERE, when the focus would
          // move, not when the action arrived: the control may render a
          // while later, and the user may have gone to the host by then
          if (!ScrollFocus.mayMoveFocus(oController.ctx)) return;
          applyFocus();
          if (oElement.getDomRef()?.contains(document.activeElement)) return;
          // The focus did not stick. A view_model_update in the same response
          // may have changed the control - e.g. re-enabled a locked input via
          // its `enabled` binding: the control already reports the new state,
          // but the DOM still carries the OLD rendering until UI5's async
          // re-render, and the browser silently ignores focus() on a disabled
          // element. Re-apply once after the pending re-render has replaced
          // the DOM.
          const prevActive = document.activeElement;
          // "Same place" by node OR by element id: when the re-render also
          // rebuilt the element that held the focus (the pressed button in the
          // same form), the focus sits on a NEW node of the SAME control
          // afterwards - that still counts as "the user did not move it".
          const samePlace = (el) =>
            el == null ||
            el === document.body ||
            el === prevActive ||
            Boolean(el.id && prevActive && el.id === prevActive.id);
          // one pending retry per control, like the outer wait (same reason)
          Lib.onNextRendering(
            oElement,
            () => {
              // Defer past the rendering task: when the re-render replaced the
              // focused element, UI5's FocusHandler restores its focus AFTER
              // all onAfterRendering delegates ran - focusing here would be
              // overridden right away.
              setTimeout(() => {
                if (!Lib.isControllerAlive(oController)) return;
                // Only when the focus was not actively moved elsewhere in
                // between - a re-render at some arbitrary later point must
                // never steal the user's focus.
                if (!samePlace(document.activeElement)) return;
                if (!ScrollFocus.mayMoveFocus(oController.ctx)) return;
                applyFocus();
              }, 0);
            },
            "focusRetry",
          );
        },
        "focus",
      );
    }

    // Scroll once the control is in the DOM - at once for a rendered one. A
    // response that makes a control visible through its model AND scrolls to
    // it met no DOM yet: UI5 renders the change in a later task, and the
    // scroll was lost without a word, where SET_FOCUS on the same control
    // waits. The wait ends with the response that asked: a control that
    // renders after a newer one (a tab opened minutes later) must not move
    // the page under the user.
    function whenScrollable(oController, oElement, fn) {
      const oResponse = oController?.ctx?.state?.oResponse;
      Lib.whenRendered(
        oElement,
        oController,
        () => {
          if (oController?.ctx?.state?.oResponse === oResponse) fn();
        },
        "scroll",
      );
    }

    // SCROLL_TO on a rendered control
    function scrollControl(oElement, x, y, behavior) {
      const smooth = behavior === "smooth";
      let handled = false;
      try {
        const delegate = oElement.getScrollDelegate?.();
        if (delegate?.scrollTo) {
          // ScrollEnablement / iScroll delegate: scrollTo(x, y, time)
          delegate.scrollTo(x, y, smooth ? SMOOTH_SCROLL_MS : 0);
          handled = true;
        }
      } catch {
        // fall through
      }

      if (!handled) {
        const dom =
          document.getElementById(`${oElement.getId()}-inner`) ||
          oElement.getDomRef();
        if (dom?.scrollTo) {
          dom.scrollTo({ top: y, left: x, behavior });
        } else if (dom) {
          dom.scrollTop = y;
          dom.scrollLeft = x;
        } else if (oElement.scrollTo) {
          // sap.m.Page.scrollTo(y, time) - vertical only
          oElement.scrollTo(y, smooth ? SMOOTH_SCROLL_MS : 0);
        }
      }
    }

    function evScrollTo(oController, args) {
      // args[1] = control id
      // args[2] = scrollTop  (Y, vertical, px)
      // args[3] = scrollLeft (X, horizontal, px) - optional, default 0
      // args[4] = behavior - "auto" (default) | "smooth" | "instant"
      // Strategy: prefer the control's scroll delegate (sap.m.Page,
      // ScrollContainer etc. expose ScrollEnablement). The delegate knows
      // the real scroll container, which often is NOT the control's root
      // DOM element - so native Element.scrollTo on getDomRef() silently
      // does nothing on a Page. ScrollEnablement.scrollTo(x, y, time)
      // animates when time > 0, so "smooth" maps to a 300ms animation.
      // Native Element.scrollTo is only used as a fallback for controls
      // without a delegate.
      try {
        const oElement = resolveTarget(oController, "SCROLL_TO", args[1]);
        if (!oElement) return;
        const y = Number(args[2]) || 0;
        const x = Number(args[3]) || 0;
        const behavior = args[4] || "auto";
        whenScrollable(oController, oElement, () =>
          scrollControl(oElement, x, y, behavior),
        );
      } catch (e) {
        Lib.logError(`SCROLL_TO: failed for '${args[1]}'`, e);
      }
    }

    function evScrollIntoView(oController, args) {
      // args[1] = control id
      // args[2] = behavior - "smooth" (default) | "auto" | "instant"
      // args[3] = block    - "start"  (default) | "center" | "end" | "nearest"
      // args[4] = inline   - "nearest" (default)| "start"  | "center" | "end"
      // Modern declarative scroll: bring a control into the viewport,
      // regardless of where the surrounding scroll container currently is.
      try {
        const oElement = resolveTarget(
          oController,
          "SCROLL_INTO_VIEW",
          args[1],
        );
        if (!oElement) return;
        whenScrollable(oController, oElement, () => {
          oElement.getDomRef()?.scrollIntoView?.({
            behavior: args[2] || "smooth",
            block: args[3] || "start",
            inline: args[4] || "nearest",
          });
        });
      } catch (e) {
        Lib.logError(`SCROLL_INTO_VIEW: failed for '${args[1]}'`, e);
      }
    }

    // The events this module owns in the eF dispatch (see
    // core/FrontendAction.js, which merges the domain modules' handler maps).
    const handlers = {
      SET_SIZE_LIMIT: evSetSizeLimit,
      SET_ODATA_MODEL: evSetODataModel,
      BIND_ELEMENT: evBindElement,
      START_TIMER: evStartTimer,
      STOP_TIMER: evStopTimer,
      SET_FOCUS: evSetFocus,
      SCROLL_TO: evScrollTo,
      SCROLL_INTO_VIEW: evScrollIntoView,
    };

    return { handlers, resumeRepeatTimer };
  },
);
