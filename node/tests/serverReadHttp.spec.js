// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, loadLib, withBusy } = require("./loadLibModule");

// Server.readHttp's ANSWER side - what a response that is not a good one
// turns into. Every branch ends in responseError with a message the user
// can read, and one of them also with a Retry:
//   HTTP != 2xx      the body as the error text, the status when the body is
//                    empty or unreadable; Retry on a 502/503 (the gateway
//                    or dispatcher answering for a backend that did not - the
//                    request may never have reached it), never on a 504 (the
//                    gateway gave up on a backend that has the request and
//                    may commit it - a Retry would run the event twice) and
//                    never on a 500 (the backend itself, a dump - re-sending
//                    would dump again); a 410 is the expired session - a
//                    message to restart instead of the body, no Retry
//   invalid JSON     "Invalid JSON response: ...", or the HTML-page message
//                    when the 2xx is a page (a logon page, a proxy's)
//   no S_FRONT       "Invalid response: missing S_FRONT - the URL probably
//                    does not reach the abap2UI5 handler..."
//   PROTOCOL         a number that is present and differs is reported; an
//                    absent one is a backend older than the field and let
//                    through
//   403 + X-CSRF-Token: Required
//                    a token layer in front (an SAP approuter, a Gateway)
//                    asks for a token: fetched once, the same body sent
//                    once more with it, kept for the POSTs after - and
//                    reported like any other 403 when no token comes back
//                    or the layer refuses again
// The sequencing (a stale response is dropped) is serverRequestSeq.spec.js,
// the timeout abort serverTimeout.spec.js.

function response({
  ok = true,
  status = 200,
  text = "",
  json,
  headers = {},
  textThrows = false,
} = {}) {
  return {
    ok,
    status,
    headers: { get: (name) => headers[name] ?? null },
    text: async () => {
      if (textThrows) throw new Error("stream reset");
      return text;
    },
    json: async () => {
      if (json === undefined) throw new SyntaxError("Unexpected token <");
      return json;
    },
  };
}

function load({ libSandbox = {} } = {}) {
  const fetches = [];
  const errors = [];
  const successes = [];
  const busy = [];
  const ctx = specContext({ oSentModel: null, url: "/sap/z2ui5" });
  const { Lib } = loadLib({ ctx, ...libSandbox });
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      // the real Lib: the sap-contextid adoption below runs through its
      // isValidContextId
      "z2ui5/core/Lib": withBusy(Lib, {
        show: (delay) => busy.push(["show", delay]),
        hide: () => busy.push(["hide"]),
      }),
      "z2ui5/core/Session": { confirmSent: () => {} },
      "z2ui5/core/ErrorView": { reset: () => {} },
    },
    sandbox: {
      AbortController: class {
        constructor() {
          this.signal = { aborted: false };
        }
        abort() {
          this.signal.aborted = true;
        }
      },
      fetch: (url, opts) => {
        const call = { url, opts };
        call.promise = new Promise((resolve, reject) => {
          call.resolve = resolve;
          call.reject = reject;
        });
        fetches.push(call);
        return call.promise;
      },
    },
  });
  Server.responseSuccess = (_ctx, r) => successes.push(r);
  Server.responseError = (_ctx, msg, title, options) =>
    errors.push({ msg, title, options });
  return { Server, ctx, fetches, errors, successes, busy };
}

// one request, one answer, settled
async function answer(env, res, body = { S_FRONT: { EVENT: "SAVE" } }) {
  const p = env.Server.readHttp(env.ctx, body, null);
  env.fetches[0].resolve(res);
  await p;
}

test.describe("HTTP status outside 2xx", () => {
  test("the body is the error text, and a 500 offers no Retry", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 500, text: "ABAP dump" }));

    expect(env.errors).toEqual([
      { msg: "ABAP dump", title: undefined, options: undefined },
    ]);
    expect(env.successes).toEqual([]);
  });

  test("a 504 offers no Retry and says the action may have run", async () => {
    // the gateway gave up waiting, the work process did not: re-sending the
    // draft the event started from would run the event a second time
    const env = load();
    await answer(env, response({ ok: false, status: 504, text: "" }));

    expect(env.errors).toHaveLength(1);
    expect(env.errors[0].msg).toMatch(
      /^HTTP 504 - The backend may still have processed the action\./,
    );
    expect(env.errors[0].options).toBeUndefined();
  });

  for (const status of [502, 503]) {
    test(`a ${status} offers a Retry that re-sends the same body`, async () => {
      const env = load();
      const body = { S_FRONT: { EVENT: "SAVE" }, MODEL: { A: 1 } };
      await answer(env, response({ ok: false, status, text: "gateway" }), body);

      expect(env.errors).toHaveLength(1);
      expect(env.errors[0].msg).toBe("gateway");
      expect(typeof env.errors[0].options?.onRetry).toBe("function");

      // the overlay's Retry: busy again, the exact same request out again -
      // and the app live again (responseError ended it)
      env.ctx.state.terminated = true;
      env.errors[0].options.onRetry();
      expect(env.ctx.state.terminated).toBe(false);
      expect(env.ctx.state.isBusy).toBe(true);
      expect(env.busy).toEqual([["show", 0]]);
      expect(env.fetches).toHaveLength(2);
      expect(env.fetches[1].opts.body).toBe(env.fetches[0].opts.body);
      expect(JSON.parse(env.fetches[1].opts.body)).toEqual({ value: body });
      env.fetches[1].resolve(
        response({ json: { S_FRONT: { ID: "ok" } } }),
      );
      await env.fetches[1].promise;
      await new Promise((r) => setTimeout(r, 0));
      expect(env.successes.map((s) => s.ID)).toEqual(["ok"]);
    });
  }

  // the overlay is no part of the component's tree: a Retry pressed after
  // the component ended found a rebuilt state (url null) and POSTed the old
  // body to ".../null"
  test("a Retry after the component ended sends nothing", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 503, text: "gateway" }));
    expect(typeof env.errors[0].options?.onRetry).toBe("function");

    env.ctx.alive = false;
    env.errors[0].options.onRetry();
    expect(env.fetches).toHaveLength(1);
    expect(env.busy).toEqual([]);
  });

  test("a 410 is the expired session: a message to restart, no dump, no Retry", async () => {
    // the draft the request continued from is gone - expired, cleaned up or
    // another logon's (z2ui5_cl_ui5_http_handler=>_error_response). Re-sending
    // the same draft id gets the same answer
    const env = load();
    await answer(
      env,
      response({ ok: false, status: 410, text: "NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND" }),
    );

    expect(env.errors).toHaveLength(1);
    expect(env.errors[0].msg).toMatch(/^Session expired - restart the app\./);
    // with hidden error details the summary is all the user reads
    expect(env.errors[0].options).toEqual({ summary: env.errors[0].msg });
    expect(env.successes).toEqual([]);
  });

  test("an app start that failed on a route's draft marks that draft", async () => {
    // the overlay's Restart re-reads the same hash; roundtrip leaves the
    // marked draft out of it (serverLocation.spec.js)
    const env = load();
    await answer(env, response({ ok: false, status: 500, text: "restore" }), {
      S_FRONT: { ROUTE: { APP: "ZCL_X", DRAFT: "D1" } },
    });
    expect(env.ctx.router.failedDraft).toBe("D1");

    // an event roundtrip names its draft by S_FRONT.ID - nothing to mark.
    // roundtrip has deleted oBody.ID by the time readHttp runs, so the
    // app-start test must read S_FRONT; a ROUTE next to an ID proves it does
    const event = load();
    await answer(event, response({ ok: false, status: 500, text: "dump" }), {
      S_FRONT: { ID: "D2", EVENT: "SAVE", ROUTE: { APP: "ZCL_X", DRAFT: "D1" } },
    });
    expect(event.ctx.router.failedDraft ?? "").toBe("");
  });

  test("a 4xx on an app start marks the draft as well", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 400, text: "bad" }), {
      S_FRONT: { ROUTE: { APP: "ZCL_X", DRAFT: "D1" } },
    });
    expect(env.ctx.router.failedDraft).toBe("D1");
  });

  for (const status of [502, 503, 504]) {
    test(`a ${status} on an app start leaves the draft unmarked`, async () => {
      // the gateway or the dispatcher answered, transient and not about the
      // draft: the Retry or Restart after a backend restart must still ask
      // for it, not start the route's class fresh
      const env = load();
      await answer(env, response({ ok: false, status, text: "gateway" }), {
        S_FRONT: { ROUTE: { APP: "ZCL_X", DRAFT: "D1" } },
      });
      expect(env.ctx.router.failedDraft ?? "").toBe("");
    });
  }

  test("an empty error body falls back to the status code", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 503, text: "" }));

    expect(env.errors[0].msg).toBe("HTTP 503");
    expect(typeof env.errors[0].options?.onRetry).toBe("function");
  });

  test("an unreadable error body says so, with the status", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 500, textThrows: true }));

    expect(env.errors[0].msg).toBe("HTTP 500: could not read error body");
    expect(env.errors[0].options).toBeUndefined();
  });

  test("a 401/403/404 is reported without a Retry", async () => {
    for (const status of [401, 403, 404]) {
      const env = load();
      await answer(env, response({ ok: false, status, text: "no" }));
      expect(env.errors[0].options).toBeUndefined();
    }
  });
});

test.describe("a body that cannot be serialized", () => {
  // `$event`, a binding context, any object holding a control: no plain
  // data, and JSON.stringify throws on its circular graph. That is not the
  // network - nothing went out - so there is no Retry to offer: it would
  // re-send the same body and fail the same way, forever.
  test("is reported as such, without a request and without a Retry", async () => {
    const env = load();
    const arg = { sId: "press" };
    arg.oSource = { parent: arg };
    await env.Server.readHttp(
      env.ctx,
      { S_FRONT: { EVENT: "SAVE", T_EVENT_ARG: [arg] } },
      null,
    );

    expect(env.fetches).toHaveLength(0);
    expect(env.errors).toHaveLength(1);
    expect(env.errors[0].msg).toMatch(/^The request could not be serialized/);
    expect(env.errors[0].msg).not.toMatch(/Network error/);
    expect(env.errors[0].options).toBeUndefined();
    expect(env.ctx.server.inflight.size).toBe(0);
  });
});

test.describe("a 2xx that is no response", () => {
  test("invalid JSON is reported with the parser's message", async () => {
    const env = load();
    await answer(env, response({ json: undefined }));

    expect(env.errors).toHaveLength(1);
    expect(env.errors[0].msg).toBe("Invalid JSON response: Unexpected token <");
    expect(env.errors[0].options).toBeUndefined();
    expect(env.successes).toEqual([]);
  });

  // A logon page after the session expired, a proxy's own page: somebody
  // else answering with a 2xx. The parser's "Unexpected token '<'" was all
  // the user got.
  test("an HTML page is reported as such, not with the parser's message", async () => {
    const env = load();
    await answer(
      env,
      response({ headers: { "content-type": "text/html; charset=utf-8" } }),
    );

    expect(env.errors).toHaveLength(1);
    expect(env.errors[0].msg).toContain(
      "The server answered with an HTML page instead of the app's data",
    );
    expect(env.errors[0].msg).toContain("logon page");
    expect(env.errors[0].options).toBeUndefined();
  });

  test("a JSON body without S_FRONT is reported", async () => {
    const env = load();
    await answer(env, response({ json: { MODEL: {} } }));

    expect(env.errors[0].msg).toMatch(/^Invalid response: missing S_FRONT - /);
    // valid JSON from somebody else: the message names where to look
    expect(env.errors[0].msg).toContain("does not reach the abap2UI5 handler");
    expect(env.errors[0].msg).toContain("z2ui5_cl_ui5_http_handler");
    expect(env.successes).toEqual([]);
  });

  test("a null JSON body is reported the same way", async () => {
    const env = load();
    await answer(env, response({ json: null }));

    expect(env.errors[0].msg).toMatch(/^Invalid response: missing S_FRONT - /);
  });
});

// check_hide_error_details of the exit, for the error dialog
// (core/ErrorView.js): every response answers it anew
test.describe("the error details switch (S_FRONT.HIDE_ERROR_DETAILS)", () => {
  test("true hides the details, a response without the key shows them again", async () => {
    const env = load();
    await answer(
      env,
      response({ json: { S_FRONT: { ID: "x", HIDE_ERROR_DETAILS: true } } }),
    );
    expect(env.ctx.state.errorDetailsHidden).toBe(true);

    const shown = load();
    shown.ctx.state.errorDetailsHidden = true;
    await answer(shown, response({ json: { S_FRONT: { ID: "y" } } }));
    expect(shown.ctx.state.errorDetailsHidden).toBe(false);
  });
});

test.describe("the wire version (S_FRONT.PROTOCOL)", () => {
  test("a different number is a mismatch, reported with both numbers", async () => {
    const env = load();
    await answer(
      env,
      response({ json: { S_FRONT: { ID: "x", PROTOCOL: 1 } } }),
    );

    expect(env.errors).toHaveLength(1);
    expect(env.errors[0].msg).toBe(
      "Protocol mismatch: this frontend speaks " +
        env.Server.PROTOCOL +
        ", the backend answered 1. Update whichever of the two is older - they ship together.",
    );
    expect(env.successes).toEqual([]);
  });

  test("the same number passes", async () => {
    const env = load();
    await answer(
      env,
      response({
        json: {
          S_FRONT: { ID: "x", PROTOCOL: env.Server.PROTOCOL },
        },
      }),
    );

    expect(env.errors).toEqual([]);
    expect(env.successes.map((s) => s.ID)).toEqual(["x"]);
  });

  test("an absent number is a backend older than the field and passes", async () => {
    const env = load();
    await answer(
      env,
      response({ json: { S_FRONT: { ID: "x" } } }),
    );

    expect(env.errors).toEqual([]);
    expect(env.successes.map((s) => s.ID)).toEqual(["x"]);
  });
});

test.describe("the session id header", () => {
  test("a valid sap-contextid is adopted, a missing one keeps the last", async () => {
    const env = load();
    await answer(
      env,
      response({
        headers: { "sap-contextid": "SID:ANON:host:abc" },
        json: { S_FRONT: { ID: "x" } },
      }),
    );
    expect(env.ctx.state.contextId).toBe("SID:ANON:host:abc");

    const p = env.Server.readHttp(env.ctx, {}, null);
    env.fetches[1].resolve(
      response({ json: { S_FRONT: { ID: "y" } } }),
    );
    await p;
    expect(env.ctx.state.contextId).toBe("SID:ANON:host:abc");
    // ... and travelled with the second request
    expect(env.fetches[1].opts.headers["sap-contextid"]).toBe(
      "SID:ANON:host:abc",
    );
    expect(env.fetches[0].opts.headers["sap-contextid"]).toBeUndefined();
  });
});

test.describe("the X-CSRF-Token handshake", () => {
  const BODY = { S_FRONT: { EVENT: "SAVE" }, MODEL: { A: 1 } };

  // what an SAP approuter answers a POST without a valid token
  const refused = () =>
    response({
      ok: false,
      status: 403,
      text: "The request does not contain a x-csrf-token",
      headers: { "x-csrf-token": "Required" },
    });
  const token = (value) => response({ headers: { "x-csrf-token": value } });
  const good = (id) =>
    response({ json: { S_FRONT: { ID: id } } });

  // let readHttp run up to its next fetch, or to its end
  async function flush() {
    for (let i = 0; i < 5; i++) await new Promise((r) => setTimeout(r, 0));
  }

  test("nothing is fetched and no token is sent while no layer asks", async () => {
    const env = load();
    await answer(env, good("x"));

    expect(env.fetches).toHaveLength(1);
    expect(env.fetches[0].opts.headers["X-CSRF-Token"]).toBeUndefined();
    expect(env.successes.map((s) => s.ID)).toEqual(["x"]);
  });

  test("a 403 asking for a token fetches one and sends the same body once more with it", async () => {
    const env = load();
    const p = env.Server.readHttp(env.ctx, BODY, null);
    env.fetches[0].resolve(refused());
    await flush();

    // the standard fetch: HEAD on the same URL, "Fetch" in the header
    expect(env.fetches).toHaveLength(2);
    expect(env.fetches[1].url).toBe("/sap/z2ui5");
    expect(env.fetches[1].opts.method).toBe("HEAD");
    expect(env.fetches[1].opts.headers).toEqual({ "X-CSRF-Token": "Fetch" });
    env.fetches[1].resolve(token("tok-1"));
    await flush();

    // the identical body again, now carrying the token
    expect(env.fetches).toHaveLength(3);
    expect(env.fetches[2].opts.method).toBe("POST");
    expect(env.fetches[2].opts.body).toBe(env.fetches[0].opts.body);
    expect(env.fetches[2].opts.headers["X-CSRF-Token"]).toBe("tok-1");
    env.fetches[2].resolve(good("x"));
    await p;

    expect(env.errors).toEqual([]);
    expect(env.successes.map((s) => s.ID)).toEqual(["x"]);
    expect(env.ctx.server.csrfToken).toBe("tok-1");
  });

  test("the token rides on every later POST without a second fetch", async () => {
    const env = load();
    env.ctx.server.csrfToken = "tok-1";
    await answer(env, good("y"));

    expect(env.fetches).toHaveLength(1);
    expect(env.fetches[0].opts.headers["X-CSRF-Token"]).toBe("tok-1");
    expect(env.successes.map((s) => s.ID)).toEqual(["y"]);
  });

  test("a token the layer stopped accepting is replaced by a fresh one", async () => {
    const env = load();
    env.ctx.server.csrfToken = "tok-old";
    const p = env.Server.readHttp(env.ctx, BODY, null);
    expect(env.fetches[0].opts.headers["X-CSRF-Token"]).toBe("tok-old");
    env.fetches[0].resolve(refused());
    await flush();
    env.fetches[1].resolve(token("tok-new"));
    await flush();
    expect(env.fetches[2].opts.headers["X-CSRF-Token"]).toBe("tok-new");
    env.fetches[2].resolve(good("z"));
    await p;

    expect(env.successes.map((s) => s.ID)).toEqual(["z"]);
  });

  test("the framework's own 403 carries no header, is final and fetches nothing", async () => {
    const env = load();
    await answer(
      env,
      response({
        ok: false,
        status: 403,
        text: "CSRF validation failed - cross-origin request rejected",
      }),
    );

    expect(env.fetches).toHaveLength(1);
    expect(env.errors).toEqual([
      {
        msg: "CSRF validation failed - cross-origin request rejected",
        title: undefined,
        options: undefined,
      },
    ]);
  });

  test("a layer that refuses the fresh token too ends in the overlay, not in a loop", async () => {
    const env = load();
    const p = env.Server.readHttp(env.ctx, BODY, null);
    env.fetches[0].resolve(refused());
    await flush();
    env.fetches[1].resolve(token("tok-1"));
    await flush();
    env.fetches[2].resolve(refused());
    await p;

    expect(env.fetches).toHaveLength(3);
    expect(env.errors).toHaveLength(1);
    expect(env.errors[0].msg).toBe(
      "The request does not contain a x-csrf-token",
    );
    expect(env.errors[0].options).toBeUndefined();
    expect(env.successes).toEqual([]);
  });

  for (const [what, answerFetch] of [
    ["an answer without a token", (call) => call.resolve(response())],
    [
      "a refused fetch",
      (call) => call.resolve(response({ ok: false, status: 403, text: "no" })),
    ],
    ["an answer that asks back", (call) => call.resolve(token("Required"))],
    ["a failed fetch", (call) => call.reject(new TypeError("Failed to fetch"))],
  ]) {
    test(`${what} reports the refusal that asked for the token, sends nothing more`, async () => {
      const env = load();
      const p = env.Server.readHttp(env.ctx, BODY, null);
      env.fetches[0].resolve(refused());
      await flush();
      answerFetch(env.fetches[1]);
      await p;

      expect(env.fetches).toHaveLength(2);
      expect(env.errors).toHaveLength(1);
      expect(env.errors[0].msg).toBe(
        "The request does not contain a x-csrf-token",
      );
      expect(env.ctx.server.csrfToken).toBe("");
    });
  }

  test("a request superseded during the fetch is not sent again and stays silent", async () => {
    const env = load();
    const p = env.Server.readHttp(env.ctx, BODY, null);
    env.fetches[0].resolve(refused());
    await flush();
    expect(env.fetches[1].opts.method).toBe("HEAD");

    // a newer request goes out while the token is on its way
    const newer = env.Server.readHttp(
      env.ctx,
      { S_FRONT: { EVENT: "NEXT" } },
      null,
    );
    expect(env.fetches).toHaveLength(3);
    env.fetches[1].resolve(token("tok-1"));
    await p;

    // the older body did not go out again, and nothing was reported for it
    expect(env.fetches).toHaveLength(3);
    expect(env.errors).toEqual([]);
    // the token is kept all the same - the POST after the newer one takes it
    expect(env.ctx.server.csrfToken).toBe("tok-1");
    // and the newer request's own answer is committed as usual
    env.fetches[2].resolve(good("n"));
    await newer;
    expect(env.successes.map((s) => s.ID)).toEqual(["n"]);
  });
});

// The browser-side duration of a roundtrip - POST to parsed response - is
// kept for the NEXT request, which carries it to the backend's roundtrip
// monitor as MS_CLIENT_PREV (serverLocation.spec.js pins that half).
test.describe("the roundtrip's own duration", () => {
  test("a good response records it, a failed one does not", async () => {
    const env = load();
    await answer(env, response({ json: { S_FRONT: { ID: "X" } } }));

    expect(typeof env.ctx.state.lastRoundtripMs).toBe("number");
    expect(env.ctx.state.lastRoundtripMs).toBeGreaterThanOrEqual(0);

    const failed = load();
    await answer(failed, response({ ok: false, status: 500, text: "dump" }));
    expect(failed.ctx.state.lastRoundtripMs).toBeFalsy();
  });
});

// The request size the developer tools' recorder shows as REQ, next to the
// response size Resource Timing reports in bytes. It used to be the
// serialized body's .length - UTF-16 code units, so every umlaut and every
// CJK character was undercounted. And it used to be counted on every
// request: the count copies the body (TextEncoder.encode), so it is a
// function now that the recorder calls when it is installed, and nothing
// else ever does.
test.describe("the request size", () => {
  test("is counted in UTF-8 bytes, not in UTF-16 code units", async () => {
    const env = load({ libSandbox: { TextEncoder } });
    const body = {
      S_FRONT: { EVENT: "SAVE" },
      MODEL: { NAME: "M\u00fcller \u20ac" },
    };
    await answer(env, response({ json: { S_FRONT: { ID: "X" } } }), body);

    const sent = env.fetches[0].opts.body;
    // u-umlaut is 2 bytes and the euro sign 3, each one code unit
    expect(env.ctx.state.lastRequestBytes()).toBe(sent.length + 1 + 2);
    expect(env.ctx.state.lastRequestBytes()).toBe(Buffer.byteLength(sent));
  });

  test("is not counted until something asks for it", async () => {
    let encodes = 0;
    class CountingEncoder extends TextEncoder {
      encode(text) {
        encodes += 1;
        return super.encode(text);
      }
    }
    const env = load({ libSandbox: { TextEncoder: CountingEncoder } });
    await answer(env, response({ json: { S_FRONT: { ID: "X" } } }), {
      S_FRONT: { EVENT: "SAVE" },
    });
    expect(typeof env.ctx.state.lastRequestBytes).toBe("function");
    // the request went out without the body being copied for the count...
    expect(encodes).toBe(0);
    // ...which happens on the first call, and once
    const bytes = env.ctx.state.lastRequestBytes();
    expect(bytes).toBe(Buffer.byteLength(env.fetches[0].opts.body));
    expect(env.ctx.state.lastRequestBytes()).toBe(bytes);
    expect(encodes).toBe(1);
  });
});

// A Back/Forward under the fatal overlay must not leave restore marks for
// the Retry: Router.sync would take the retried response for a restore,
// keep the URL on the entry Back went to and write nothing. The Retry
// re-sends the failed request, so it gets the marks that request went
// out with - none for a click, a retried restore keeps its own.
test.describe("the Retry and the browser-navigation marks", () => {
  test("marks set behind the overlay are cleared", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 503, text: "gateway" }));
    env.ctx.state.terminated = true;
    env.ctx.state.navFromHash = true;
    env.ctx.state.navDirection = "back";
    env.errors[0].options.onRetry();
    expect(env.ctx.state.navFromHash).toBe(false);
    expect(env.ctx.state.navDirection).toBe("");
  });

  test("a retried restore keeps the marks it went out with", async () => {
    const env = load();
    env.ctx.state.navFromHash = true;
    env.ctx.state.navDirection = "forward";
    await answer(env, response({ ok: false, status: 503, text: "gateway" }), {});
    env.ctx.state.terminated = true;
    env.ctx.state.navDirection = "back";
    env.errors[0].options.onRetry();
    expect(env.ctx.state.navFromHash).toBe(true);
    expect(env.ctx.state.navDirection).toBe("forward");
  });
});

// The Retry closure is also recorded on state.lastError (ErrorView.show),
// where the developer tools' Error view offers it again - and it outlived
// the retry: pressed a second time it re-sent the OLD body with the OLD
// draft id, after the retried roundtrip had already run the event.
test.describe("the Retry runs once", () => {
  test("a second call re-sends nothing", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 503, text: "gateway" }));
    const { onRetry } = env.errors[0].options;
    env.ctx.state.terminated = true;
    onRetry();
    expect(env.fetches).toHaveLength(2);
    // the retried roundtrip came back fine; the app is live again
    env.ctx.state.terminated = false;
    env.ctx.state.isBusy = false;
    onRetry();
    expect(env.fetches).toHaveLength(2);
    expect(env.ctx.state.isBusy).toBe(false);
  });

  test("and takes itself off the recorded error", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 503, text: "gateway" }));
    const { onRetry } = env.errors[0].options;
    // what ErrorView.show records for the developer tools
    env.ctx.state.lastError = { title: "t", text: "gateway", onRetry };
    onRetry();
    expect(env.ctx.state.lastError.onRetry).toBe(null);
    // the error itself stays readable in the Error view
    expect(env.ctx.state.lastError.text).toBe("gateway");
  });

  test("a newer error's Retry is left alone", async () => {
    const env = load();
    await answer(env, response({ ok: false, status: 503, text: "gateway" }));
    const { onRetry } = env.errors[0].options;
    const newer = () => {};
    env.ctx.state.lastError = { title: "t", text: "other", onRetry: newer };
    onRetry();
    expect(env.ctx.state.lastError.onRetry).toBe(newer);
  });
});

// A component that does not own the page (state.ownsPage false, embedded -
// Component.init) shows the busy state on its own area: the global
// BusyIndicator would block the host's whole page. The overlay goes on the
// component's root control (Lib.setComponentBusy), at the same delay.
test("the Retry of an embedded component is busy on its own area, not the page's", async () => {
  const env = load();
  const root = { calls: [] };
  root.setBusyIndicatorDelay = (d) => root.calls.push(["delay", d]);
  root.setBusy = (b) => root.calls.push(["busy", b]);
  env.ctx.state.ownsPage = false;
  env.ctx.component = { getRootControl: () => root };

  await answer(env, response({ ok: false, status: 503, text: "gateway" }));
  env.errors[0].options.onRetry();

  expect(env.ctx.state.isBusy).toBe(true);
  expect(env.busy).toEqual([]);
  expect(root.calls).toEqual([
    ["delay", 0],
    ["busy", true],
  ]);
});

// The record readHttp hands to responseSuccess carries its own identity:
// a slot remembers which response built its view, a model which response
// it was built from, a kept event which response was building - and all
// three only compare. They kept the record itself until 2026-11, and with
// it the whole model and the view XML of a response long replaced.
test.describe("the response record's token", () => {
  test("every response has one of its own, holding none of its data", async () => {
    const env = load();
    const json = (id) => ({ S_FRONT: { ID: id }, MODEL: { ROWS: [1, 2, 3] } });
    await answer(env, response({ json: json("A") }));
    const second = env.Server.readHttp(
      env.ctx,
      { S_FRONT: { EVENT: "NEXT" } },
      null,
    );
    env.fetches[1].resolve(response({ json: json("B") }));
    await second;

    const [a, b] = env.successes;
    expect(a.TOKEN).toBeTruthy();
    expect(b.TOKEN).toBeTruthy();
    expect(a.TOKEN).not.toBe(b.TOKEN);
    // the request stamp, for a reader of a state dump - nothing else
    expect(Object.keys(a.TOKEN)).toEqual(["seq"]);
    expect(Object.isFrozen(a.TOKEN)).toBe(true);
    expect(b.TOKEN.seq).toBe(a.TOKEN.seq + 1);
  });
});
