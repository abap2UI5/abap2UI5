sap.ui.define(
  [
    "sap/ui/core/Control",
    "sap/m/Button",
    "sap/ui/unified/FileUploader",
    "sap/m/HBox",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/cc/lib",
  ],
  (Control, Button, FileUploader, HBox, Lib, Env, CcLib) => {
    "use strict";

    // File picker: wraps sap.ui.unified.FileUploader plus an optional
    // Upload button. The chosen file is read as a base64 data URL into
    // `value` and handed to the backend via the `upload` event - either
    // when the button is pressed or, with checkDirectUpload, right after
    // the file was selected.
    const FileUploaderControl = Control.extend("z2ui5.cc.FileUploader", {
      metadata: {
        aggregations: {
          _content: {
            type: "sap.m.HBox",
            multiple: false,
            visibility: "hidden",
          },
        },
        properties: {
          value: {
            type: "string",
            defaultValue: "",
          },
          path: {
            type: "string",
            defaultValue: "",
          },
          // No `tooltip` property: sap.ui.core.Element already declares
          // `tooltip` as an aggregation (altType string) and ships
          // setTooltip/getTooltip, and ManagedObjectMetadata only generates
          // an accessor for a property when the prototype has none - so a
          // property of that name got the INHERITED aggregation setter, its
          // value landed in the aggregation, and the getProperty("tooltip")
          // the sync read stayed "" forever. The inherited aggregation is
          // the tooltip; _syncControls forwards it as a string.
          fileType: {
            type: "string",
            defaultValue: "",
          },
          placeholder: {
            type: "string",
            defaultValue: "",
          },
          buttonText: {
            type: "string",
            defaultValue: "",
          },
          style: {
            type: "string",
            defaultValue: "",
          },
          uploadButtonText: {
            type: "string",
            defaultValue: "Upload",
          },
          enabled: {
            type: "boolean",
            defaultValue: true,
          },
          icon: {
            type: "string",
            defaultValue: "sap-icon://browse-folder",
          },
          iconOnly: {
            type: "boolean",
            defaultValue: false,
          },
          buttonOnly: {
            type: "boolean",
            defaultValue: false,
          },
          multiple: {
            type: "boolean",
            defaultValue: false,
          },
          // `visible` is inherited from sap.ui.core.Control - same type,
          // same default; a redeclaration here was dead metadata
          checkDirectUpload: {
            type: "boolean",
            defaultValue: false,
          },
          // The largest file read, in megabytes - the unit of the inner
          // sap.ui.unified.FileUploader, which gets it too. 0 reads every
          // file, as before. A file is read into `value` as a data URL and
          // travels in the roundtrip body: a 400 MB video froze the tab
          // building a ~540 MB string, and the ICF refused the request with
          // no word the app could act on. A bigger file is not read; the
          // control fires fileSizeExceed and the backend decides.
          maximumFileSize: {
            type: "float",
            defaultValue: 0,
          },
        },

        events: {
          // a selected file over maximumFileSize, not read - one event each
          fileSizeExceed: {
            parameters: {
              fileName: { type: "string" },
              fileSize: { type: "float" },
            },
          },
          // a selected file whose ending is not in fileType, not read -
          // the inner sap.ui.unified.FileUploader's event under its own
          // name (spelling included), with its parameters: fileType for a
          // wrong ending, mimeType for a wrong MIME type
          typeMissmatch: {
            parameters: {
              fileName: { type: "string" },
              fileType: { type: "string" },
              mimeType: { type: "string" },
            },
          },
          upload: {
            allowPreventDefault: true,
            parameters: {},
          },
        },
      },

      // `value` holds ONE file and every upload event is one roundtrip. With
      // `multiple` the inner control hands over every selected file, and only
      // files[0] was ever read - the rest were dropped without a word. The
      // sequential read queue is CcLib.readFilesInTurn (cc/UploadSetExt uses
      // the same one): all this control keeps is what to do with a file that
      // finished reading.
      _readFiles(selected) {
        const files = CcLib.withinFileSize(
          selected,
          this.getProperty("maximumFileSize"),
          (file) =>
            this.fireFileSizeExceed({
              fileName: file.name,
              fileSize: file.size / (1024 * 1024),
            }),
        );
        if (!files.length) return;
        if (!this._reader) {
          this._reader = CcLib.readFilesInTurn(
            this,
            "FileUploader",
            (_, result) => {
              // the renderer draws nothing from `value` - write it without
              // invalidating (AGENTS.md rule 10); the binding still sees it
              this.setProperty("value", result, true);
              this.fireUpload();
            },
          );
        }
        this._reader.add(files);
      },

      // A path can also come from the model or a completed upload. Only
      // the matching, unconsumed browser selection can be read.
      _canUpload() {
        return Boolean(
          this.getProperty("enabled") &&
          this._pendingFiles?.length &&
          this.getProperty("path") === this._pendingPath,
        );
      },

      _clearSelection() {
        this._pendingFiles = null;
        this._pendingPath = "";
        this.oUploadButton?.setEnabled(false);
        this.setProperty("path", "");
      },

      // Hand the remembered selection to the queue and FORGET it: the same
      // set must only be read once. Pressing Upload a second time without
      // picking a new file queued it again, so every file reached the
      // backend twice.
      _uploadPendingFiles() {
        if (!this._canUpload()) return;
        const files = this._pendingFiles;
        this._pendingFiles = null;
        this.oUploadButton?.setEnabled(false);
        this._readFiles(files);
      },

      exit() {
        if (this._oHBox) this._oHBox.destroy();
        if (this._reader) this._reader.cancel();
      },

      // Build the inner controls ONCE and update their properties per
      // render - the renderer used to create (and destroy) all three on
      // every pass, which violates the "renderers stay cheap and free of
      // visible side effects" rule (core/Lib.js) and threw away the inner
      // file input's selection and focus on every roundtrip that re-
      // rendered the view. Create-once is the cc/CameraPicture pattern.
      // checkDirectUpload changes the STRUCTURE (upload button yes/no), so a
      // toggle of it is the one case that rebuilds.
      _ensureControls(directUpload) {
        if (this._oHBox && this._builtDirectUpload === directUpload) return;
        if (this._oHBox) this._oHBox.destroy();
        this._builtDirectUpload = directUpload;
        this.oUploadButton = null;

        if (!directUpload) {
          // No `text` in the settings object: a string setting is read as
          // binding syntax, so an uploadButtonText with braces ("Upload
          // {file}") became a binding and one with an unbalanced { threw out
          // of the constructor. _syncControls sets it through the setter,
          // which takes the value as it is, right after this build.
          this.oUploadButton = new Button({
            enabled: false,
            press: () => this._uploadPendingFiles(),
          });
        }

        // uploadOnChange stays false in BOTH modes. Direct upload means "read
        // the file as soon as it is picked", not the inner control's own
        // HTTP upload: with uploadOnChange true and no uploadUrl it POSTed
        // every selected file to the PAGE's URL (a multipart request the
        // ICF node answered with the app's GET page, a file of any size
        // sent for nothing) and only its uploadComplete started the read.
        // The file travels as `value` with the upload event's roundtrip,
        // like in button mode - so change reads it right away.
        this.oFileUploader = new FileUploader({
          uploadOnChange: false,
          // the browser fires no change when the file chosen is the one
          // the input already holds: picking the same file again (after a
          // failed upload, or a file edited meanwhile) did nothing at all.
          // The inner control clears its input on each click then.
          sameFilenameAllowed: true,
          change: (oEvent) => {
            // Remember the selected files from the event's public "files"
            // parameter (the inner file input is private API). They are
            // consumed by the upload button press or, in direct-upload
            // mode, right here.
            const files = oEvent.getParameter("files");
            this._pendingFiles = files ? Array.from(files) : [];
            const value = oEvent.getSource().getProperty("value");
            this._pendingPath = value;
            this.setProperty("path", value);
            if (directUpload) this._uploadPendingFiles();
            else this.oUploadButton?.setEnabled(this._canUpload());
          },
          // maximumFileSize is synced onto the inner control, which rejects
          // an oversized selection itself: it resets the input, fires its
          // own fileSizeExceed and no change - so _readFiles never sees the
          // file. Forward the event, or this control's fileSizeExceed
          // never fires.
          fileSizeExceed: (oEvent) => {
            this._clearSelection();
            this.fireFileSizeExceed({
              fileName: oEvent.getParameter("fileName"),
              fileSize: Number(oEvent.getParameter("fileSize")),
            });
          },
          // the same for fileType: the inner control rejects a file of
          // another ending itself (resets the input, fires typeMissmatch
          // and no change) - without the forward the selection just
          // vanished and the app heard nothing
          typeMissmatch: (oEvent) => {
            this._clearSelection();
            this.fireTypeMissmatch({
              fileName: Lib.toText(oEvent.getParameter("fileName")),
              fileType: Lib.toText(oEvent.getParameter("fileType")),
              mimeType: Lib.toText(oEvent.getParameter("mimeType")),
            });
          },
        });

        this._oHBox = new HBox().addItem(this.oFileUploader);
        if (this.oUploadButton) {
          this._oHBox.addItem(this.oUploadButton);
        }
        // The children need a parent to inherit the model and propagate
        // invalidation. Merely rendering an unowned HBox leaves Upload
        // visibly disabled after a selection even though its property changed.
        this.setAggregation("_content", this._oHBox, true);
      },

      // Push the current property values into the inner controls - cheap,
      // and UI5 only invalidates them when a value actually changed.
      _syncControls() {
        const u = this.oFileUploader;
        // the inherited Element aggregation, as a string: a TooltipBase
        // instance has one parent and must not be re-parented into the
        // inner control (see the metadata comment on the missing property)
        u.setTooltip(this.getTooltip_AsString());
        u.setIcon(this.getProperty("icon"));
        u.setIconOnly(this.getProperty("iconOnly"));
        u.setButtonOnly(this.getProperty("buttonOnly"));
        u.setButtonText(this.getProperty("buttonText"));
        u.setStyle(this.getProperty("style"));
        u.setFileType(this.getProperty("fileType"));
        u.setVisible(this.getProperty("visible"));
        u.setMultiple(this.getProperty("multiple"));
        u.setEnabled(this.getProperty("enabled"));
        u.setValue(this.getProperty("path"));
        u.setPlaceholder(this.getProperty("placeholder"));
        u.setMaximumFileSize(this.getProperty("maximumFileSize") || undefined);
        if (this.oUploadButton) {
          this.oUploadButton.setText(this.getProperty("uploadButtonText"));
          this.oUploadButton.setEnabled(this._canUpload());
        }
      },

      renderer: {
        apiVersion: 2,
        render(oRm, oControl) {
          oControl._ensureControls(oControl.getProperty("checkDirectUpload"));
          oControl._syncControls();
          // UI5 rerenders this control by its own DOM id when path changes.
          oRm.openStart("div", oControl);
          oRm.openEnd();
          oRm.renderControl(oControl._oHBox);
          oRm.close("div");
        },
      },
    });
    return Env.ownClass(FileUploaderControl);
  },
);
