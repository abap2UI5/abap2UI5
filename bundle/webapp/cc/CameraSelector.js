sap.ui.define(
  [
    "sap/m/ComboBox",
    "sap/ui/core/Item",
    "sap/m/ComboBoxRenderer",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
  ],
  (ComboBox, Item, ComboBoxRenderer, Lib, Env) => {
    "use strict";
    // ComboBox pre-filled with the device's cameras (video inputs) so the
    // user can pick which one the CameraPicture control should use.
    const CameraSelector = ComboBox.extend("z2ui5.cc.CameraSelector", {
      // init() is a UI5 lifecycle listener and must not return a value, so it
      // cannot be async - kick off the (async) device enumeration separately.
      //
      // The list is read again whenever the dropdown opens (loadItems) and
      // when the browser reports a device change: before the page has the
      // camera permission, a browser lists each camera with an EMPTY id and
      // label, and granting it (CameraPicture's getUserMedia) fires no
      // devicechange in Chromium - read once in init, the selector kept
      // one blank entry for good, and picking it handed "" on as the
      // default camera.
      init() {
        ComboBox.prototype.init.call(this);
        this._onDeviceChange = () => this._loadCameras();
        navigator.mediaDevices?.addEventListener?.(
          "devicechange",
          this._onDeviceChange,
        );
        this.attachLoadItems?.(this._onDeviceChange);
        this._loadCameras();
      },

      exit() {
        navigator.mediaDevices?.removeEventListener?.(
          "devicechange",
          this._onDeviceChange,
        );
        ComboBox.prototype.exit?.call(this);
      },

      async _loadCameras() {
        try {
          const md = navigator.mediaDevices;
          if (!md?.enumerateDevices) return;
          const devices = await md.enumerateDevices();
          // The ComboBox may have been destroyed during the await.
          if (!devices || Lib.isDestroyed(this)) return;
          // Only video inputs are relevant - and only the ones the browser
          // names: an empty id is a camera listed before the permission
          const cameras = devices
            .filter((d) => d.kind === "videoinput" && d.deviceId)
            .map((d) => ({ key: d.deviceId, text: d.label || d.deviceId }));
          // rebuilt only when the list changed: every open of the dropdown
          // reads it again, and destroying the items clears the selected
          // key (and the value typed into the field) for nothing
          if (!this._sameCameras(cameras)) {
            const selected = this.getSelectedKey?.();
            this.destroyItems?.();
            for (const camera of cameras) {
              // through the setters: a label handed over as a setting is
              // read as binding syntax ("Integrated Camera {front}" lost
              // its {front})
              const item = new Item();
              item.setKey(camera.key);
              item.setText(camera.text);
              this.addItem(item);
            }
            if (selected) this.setSelectedKey?.(selected);
          }
        } catch (err) {
          Lib.logError("CameraSelector: enumerateDevices failed", err);
        } finally {
          // addItem (unlike insertItem) does not tell the ComboBoxBase the
          // loadItems event was answered: without this its
          // bProcessingLoadItemsEvent stayed set for good - loadItems never
          // fired again (an empty list stayed empty after the permission),
          // the queued open never ran and the busy indicator stuck
          if (!Lib.isDestroyed(this) && this.bProcessingLoadItemsEvent) {
            this.onItemsLoaded?.();
          }
        }
      },

      // whether the items are already exactly these cameras, in this order
      _sameCameras(cameras) {
        const items = this.getItems?.() || [];
        return (
          items.length === cameras.length &&
          items.every(
            (item, i) =>
              item.getKey?.() === cameras[i].key &&
              item.getText?.() === cameras[i].text,
          )
        );
      },

      renderer: ComboBoxRenderer,
    });
    return Env.ownClass(CameraSelector);
  },
);
