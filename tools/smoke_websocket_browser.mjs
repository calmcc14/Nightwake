// Node 22+; no third-party packages, no external URLs, no personal browser profile.
import assert from "node:assert/strict";
import {spawn} from "node:child_process";
import {createReadStream} from "node:fs";
import {mkdtemp,readFile,stat,writeFile} from "node:fs/promises";
import {createServer} from "node:http";
import {tmpdir} from "node:os";
import {extname,join,resolve} from "node:path";
import {setTimeout as wait} from "node:timers/promises";

const site=resolve(process.argv[2] || ".build-web-probe");
await stat(join(site,"index.html"));
const scratch=await mkdtemp(join(tmpdir(),"nightwake-web-"));
const browser=process.env.CHROME || (process.platform==="win32"
    ? "C:/Program Files/Google/Chrome/Application/chrome.exe" : "chromium");
const mime={".html":"text/html",".js":"text/javascript",".wasm":"application/wasm",".png":"image/png"};
const server=createServer(async(req,res)=>{
    let name=new URL(req.url,"http://localhost").pathname.slice(1) || "index.html";
    if(name==="favicon.ico") name="index.icon.png";
    if(!/^(?:index\.[\w.-]+|nes-controller\.js)$/.test(name)){res.writeHead(404).end();return;}
    const file=join(site,name);
    try{const s=await stat(file);res.writeHead(200,{"Content-Type":mime[extname(name)]||"application/octet-stream","Content-Length":s.size});createReadStream(file).pipe(res);}
    catch{res.writeHead(404).end();}
});
await new Promise((ok,fail)=>server.once("error",fail).listen(0,"127.0.0.1",ok));
let hostLog="",invite="";
const godot=process.env.GODOT || "godot";
const host=spawn(godot,["--headless","--path",".","res://tests/websocket_browser_probe.tscn","--","39188"],{windowsHide:true,env:{...process.env,APPDATA:join(scratch,"appdata")}});
host.stdout.on("data",data=>{hostLog+=data.toString();invite=hostLog.match(/PROBE_INVITE ([^\r\n]+)/)?.[1]||invite;});
host.stderr.on("data",data=>hostLog+=data.toString());
const chrome=spawn(browser,["--headless","--no-first-run","--disable-background-networking","--disable-extensions","--use-angle=swiftshader","--enable-unsafe-swiftshader","--window-size=1200,735","--remote-debugging-port=0","--user-data-dir="+scratch,"about:blank"],{windowsHide:true,stdio:"ignore"});
let failure,ws;
chrome.on("error",e=>failure=e);
try{
    let port;
    for(let i=0;i<120&&!port;i++){
        if(failure)throw failure;if(chrome.exitCode!==null)throw Error("Chrome exited early");
        try{port=(await readFile(join(scratch,"DevToolsActivePort"),"utf8")).split("\n")[0].trim();}catch{await wait(200);}
    }
    assert(port,"Chrome debugging did not start");
    const [tab]=await(await fetch("http://127.0.0.1:"+port+"/json/list")).json();
    ws=new WebSocket(tab.webSocketDebuggerUrl);await new Promise((ok,fail)=>{ws.onopen=ok;ws.onerror=fail;});
    const pending=new Map(),errors=[],loads=new Map();let id=0,browserOK=false;
    ws.onmessage=({data})=>{
        const e=JSON.parse(data);
        if(pending.has(e.id)){const [ok,fail]=pending.get(e.id);pending.delete(e.id);if(e.error)fail(Error(e.error.message));else ok(e.result);return;}
        if(e.method==="Runtime.exceptionThrown")errors.push(e.params.exceptionDetails.exception?.description||"JS exception");
        if(e.method==="Network.responseReceived"){
            const {url,status}=e.params.response;loads.set(new URL(url).pathname,status);
            if(status>=400)errors.push(status+" "+url);
        }
        if(e.method==="Runtime.consoleAPICalled"){
            const line=e.params.args.map(a=>a.value||a.description).join(" ");
            if(e.params.type==="error")errors.push(line);
            if(line.includes("PROBE_BROWSER_OK"))browserOK=true;
        }
    };
    const send=(method,params={})=>new Promise((ok,fail)=>{const key=++id;pending.set(key,[ok,fail]);ws.send(JSON.stringify({id:key,method,params}));});
    await Promise.all(["Runtime.enable","Network.enable","Page.enable"].map(x=>send(x)));
    for(let i=0;i<160&&!invite;i++){if(host.exitCode!==null)throw Error(hostLog);await wait(200);}
    assert(invite,"Host did not print a private WebSocket invite: "+hostLog);
    await send("Page.navigate",{url:"http://127.0.0.1:"+server.address().port+"/#"+encodeURIComponent(invite)});
    for(let i=0;i<600&&(!browserOK||!hostLog.includes("PROBE_HOST_OK"));i++){if(errors.length)break;await wait(250);}
    assert.deepEqual(errors,[],hostLog);
    assert(browserOK,"Browser never verified co-op flight and rewards: "+hostLog);
    assert(hostLog.includes("PROBE_HOST_OK"),"Native host never verified co-op flight and rewards: "+hostLog);
    console.log("PASS: actual Chromium Web build and native desktop TCP lobby verified room identity, authenticated friendship, and committed card trade, real co-op input and host-simulated movement, authoritative results and per-device persisted rewards (deterministic completion fixture).");
} finally {ws?.close();chrome.kill();host.kill();server.closeAllConnections();server.close();}
