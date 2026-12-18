// Tests our WebHID adapter without claiming access to physical hardware.
import { strict as assert } from "node:assert";
import { readFileSync } from "node:fs";
import vm from "node:vm";
const source = readFileSync(new URL("../docs/nes-controller.js",import.meta.url),"utf8");
function event(type,props={}) { return Object.assign(new Event(type),props); }
const win=new EventTarget(), doc=new EventTarget(), hid=new EventTarget(), native=[{index:0,id:"Xbox Pad",buttons:[]}];
doc.hasFocus=()=>true; doc.querySelector=()=>null; doc.hidden=false;
hid.getDevices=async()=>[]; let choices=[], status="";
hid.requestDevice=async()=>choices;
const nav={hid,getGamepads:()=>native.slice()};
vm.runInNewContext(source,{window:win,navigator:nav,document:doc,Event});
function device(side){const d=new EventTarget();return Object.assign(d,{vendorId:0x057e,productId:0x2007,productName:"NES Controller ("+side+")",opened:true});}
const request=()=>win.NightwakeNES.request(s=>status=s);
function report(p,face=2,hat=8){const buf=Uint8Array.of(face,0,hat);p.dispatchEvent(event("inputreport",{reportId:0x3f,data:new DataView(buf.buffer)}));}
const left=device("L"), right=device("R"); choices=[left,right];await request();
let pads=nav.getGamepads();assert.equal(pads[0],native[0]);assert.equal(pads.filter(Boolean).length,3);
report(left,2,0);assert.equal(pads[1].buttons[0].pressed,true);assert.equal(pads[1].buttons[12].pressed,true);assert.equal(pads[2].buttons[0].pressed,false);
doc.hidden=true;doc.dispatchEvent(new Event("visibilitychange"));report(left);assert.equal(pads[1].buttons[0].pressed,false);
doc.hidden=false;report(right);assert.equal(pads[2].buttons[0].pressed,true);win.dispatchEvent(new Event("blur"));assert.equal(pads[2].buttons[0].value,0);
hid.dispatchEvent(event("disconnect",{device:left}));assert.equal(nav.getGamepads().filter(Boolean).length,2);assert.equal(pads[1].connected,false);
const slow=device("L");slow.opened=false;let resolve;slow.open=()=>new Promise(ok=>resolve=ok);
choices=[slow];let waiting=request();await new Promise(ok=>setTimeout(ok,0));
hid.dispatchEvent(event("disconnect",{device:slow}));resolve();await waiting;assert.equal(nav.getGamepads().filter(Boolean).length,2);
slow.opened=true;await request();assert.equal(nav.getGamepads().filter(Boolean).length,3);assert.equal(status,"NES controller connected");
const navNoHid={getGamepads:()=>native};const orig=navNoHid.getGamepads;vm.runInNewContext(source,{navigator:navNoHid});assert.equal(navNoHid.getGamepads,orig);
console.log("PASS: two independent pads, HID reconnect race, tab visibility/blur, and non-WebHID fallback (simulated reports).");
