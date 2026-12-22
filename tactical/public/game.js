import * as T from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {clone} from 'three/addons/utils/SkeletonUtils.js';
const skins=[];
const loader=new GLTFLoader();
loader.load('/operadora.glb',g=>{skins[0]=g.scene},undefined,()=>{});
const $=id=>document.getElementById(id);
const ws=new WebSocket(location.origin.replace(/^http/,'ws'));
const send=data=>{if(ws.readyState===WebSocket.OPEN)ws.send(JSON.stringify(data))};
const renderer=new T.WebGLRenderer({antialias:false,powerPreference:'low-power'});
document.body.prepend(renderer.domElement);
const scene=new T.Scene(), camera=new T.PerspectiveCamera(74,1,.045,105);
camera.rotation.order='YXZ';
scene.add(camera);
scene.background=new T.Color(0x8895a0);
scene.fog=new T.FogExp2(0x8895a0,.021);
scene.add(new T.HemisphereLight(0xd5e8ff,0x5e5851,2.1));
const sun=new T.DirectionalLight(0xffead2,1.5);sun.position.set(8,16,5);scene.add(sun);
const floor=new T.Mesh(new T.PlaneGeometry(124,124),new T.MeshLambertMaterial({color:0x4d5359}));
floor.rotation.x=-Math.PI/2;scene.add(floor);
const cube=new T.BoxGeometry();
const gun=new T.Group();camera.add(gun);gun.position.set(.23,-.24,-.4);
function box(parent,color,x,y,z,w,h,d){
  const m=new T.Mesh(cube,new T.MeshLambertMaterial({color}));
  m.position.set(x,y,z);m.scale.set(w,h,d);parent.add(m);return m;
}
box(gun,0x292d31,0,0,-.11,.12,.14,.46);
const barrel=box(gun,0x181b20,0,.025,-.4,.049,.049,.24);
box(gun,0x444a50,0,-.105,-.14,.068,.16,.085);
box(gun,0x181b20,0,.09,-.17,.038,.039,.06);
box(gun,0x776655,.047,-.12,.065,.12,.12,.19);
const duck=new T.Group();gun.add(duck);
const plumage=new T.MeshLambertMaterial({color:0xf4c132});
function sphere(parent,mat,x,y,z,w,h,d){
  const mesh=new T.Mesh(new T.SphereGeometry(1,12,8),mat);
  mesh.position.set(x,y,z);mesh.scale.set(w,h,d);parent.add(mesh);return mesh;
}
sphere(duck,plumage,0,0,-.11,.13,.10,.20);
sphere(duck,plumage,0,.113,-.238,.073,.075,.077);
box(duck,0xff8133,0,.095,-.315,.085,.034,.079);
for(const side of [-1,1])box(duck,0x191919,side*.052,.131,-.277,.019,.02,.019);
function selectWeapon(next){slot=next;for(const part of gun.children)part.visible=part===duck?slot===2:slot!==2;barrel.visible=slot===0}
const eggs=[];
const eggGeo=new T.SphereGeometry(.08,8,6),eggMat=new T.MeshBasicMaterial({color:0xffedc9});
const dummy=new T.Object3D(), actors=new Map();
const bodyGeo=new T.CapsuleGeometry(.32,.65,4,8);
const blue=new T.MeshLambertMaterial({color:0x367c9a}), red=new T.MeshLambertMaterial({color:0x995242});
const fallbackHead=new T.SphereGeometry(.22,8,6);
const skinTone=new T.MeshLambertMaterial({color:0xba8866});
const mustache=new T.MeshLambertMaterial({color:0x332820});
const hat=new T.MeshLambertMaterial({color:0xc2652d});
function operator(team){
  const model=new T.Group();
  const jacket=new T.Mesh(bodyGeo,team);jacket.position.y=.73;model.add(jacket);
  for(const side of [-1,1]){
    box(model,0x2c3034,side*.16,.31,0,.26,.63,.27);
    box(model,0x323741,side*.36,.91,-.1,.16,.19,.38);
    sphere(model,mustache,side*.054,1.39,-.183,.076,.029,.044).rotation.z=side*.30;
  }
  const head=new T.Mesh(fallbackHead,skinTone);head.position.y=1.48;model.add(head);
  sphere(model,hat,0,1.62,.028,.232,.135,.232);
  box(model,0xc3a42a,.14,1.03,-.256,.08,.08,.038);
  return model;
}
let walls,id,roomCode='',state=null,yaw=0,pitch=0,slot=0,fire=false,reload=false,lastEnd=0,recoil=0,audio;
const desired=new T.Vector2();
let pos=new T.Vector2(), live=false;
const keys=new Set();
const resize=()=>{renderer.setPixelRatio(Math.min(devicePixelRatio,1.25)*Number($('quality').value));renderer.setSize(innerWidth,innerHeight);camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix()};
addEventListener('resize',resize);$('quality').onchange=resize;resize();
$('nick').value=localStorage.getItem('nick')||'';
$('code').value=new URLSearchParams(location.search).get('room')||'';
function enter(type){localStorage.setItem('nick',$('nick').value);send({type,name:$('nick').value,code:$('code').value,mode:Number($('mode').value)})}
$('create').onclick=()=>enter('create');
$('join').onclick=()=>enter('join');
$('start').onclick=()=>{activateAudio();send({type:'start'})};
$('leave').onclick=()=>{send({type:'leave'});$('room').hidden=true};
$('leaveGame').onclick=()=>{send({type:'leave'});endGame();$('room').hidden=true};
$('copy').onclick=async()=>{const url=new URL(location.href);url.searchParams.set('room',roomCode);try{await navigator.clipboard.writeText(url);$('message').textContent='Convite copiado'}catch{$('code').value=roomCode;$('message').textContent='Envie o código '+roomCode}};
function activateAudio(){audio??=new AudioContext();audio.resume()}
function clickSound(hit){
  if(!audio||audio.state!=='running')return;
  const osc=audio.createOscillator(),gain=audio.createGain(),now=audio.currentTime;
  osc.type=hit?'triangle':'sawtooth';
  osc.frequency.setValueAtTime(hit?630:130,now);osc.frequency.exponentialRampToValueAtTime(hit?410:42,now+.09);
  gain.gain.setValueAtTime(Number($('volume').value)*.25,now);gain.gain.exponentialRampToValueAtTime(.001,now+.13);
  osc.connect(gain).connect(audio.destination);osc.start();osc.stop(now+.14);
}
function lock(){if(!live)return;activateAudio();$('settings').hidden=true;renderer.domElement.requestPointerLock()}
$('resume').onclick=lock;
$('gear').onclick=()=>{document.exitPointerLock();$('settings').hidden=false};
renderer.domElement.onclick=()=>{if(!document.pointerLockElement)lock()};
document.addEventListener('pointerlockchange',()=>{
  if(!document.pointerLockElement){keys.clear();fire=false;if(live)$('settings').hidden=false}
});
addEventListener('blur',()=>{keys.clear();fire=false});
addEventListener('keydown',e=>{if(!document.pointerLockElement)return;keys.add(e.code);if(['Digit1','Digit2','Digit3'].includes(e.code)){selectWeapon(Number(e.code.at(-1))-1)}if(e.code==='KeyR')reload=true});
addEventListener('keyup',e=>keys.delete(e.code));
addEventListener('mousedown',e=>{if(e.button===0&&document.pointerLockElement)fire=true});
addEventListener('mouseup',e=>{if(e.button===0)fire=false});
addEventListener('mousemove',e=>{if(!document.pointerLockElement)return;const k=Number($('sensitivity').value)*.0014;yaw-=e.movementX*k;pitch=T.MathUtils.clamp(pitch-e.movementY*k,-1.3,1.3)});
setInterval(()=>{
  if(!live)return;
  send({type:'input',yaw,pitch,slot,fire,reload,forward:keys.has('KeyW'),back:keys.has('KeyS'),left:keys.has('KeyA'),right:keys.has('KeyD'),walk:keys.has('ShiftLeft')});
  reload=false;
},1000/30);
function buildMap(rows){
  if(walls){scene.remove(walls);walls.dispose();walls.material.dispose()}
  walls=new T.InstancedMesh(cube,new T.MeshLambertMaterial({color:0xffffff}),rows.length*2);
  rows.forEach(([x,z,w,d],i)=>{
    dummy.position.set(x,1.65,z);dummy.scale.set(w,3.3,d);dummy.updateMatrix();walls.setMatrixAt(i*2,dummy.matrix);walls.setColorAt(i*2,new T.Color(i%4===0?0x6d747b:0x899198));
    dummy.position.y=.22;dummy.scale.set(w+.035,.11,d+.035);dummy.updateMatrix();walls.setMatrixAt(i*2+1,dummy.matrix);walls.setColorAt(i*2+1,new T.Color(0x3b4551));
  });
  scene.add(walls);
}
function endGame(){closeVoice();live=false;state=null;document.exitPointerLock();$('hud').hidden=true;$('settings').hidden=true;$('lobby').hidden=false;for(const a of actors.values())scene.remove(a.mesh);actors.clear()}
ws.onclose=()=>{endGame();$('message').textContent='Conexão encerrada. Recarregue a página.'};
ws.onmessage=event=>{
  const m=JSON.parse(event.data);
  switch(m.type){
    case 'id':id=m.id;break;
    case 'error':$('message').textContent=m.message;break;
    case 'lobby':
      roomCode=m.code;$('room').hidden=false;$('start').hidden=m.host!==id;
      $('roster').textContent='Sala '+m.code+' · '+m.players.map(p=>p[1]).join(', ');break;
    case 'start':
      buildMap(m.walls);lastEnd=m.end;live=true;state=null;selectWeapon(0);
      $('lobby').hidden=true;$('hud').hidden=false;$('settings').hidden=false;break;
    case 'voice':handleVoice(m).catch(()=>{});break;
    case 'state':{
      if(!state){pos.set(m.x,m.z);yaw=Math.atan2(m.x,m.z);pitch=0}
      state=m;const seen=new Set();
      for(const [peer,x,z,angle,hp,team] of m.players){
        if(team===m.team&&micStream&&id<peer&&!voice.has(peer))offerVoice(peer).catch(()=>dropVoice(peer));
        if(!hp)continue;seen.add(peer);
        if(!actors.has(peer)){const skin=skins[parseInt(peer.slice(-1),16)%2];
          const mesh=skin?clone(skin):operator(team===m.team?blue:red);
          if(skin)mesh.scale.setScalar(1.84);
          mesh.position.set(x,0,z);
          if(team===m.team)box(mesh,0x61c8e7,0,skin?1.15:2.02,0,.15,.05,.15);scene.add(mesh);actors.set(peer,{mesh})}
        Object.assign(actors.get(peer),{x,z,angle});
      }
      for(const [peer,a] of actors)if(!seen.has(peer)){scene.remove(a.mesh);actors.delete(peer)}
      break;
    }
    case 'shot':if(m.egg){const mesh=new T.Mesh(eggGeo,eggMat);mesh.scale.y=1.35;scene.add(mesh);eggs.push({mesh,m,time:performance.now()})}if(m.id===id){recoil=1;clickSound(m.hit);if(m.hit){$('aim').style.color='#ff7676';setTimeout(()=>$('aim').style.color='',120)}}break;
    case 'end':endGame();$('message').textContent=m.winner===null?'Tempo esgotado':'Equipe '+(m.winner+1)+' venceu';break;
  }
};
renderer.setAnimationLoop(()=>{
  if(!live||!state)return;
  pos.lerp(desired.set(state.x,state.z),.44);
  camera.position.set(pos.x,1.62,pos.y);camera.rotation.set(pitch,yaw,0);
  gun.visible=state.hp>0;gun.position.z=-.4+recoil*.05;gun.rotation.x=-recoil*.1;
  recoil*=.73;
  for(const a of actors.values()){a.mesh.position.x+=(a.x-a.mesh.position.x)*.4;a.mesh.position.z+=(a.z-a.mesh.position.z)*.4;a.mesh.rotation.y=a.angle}
  const seconds=Math.max(0,Math.ceil((lastEnd-Date.now())/1000));
  $('info').textContent=state.hp>0?'Vida '+state.hp+'   |   '+['Fuzil','Pistola','Pato'][slot]+' '+state.ammo+'   |   Equipe '+(state.team+1)+'   |   '+seconds+'s':'Eliminado · Aguarde a próxima rodada';
  $('notice').textContent=state.reload?'Recarregando…':'';
  for(let i=eggs.length-1;i>=0;i--){
    const {mesh,m,time}=eggs[i],d=(performance.now()-time)*.1;
    mesh.position.set(m.x+m.dx*d,1.54+Math.tan(m.pitch)*d,m.z+m.dz*d);
    if(d>=m.limit){scene.remove(mesh);eggs.splice(i,1)}
  }
  renderer.render(scene,camera);
});

let micStream;
const voice=new Map();
function dropVoice(peer){const call=voice.get(peer);if(!call)return;call.pc.close();call.output.remove();voice.delete(peer)}
function closeVoice(){
  if(micStream){for(const track of micStream.getTracks())track.stop();micStream=null}
  for(const peer of voice.keys())dropVoice(peer);
  $('mic').textContent='🎙 Desligado';
}
$('mic').onclick=async()=>{
  if(micStream){closeVoice();return}
  try{
    const stream=await navigator.mediaDevices.getUserMedia({audio:{echoCancellation:true}});
    if(!live){for(const track of stream.getTracks())track.stop();return}
    micStream=stream;$('mic').textContent='🎙 Ligado';
    for(const peer of voice.keys())dropVoice(peer);
    for(const [peer,,,,,team] of state?.players||[])if(team===state.team)offerVoice(peer).catch(()=>dropVoice(peer));
  }catch{$('mic').textContent='🎙 Indisponível'}
};
function connection(peer){
  if(voice.has(peer))return voice.get(peer);
  const pc=new RTCPeerConnection({iceServers:[{urls:'stun:stun.l.google.com:19302'}]});
  const output=new Audio();output.autoplay=true;
  const call={pc,output,ice:[]};voice.set(peer,call);
  pc.ontrack=e=>{output.srcObject=e.streams[0];output.play().catch(()=>{})};
  pc.onicecandidate=e=>{if(e.candidate)send({type:'voice',to:peer,signal:{ice:e.candidate}})};
  const track=micStream?.getAudioTracks()[0];
  if(track)pc.addTrack(track,micStream);
  return call;
}
async function offerVoice(peer){
  const {pc}=connection(peer);await pc.setLocalDescription(await pc.createOffer());
  send({type:'voice',to:peer,signal:{sdp:pc.localDescription}});
}
async function handleVoice({from,signal}){
  if(!live||!signal)return;
  const call=connection(from),{pc}=call;
  if(signal.ice){if(pc.remoteDescription)await pc.addIceCandidate(signal.ice);else call.ice.push(signal.ice);return}
  if(!signal.sdp)return;
  if(signal.sdp.type==='offer'&&pc.signalingState!=='stable'&&id<from)return;
  await pc.setRemoteDescription(signal.sdp);
  for(const ice of call.ice.splice(0))await pc.addIceCandidate(ice);
  if(signal.sdp.type==='offer'){
    await pc.setLocalDescription(await pc.createAnswer());
    send({type:'voice',to:from,signal:{sdp:pc.localDescription}});
  }
}
