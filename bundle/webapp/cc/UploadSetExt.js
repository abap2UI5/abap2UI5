sap.ui.define(
  [
    "sap/ui/core/Control",
    "z2ui5/core/Lib",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/Env",
    "z2ui5/cc/lib",
  ],
  (Control, Lib, ViewSlots, Env, CcLib) => {
    "use strict";

    // Invisible companion control for a sap.m.upload.UploadSet (referenced
    // via uploadSetId): reads every added file as a base64 data URL into
    // the bindable fileData/fileName/... properties and reports removals,
    // so the backend receives the file content without an upload endpoint
    // (and switches the target's instantUpload off when it has none - see
    // _noInstantUpload).
    const UploadSetExt = Control.extend("z2ui5.cc.UploadSetExt", {
      metadata: {
        properties: {
          uploadSetId: {
            type: "string",
          },
          fileData: {
            type: "string",
            defaultValue: "",
          },
          fileName: {
            type: "string",
            defaultValue: "",
          },
          mediaType: {
            type: "string",
            defaultValue: "",
          },
          fileSize: {
            type: "string",
            defaultValue: "",
          },
          removedFileName: {
            type: "string",
            defaultValue: "",
          },
          checkInit: {
            type: "boolean",
            defaultValue: false,
          },
        },
        events: {
          change: {
            allowPreventDefault: true,
            parameters: {},
          },
          remove: {
            allowPreventDefault: true,
            parameters: {},
          },
        },
      },

      init() {
        this._unhook = CcLib.hookCallback(
          this,
          "onAfterRendering",
          "setControl",
        );
      },
      exit() {
        this._unhook();
        this._detach();
        if (this._reader) this._reader.cancel();
      },

      // The handlers setControl put on the TARGET upload set, taken off
      // again: a companion destroyed while its target survives used to
      // leave them on the target for good (cc/MultiInputExt has the same
      // pair). Optional-chained: the removal handler is only attached on
      // UI5 >= 1.83, and the target may be gone already.
      _detach() {
        const uploadSet = this._target;
        this._target = null;
        if (!uploadSet || Lib.isDestroyed(uploadSet)) return;
        if (this._onItemAdded) {
          uploadSet.detachAfterItemAdded?.(this._onItemAdded);
        }
        if (this._onItemRemoved) {
          uploadSet.detachAfterItemRemoved?.(this._onItemRemoved);
        }
        this._onItemAdded = null;
        this._onItemRemoved = null;
      },

      // The properties hold ONE file, and each change starts one roundtrip.
      // UploadSet fires afterItemAdded once per file of a multi-select, in
      // one synchronous loop: every reader used to start at once, each
      // onload overwrote the properties and fired change, and the busy guard
      // (View1.eB) dropped every change but the first - three files picked,
      // one arrived. CcLib.readFilesInTurn owns that queue (cc/FileUploader
      // uses the same one); what stays here is only what one finished file
      // does to the bindable properties.
      _readFile(file) {
        if (!this._reader) {
          this._reader = CcLib.readFilesInTurn(
            this,
            "UploadSetExt",
            (f, result) => {
              // suppressed invalidation: the control renders nothing, and
              // the binding write the backend reads happens either way
              this.setProperty("fileData", result, true);
              this.setProperty("fileName", f.name, true);
              this.setProperty("mediaType", f.type, true);
              this.setProperty("fileSize", String(f.size), true);
              this.fireChange();
            },
          );
        }
        this._reader.add([file]);
      },

      // A file over the target's maxFileSize (megabytes, the UploadSet's own
      // limit, which fires its fileSizeExceeded for it) is not read: read
      // anyway it went into fileData as a data URL and into the roundtrip
      // body, whatever its size.
      onItemAdded(oEvent) {
        const item = oEvent.getParameter("item");
        // an UploadSetItem without getFileObject (an older UI5 release)
        // hands over nothing to read - said, as the missing afterItemRemoved
        // is, instead of a file the user picked and nothing ever happening
        if (item && typeof item.getFileObject !== "function") {
          Lib.logError(
            "UploadSetExt: this UI5 release's UploadSetItem has no getFileObject, the added file is not read",
          );
          return;
        }
        const file = item?.getFileObject();
        if (!file) return;
        const max = this._target?.getMaxFileSize?.() || 0;
        if (!CcLib.withinFileSize([file], max).length) return;
        // ... and so is a file the upload set refuses for another of its
        // restrictions (fileTypes, mediaTypes, maxFileNameLength). Its Upload
        // button filters by file type, a file DROPPED on the set comes
        // through: the set marks the item, fires fileTypeMismatch and never
        // uploads it - read here all the same, an .exe dropped on a set for
        // PDFs reached the backend. isRestricted is public from 1.98 on;
        // below that only the size is checked.
        if (item.isRestricted?.()) {
          Lib.logError(
            `UploadSetExt: '${file.name}' breaks a restriction of the upload set - not read`,
          );
          return;
        }
        this._readFile(file);
      },

      onItemRemoved(oEvent) {
        const name = oEvent.getParameter("item")?.getFileName?.() ?? "";
        this.setProperty("removedFileName", name, true);
        this.fireRemove();
      },

      // The twin of cc/FileUploader's uploadOnChange: false. UploadSet's
      // instantUpload defaults to true, and right after afterItemAdded it
      // POSTs the file to uploadUrl (UploadSet._processNewFileObjects, 1.71
      // on) - which an upload set read through this companion does not
      // have: the request went to "null" relative to the page, the whole
      // file crossed the network for nothing and the item ended as failed,
      // while the file travels in the roundtrip body anyway. Switched off
      // only when the target has no endpoint of its own - no uploadUrl and
      // no uploader - so an app that does upload somewhere keeps doing so.
      _noInstantUpload(uploadSet) {
        if (!uploadSet.getInstantUpload?.()) return;
        if (uploadSet.getUploadUrl?.() || uploadSet.getUploader?.()) return;
        uploadSet.setInstantUpload(false);
      },

      renderer: Lib.EMPTY_RENDERER,
      setControl() {
        // Once claimed there is nothing left to do - skip the target lookup
        // (byIdOfOwner walks the parent chain on every roundtrip) entirely.
        if (this.getProperty("checkInit")) return;
        const uploadSet = ViewSlots.byIdOfOwner(
          this,
          this.getProperty("uploadSetId"),
        );
        if (!CcLib.claimOnce(this, uploadSet)) return;
        try {
          // the bound handlers are kept for exit( )'s detach - see _detach
          this._target = uploadSet;
          this._onItemAdded = this.onItemAdded.bind(this);
          uploadSet.attachAfterItemAdded(this._onItemAdded);
          this._noInstantUpload(uploadSet);
          // afterItemRemoved is @since 1.83; below that, adds keep working
          // and the gap is reported instead of failing the whole setup
          // (beforeItemRemoved is no substitute - it fires before the
          // confirm dialog and would report cancelled removals)
          if (uploadSet.attachAfterItemRemoved) {
            this._onItemRemoved = this.onItemRemoved.bind(this);
            uploadSet.attachAfterItemRemoved(this._onItemRemoved);
          } else {
            Lib.logError(
              "UploadSetExt: afterItemRemoved needs UI5 >= 1.83, removals will not be reported",
            );
          }
        } catch (e) {
          Lib.logError(
            `UploadSetExt.setControl: setup failed for uploadSetId '${this.getProperty("uploadSetId")}'`,
            e,
          );
        }
      },
    });
    return Env.ownClass(UploadSetExt);
  },
);
