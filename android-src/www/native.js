/* Native Android layer: real scheduled notifications (work with app closed). */
(function(){
  var C=window.Capacitor;
  if(!C||!C.isNativePlatform||!C.isNativePlatform())return;
  var LN=(C.Plugins&&C.Plugins.LocalNotifications)||(C.registerPlugin&&C.registerPlugin('LocalNotifications'));
  if(!LN)return;
  window.__native=true;
  var A=window.__app||{};
  var calcTimes=A.calcTimes,FIVE=A.FIVE,NAMES=A.NAMES,loc=A.loc,salSt=A.salSt,optSt=A.optSt,toast=A.toast,render=A.render;
  var AB=window.AndroidBridge,AA=window.AdhanAlarm,aaCount=0;
  function muteUntil(){try{return (A.st&&A.st.muteUntil)||0}catch(e){return 0}}
  window.__clearNative=function(){try{LN.removeAllDeliveredNotifications()}catch(e){}};
  var perm='default';
  function ensureChannels(){
    return Promise.all([
      LN.deleteChannel({id:'prayer'}).catch(function(){}),
      LN.createChannel({id:'prayer2',name:'مواقيت الصلاة',description:'قوم صلي',importance:5,sound:'adhan2.mp3',vibration:true,visibility:1}),
      LN.createChannel({id:'calm',name:'تنبيهات هادئة',description:'قبل الأذان وقيام الليل والضحى والوتر',importance:4,sound:'calm.mp3',vibration:false,visibility:1}),
      LN.createChannel({id:'quiet',name:'بدون صوت (كتم)',description:'تنبيهات أثناء الكتم',importance:2,vibration:false,visibility:1}),
      LN.createChannel({id:'salawat',name:'الصلاة على النبي',description:'تذكير',importance:4,vibration:false,visibility:1})
    ]).catch(function(){});
  }
  function refreshPerm(){return LN.checkPermissions().then(function(r){perm=r.display==='granted'?'granted':(r.display==='denied'?'denied':'default');return perm}).catch(function(){return perm})}
  function request(){return LN.requestPermissions().then(function(r){perm=r.display==='granted'?'granted':'denied';return LN.checkExactNotificationSetting().then(function(s){if(s&&s.exact_alarm!=='granted'){return LN.changeExactNotificationSetting().catch(function(){})}}).catch(function(){}).then(function(){return perm})}).catch(function(){return perm})}
  function N(title,o){
    o=o||{};
    LN.schedule({notifications:[{id:900000+Math.floor(Math.random()*90000),title:title,body:o.body||'',channelId:/قوم صلي/.test(title)?'prayer2':'salawat',schedule:{at:new Date(Date.now()+700),allowWhileIdle:true}}]}).catch(function(){});
  }
  N.requestPermission=function(cb){return request().then(function(p){N.permission=p;if(cb)cb(p);return p})};
  Object.defineProperty(N,'permission',{get:function(){return perm},set:function(){},configurable:true});
  try{Object.defineProperty(window,'Notification',{value:N,configurable:true,writable:true})}catch(e){window.Notification=N}
  window.__refreshNotifPerm=refreshPerm;
  window.__nativePerms=function(){
    var r={};
    function b(f){try{return !!AB[f]()}catch(e){return undefined}}
    if(AB){r.overlay=b('canOverlay');r.battery=b('canBattery');r.mic=b('hasMic');r.exact=b('canExact')}
    return refreshPerm().then(function(p){r.notif=p;return r}).catch(function(){return r});
  };
  var MSG='اللهم صل وسلم على نبينا محمد';
  var xc;
  function schedule(){
    if(typeof calcTimes!=='function')return Promise.resolve(0);
    try{
      if(AB){
        AB.setMuteUntil(String(muteUntil()));
        var l0=loc(),la=[],n0=Date.now();
        for(var di=0;di<14;di++){var dd0=new Date(n0+di*864e5);dd0.setHours(12,0,0,0);var tt0=calcTimes(dd0,l0.lat,l0.lng);
          if(!(A.optSt&&A.optSt().prayer===false))FIVE.forEach(function(k){var ms=tt0[k].getTime();if(ms>n0+5000)la.push([ms,k])})}
        if(AA){var la2=la.map(function(x){return [x[0],x[1],NAMES[x[1]]||'']});aaCount=AA.schedule(JSON.stringify(la2))}else{AB.setLaunchAlarms(JSON.stringify(la))}
      }
    }catch(e){}
    return refreshPerm().then(function(p){
      if(p!=='granted')return 0;
      return ensureChannels().then(function(){return LN.getPending()}).then(function(pend){
        var ids=(pend.notifications||[]).filter(function(n){return n.id<900000}).map(function(n){return {id:n.id}});
        return ids.length?LN.cancel({notifications:ids}):null;
      }).then(function(){
        var l=(typeof loc==='function')?loc():{lat:30.0444,lng:31.2357};
        var S=(typeof salSt==='function')?salSt():{on:true,min:30};
        var now=Date.now(),list=[],id=1;
        for(var i=0;i<14;i++){
          var d=new Date(now+i*864e5);d.setHours(12,0,0,0);
          var t=calcTimes(d,l.lat,l.lng);
          if(!aaCount&&!(typeof optSt==='function'&&optSt().prayer===false))FIVE.forEach(function(k){
            if(t[k].getTime()>now+5000)list.push({id:id++,title:'قوم صلي',body:'حان الآن موعد صلاة '+NAMES[k]+'. اللي في إيدك يستنى.',channelId:'prayer2',schedule:{at:t[k],allowWhileIdle:true}});
          });
        }
        var O=(typeof optSt==='function')?optSt():{pre:true,qiyam:true,duha:true,witr:true},cid=500;
        for(var i2=0;i2<14;i2++){
          var dd=new Date(now+i2*864e5);dd.setHours(12,0,0,0);
          var t0=calcTimes(dd,l.lat,l.lng),dn=new Date(dd.getTime()+864e5),t1=calcTimes(dn,l.lat,l.lng);
          if(O.pre)FIVE.forEach(function(k){var at=new Date(t0[k].getTime()-15*60000);if(at.getTime()>now+5000)list.push({id:cid++,title:'اقتربت صلاة '+NAMES[k],body:'باقي ١٥ دقيقة على أذان '+NAMES[k]+'. استعد للصلاة.',channelId:'calm',schedule:{at:at,allowWhileIdle:true}})});
          if(O.duha){var du=new Date(t0.sunrise.getTime()+25*60000);if(du.getTime()>now+5000)list.push({id:cid++,title:'صلاة الضحى',body:'دخل وقت صلاة الضحى. ركعتان أو أكثر.',channelId:'calm',schedule:{at:du,allowWhileIdle:true}})}
          if(O.witr){var wi=new Date(t0.isha.getTime()+60*60000);if(wi.getTime()>now+5000)list.push({id:cid++,title:'الوتر',body:'لا تنم قبل أن توتر.',channelId:'calm',schedule:{at:wi,allowWhileIdle:true}})}
          if(A.extraAlerts){var ex=A.extraAlerts(dd),xi;for(xi=0;xi<ex.length;xi++){if(ex[xi].at.getTime()>now+5000)list.push({id:600000+(xc=(typeof xc==='number'?xc+1:0)),title:ex[xi].title,body:ex[xi].body,channelId:'calm',schedule:{at:ex[xi].at,allowWhileIdle:true}})}}
          if(O.qiyam){var q=new Date(t0.maghrib.getTime()+(t1.fajr.getTime()-t0.maghrib.getTime())*2/3);if(q.getTime()>now+5000)list.push({id:cid++,title:'قيام الليل',body:'دخل الثلث الأخير من الليل. وقت الدعاء والقيام.',channelId:'calm',schedule:{at:q,allowWhileIdle:true}})}
        }
        if(S.on){
          var per=Math.floor(14*60/S.min)+1,days=Math.max(1,Math.min(14,Math.floor((440-list.length)/per))),sid=1000;
          for(var j=0;j<days;j++){
            var d0=new Date();d0.setDate(d0.getDate()+j);d0.setHours(8,0,0,0);
            for(var tt=d0.getTime();tt<=d0.getTime()+14*3600e3;tt+=S.min*60000){
              if(tt>now+5000)list.push({id:sid++,title:'صلّ على النبي ﷺ',body:MSG,channelId:'salawat',schedule:{at:new Date(tt),allowWhileIdle:true}});
            }
          }
        }
        var mu=muteUntil();if(mu>now)list.forEach(function(n){if(n.schedule.at.getTime()<mu)n.channelId='quiet'});
        return LN.schedule({notifications:list}).then(function(){return list.length});
      });
    }).catch(function(){return 0});
  }
  window.__scheduleNative=schedule;
  (function askOverlay(){
    if(!AB)return;var ok=false;try{ok=AB.canOverlay()}catch(e){return}
    if(ok)return;try{if(localStorage.getItem('wird.ovask'))return}catch(e){}
    if(document.getElementById('intro')||document.getElementById('namedlg')||!A.st||A.st.name===undefined){setTimeout(askOverlay,1500);return}
    try{localStorage.setItem('wird.ovask','1')}catch(e){}
    if(confirm('عشان شاشة «قوم صلي» تظهر لوحدها وقت الصلاة حتى وإنت بتستخدم الموبايل، محتاج إذن «الظهور فوق التطبيقات الأخرى». تفتح الإعدادات؟')){try{AB.openOverlaySettings()}catch(e){}}
  })();

  /* ===== Fajr/adhan alarm: status, test button, battery and maker instructions ===== */
  window.__nativeAdhanPlaying=function(){try{return !!(AA&&AA.isPlaying())}catch(e){return false}};
  window.__nativeAdhanStop=function(){try{if(AA)AA.stop()}catch(e){}};
  function brandHelp(b){
    b=b||'';
    if(/xiaomi|redmi|poco/.test(b))return ['شاومي / ريدمي / بوكو','١) اضغط «إعدادات الشركة» وفعّل «التشغيل التلقائي» للتطبيق.','٢) من إعدادات التطبيق > توفير البطارية، اختار «بدون قيود».','٣) افتح الأخيرة (Recent) واسحب التطبيق لتحت واضغط على القفل 🔒 عشان ما يتقفلش.'];
    if(/oppo|realme|oneplus/.test(b))return ['أوبو / ريلمي / ون بلس','١) اضغط «إعدادات الشركة» وفعّل «التشغيل التلقائي» أو «السماح بالنشاط في الخلفية».','٢) من البطارية اختار «السماح بالنشاط في الخلفية» للتطبيق.','٣) في الأخيرة اسحب كارت التطبيق لتحت واضغط قفل 🔒.'];
    if(/vivo|iqoo/.test(b))return ['فيفو','١) اضغط «إعدادات الشركة» وفعّل «التشغيل التلقائي».','٢) من البطارية > استهلاك الطاقة في الخلفية، اختار «السماح بالاستهلاك العالي».','٣) في الأخيرة اقفل كارت التطبيق بالقفل 🔒.'];
    if(/samsung/.test(b))return ['سامسونج','١) افتح الإعدادات > البطارية > حدود استخدام الخلفية.','٢) شيل التطبيق من «التطبيقات النائمة» و«التطبيقات النائمة بعمق» وضيفه في «تطبيقات لا تنام أبداً».','٣) شغّل «السماح بالنشاط في الخلفية» من معلومات التطبيق > البطارية.'];
    return ['موبايلك','١) من الإعدادات > التطبيقات > طريقك للجنة > البطارية اختار «بدون قيود».','٢) فعّل أي خيار اسمه «التشغيل التلقائي» أو «السماح بالنشاط في الخلفية» لو لقيته.','٣) في الأخيرة قفل كارت التطبيق لو الموبايل بيدعم.'];
  }
  function st(){try{return JSON.parse(AA.status())}catch(e){return {}}}
  function fmtT(ms){if(!ms)return '—';var d=new Date(ms);return d.toLocaleString('ar-EG',{weekday:'short',hour:'numeric',minute:'2-digit'})}
  function css(){
    if(document.getElementById('aadcss'))return;
    var c=document.createElement('style');c.id='aadcss';
    c.textContent='#aad{position:fixed;inset:0;z-index:2147483000;background:rgba(0,0,0,.55);display:flex;align-items:center;justify-content:center;padding:14px;direction:rtl}#aad .bx{background:var(--card,#fffdf8);color:var(--ink,#1c2a24);border-radius:20px;max-width:440px;width:100%;max-height:92vh;overflow:auto;padding:18px;box-shadow:0 10px 40px #0007;line-height:1.8}#aad h2{margin:0 0 6px;color:var(--green,#0f4c3a);font-size:21px}#aad .ln{display:flex;justify-content:space-between;gap:8px;padding:5px 0;border-bottom:1px solid var(--line,#e4dccb);font-size:15px}#aad .ok{color:#1d6b52;font-weight:700}#aad .no{color:#a33a2a;font-weight:700}#aad button{display:block;width:100%;margin:8px 0 0;padding:12px;border-radius:14px;border:0;font:inherit;font-size:16px;font-weight:700;background:var(--green,#0f4c3a);color:#fff}#aad button.alt{background:#efe6d2;color:var(--green,#0f4c3a)}#aad .hp{background:#f6f1e7;border-radius:12px;padding:10px 12px;margin-top:10px;font-size:14px}#aad .tm{margin-top:10px;padding:10px;border-radius:12px;background:#fff3d0;font-size:15px;display:none}';
    document.head.appendChild(c);
  }
  function closeD(){var d=document.getElementById('aad');if(d)d.remove();clearInterval(closeD.t)}
  window.__openAlarmDialog=function(){
    if(!AA)return;css();closeD();
    var d=document.createElement('div');d.id='aad';document.body.appendChild(d);
    function draw(){
      var s=st(),h=brandHelp(s.brand);
      function row(t,v,fix){return '<div class="ln"><span>'+t+'</span><span class="'+(v?'ok':'no')+'">'+(v?'تمام ✓':'ناقص ✗')+'</span></div>'}
      d.innerHTML='<div class="bx"><h2>منبه الأذان</h2><div style="font-size:14px;color:var(--mute,#66736c)">عشان الأذان يشتغل وقت الفجر والتطبيق مقفول.</div>'
       +row('الإشعارات',s.notif)+row('ظهور «قوم صلي» على القفل',s.fullscreen)+row('استثناء البطارية',s.battery)
       +'<div class="ln"><span>تنبيهات الصلاة المجدولة</span><span>'+(s.count||0)+' · الجاي '+fmtT(s.next)+'</span></div>'
       +'<button id="aat">⏰ جرّب المنبه دلوقتي</button><div class="tm" id="aatm"></div>'
       +(s.notif?'':'<button class="alt" id="aan">فعّل الإشعارات</button>')
       +(s.fullscreen?'':'<button class="alt" id="aaf">اسمح بالظهور على شاشة القفل</button>')
       +(s.battery?'':'<button class="alt" id="aab">اسمح للتطبيق يشتغل في الخلفية (البطارية)</button>')
       +'<div class="hp"><b>'+h[0]+'</b><br>'+h.slice(1).join('<br>')+'</div><button class="alt" id="aao">إعدادات الشركة (التشغيل التلقائي)</button><button class="alt" id="aac">إغلاق</button></div>';
      var $=function(i){return d.querySelector('#'+i)};
      $('aac').onclick=closeD;
      $('aao').onclick=function(){AA.openOemSettings()};
      if($('aab'))$('aab').onclick=function(){AA.openBatteryExemption()};
      if($('aaf'))$('aaf').onclick=function(){AA.openFullScreenSettings()};
      if($('aan'))$('aan').onclick=function(){request().then(function(p){if(p!=='granted')AA.openNotificationSettings();draw()})};
      $('aat').onclick=function(){
        var ms=+AA.testIn(60),tm=$('aatm');tm.style.display='block';
        tm.innerHTML='اتجدول منبه حقيقي. <b>اقفل التطبيق دلوقتي</b> (اسحبه من الأخيرة) وسيب الموبايل. الأذان هيشتغل بعد دقيقة تقريباً.';
        clearInterval(closeD.t);
      };
    }
    draw();
    d.addEventListener('click',function(e){if(e.target===d)closeD()});
    document.addEventListener('visibilitychange',function f(){if(!document.getElementById('aad')){document.removeEventListener('visibilitychange',f);return}if(!document.hidden)draw()});
  };
  (function addBtn(){
    setInterval(function(){
      var t=document.querySelector('[data-act="saltest"]');
      if(!t||document.getElementById('aabtn'))return;
      var b=document.createElement('button');b.id='aabtn';b.className='btn gold sm';b.textContent='⏰ منبه الأذان (تجربة)';
      b.addEventListener('click',function(){window.__openAlarmDialog()});
      t.parentNode.appendChild(b);
    },1200);
  })();
  (function askOnce(){
    if(!AA)return;try{if(localStorage.getItem('wird.alarmask2'))return}catch(e){return}
    if(document.getElementById('intro')||document.getElementById('namedlg')||!A.st||A.st.name===undefined||document.querySelector('.ovl')){setTimeout(askOnce,2500);return}
    try{if(!localStorage.getItem('wird.ovask')&&AB&&!AB.canOverlay()){setTimeout(askOnce,2500);return}}catch(e){}
    try{localStorage.setItem('wird.alarmask2','1')}catch(e){}
    var s=st();if(s.notif&&s.battery&&s.fullscreen)return;
    window.__openAlarmDialog();
  })();
  refreshPerm().then(function(){ensureChannels();schedule()});
  document.addEventListener('visibilitychange',function(){if(!document.hidden)schedule()});
  /* intercept the "enable in background" button and settings changes */
  document.addEventListener('click',function(e){
    var b=e.target.closest&&e.target.closest('button');if(!b||!b.dataset.act)return;
    var a=b.dataset.act;
    if(a==='pushon'){
      e.stopImmediatePropagation();e.preventDefault();
      request().then(function(p){
        if(p!=='granted'){toast('لازم تسمح بالإشعارات');return}
        return schedule().then(function(n){toast('تمام، التنبيه شغال حتى والتطبيق مقفول ('+n+' تنبيه مجدول)');var m=document.getElementById('pushmsg');if(m)m.textContent='التنبيه وهو مقفول مفعّل ✓';render(true)});
      });
    } else if(['saltog','salmin','geo','cairo'].indexOf(a)>=0){
      setTimeout(schedule,1500);
    } else if(a==='opt'||a==='setnotif'){setTimeout(schedule,800);
    } else if(a==='notif'){
      setTimeout(schedule,1500);
    }
  },true);
})();
