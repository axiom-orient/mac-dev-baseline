/* Select a preset shipped by the current installation of Apple Terminal.
 * The mac-dev front end owns operation locking and receipt binding.
 * This helper does not export, import, copy across Macs, or launch Terminal.
 */
ObjC.import("Foundation"); ObjC.import("CoreFoundation"); ObjC.import("AppKit");

function run(args) {
  const mode=args[0], target=args[1], receipt=args[2], domain="com.apple.Terminal";
  const table="Window Settings", def="Default Window Settings", start="Startup Window Settings";
  const keys=[table,def,start];
  const resources="/System/Applications/Utilities/Terminal.app/Contents/Resources/Initial Settings";
  const require=(ok,msg)=>{if(!ok)throw Error(msg);};
  const nil=x=>!x || (typeof x.isNil==="function" && x.isNil());
  const obj=(d,k)=>{if(d===null)return null;const v=d.objectForKey($(k));return nil(v)?null:v;};
  const box=x=>x===null?null:$(x);
  const same=(a,b)=>a===null?b===null:b!==null&&!!a.isEqual(b);
  function readDictionary(path) {
    const d=$.NSDictionary.dictionaryWithContentsOfFile($(path));
    require(!nil(d),"Apple Terminal preset layout not available; no changes.");
    return d;
  }
  const dir=$.NSFileManager.defaultManager.contentsOfDirectoryAtPathError($(resources),null);
  require(!nil(dir),"Apple Terminal preset directory unavailable; no changes.");
  const presets=new Map();
  for(const item of dir.js){
    const file=item.js;
    if(!file.endsWith(".terminal"))continue;
    const d=readDictionary(resources+"/"+file),n=obj(d,"name"),type=obj(d,"type");
    require(n!==null&&n.isKindOfClass($.NSString)&&n.js.length>0&&!/[\x00-\x1f\x7f]/.test(n.js)&&
      type!==null&&type.js==="Window Settings"&&!presets.has(n.js)&&
      ["CommandString","RunCommandAsShell","WorkingDirectory","CustomCommand"].every(k=>obj(d,k)===null),
      "Unverified Apple Terminal preset metadata; no changes.");
    presets.set(n.js,d);
  }
  require(presets.size>0,"No shipped Apple Terminal presets found; no changes.");
  function presetTable(){
    const d=$.NSMutableDictionary.alloc.init;
    presets.forEach((v,k)=>d.setObjectForKey(v,$(k)));
    return d;
  }
  function suite(dom,test) {
    const keyDomain=$(dom),user=$.kCFPreferencesCurrentUser,host=$.kCFPreferencesAnyHost;
    return {
      get(k){const v=ObjC.castRefToObject($.CFPreferencesCopyValue($(k),keyDomain,user,host));return nil(v)?null:v;},
      set(k,v){
        $.CFPreferencesSetValue($(k),v===null?null:ObjC.castObjectToRef(v),keyDomain,user,host);
        require(!!$.CFPreferencesSynchronize(keyDomain,user,host),"Preference sync failed.");
        require(same(this.get(k),v),"Preference readback failed.");
      },
      canWrite(){
        return test || (Number($.NSRunningApplication.runningApplicationsWithBundleIdentifier($(domain)).count)===0&&
          keys.every(k=>!$.NSUserDefaults.standardUserDefaults.objectIsForcedForKeyInDomain($(k),keyDomain)));
      }
    };
  }
  const real=suite(domain,false), name=o=>o===null?null:o.js;
  function snapshot(io){
    const s={};
    for(const k of keys)s[k]=io.get(k);
    require(s[table]===null||s[table].isKindOfClass($.NSDictionary),"Invalid profile table; no changes.");
    for(const k of [def,start])require(s[k]===null||s[k].isKindOfClass($.NSString),"Invalid profile selection; no changes.");
    return s;
  }
  function stock(t,n){return presets.has(n)&&same(obj(t,n),presets.get(n));}
  function label(s,v){
    const n=name(v);
    if(n===null)return "unset";
    return stock(s[table],n)?n:"custom or unverified (name hidden)";
  }
  function plan(io,requested){
    require(presets.has(requested),"Choose an exact preset from: ./mac-dev terminal presets");
    const before=snapshot(io),fresh=keys.every(k=>before[k]===null);
    if(!fresh) {
      if(!stock(before[table],requested))return {status:"HOLD: requested preset is missing, edited, or unverified",before};
      if(![def,start].every(k=>stock(before[table],name(before[k]))))
        return {status:"HOLD: a current preset is missing, edited, or custom; preserved",before};
      if([def,start].every(k=>name(before[k])===requested))return {status:"ALREADY",before};
    }
    if(!io.canWrite())return {status:"HOLD: Terminal is running or settings are managed",before};
    return {status:"READY",before,target:requested,fresh};
  }
  function note(p){
    return {schema:3,preset:p.target,previousDefault:name(p.before[def]),previousStartup:name(p.before[start]),fresh:p.fresh};
  }
  function entry(id){return "./mac-dev terminal restore "+id;}
  function guarded(io,expected,attempted){
    return (k,v)=>{
      require(io.canWrite(),"Terminal opened or settings became managed.");
      const now=snapshot(io);
      require(keys.every(x=>same(now[x],expected[x])),"Terminal preferences changed during operation.");
      attempted(); io.set(k,v);expected[k]=v;
    };
  }
  function apply(io,p,attempted=()=>{}){
    require(p.status==="READY"&&io.canWrite(),"Preset is not eligible for writing.");
    const now=snapshot(io);
    require(keys.every(k=>same(now[k],p.before[k])),"Terminal changed since planning.");
    const put=guarded(io,now,attempted);
    if(p.fresh)put(table,presetTable());
    for(const k of [def,start])if(name(now[k])!==p.target)put(k,$(p.target));
    const final=snapshot(io);
    require(stock(final[table],p.target)&&[def,start].every(k=>name(final[k])===p.target),"Preset readback failed.");
  }
  function restore(io,r,attempted=()=>{}){
    require(r&&r.schema===3&&presets.has(r.preset)&&typeof r.fresh==="boolean"&&
      (r.fresh?(r.previousDefault===null&&r.previousStartup===null):
        [r.previousDefault,r.previousStartup].every(p=>presets.has(p))),"Unverified Terminal receipt; no changes.");
    require(io.canWrite(),"Terminal is running or settings are managed.");
    const now=snapshot(io),old={[def]:r.previousDefault,[start]:r.previousStartup};
    require([def,start].every(k=>name(now[k])===r.preset||name(now[k])===old[k]),"A selection was edited after apply; restore refused.");
    if(r.fresh){
      require(now[table]===null||same(now[table],presetTable()),"Terminal's profile table was edited; restore refused.");
      require(now[table]!==null||[def,start].every(k=>now[k]===null),"Terminal's profile table is missing; restore refused.");
    }else{
      require([r.preset,r.previousDefault,r.previousStartup].every(n=>stock(now[table],n)),"A referenced Apple preset changed; restore refused.");
    }
    const put=guarded(io,now,attempted);
    for(const k of [def,start])if(name(now[k])!==old[k])put(k,box(old[k]));
    if(r.fresh&&now[table]!==null)put(table,null);
    const final=snapshot(io);
    require([def,start].every(k=>name(final[k])===old[k])&&(!r.fresh||final[table]===null),"Restore readback failed.");
  }
  function diagnoseApply(io,p,r,id){
    let attempted=false;
    try{apply(io,p,()=>{attempted=true;});}catch(error){
      if(!attempted)throw Error("Apply refused before preference writes: "+error.message+". Receipt: "+id);
      let failure=null;
      try{restore(io,r);}catch(e){failure=e;}
      if(failure)throw Error("Apply failed; automatic rollback failed. Settings may be partially applied. Apply: "+error.message+"; rollback: "+failure.message+". Receipt retained. Retry: "+entry(id));
      throw Error("Apply failed; automatic rollback succeeded: "+error.message+". Receipt retained: "+id);
    }
  }
  function diagnoseRestore(io,r,id){
    let attempted=false;
    try{restore(io,r,()=>{attempted=true;});}catch(e){
      throw Error((attempted?"Restore failed; settings may be partially restored. ":"Restore refused before preference writes. ")+e.message+". Receipt retained. Retry: "+entry(id));
    }
  }
  function receiptID(){
    const id=(receipt||"").split("/").pop();
    require(/^theme3\.[A-Za-z0-9]{8}$/.test(id),"Use mac-dev with an authenticated Terminal receipt.");
    const home=$.NSProcessInfo.processInfo.environment.objectForKey($("HOME")).js;
    const root=home+"/Library/Application Support/MacDevBaseline-public-v1";
    require(receipt===root+"/"+id,"Use the mac-dev terminal front end; no direct writes.");
    ObjC.bindFunction("getppid",["int",[]]);
    const m=$.NSString.stringWithContentsOfFileEncodingError($(root+"/lock/terminal-request"),$.NSUTF8StringEncoding,null);
    require(!nil(m)&&m.js===mode+":"+id+":"+Number($.getppid()),"No matching active wrapper. No changes.");
    return id;
  }
  function save(r){
    require($(JSON.stringify(r)).writeToFileAtomicallyEncodingError($(receipt+"/theme.json"),true,$.NSUTF8StringEncoding,null),"Could not save the restore receipt before changing preferences.");
  }
  function load(){
    const raw=$.NSString.stringWithContentsOfFileEncodingError($(receipt+"/theme.json"),$.NSUTF8StringEncoding,null);
    require(!nil(raw),"Could not read Terminal receipt.");
    return JSON.parse(raw.js);
  }
  function test(){
    const first=presets.keys().next().value,second=[...presets.keys()].find(n=>n!==first);
    require(second!==undefined,"Need at least two Apple presets to qualify.");
    const memory=new Map();
    const io={get:k=>memory.has(k)?memory.get(k):null,set(k,v){if(v===null)memory.delete(k);else memory.set(k,v);},canWrite:()=>true};
    const demoID="theme3.A1B2C3D4";
    const fresh=plan(io,second),receipt1=note(fresh);
    diagnoseApply(io,fresh,receipt1,demoID);
    require(plan(io,second).status==="ALREADY","No-op was not preserved.");
    diagnoseRestore(io,receipt1,demoID);
    require(memory.size===0,"Fresh restore did not recover absent values.");
    const stockTable=presetTable(),reference=$(first);
    io.set(table,stockTable);io.set(def,reference);io.set(start,reference);
    const other=$.NSMutableDictionary.alloc.init;
    other.setObjectForKey($("Untouched"),$("name"));
    const withOther=stockTable.mutableCopy;withOther.setObjectForKey(other,$("Untouched"));
    io.set(table,withOther);
    const existing=plan(io,second),receipt2=note(existing);
    diagnoseApply(io,existing,receipt2,demoID);
    require(same(io.get(table),withOther),"An existing profile changed.");
    io.set(start,$("Unrelated user profile"));
    let refused=false;
    try{diagnoseRestore(io,receipt2,demoID);}catch(e){refused=e.message.includes("refused before preference writes");}
    require(refused&&name(io.get(start))==="Unrelated user profile","Conflicting manual edit was not preserved.");
    io.set(start,$(second));diagnoseRestore(io,receipt2,demoID);
    require(same(io.get(table),withOther)&&[def,start].every(k=>name(io.get(k))===first),"Existing presets did not restore.");
    const edited=(baseName)=>{
      const d=withOther.mutableCopy,p=presets.get(baseName).mutableCopy;
      p.setObjectForKey($(2.75),$("FontWidthSpacing"));d.setObjectForKey(p,$(baseName));return d;
    };
    for(const [n,expected] of [[first,"current preset"],[second,"requested preset"]]){
      const v=edited(n);io.set(table,v);
      require(plan(io,second).status.includes(expected)&&same(io.get(table),v)&&[def,start].every(k=>name(io.get(k))===first),"Edited stock preset did not block apply.");
    }
    io.set(table,null);
    require(plan(io,second).status.includes("requested preset"),"Explicit choices without a stored profile were not refused.");
    memory.clear();
    let unknown=false;
    try{plan(io,"not a shipped Apple preset");}catch(e){unknown=e.message.includes("exact preset");}
    require(unknown,"Unknown preset was accepted.");
    const held={...io,canWrite:()=>false};
    require(plan(held,second).status.includes("running or settings are managed"),"Running or managed policy did not hold.");
    const broken={get:io.get,canWrite:()=>true,set(k,v){
      if(k===start&&v!==null)throw Error("test startup update failure");
      if(k===def&&v===null)throw Error("test rollback update failure");
      io.set(k,v);
    }};
    const p=plan(broken,second),r=note(p);
    let outcome=false;
    try{diagnoseApply(broken,p,r,demoID);}catch(e){
      outcome=["automatic rollback failed","partially applied","test startup update failure","test rollback update failure",entry(demoID)].every(x=>e.message.includes(x));
    }
    require(outcome&&name(io.get(def))===second&&io.get(start)===null,"Double failure was not disclosed.");
    diagnoseRestore(io,r,demoID);
    require(memory.size===0,"Explicit restore did not recover partial apply.");
    apply(io,p);
    const failRestore={get:io.get,canWrite:()=>true,set(k,v){
      if(k===start&&v===null)throw Error("test restore update failure");
      io.set(k,v);
    }};
    let restoreOutcome=false;
    try{diagnoseRestore(failRestore,r,demoID);}catch(e){restoreOutcome=e.message.includes("partially restored")&&e.message.includes(entry(demoID));}
    require(restoreOutcome&&io.get(def)===null&&name(io.get(start))===second,"Partial restore was not disclosed.");
    diagnoseRestore(io,r,demoID);
    require(memory.size===0,"Recovery retry failed.");
    const native=suite("com.macdevbaseline.test."+$.NSUUID.UUID.UUIDString.js,true);
    const nativePlan=plan(native,second),nativeReceipt=note(nativePlan);
    require(nativePlan.fresh,"Unexpected preexisting test domain.");
    try{
      diagnoseApply(native,nativePlan,nativeReceipt,demoID);
      require(plan(native,second).status==="ALREADY","Native no-op not observed.");
      diagnoseRestore(native,nativeReceipt,demoID);
      require(keys.every(k=>native.get(k)===null),"Native restoration did not remove test keys.");
    }finally{for(const k of keys)native.set(k,null);}
    return "PASS Terminal: native isolated apply/no-op/restore; edited or missing current/target presets protected; custom profiles preserved; partial apply/rollback/restore diagnosed; retry recovered.";
  }
  if(mode==="presets")return [...presets.keys()].sort().join("\n");
  if(mode==="self-test")return test();
  if(mode==="audit"){
    const s=snapshot(real);
    return "Terminal: default="+label(s,s[def])+", startup="+label(s,s[start])+". Query eligible changes with ./mac-dev terminal plan <name>.";
  }
  if(mode==="plan")return plan(real,target).status;
  if(mode==="apply"){
    const id=receiptID(),p=plan(real,target);
    require(p.status==="READY",p.status);
    const r=note(p);save(r);diagnoseApply(real,p,r,id);
    return "Applied Apple preset: "+target+". Restore with "+entry(id);
  }
  if(mode==="restore"){
    const id=receiptID();diagnoseRestore(real,load(),id);
    return "Restored Terminal settings from "+id+".";
  }
  throw Error("Unknown Terminal command.");
}
