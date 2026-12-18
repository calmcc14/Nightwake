(() => {
  'use strict';

  if (!navigator.hid || !navigator.getGamepads) return;

  // Both NES pads use the same USB identifiers as the right Joy-Con.
  const filter = { vendorId: 0x057e, productId: 0x2007 };
  const sideOf = (name) => /\bNES Controller\s*\(([LR])\)/i.exec(name)?.[1].toUpperCase();
  const anonymousPad = (name) => /^Wireless Gamepad \(STANDARD GAMEPAD Vendor: 057e Product: 2007\)$/i.test(name);
  const nativeGamepads = navigator.getGamepads.bind(navigator);
  const controllers = new Map();
  const pending = new Map();

  function getGamepads() {
    const gamepads = Array.from(nativeGamepads());
    for (const { pad, browserIndex } of controllers.values()) {
      if (browserIndex != null) gamepads[browserIndex] = null;
      gamepads[pad.index] = pad;
    }
    return gamepads;
  }

  navigator.getGamepads = getGamepads;

  function notify(type, gamepad) {
    const event = new Event(type);
    Object.defineProperty(event, 'gamepad', { value: gamepad });
    window.dispatchEvent(event);
  }

  function findBrowserPad(entry, gamepads) {
    const claimed = new Set([...controllers.values()].map((controller) => controller.browserIndex));
    const available = gamepads.filter((pad) => pad && !claimed.has(pad.index));
    const named = available.find((pad) => sideOf(pad.id) === entry.side);
    if (named) return named;

    const anonymous = available.filter((pad) => anonymousPad(pad.id));
    const buttons = entry.pad.buttons;
    // Chromium on Windows can replace the NES name with "Wireless Gamepad".
    // Match the press as well as the shared product ID to avoid catching other Joy-Cons.
    const simultaneous = anonymous.filter((pad) => (
      (buttons[9].pressed && pad.buttons[9]?.pressed) ||
      ((buttons[0].pressed || buttons[1].pressed) && pad.buttons.slice(0, 4).some((button) => button.pressed))
    ));
    return simultaneous.length === 1 ? simultaneous[0] : undefined;
  }

  window.addEventListener('gamepaddisconnected', (event) => {
    if (!event.isTrusted) return;
    for (const entry of controllers.values()) {
      if (entry.browserIndex !== event.gamepad.index) continue;
      entry.browserIndex = null;
      event.stopImmediatePropagation();
      break;
    }
  }, true);

  function readReport({ reportId, data }, pad) {
    let face, system, directions, maskA, maskB, maskL, maskR;
    if (reportId === 0x3f && data.byteLength >= 3) {
      // Simple input encodes eight directions as positions around a hat switch.
      face = data.getUint8(0);
      system = data.getUint8(1);
      const hat = data.getUint8(2) & 0x0f;
      directions = [2, 6, 4, 5, 1, 9, 8, 10][hat] ?? 0;
      maskA = 0x02;
      maskB = 0x01;
      maskL = 0x10;
      maskR = 0x20;
    } else if ((reportId === 0x30 || reportId === 0x21) && data.byteLength >= 5) {
      // Full reports encode the D-pad as four independent bits.
      face = data.getUint8(2);
      system = data.getUint8(3);
      directions = data.getUint8(4);
      maskA = 0x08;
      maskB = 0x04;
      maskL = 0;
      maskR = 0x40;
    } else {
      return;
    }

    const inputs = [
      [0, face & maskA], [1, face & maskB],
      [4, maskL ? face & maskL : directions & 0x40], [5, face & maskR],
      [8, system & 0x01], [9, system & 0x02],
      [12, directions & 0x02], [13, directions & 0x01],
      [14, directions & 0x08], [15, directions & 0x04],
    ];
    for (const [index, mask] of inputs) {
      const button = pad.buttons[index];
      button.pressed = !!mask;
      button.value = mask ? 1 : 0;
    }
  }

  async function open(device, side, attempt) {
    if (!device.opened) await device.open();
    // A delayed open must not reconnect a physical pad that was unplugged.
    if (pending.get(device) !== attempt) return;
    const browserPads = Array.from(nativeGamepads());
    let index = browserPads.length;
    while ([...controllers.values()].some(({ pad }) => pad.index === index)) index++;

    const pad = {
      id: `Nintendo NES Controller (${side})`, index, mapping: 'nightwake-nes', connected: true,
      axes: [], buttons: Array.from({ length: 16 }, () => ({ pressed: false, value: 0 })),
    };
    const entry = { pad, side, browserIndex: null, read: (event) => {
      if (document.hidden || !document.hasFocus()) return;
      readReport(event, pad);
      if (entry.browserIndex != null) return;
      const original = findBrowserPad(entry, Array.from(nativeGamepads()));
      if (!original) return;
      entry.browserIndex = original.index;
      notify('gamepaddisconnected', original);
    } };
    const original = findBrowserPad(entry, browserPads);
    if (original) entry.browserIndex = original.index;
    controllers.set(device, entry);
    device.addEventListener('inputreport', entry.read);
    if (original) notify('gamepaddisconnected', original);
    notify('gamepadconnected', pad);
  }

  async function connect(device) {
    const side = sideOf(device.productName);
    if (device.vendorId !== filter.vendorId || device.productId !== filter.productId || !side) return false;
    if (controllers.has(device)) return true;
    if (pending.has(device)) return pending.get(device).promise;
    const attempt = {};
    pending.set(device, attempt);
    attempt.promise = open(device, side, attempt).then(() => controllers.has(device));
    try {
      return await attempt.promise;
    } finally {
      if (pending.get(device) === attempt) pending.delete(device);
    }
  }

  navigator.hid.addEventListener('disconnect', ({ device }) => {
    pending.delete(device);
    const entry = controllers.get(device);
    if (!entry) return;
    device.removeEventListener('inputreport', entry.read);
    controllers.delete(device);
    entry.pad.connected = false;
    notify('gamepaddisconnected', entry.pad);
  });
  navigator.hid.addEventListener('connect', ({ device }) => connect(device).catch(() => {}));
  function releaseButtons() {
    for (const { pad } of controllers.values()) {
      for (const button of pad.buttons) {
        button.pressed = false;
        button.value = 0;
      }
    }
  }
  window.addEventListener('blur', releaseButtons);
  document.addEventListener('visibilitychange', () => { if (document.hidden) releaseButtons(); });

  navigator.hid.getDevices().then((devices) => {
    for (const device of devices) connect(device).catch(() => {});
  }).catch(() => {});

  window.NightwakeNES = {
    async request(status) {
      try {
        const devices = await navigator.hid.requestDevice({ filters: [filter] });
        if (devices.length === 0) {
          status('Connect NES controller');
          return;
        }
        const matches = await Promise.all(devices.map(connect));
        status(matches.some(Boolean) ? 'NES controller connected' : 'Choose an NES Controller (L or R)');
      } catch {
        status('Could not connect. Try again.');
      } finally {
        document.querySelector('canvas')?.focus();
      }
    },
  };
})();
