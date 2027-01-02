// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, bindContext } = require("./loadLibModule");

// Tests core/Router.js - the hash router (UI5 Router style). Three areas:
//
//  1. splitHash: the FLP shell hash vs. the app hash. Inside the
//     launchpad the browser hash is "#<SemanticObject>-<action>&/<app hash>";
//     the shell owns the part before "&/" and only what follows belongs to the
//     running app. Every read and every URL the router builds has to respect
//     that, or the launchpad loses the tile the user is on.
//  2. parse / patternFor: the route "app/{class}/{state}" - KEEP routes carry
//     the app state as a draft id, FRESH routes carry the class only.
//  3. onHashChanged (read side) and sync (write side): which history entry a
//     roundtrip touches, and when a hash change triggers a restore.

const CALLER = "Z2UI5_CL_CALLER";
const CALLEE = "Z2UI5_CL_CALLEE";
const FLP_SHELL = "Z2UI5App-display";

function loadRouter({ state: stateOverrides = {}, hash = "", href } = {}) {
  // records every hash write plus the echo guard (currentDraftId) in place at
  // that moment - onHashChanged compares against it
  const writes = [];
  // the listeners init attached, and how often it initialized the engine
  const listeners = [];
  let inits = 0;
  let current = hash;
  const hashChanger = {
    getHash: () => current,
    setHash: (h) => {
      writes.push({ op: "set", hash: h, guard: state.currentDraftId });
      current = h;
    },
    replaceHash: (h) => {
      writes.push({ op: "replace", hash: h, guard: state.currentDraftId });
      current = h;
    },
    attachEvent: (name, fn) => listeners.push({ name, fn }),
    detachEvent: () => {},
    init: () => {
      inits += 1;
    },
  };
  // the router works on the component's context (core/Context.js); the
  // module functions below are bound to this one, so the specs read as
  // before
  const ctx = specContext({
    navRouting: true,
    navMode: "KEEP",
    currentApp: CALLER,
    currentDraftId: "D1",
    navFromHash: false,
    hashPushCount: 0,
    ...stateOverrides,
  });
  const state = ctx.state;
  const pushes = [];
  const replaces = [];
  const backs = [];
  const errors = [];
  const location = {
    href: href || "https://host/sap/z2ui5",
    hash: href && href.includes("#") ? `#${href.split("#")[1]}` : "",
    pathname: "/sap/z2ui5",
    search: "",
  };
  const { module } = loadModule("core/Router.js", {
    deps: {
      "sap/ui/core/routing/HashChanger": { getInstance: () => hashChanger },
      "z2ui5/core/Lib": {
        logError: (msg, e) => errors.push({ msg, e }),
        isControllerAlive: (o) => !!(o && !o.destroyed),
      },
      // the real slot registry: the hash listener asks it who owns MAIN
      // (ViewSlots.foreignApp), off the context's own records
      "z2ui5/core/ViewSlots": loadModule("core/ViewSlots.js").module,
    },
    sandbox: {
      window: {
        location,
        history: { back: () => backs.push(1) },
      },
      history: {
        pushState: (a, b, url) => pushes.push(url),
        replaceState: (a, b, url) => replaces.push(url),
      },
    },
  });
  const Router = bindContext(module, ctx, [
    "init",
    "exit",
    "sync",
    "navBack",
    "onHashChanged",
    "dispatchPendingAppHash",
  ]);
  return {
    Router,
    ctx,
    state,
    writes,
    pushes,
    replaces,
    backs,
    errors,
    listeners,
    location,
    inits: () => inits,
    setHash: (h) => {
      current = h;
    },
  };
}

// ---------------------------------------------------------------------------
// 1. FLP shell hash vs. app hash
// ---------------------------------------------------------------------------

test("splitHash separates the FLP shell hash from the app hash", () => {
  const { Router } = loadRouter();
  expect(Router.splitHash(`#${FLP_SHELL}&/app/${CALLER}/D1`)).toEqual({
    shell: FLP_SHELL,
    app: `/app/${CALLER}/D1`,
  });
  // shell hash with its own parameters
  expect(Router.splitHash(`#${FLP_SHELL}?a=b&c=d&/app/${CALLER}`)).toEqual({
    shell: `${FLP_SHELL}?a=b&c=d`,
    app: `/app/${CALLER}`,
  });
  // standalone - no shell hash at all, with and without the leading "#"
  expect(Router.splitHash(`#/app/${CALLER}/D1`)).toEqual({
    shell: "",
    app: `/app/${CALLER}/D1`,
  });
  expect(Router.splitHash(`/app/${CALLER}/D1`)).toEqual({
    shell: "",
    app: `/app/${CALLER}/D1`,
  });
  expect(Router.splitHash("")).toEqual({ shell: "", app: "" });
  // a bare FLP shell hash carries no app hash
  expect(Router.splitHash(`#${FLP_SHELL}`)).toEqual({
    shell: "",
    app: FLP_SHELL,
  });
});

test("an app hash containing '&/' is never split", () => {
  // the split must key off the leading "/" of an app hash, not off the first
  // "&/" - an app-owned query parameter may legitimately contain one
  const { Router } = loadRouter();
  expect(Router.splitHash(`#/app/${CALLER}/D1?next=&/x`)).toEqual({
    shell: "",
    app: `/app/${CALLER}/D1?next=&/x`,
  });
});

test("routes are parsed the same with or without a shell hash", () => {
  const { Router } = loadRouter();
  for (const prefix of ["#", `#${FLP_SHELL}&`, ""]) {
    expect(Router.parse(`${prefix}/app/${CALLER}/D1`)).toEqual({
      app: CALLER,
      draft: "D1",
    });
  }
  expect(Router.parse(`#${FLP_SHELL}&/app/${CALLER}`)).toEqual({
    app: CALLER,
    draft: "",
  });
});

test("patternFor / parse round-trip", () => {
  const { Router } = loadRouter();
  expect(Router.patternFor("Z2UI5_CL_X", "DRAFT9")).toBe(
    "/app/Z2UI5_CL_X/DRAFT9",
  );
  expect(Router.patternFor("Z2UI5_CL_X")).toBe("/app/Z2UI5_CL_X"); // no draft
  // parse( ) is the one reader of a route: the appOf / draftOf accessors
  // next to it had no caller left outside this spec
  expect(Router.parse("/app/Z2UI5_CL_X/DRAFT9")).toEqual({
    app: "Z2UI5_CL_X",
    draft: "DRAFT9",
  });
  expect(Router.parse("#/app/Z2UI5_CL_X/DRAFT9").draft).toBe("DRAFT9");
  expect(Router.parse("/app/Z2UI5_CL_X").draft).toBe(""); // class only
});

test("a namespaced class round-trips through the route", () => {
  const { Router } = loadRouter();
  // the class carries the route separator in its own name, so its token is
  // three segments long - reading only the first answered no route at all
  expect(Router.patternFor("/NS/CL_X", "D1")).toBe("/app//NS/CL_X/D1");
  expect(Router.parse("/app//NS/CL_X/D1")).toEqual({
    app: "/NS/CL_X",
    draft: "D1",
  });
  expect(Router.parse("#/app//NS/CL_X")).toEqual({
    app: "/NS/CL_X",
    draft: "",
  });
  expect(Router.parse(`#${FLP_SHELL}&/app//NS/CL_X/D1`).draft).toBe("D1");
  // a lone leading slash names no class
  expect(Router.parse("/app//NS")).toBe(null);
  expect(Router.parse("/app//")).toBe(null);
});

// What the frontend sends as S_FRONT.ROUTE with a request that starts an
// app. The cases are the ones the backend's own parsers were tested with
// until protocol 3 (z2ui5_cl_ui5_handler: test_route_standalone,
// test_route_launchpad, test_route_no_route, test_app_state_hash) - there
// is one reader of the hash now, and it is this one.
test.describe("startRoute - what a hash asks an app start to restore", () => {
  const { Router } = loadRouter();

  test("a route names its class, and its draft when it carries one", () => {
    expect(Router.startRoute("#/app/ZCL_X")).toEqual({ APP: "ZCL_X" });
    expect(Router.startRoute("#/app/ZCL_X/ABC123")).toEqual({
      APP: "ZCL_X",
      DRAFT: "ABC123",
    });
    // further parameters of the app hash are not part of the draft
    expect(Router.startRoute("#/app/ZCL_X/ABC123&my-state=1")).toEqual({
      APP: "ZCL_X",
      DRAFT: "ABC123",
    });
  });

  test("inside the launchpad only the app part is read", () => {
    expect(Router.startRoute("#Z2UI5-display&/app/ZCL_X/ABC123")).toEqual({
      APP: "ZCL_X",
      DRAFT: "ABC123",
    });
    // the two spellings of the separator the launchpad produces
    expect(Router.startRoute("#Z2UI5-display&//app/ZCL_X")).toEqual({
      APP: "ZCL_X",
    });
  });

  test("the stacked leading slashes of older URLs are read too", () => {
    expect(Router.startRoute("#//app/ZCL_X/ABC123")).toEqual({
      APP: "ZCL_X",
      DRAFT: "ABC123",
    });
    expect(Router.startRoute("#app/ZCL_X")).toEqual({ APP: "ZCL_X" });
  });

  test("a namespaced class keeps its slashes", () => {
    expect(Router.startRoute("#/app//NS/CL_X/ABC123")).toEqual({
      APP: "/NS/CL_X",
      DRAFT: "ABC123",
    });
    expect(Router.startRoute("#/app//NS/CL_X")).toEqual({ APP: "/NS/CL_X" });
  });

  test("the former app-state link is read no more", () => {
    // the app state is KEEP routing since 2026-12-14 - its link is a route
    expect(Router.startRoute("#/z2ui5-xapp-state=ABC123")).toBeNull();
    expect(Router.startRoute("#Z2UI5-display&/z2ui5-xapp-state=ABC123")).toBeNull();
    expect(Router.startRoute("#/other=1&z2ui5-xapp-state=ABC123")).toBeNull();
  });

  test("a hash that names neither asks for nothing", () => {
    expect(Router.startRoute("")).toBeNull();
    expect(Router.startRoute("#")).toBeNull();
    expect(Router.startRoute("#Z2UI5-display")).toBeNull();
    expect(Router.startRoute("#/Page2")).toBeNull();
    expect(Router.startRoute("#/detail/app/ZCL_X")).toBeNull();
    expect(Router.startRoute("#/z2ui5-xapp-state=")).toBeNull();
  });
});

test("non-app hashes parse to no route", () => {
  const { Router } = loadRouter();
  expect(Router.parse("")).toBe(null);
  expect(Router.parse("/head/pos/42")).toBe(null);
  expect(Router.parse("#/z2ui5-xapp-state=abc")).toBe(null);
  expect(Router.parse(`#${FLP_SHELL}`)).toBe(null); // bare launchpad hash
});

// ---------------------------------------------------------------------------
// 3a. Read side - onHashChanged
// ---------------------------------------------------------------------------

test("a different draft (state) triggers a restore and marks it browser-initiated", () => {
  const { Router, state } = loadRouter();
  let restores = 0;
  Router.init(() => restores++);
  Router.onHashChanged(`/app/${CALLEE}/D2`);
  expect(restores).toBe(1);
  // so the render skips the hash rewrite (keeps the forward history entries)
  expect(state.navFromHash).toBe(true);
});

test("a Back press inside the FLP restores just like standalone", () => {
  // the shell's hashChanged hands over the app hash; a full hash must work too
  const { Router } = loadRouter();
  let restores = 0;
  Router.init(() => restores++);
  Router.onHashChanged(`#${FLP_SHELL}&/app/${CALLEE}/D2`);
  expect(restores).toBe(1);
});

test("the echo of the current draft is ignored (no loop)", () => {
  const { Router } = loadRouter({
    state: { currentApp: CALLEE, currentDraftId: "D2" },
  });
  let restores = 0;
  Router.init(() => restores++);
  Router.onHashChanged(`/app/${CALLEE}/D2`);
  expect(restores).toBe(0);
});

test("same class but a different draft still restores (state changed)", () => {
  const { Router } = loadRouter({
    state: { currentApp: CALLEE, currentDraftId: "D2" },
  });
  let restores = 0;
  Router.init(() => restores++);
  Router.onHashChanged(`/app/${CALLEE}/D9`);
  expect(restores).toBe(1);
});

test("FRESH mode: a draft-less route to a different class restarts it", () => {
  const { Router, state } = loadRouter({
    state: { currentApp: CALLER, currentDraftId: null },
  });
  let restores = 0;
  Router.init(() => restores++);
  Router.onHashChanged(`/app/${CALLER}`); // same class, no draft -> echo
  expect(restores).toBe(0);
  Router.onHashChanged(`/app/${CALLEE}`); // different class, no draft
  expect(restores).toBe(1);
  expect(state.navFromHash).toBe(true);
});

test("a non-app hash and disabled routing are both ignored", () => {
  const { Router } = loadRouter();
  let restores = 0;
  Router.init(() => restores++);
  Router.onHashChanged("/head/pos/42");
  expect(restores).toBe(0);

  const off = loadRouter({ state: { navRouting: false } });
  let offRestores = 0;
  off.Router.init(() => offRestores++);
  off.Router.onHashChanged(`/app/${CALLEE}/D2`);
  expect(offRestores).toBe(0);
});

// ---------------------------------------------------------------------------
// 3a'. The trail - which way a browser navigation went. The page transition
//      of the MAIN view plays a Back in reverse (actions/Slots), so a
//      restore has to know whether the browser went back or forward.
// ---------------------------------------------------------------------------

// A -> nav_app_call B -> nav_app_call C, written the way Router.sync writes
// it. The fake HashChanger does not echo, so the boot hash is replayed by
// hand: HashChanger.init( ) fires it, and that is what seeds the trail.
function threeApps(stateOverrides = {}) {
  const env = loadRouter({
    state: { currentApp: "A", currentDraftId: "D1", ...stateOverrides },
  });
  let restores = 0;
  env.Router.init(() => restores++);
  const keep = env.state.navMode !== "FRESH";
  env.Router.onHashChanged(keep ? "app/A/D1" : "app/A");
  env.state.oResponse = { APP: "B" };
  env.Router.sync({ checkNavAppCall: true, id: "D2" });
  env.state.oResponse = { APP: "C" };
  env.Router.sync({ checkNavAppCall: true, id: "D3" });
  return { ...env, restores: () => restores };
}

test("the trail follows the writes: a push appends, the browser stands on the last", () => {
  const { ctx } = threeApps();
  expect(ctx.router.trail).toEqual(["/app/A/D1", "/app/B/D2", "/app/C/D3"]);
  expect(ctx.router.trailPos).toBe(2);
});

test("a Back along the trail is a way back, a Forward a way forward", () => {
  const { Router, state, ctx, restores } = threeApps();

  Router.onHashChanged("app/B/D2");
  expect(restores()).toBe(1);
  expect(state.navFromHash).toBe(true);
  expect(state.navDirection).toBe("back");
  expect(ctx.router.trailPos).toBe(1);

  // the restore renders: the direction goes with navFromHash
  state.oResponse = { APP: "B" };
  Router.sync({ id: "D2" });
  expect(state.navFromHash).toBe(false);
  expect(state.navDirection).toBe("");

  Router.onHashChanged("app/C/D3");
  expect(state.navDirection).toBe("forward");
  expect(ctx.router.trailPos).toBe(2);
});

// Back, then Forward before the restore has answered: the hash is back at the
// app on screen, but the restore in flight would still render the other one
// under it. The Forward is a navigation, not the echo of our own write.
for (const navMode of ["KEEP", "FRESH"]) {
  test(`a Forward during the restore of a Back restores again (${navMode})`, () => {
    const keep = navMode === "KEEP";
    const { Router, state, ctx, restores } = threeApps({ navMode });

    Router.onHashChanged(keep ? "app/B/D2" : "app/B");
    expect(restores()).toBe(1);

    // B has not rendered: C is still the current app
    Router.onHashChanged(keep ? "app/C/D3" : "app/C");
    expect(restores()).toBe(2);
    expect(state.navFromHash).toBe(true);
    expect(state.navDirection).toBe("forward");
    expect(ctx.router.trailPos).toBe(2);

    // the second restore renders and the guard is back to normal
    state.oResponse = { APP: "C" };
    Router.sync({ id: "D3" });
    expect(state.navFromHash).toBe(false);
    Router.onHashChanged(keep ? "app/C/D3" : "app/C");
    expect(restores()).toBe(2);
  });
}

test("a longer jump back - the history menu of the button - is still back", () => {
  const { Router, state, ctx } = threeApps();
  Router.onHashChanged("app/A/D1");
  expect(state.navDirection).toBe("back");
  expect(ctx.router.trailPos).toBe(0);
});

test("the echo of a write moves nothing", () => {
  const { Router, state, ctx, restores } = threeApps();
  Router.onHashChanged("app/C/D3");
  expect(restores()).toBe(0);
  expect(ctx.router.trailPos).toBe(2);
  expect(state.navDirection).toBe("");
});

test("a hash nowhere on the trail has no direction - and joins it", () => {
  const { Router, state, ctx } = threeApps();
  // a manual edit or a bookmark: a new browser entry
  Router.onHashChanged("app/X/D7");
  expect(state.navFromHash).toBe(true);
  expect(state.navDirection).toBe("");
  expect(ctx.router.trail[ctx.router.trailPos]).toBe("/app/X/D7");
});

test("a push after a Back cuts the forward part off, as the browser does", () => {
  const { Router, state, ctx } = threeApps();
  Router.onHashChanged("app/B/D2");
  state.oResponse = { APP: "B" };
  Router.sync({ id: "D2" });
  state.oResponse = { APP: "E" };
  Router.sync({ checkNavAppCall: true, id: "D5" });
  expect(ctx.router.trail).toEqual(["/app/A/D1", "/app/B/D2", "/app/E/D5"]);
});

// Server.responseError ended the app: restoreFromRoute turns a Back away,
// so nothing may be marked for a restore. The marks were set first and
// stayed - the Retry's response (the failed request again) took itself
// for the restore, kept the URL on the entry Back went to and wrote
// nothing, while the screen showed the retried state.
test("a Back under the fatal overlay marks no restore - the trail still follows the browser", () => {
  const { Router, state, ctx, writes, restores } = threeApps();
  state.terminated = true;
  Router.onHashChanged("app/B/D2");
  expect(restores()).toBe(0);
  expect(state.navFromHash).toBe(false);
  expect(state.navDirection).toBe("");
  // the browser does stand on B's entry now
  expect(ctx.router.trailPos).toBe(1);
  expect(state.hashPushCount).toBe(1);

  // the overlay's Retry: the failed request of C comes back and its
  // route goes into the entry the browser stands on
  state.terminated = false;
  const before = writes.length;
  state.oResponse = { APP: "C" };
  Router.sync({ id: "D4" });
  expect(writes.slice(before)).toEqual([
    { op: "replace", hash: "app/C/D4", guard: "D4" },
  ]);
  expect(ctx.router.trail[ctx.router.trailPos]).toBe("/app/C/D4");
});

test("FRESH: one app on both sides of the entry leaves the direction open", () => {
  // A -> B -> A, a FRESH route carries the class only
  const { Router, state, ctx } = loadRouter({
    state: { navMode: "FRESH", currentApp: "A", currentDraftId: null },
  });
  Router.init(() => {});
  Router.onHashChanged("app/A");
  state.oResponse = { APP: "B" };
  Router.sync({ checkNavAppCall: true, id: "D2" });
  state.oResponse = { APP: "A" };
  Router.sync({ checkNavAppCall: true, id: "D3" });
  expect(ctx.router.trail).toEqual(["/app/A", "/app/B", "/app/A"]);

  // Back to B - A is only below
  Router.onHashChanged("app/B");
  expect(state.navDirection).toBe("back");
  state.oResponse = { APP: "B" };
  Router.sync({ id: "D4" });

  // standing on B, A is below AND above: either button - no claim
  Router.onHashChanged("app/A");
  expect(state.navFromHash).toBe(true);
  expect(state.navDirection).toBe("");
});

// ---------------------------------------------------------------------------
// 3b. Write side - sync
// ---------------------------------------------------------------------------

// Writes reach the HashChanger WITHOUT the route's leading slash: standalone,
// hasher (prependHash "/") adds exactly one of its own - handing it a
// slash-prefixed route put "#//app/X" into the URL, which the frontend never
// saw (reads come back trimmed) but which hid the route from the backend's
// raw window.location.hash parser: every Back/Forward/reload fell back to
// the "?app_start=" boot query and restarted the boot app instead of
// restoring the routed one (forward navigation appeared to do nothing).

// the response of the roundtrip that ran client->nav_app_call
function navCallParams() {
  return {
    checkNavAppCall: true,
    navAppCallPrevApp: CALLER,
    navAppCallPrevId: "D2",
  };
}

test("a plain roundtrip replaces the current entry with the newest draft", () => {
  const { Router, state, writes } = loadRouter();
  state.oResponse = { APP: CALLER };

  Router.sync({ id: "D2" });

  expect(writes).toEqual([
    { op: "replace", hash: `app/${CALLER}/D2`, guard: "D2" },
  ]);
});

test("a nav_app_call repoints the caller's entry, then pushes the called app", () => {
  const { Router, state, writes, setHash } = loadRouter();
  setHash(`/app/${CALLER}/D1`); // the entry the browser is standing on
  state.oResponse = { APP: CALLEE };

  Router.sync({ ...navCallParams(), id: "D9" });

  expect(writes).toEqual([
    // the caller's entry now points at the draft that carries the user's
    // client-side changes ...
    { op: "replace", hash: `app/${CALLER}/D2`, guard: "D2" },
    // ... and the called app gets a NEW entry, so Back returns to it
    { op: "set", hash: `app/${CALLEE}/D9`, guard: "D9" },
  ]);
  // the state ends up on the called app (the repoint must not leak)
  expect(state.currentApp).toBe(CALLEE);
  expect(state.currentDraftId).toBe("D9");
});

test("the repoint is skipped when the caller's entry is already current", () => {
  const { Router, state, writes, setHash } = loadRouter();
  setHash(`/app/${CALLER}/D2`);
  state.oResponse = { APP: CALLEE };

  Router.sync({ ...navCallParams(), id: "D9" });

  expect(writes).toEqual([
    { op: "set", hash: `app/${CALLEE}/D9`, guard: "D9" },
  ]);
});

test("a nav_app_call without the caller info only pushes (older backend)", () => {
  const { Router, state, writes } = loadRouter();
  state.oResponse = { APP: CALLEE };

  Router.sync({ checkNavAppCall: true, id: "D9" });

  expect(writes).toEqual([
    { op: "set", hash: `app/${CALLEE}/D9`, guard: "D9" },
  ]);
});

test("FRESH mode routes by class only and never repoints", () => {
  const { Router, state, writes } = loadRouter({
    state: { navMode: "FRESH", currentDraftId: null },
  });
  state.oResponse = { APP: CALLEE };

  Router.sync({ ...navCallParams(), id: "D9" });

  expect(writes).toEqual([{ op: "set", hash: `app/${CALLEE}`, guard: null }]);
});

test("a render caused by browser Back/Forward writes no hash at all", () => {
  const { Router, state, writes } = loadRouter({
    state: { navFromHash: true },
  });
  state.oResponse = { APP: CALLER };

  Router.sync({ id: "D2" });

  expect(writes).toEqual([]);
  expect(state.navFromHash).toBe(false);
});

test("a restored app that turns routing off leaves no marks of the navigation", () => {
  const { Router, state } = loadRouter({
    state: { navFromHash: true, navDirection: "back" },
  });
  state.oResponse = { APP: CALLER };

  Router.sync({ setNavRouting: "DEFAULT", id: "D2" });

  expect(state.navFromHash).toBe(false);
  expect(state.navDirection).toBe("");
});

test("the routing mode arrives with every response and switches modes live", () => {
  const { Router, state, writes } = loadRouter({
    state: { navRouting: false, navMode: null },
  });
  state.oResponse = { APP: CALLER };

  Router.sync({ setNavRouting: "KEEP", id: "D2" });
  expect(state.navRouting).toBe(true);
  expect(state.navMode).toBe("KEEP");
  expect(writes).toEqual([
    { op: "replace", hash: `app/${CALLER}/D2`, guard: "D2" },
  ]);

  // DEFAULT turns routing off again and hands the hash back to the app
  Router.sync({ setNavRouting: "DEFAULT", id: "D3" });
  expect(state.navRouting).toBe(false);
  expect(state.navMode).toBe(null);
});

// An app writes the hash only as its owner: routing off and a listener
// registered. Until 2026-11 a write without one was appended to the hash the
// page had, as a suffix - with history.pushState, or behind the route in
// KEEP mode.
test("a hash write without a listener is refused, and said so", () => {
  for (const options of [
    { setPushState: "?pos=42", id: "D2" },
    { setHashReplace: "?pos=42", id: "D2" },
  ]) {
    const { Router, pushes, replaces, writes, errors } = loadRouter({
      state: { navRouting: false },
      href: "https://host/sap/z2ui5#/somewhere",
    });
    Router.sync(options);
    expect(pushes).toEqual([]);
    expect(replaces).toEqual([]);
    // nothing of the value reaches the URL - what is written is the
    // per-response cleanup of a page without an app-state hash
    expect(writes.filter((w) => w.hash.includes("pos=42"))).toEqual([]);
    expect(errors).toHaveLength(1);
    expect(errors[0].msg).toContain("?pos=42");
    expect(errors[0].msg).toContain("hash_attach_changed");
  }
});

test("under routing a hash write is refused and the route is synced as usual", () => {
  for (const navMode of ["KEEP", "FRESH"]) {
    const { Router, state, writes, pushes, errors } = loadRouter({
      state: {
        navRouting: true,
        navMode,
        currentApp: CALLER,
        currentDraftId: navMode === "KEEP" ? "D1" : null,
      },
      hash: navMode === "KEEP" ? `app/${CALLER}/D1` : `app/${CALLER}`,
      href: `https://host/sap/z2ui5#/app/${CALLER}`,
    });
    state.oResponse = { APP: CALLER };
    Router.sync({ setPushState: "/Page2", id: "D2" });
    expect(pushes).toEqual([]);
    // the route follows the response - with its draft in KEEP mode, already
    // current in FRESH mode - and carries no suffix
    expect(writes).toEqual(
      navMode === "KEEP"
        ? [{ op: "replace", hash: `app/${CALLER}/D2`, guard: "D2" }]
        : [],
    );
    expect(errors).toHaveLength(1);
    expect(errors[0].msg).toContain("the hash is the router's");
  }
});

// ---------------------------------------------------------------------------
// App-owned hash routing (HASH_LISTENER, routing off)
// ---------------------------------------------------------------------------

test("a registered hash listener turns set_push_state into a HashChanger push", () => {
  // history.pushState bypasses hasher's cache, so the next browser Back
  // landed exactly on the cached value and hasher read "no change" - the
  // registered event never fired. With a listener the value is the whole
  // app hash, pushed through setHash so the cache follows. The registration
  // arrives as a nav OPTION (setHashEvent) so the very response that
  // registers is already covered.
  const { Router, state, writes, pushes } = loadRouter({
    state: { navRouting: false },
  });
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/Page2", id: "D2" });
  expect(pushes).toEqual([]);
  expect(writes).toEqual([{ op: "set", hash: "Page2", guard: "D1" }]);
  expect(state.hashEvent).toBe("HASH_CHANGED");
  expect(state.appHash).toBe("/Page2");
});

test("the listener fires on a foreign hash change and swallows its own echo", () => {
  const { Router, state } = loadRouter({ state: { navRouting: false } });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/Page2", id: "D2" });
  // the echo of our own write - both spellings hasher hands back
  Router.onHashChanged("Page2");
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([]);
  // browser Back to the entry without the hash
  Router.onHashChanged("");
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.appHash).toBe("");
  // browser Forward to the pushed entry again
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([["HASH_CHANGED"], ["HASH_CHANGED"]]);
});

test("a hash change during a roundtrip is parked and delivered when it lands", () => {
  // the busy guard in View1.eB drops an ordinary event while a roundtrip is
  // in flight; the hash used to be adopted BEFORE the dispatch, so Back
  // during a click left the URL on Page2 and the app on Page1 for good
  const { Router, state, location } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  state.isBusy = true;
  location.hash = "#/Page2";
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([]);
  expect(state.appHash).toBe("");
  expect(state.pendingAppHash).toBe("/Page2");
  // a second change while still busy replaces the first - the browser is
  // standing on the second one
  location.hash = "#/Page3";
  Router.onHashChanged("/Page3");
  expect(state.pendingAppHash).toBe("/Page3");
  // nothing to deliver while still busy
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([]);
  expect(state.pendingAppHash).toBe("/Page3");
  // the roundtrip landed (View1 calls this from its finally)
  state.isBusy = false;
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.appHash).toBe("/Page3");
  expect(state.pendingAppHash).toBe(null);
  // idempotent - a second delivery finds nothing parked
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([["HASH_CHANGED"]]);
});

// The listener runs on the MAIN controller, and its event goes out under the
// draft of the response that came last. While a popup app answers (the
// listener's app called it with nav_app_call, MAIN still shows the caller)
// that draft is the popup app's: the event ran there and was ignored, and
// appHash moved on - the caller never learnt of the change. Parked instead,
// as during a roundtrip, until the caller answers again.
test("a hash change while a popup app answers waits for the caller to answer again", () => {
  const { Router, state, location } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  state.slotApp.MAIN = "ZCL_CALLER";
  state.oResponse = { ID: "D1", APP: "ZCL_CALLER" };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  // the caller opened a popup app, which displays its dialog
  state.oResponse = { ID: "D2", APP: "ZCL_POP" };
  state.slotApp.POPUP = "ZCL_POP";
  location.hash = "#/Page2";
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([]);
  expect(state.appHash).toBe("");
  expect(state.pendingAppHash).toBe("/Page2");
  // the popup app answers again (an event of its dialog): still parked
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([]);
  expect(state.pendingAppHash).toBe("/Page2");
  // the popup app left - the caller answers, and gets the change
  state.oResponse = { ID: "D3", APP: "ZCL_CALLER" };
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.appHash).toBe("/Page2");
  expect(state.pendingAppHash).toBe(null);
});

test("a hash change of a single app goes out as before", () => {
  const { Router, state } = loadRouter({ state: { navRouting: false } });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  state.slotApp.MAIN = "ZCL_A";
  state.oResponse = { ID: "D1", APP: "ZCL_A" };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.pendingAppHash).toBe(null);
});

test("a parked change the user undid during the roundtrip fires nothing", () => {
  // Back then Forward while busy: the browser stands where the app already
  // is. The early return for "no change" left the parked Back in place -
  // the roundtrip's end fired a spurious event for a page the user is not
  // on, and appHash then disagreed with the browser
  const { Router, state, location } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  location.hash = "#/Page2";
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  expect(state.appHash).toBe("/Page2");
  state.isBusy = true;
  location.hash = "#/Page1";
  Router.onHashChanged("/Page1");
  expect(state.pendingAppHash).toBe("/Page1");
  location.hash = "#/Page2";
  Router.onHashChanged("/Page2");
  expect(state.pendingAppHash).toBe(null);
  state.isBusy = false;
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([]);
  expect(state.appHash).toBe("/Page2");
  // the next real Back is a change again and is delivered
  location.hash = "#/Page1";
  Router.onHashChanged("/Page1");
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.appHash).toBe("/Page1");
});

test("a parked change is delivered as the hash the browser stands on now", () => {
  // the parked string is only a mark that something changed: what reaches
  // the app is where the browser is when the roundtrip lands
  const { Router, state, location } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  state.isBusy = true;
  location.hash = "#/Page2";
  Router.onHashChanged("/Page2");
  // the browser moved on without a hashChanged reaching the router yet
  location.hash = "#/Page4";
  state.isBusy = false;
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.appHash).toBe("/Page4");
  // undone back to the known value before it landed: nothing fires
  state.isBusy = true;
  location.hash = "#/Page5";
  Router.onHashChanged("/Page5");
  location.hash = "#/Page4";
  state.isBusy = false;
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.pendingAppHash).toBe(null);
});

test("a re-registration in the response does not swallow a parked hash change", () => {
  // apps re-register the listener on every render (setHashEvent on each
  // response). applyHashEvent used to adopt the hash the browser stands on
  // every time - with a Back parked during the roundtrip, that was the
  // parked hash, so dispatchPendingAppHash saw "no change" and the Back was
  // lost: URL on Page1, app still on Page2
  const { Router, state, location } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  state.isBusy = true;
  location.hash = "#/Page1";
  Router.onHashChanged("/Page1");
  expect(state.pendingAppHash).toBe("/Page1");
  // the in-flight response re-registers the same event
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D2" });
  expect(state.appHash).toBe("");
  state.isBusy = false;
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([["HASH_CHANGED"]]);
  expect(state.appHash).toBe("/Page1");
});

test("a changed registration keeps a parked change and fires the new event", () => {
  const { Router, state, location } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  state.isBusy = true;
  location.hash = "#/Page1";
  Router.onHashChanged("/Page1");
  Router.sync({ setHashEvent: "ROUTE_CHANGED", id: "D2" });
  expect(state.appHash).toBe("");
  state.isBusy = false;
  Router.dispatchPendingAppHash();
  expect(fired).toEqual([["ROUTE_CHANGED"]]);
});

test("a re-registration without a parked change keeps the known value", () => {
  // appHash already follows every write and dispatch while the listener
  // lives; only a NEW registration adopts the live hash
  const { Router, state, location } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  location.hash = "#/Page9";
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D2" });
  expect(state.appHash).toBe("");
  // a new event name is a new registration: it adopts
  Router.sync({ setHashEvent: "OTHER", id: "D3" });
  expect(state.appHash).toBe("/Page9");
  expect(fired).toEqual([]);
});

test("a hash change under the fatal overlay sends nothing and parks nothing", () => {
  // Server.responseError ended the app (state.terminated): the overlay's
  // Retry / Restart decide what comes next, not a Back pressed behind it
  const { Router, state } = loadRouter({ state: { navRouting: false } });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  state.terminated = true;
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([]);
  expect(state.pendingAppHash).toBe(null);
});

test("a hash listener keeps the per-response cleanup off the hash", () => {
  // with the app's value in hasher's cache, the trailing replaceHash("")
  // would count as a change and wipe the hash on the NEXT unrelated
  // roundtrip - sync must leave a listener-owned hash alone. The same
  // response registering the listener is already covered (applyHashEvent
  // runs before the cleanup), which is what a boot on a deep link needs.
  const { Router, writes, pushes } = loadRouter({
    state: { navRouting: false },
  });
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ id: "D2" });
  expect(writes).toEqual([]);
  expect(pushes).toEqual([]);
});

test("a deep-link boot adopts the hash it was opened on", () => {
  // opening ?app_start=...#/Page2 cold: the first response registers the
  // listener, applyHashEvent adopts the live hash as the known value - no
  // dispatch for the boot hash itself, and the cleanup leaves it alone
  const { Router, state, writes } = loadRouter({
    state: { navRouting: false },
    href: "https://host/sap/z2ui5#/Page2",
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([]);
  expect(writes).toEqual([]);
});

test("a blank setHashEvent unregisters, a destroyed controller stays silent", () => {
  const { Router, state } = loadRouter({ state: { navRouting: false } });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a), destroyed: false };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  // the controller died with its view mid-rebuild
  state.oController.destroyed = true;
  Router.onHashChanged("/Page2");
  expect(fired).toEqual([]);
  // a single space is the unregister encoding (empty means "no change")
  state.oController.destroyed = false;
  Router.sync({ setHashEvent: " ", id: "D2" });
  expect(state.hashEvent).toBe(null);
  Router.onHashChanged("/other");
  expect(fired).toEqual([]);
});

test("a listener push of the bare '/' writes the empty hash and its echo dies", () => {
  // an app whose current route is the EMPTY pattern (a ':section:' route
  // without a section) pushes "/": navTo strips the slash, the URL loses its
  // app hash - and the echo of that write must be swallowed like any other,
  // so both sides normalize to ""
  const { Router, state, writes } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/detail/OneColumn", id: "D2" });
  Router.sync({ setPushState: "/", id: "D3" });
  expect(writes).toEqual([
    { op: "set", hash: "detail/OneColumn", guard: "D1" },
    { op: "set", hash: "", guard: "D1" },
  ]);
  expect(state.appHash).toBe("");
  // the write's own echo - hasher hands back the empty hash
  Router.onHashChanged("");
  expect(fired).toEqual([]);
  // browser Back to the detail entry still dispatches
  Router.onHashChanged("/detail/OneColumn");
  expect(fired).toEqual([["HASH_CHANGED"]]);
});

test("a hash replace writes in place - no new entry, echo swallowed", () => {
  // the router's navTo( ..., true ): an FCL navigation arrow rewrites the
  // URL without adding a Back step - hashChanger.replaceHash, adopted first
  // so the write's own echo dies like a push's would
  const { Router, state, writes } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/detail/0/TwoColumnsMidExpanded", id: "D2" });
  Router.sync({ setHashReplace: "/detail/0/MidColumnFullScreen", id: "D3" });
  expect(writes).toEqual([
    { op: "set", hash: "detail/0/TwoColumnsMidExpanded", guard: "D1" },
    { op: "replace", hash: "detail/0/MidColumnFullScreen", guard: "D1" },
  ]);
  // only the PUSH counts as a consumable history entry
  expect(state.hashPushCount).toBe(1);
  Router.onHashChanged("/detail/0/MidColumnFullScreen");
  expect(fired).toEqual([]);
});

test("navBack consumes a pushed entry and guards the cold deep link", () => {
  const { Router, state, writes, backs } = loadRouter({
    state: { navRouting: false },
  });
  const fired = [];
  state.oController = { eB: (a) => fired.push(a) };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });

  // cold deep link: nothing pushed this page load - the fallback replaces
  // instead of leaving the app, and is deliberately NOT adopted, so the
  // write's change dispatches the listener and the backend renders it
  Router.navBack("/home");
  expect(backs).toEqual([]);
  expect(writes).toEqual([{ op: "replace", hash: "home", guard: "D1" }]);
  Router.onHashChanged("/home");
  expect(fired).toEqual([["HASH_CHANGED"]]);

  // after a push there IS an in-app entry - one real, consumed history step
  Router.sync({ setPushState: "/detail", id: "D2" });
  Router.navBack("/home");
  expect(backs).toEqual([1]);

  // and without a fallback it always behaves like the browser button
  Router.navBack();
  expect(backs).toEqual([1, 1]);
});

test("navBack counts the entries behind the browser, not every push", () => {
  // cold deep link #/detail/1, one push, then the in-app Back twice: the
  // first consumes the pushed entry, the second stands on the bookmark
  // again and must take the fallback instead of leaving the page
  const { Router, state, writes, backs } = loadRouter({
    state: { navRouting: false },
  });
  state.oController = { eB: () => {} };
  Router.onHashChanged("/detail/1");
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/detail/2", id: "D2" });
  expect(state.hashPushCount).toBe(1);

  Router.navBack("/list");
  expect(backs).toEqual([1]);
  // the browser's answer to history.back( )
  Router.onHashChanged("/detail/1");
  expect(state.hashPushCount).toBe(0);

  Router.navBack("/list");
  expect(backs).toEqual([1]);
  expect(writes.at(-1)).toEqual({ op: "replace", hash: "list", guard: "D1" });

  // the fallback's echo moves nothing; a browser Forward onto the pushed
  // entry puts one in-app entry behind the browser again
  Router.onHashChanged("/list");
  expect(state.hashPushCount).toBe(0);
  Router.onHashChanged("/detail/2");
  expect(state.hashPushCount).toBe(1);
});

// hashPushCount is navBack's only witness of an in-app entry behind the
// browser - it has to follow the entries the browser really has, in both
// directions: a push the browser never made must not count, a push it made
// must.
test("a jump over several entries moves the count by every entry it stepped over", () => {
  // two pushes on a cold deep link, then the history menu of the button
  // two entries back: both pushed entries are in front of the browser now.
  // Counted as one step, one push stayed, and hash_back went
  // history.back( ) off the page instead of taking its fallback
  const { Router, state, writes, backs } = loadRouter({
    state: { navRouting: false },
  });
  state.oController = { eB: () => {} };
  Router.onHashChanged("/detail/1");
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/detail/2", id: "D2" });
  Router.sync({ setPushState: "/detail/3", id: "D3" });
  expect(state.hashPushCount).toBe(2);
  Router.onHashChanged("/detail/1");
  expect(state.hashPushCount).toBe(0);
  Router.navBack("/list");
  expect(backs).toEqual([]);
  expect(writes.at(-1)).toEqual({ op: "replace", hash: "list", guard: "D1" });
});

test("a jump forward over several entries counts every entry, and back is clamped", () => {
  const { Router, state } = loadRouter({ state: { navRouting: false } });
  state.oController = { eB: () => {} };
  Router.onHashChanged("/detail/1");
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/detail/2", id: "D2" });
  Router.sync({ setPushState: "/detail/3", id: "D3" });
  Router.onHashChanged("/detail/1");
  expect(state.hashPushCount).toBe(0);
  Router.onHashChanged("/detail/3");
  expect(state.hashPushCount).toBe(2);
  // a count that lost track (a leave popped a push) never goes below 0
  state.hashPushCount = 1;
  Router.onHashChanged("/detail/1");
  expect(state.hashPushCount).toBe(0);
});

test("a push of the hash the browser already stands on counts nothing", () => {
  // hasher's setHash leaves an unchanged hash alone - no history entry. It
  // used to be counted, and the next navBack went history.back( ) off the
  // app instead of taking its fallback
  const { Router, state, writes, backs } = loadRouter({
    state: { navRouting: false },
    hash: "detail/1",
  });
  state.oController = { eB: () => {} };
  Router.sync({ setHashEvent: "HASH_CHANGED", id: "D1" });
  Router.sync({ setPushState: "/detail/1", id: "D2" });
  expect(writes).toEqual([]);
  expect(state.hashPushCount).toBe(0);
  Router.navBack("/list");
  expect(backs).toEqual([]);
  expect(writes).toEqual([{ op: "replace", hash: "list", guard: "D1" }]);
});

test("the route a nav_app_call pushes is counted, so hash_back consumes it", () => {
  // hash_routing: the push of the called app's route is a history entry
  // like a hash_set push - uncounted, hash_back took the fallback and
  // stayed on the called app instead of returning to the caller
  const { Router, state, backs, setHash } = loadRouter();
  setHash(`/app/${CALLER}/D1`);
  state.oResponse = { APP: CALLEE };
  Router.sync({ ...navCallParams(), id: "D9" });
  expect(state.hashPushCount).toBe(1);
  Router.navBack(`/app/${CALLER}`);
  expect(backs).toEqual([1]);
  // a plain roundtrip of the called app replaces and counts nothing
  Router.sync({ id: "D10" });
  expect(state.hashPushCount).toBe(1);
});

// nav_app_call pushes, nav_app_leave pops: the leave writes the caller's
// route over the entry the call pushed, and the count kept the push - a
// hash_back with a fallback in the caller stepped history.back( ) onto
// the caller's own older entry (under FRESH both read "app/A", so the step
// changed no hash, nothing saw it, and the next hash_back left the page).
for (const mode of ["KEEP", "FRESH"]) {
  test(`${mode}: nav_app_call then nav_app_leave gives the push back - hash_back takes its fallback`, () => {
    const env = loadRouter({
      state: { navMode: mode, currentApp: "A", currentDraftId: "D1" },
    });
    const { Router, state, backs, writes } = env;
    Router.init(() => {});
    Router.onHashChanged(mode === "KEEP" ? "app/A/D1" : "app/A");
    // A calls B: B's route is pushed and counted
    state.oResponse = { APP: "B" };
    Router.sync({ checkNavAppCall: true, id: "D2" });
    expect(state.hashPushCount).toBe(1);
    // B leaves back to A: A's route goes over B's entry - the pop
    state.oResponse = { APP: "A" };
    Router.sync({ id: "D3" });
    expect(state.hashPushCount).toBe(0);
    const before = writes.length;
    Router.navBack("/home");
    expect(backs).toEqual([]);
    expect(writes.slice(before).map((w) => [w.op, w.hash])).toEqual([
      ["replace", "home"],
    ]);
  });
}

// Two levels deep the browser keeps every entry: C's leave lands on B over
// C's entry, with B's own older entry behind it - that step is the pop.
// B's leave to A then stands on top of B's entry, a different app: a
// hash_back steps back onto it, as the browser Back button does.
test("a nested leave pops the push whose step back would land on the app itself", () => {
  const { Router, state } = threeApps();
  state.oResponse = { APP: "B" };
  Router.sync({ id: "D4" });
  expect(state.hashPushCount).toBe(1);
  state.oResponse = { APP: "A" };
  Router.sync({ id: "D5" });
  expect(state.hashPushCount).toBe(1);
});

test("a plain roundtrip, or a leave to another app than the caller, keeps the push", () => {
  const { Router, state, backs } = threeApps();
  // C's own next roundtrip: same app, a new draft
  state.oResponse = { APP: "C" };
  Router.sync({ id: "D4" });
  expect(state.hashPushCount).toBe(2);
  // C leaves to an app that is not its caller B: no pop of C's push
  state.oResponse = { APP: "X" };
  Router.sync({ id: "D5" });
  expect(state.hashPushCount).toBe(2);
  Router.navBack("/home");
  expect(backs).toEqual([1]);
});

test("navBack leaves a host's history alone, and does nothing under the fatal overlay", () => {
  const embedded = loadRouter({ state: { ownsPage: false, navRouting: false } });
  embedded.Router.navBack("/home");
  embedded.Router.navBack();
  expect(embedded.backs).toEqual([]);
  expect(embedded.writes).toEqual([]);
  expect(embedded.errors).toHaveLength(2);
  expect(embedded.errors[0].msg).toContain("does not own it");

  const ended = loadRouter({ state: { terminated: true, hashPushCount: 1 } });
  ended.Router.navBack("/home");
  ended.Router.navBack();
  expect(ended.backs).toEqual([]);
  expect(ended.writes).toEqual([]);
  expect(ended.errors).toEqual([]);
});

test("the former setAppStateActive writes no app-state hash any more", () => {
  // the app state is KEEP routing since 2026-12-14; without routing and
  // without a listener the app hash is cleaned up, whatever the option says
  const { Router, writes } = loadRouter({ state: { navRouting: false } });
  Router.sync({ setAppStateActive: true, id: "ABC" });
  expect(writes).toEqual([{ op: "replace", hash: "", guard: "D1" }]);
});

test("navTo strips every leading slash before writing", () => {
  // regression: with the slash left in, hasher turned "/app/X" into
  // "#//app/X" and the backend route parser no longer matched it
  const { Router, writes } = loadRouter();
  Router.navTo(`/app/${CALLEE}/D9`);
  Router.navTo(`//app/${CALLEE}`, true);
  expect(writes).toEqual([
    { op: "set", hash: `app/${CALLEE}/D9`, guard: "D1" },
    { op: "replace", hash: `app/${CALLEE}`, guard: "D1" },
  ]);
});

test("routes with stacked leading slashes still parse (old history entries)", () => {
  // "#//app/X" URLs written before navTo stripped its slash live on in
  // bookmarks and history entries - Back/Forward hands them to the router
  const { Router } = loadRouter();
  expect(Router.parse(`#//app/${CALLEE}/D9`)).toEqual({
    app: CALLEE,
    draft: "D9",
  });
  expect(Router.parse(`//app/${CALLEE}`).app).toBe(CALLEE);
});

// ---------------------------------------------------------------------------
// Embedded - the hash is the host's (state.embedded), unless the host handed
// it back (state.ownsPage, which Component.init derives from both)
// ---------------------------------------------------------------------------

test("an embedded component neither listens to the hash nor starts its engine", () => {
  // the host routes by the hash (a Fiori elements object page) or not at
  // all - either way a hash change is none of the component's business
  const { Router, listeners, inits } = loadRouter({
    state: { ownsPage: false },
    hash: "Customers('1001')",
  });
  Router.init(() => {
    throw new Error("an embedded component restored from a host route");
  });
  expect(listeners).toEqual([]);
  expect(inits()).toBe(0);
  // the standalone page does both
  const page = loadRouter();
  page.Router.init(() => {});
  expect(page.listeners.map((l) => l.name)).toEqual(["hashChanged"]);
  expect(page.inits()).toBe(1);
});

test("an embedded component's roundtrips leave the host's hash alone", () => {
  // the per-roundtrip cleanup is what broke a Fiori elements host: its
  // replaceHash("") took the object page's route away after every click
  for (const navRouting of [false, true]) {
    const { Router, writes, pushes, replaces, errors } = loadRouter({
      state: { ownsPage: false, navRouting },
      hash: "Customers('1001')",
    });
    Router.sync({ id: "D2" });
    Router.sync({ setAppStateActive: true, id: "D3" });
    // an app that asks for routing or a hash of its own gets neither
    Router.sync({ setNavRouting: "KEEP", id: "D4" });
    Router.sync({ setPushState: "?pos=1", id: "D5" });
    Router.sync({ setHashReplace: "?pos=2", id: "D6" });
    Router.sync({ setHashEvent: "HASH_CHANGED", id: "D7" });
    expect(writes).toEqual([]);
    expect(pushes).toEqual([]);
    expect(replaces).toEqual([]);
    expect(errors).toEqual([]);
  }
});

// A host whose page is this one component (the BSP of src/03/02, the app
// of the branch cloud) hands
// the hash back: the component listens, initializes the engine and writes
// its routes as on a page of its own.
test("an embedded component the host handed the hash to routes as on its own page", () => {
  const { Router, state, listeners, inits, writes } = loadRouter({
    state: { ownsPage: true },
  });
  let restored = 0;
  Router.init(() => {
    restored += 1;
  });
  expect(listeners.map((l) => l.name)).toEqual(["hashChanged"]);
  expect(inits()).toBe(1);

  // a roundtrip writes the route of the rendered app
  state.oResponse = { APP: CALLER };
  Router.sync({ id: "D2" });
  expect(writes).toEqual([
    { op: "replace", hash: `app/${CALLER}/D2`, guard: "D2" },
  ]);

  // a browser Back to another route restores it
  listeners[0].fn({ getParameter: () => `/app/${CALLEE}/D9` });
  expect(restored).toBe(1);
});

// The option names are a contract with the backend: z2ui5_cl_ui5_act_front=>
// nav_serialize writes exactly these keys into the ROUTER/sync call.
// A rename on either side silently disables routing - the router would read
// undefined everywhere and simply do nothing - so pin the set here.
test("reads exactly the option names the backend writes", () => {
  const src = require("fs").readFileSync(
    require("path").join(
      __dirname,
      "..",
      "..",
      "bundle",
      "webapp",
      "core",
      "Router.js",
    ),
    "utf8",
  );
  const read = [...src.matchAll(/mOptions\.([a-zA-Z]+)/g)].map((m) => m[1]);
  expect([...new Set(read)].sort()).toEqual([
    "checkNavAppCall",
    "id",
    "navAppCallPrevApp",
    "navAppCallPrevId",
    "setHashEvent",
    "setHashReplace",
    "setNavRouting",
    "setPushState",
  ]);
});
