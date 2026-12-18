// Node 22+; no third-party packages, no external URLs, no personal browser profile.
import assert from "node:assert/strict";
import {spawn} from "node:child_process";
import {createReadStream} from "node:fs";
import {mkdtemp,readFile,stat,writeFile} from "node:fs/promises";
import {createServer} from "node:http";
import {tmpdir} from "node:os";
import {extname,join,resolve} from "node:path";
import {setTimeout as wait} from "node:timers/promises";

const site=resolve(process.argv[2] || "docs");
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
    const pending=new Map(),errors=[],loads=new Map();let id=0;
    ws.onmessage=({data})=>{
        const e=JSON.parse(data);
        if(pending.has(e.id)){const [ok,fail]=pending.get(e.id);pending.delete(e.id);if(e.error)fail(Error(e.error.message));else ok(e.result);return;}
        if(e.method==="Runtime.exceptionThrown")errors.push(e.params.exceptionDetails.exception?.description||"JS exception");
        if(e.method==="Network.responseReceived"){
            const {url,status}=e.params.response;loads.set(new URL(url).pathname,status);
            if(status>=400)errors.push(status+" "+url);
        }
        if(e.method==="Runtime.consoleAPICalled"&&e.params.type==="error")errors.push(e.params.args.map(a=>a.value||a.description).join(" "));
    };
    const send=(method,params={})=>new Promise((ok,fail)=>{const key=++id;pending.set(key,[ok,fail]);ws.send(JSON.stringify({id:key,method,params}));});
    await Promise.all(["Runtime.enable","Network.enable","Page.enable"].map(x=>send(x)));
    await send("Page.navigate",{url:"http://127.0.0.1:"+server.address().port+"/"});
    let ready=false;
    for(let i=0;i<180;i++){
        const {result}=await send("Runtime.evaluate",{expression:"!!document.querySelector('canvas') && !document.querySelector('#status')"});
        if(result.value){ready=true;break;}if(errors.length)break;await wait(250);
    }
    assert.deepEqual(errors,[]);assert(ready,"Godot did not reach canvas startup");
    await wait(2000);
    for(const path of ["/index.wasm","/index.pck","/nes-controller.js"])assert.equal(loads.get(path),200,"Missing "+path);
    assert.deepEqual(errors,[]);
    const image=Buffer.from((await send("Page.captureScreenshot",{format:"png"})).data,"base64");
    await writeFile(join(scratch,"startup.png"),image);
    console.log("Chromium loaded engine, game pack, controller helper and canvas. Screenshot:",join(scratch,"startup.png"));
} finally {ws?.close();chrome.kill();server.closeAllConnections();server.close();}
