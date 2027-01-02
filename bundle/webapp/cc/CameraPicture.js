sap.ui.define(
  [
    "sap/ui/core/Control",
    "sap/m/Dialog",
    "sap/m/Button",
    "sap/m/Text",
    "sap/ui/core/HTML",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/cc/lib",
  ],
  (Control, Dialog, Button, Text, HTML, Lib, Env, CcLib) => {
    "use strict";
    // Camera button: opens a dialog with the live camera stream, captures
    // a photo on demand and hands it to the backend as a base64 JPEG in
    // `value` (plus a small preview thumbnail) via the OnPhoto event.
    /** @type {CanvasRenderingContext2DSettings} */
    const _CTX_2D_OPTS = { willReadFrequently: true };
    const _THUMB_W = 300;
    // width/height size the trigger button; a bare number is treated as px.
    const PX_NUMBER = /^\d+$/;
    const toCssSize = (val) => (PX_NUMBER.test(val) ? `${val}px` : val);
    const CameraPicture = Control.extend("z2ui5.cc.CameraPicture", {
      metadata: {
        properties: {
          value: { type: "string" },
          thumbnail: { type: "string" },
          // Empty default leaves the trigger button auto-sized; a bare
          // number is treated as px (see renderer / onAfterRendering).
          width: { type: "string", defaultValue: "" },
          height: { type: "string", defaultValue: "" },
          autoplay: { type: "boolean", defaultValue: true },
          facingMode: { type: "string" },
          deviceId: { type: "string" },
        },
        events: {
          OnPhoto: {
            allowPreventDefault: true,
            parameters: {
              photo: {
                type: "string",
              },
            },
          },
          // Fired when the trigger button is pressed (the backend binds it
          // via the `press` attribute, the same way as OnPhoto).
          press: {
            allowPreventDefault: true,
            parameters: {},
          },
        },
      },

      // Returns true when a photo was taken, false when it could not be (so
      // the caller can keep the dialog open and let the status line explain).
      capture() {
        const video = /** @type {HTMLVideoElement | null} */ (
          document.getElementById(`${this.getId()}-video`)
        );
        const canvas = /** @type {HTMLCanvasElement | null} */ (
          document.getElementById(`${this.getId()}-canvas`)
        );
        if (!video || !canvas) return false;

        const videoWidth = video.videoWidth;
        const videoHeight = video.videoHeight;
        // The camera may not have delivered a frame yet (Capture pressed too
        // early, or the stream failed): videoWidth/Height are 0, which would
        // make the canvas 0-sized and drawImage() throw an InvalidStateError.
        if (!videoWidth || !videoHeight) {
          this._setStatus("Camera not ready yet - no frame captured.");
          Lib.logError("CameraPicture: camera not ready, no frame to capture");
          return false;
        }
        canvas.width = videoWidth;
        canvas.height = videoHeight;

        const ctx = canvas.getContext("2d", _CTX_2D_OPTS);
        if (!ctx) return false;
        ctx.drawImage(video, 0, 0, videoWidth, videoHeight);

        // Full-resolution JPEG (quality 0.85) for the value, plus a small
        // thumbnail (max width _THUMB_W) at lower quality for previews.
        let resultb64;
        try {
          resultb64 = canvas.toDataURL("image/jpeg", 0.85);
        } catch (e) {
          this._setStatus("Could not read the captured image.");
          Lib.logError("CameraPicture: canvas toDataURL failed", e);
          return false;
        }

        // videoWidth is guaranteed non-zero here (the guard above returns
        // early when it is falsy), so no divide-by-zero fallback is needed.
        const thumbH = Math.round((videoHeight * _THUMB_W) / videoWidth);
        const thumbCanvas = document.createElement("canvas");
        thumbCanvas.width = _THUMB_W;
        thumbCanvas.height = thumbH;
        const thumbCtx = thumbCanvas.getContext("2d", _CTX_2D_OPTS);
        if (thumbCtx) thumbCtx.drawImage(canvas, 0, 0, _THUMB_W, thumbH);

        let thumbB64 = "";
        try {
          thumbB64 = thumbCanvas.toDataURL("image/jpeg", 0.7);
        } catch (e) {
          Lib.logError("CameraPicture: thumb toDataURL failed", e);
        }

        if (Lib.isDestroyed(this)) return false;
        // the renderer draws neither - written without invalidating
        // (AGENTS.md rule 10), the binding still carries them to the model
        this.setProperty("value", resultb64, true);
        this.setProperty("thumbnail", thumbB64, true);
        // the user may take a while in the dialog: a roundtrip that started
        // meanwhile (a push, a timer tick) dropped the photo's event on its
        // busy guard - it waits for that one instead
        this._cancelFire?.();
        this._cancelFire = CcLib.fireWhenIdle(this, () =>
          this.fireOnPhoto({ photo: resultb64 }),
        );
        this._stopCamera();
        return true;
      },

      _stopCamera() {
        // Stop every track of the active stream so the OS frees the camera.
        if (this._stream) {
          for (const track of this._stream.getTracks()) track.stop();
        }
        this._stream = null;
        const video = /** @type {HTMLVideoElement | null} */ (
          document.getElementById(`${this.getId()}-video`)
        );
        if (video) video.srcObject = null;
      },

      onPicture() {
        if (this._oScanDialog?.isOpen()) return;
        if (!this._oScanDialog) {
          // Visible status line inside the dialog so the user is told what is
          // happening (starting, ready, or why the camera stays black).
          this._oStatus = new Text().addStyleClass(
            "sapUiSmallMarginBegin sapUiSmallMarginTop",
          );
          const id = this.getId();
          this._oScanDialog = new Dialog({
            title: "Device Photo Function",
            contentWidth: "640px",
            contentHeight: "480px",
            horizontalScrolling: false,
            verticalScrolling: false,
            stretch: true,
            afterClose: () => this._stopCamera(),
            content: [
              this._oStatus,
              new HTML({
                id: `${id}PictureContainer`,
                // playsinline + muted are required for autoplay of a live
                // stream on iOS/Safari; min-height keeps the preview visible
                // even if the dialog content box does not give it a height;
                // the tag must be explicitly closed or the parser mangles it.
                content: `<video style="width:100%;height:100%;min-height:60vh;object-fit:contain;background:#000;" playsinline muted${this.getAutoplay() ? " autoplay" : ""} id="${id}-video"></video>`,
              }),
              new Button({
                text: "Capture",
                // Keep the dialog open when the capture failed so the status
                // line stays visible to explain why.
                press: () => {
                  if (this.capture()) this._oScanDialog.close();
                },
              }),
              new HTML({
                content: `<canvas hidden id="${id}-canvas" style="overflow:auto"></canvas>`,
              }),
            ],
            endButton: new Button({
              text: "Cancel",
              press: () => {
                this._stopCamera();
                this._oScanDialog.close();
              },
            }),
          });
        }

        this._setStatus("Starting camera...");

        // which opening of the dialog this is - a stream may only be kept
        // by the opening that asked for it (see the guard after getUserMedia)
        const openSeq = (this._openSeq = (this._openSeq || 0) + 1);

        this._oScanDialog.attachEventOnce("afterOpen", async () => {
          if (Lib.isDestroyed(this)) return;
          const video = /** @type {HTMLVideoElement | null} */ (
            document.getElementById(`${this.getId()}-video`)
          );
          if (!video) {
            this._setStatus("Camera preview element not found.");
            Lib.logError(
              "CameraPicture: video element not found after dialog open",
            );
            return;
          }
          const facingMode = this.getProperty("facingMode");
          const deviceId = this.getProperty("deviceId");
          const options = {
            video: { width: { ideal: 1920 }, height: { ideal: 1080 } },
          };
          if (deviceId) options.video.deviceId = deviceId;
          if (facingMode) options.video.facingMode = { exact: facingMode };

          try {
            const md = navigator.mediaDevices;
            if (!md?.getUserMedia) {
              this._setStatus(
                "Camera not available - a secure (HTTPS) connection is required.",
              );
              Lib.logError("CameraPicture: mediaDevices API not available");
              return;
            }
            const stream = await md.getUserMedia(options);
            if (!stream) return;
            // Guard: during the getUserMedia await the control could have
            // been destroyed, or the user could have closed the dialog
            // (Cancel/afterClose). In both cases afterClose's _stopCamera()
            // has already run with no stream to stop, so release the camera
            // here instead of leaving it active. The same for a stream of an
            // EARLIER opening: cancelled and reopened while the consent prompt
            // was pending, both requests resolve into the open dialog, and
            // the later one replaced this._stream - _stopCamera( ) then never
            // reached the first stream, and the camera stayed on.
            if (
              Lib.isDestroyed(this) ||
              !this._oScanDialog?.isOpen() ||
              openSeq !== this._openSeq
            ) {
              for (const t of stream.getTracks()) t.stop();
              return;
            }
            this._stream = stream;
            // the dialog's markup is built at the first opening: the
            // attribute it got then is not what `autoplay` says now - set
            // at every opening, before the stream arrives
            const autoplay = this.getAutoplay();
            video.autoplay = autoplay;
            video.srcObject = stream;
            this._setStatus("Camera ready - press Capture to take a photo.");
            // Some browsers do not honour the autoplay attribute for a
            // srcObject stream - start playback explicitly, unless the app
            // switched autoplay off
            if (autoplay) {
              try {
                await video.play();
              } catch (e) {
                Lib.logError("CameraPicture: video.play() failed", e);
              }
            }
          } catch (error) {
            this._setStatus(
              `Camera unavailable: ${error.name || "Error"} - ${error.message}`,
            );
            Lib.logError("CameraPicture: getUserMedia failed", error);
          }
        });
        this._oScanDialog.open();
      },

      // Update the status line inside the camera dialog, if it exists.
      _setStatus(message) {
        if (Lib.isAlive(this._oStatus)) {
          this._oStatus.setText(message);
        }
      },

      exit() {
        this._stopCamera();
        this._cancelFire?.();
        if (this._oButton) this._oButton.destroy();
        if (this._oScanDialog) this._oScanDialog.destroy();
      },

      // sap.m.Button has no height property, so apply it to the DOM here.
      onAfterRendering() {
        const h = this.getHeight();
        const dom = this._oButton?.getDomRef();
        if (h && dom) dom.style.height = toCssSize(h);
      },

      renderer: {
        apiVersion: 2,
        render(oRm, oControl) {
          if (!oControl._oButton) {
            oControl._oButton = new Button({
              icon: "sap-icon://camera",
              text: "Camera",
              // Pressing the trigger notifies the backend (press event, when
              // bound) and opens the local camera dialog.
              //
              // press is declared allowPreventDefault, so firePress( )
              // returns false when a handler vetoed it - and a veto means
              // "do not do the default thing", which here is opening the
              // camera. Opening it anyway made the declaration a lie: an
              // app could not stop the dialog, only be told afterwards.
              press: () => {
                if (oControl.firePress()) oControl.onPicture();
              },
            });
          }
          oControl._oButton.setWidth(toCssSize(oControl.getWidth()));
          // a DOM root of its own around the inner button (which is no
          // aggregation): without one, UI5 could not find this control
          // again to re-render it - a model change of visible or width
          // never reached the screen
          oRm.openStart("span", oControl);
          oRm.openEnd();
          oRm.renderControl(oControl._oButton);
          oRm.close("span");
        },
      },
    });
    return Env.ownClass(CameraPicture);
  },
);
