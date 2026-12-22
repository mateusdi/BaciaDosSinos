import http from 'node:http';
import {readFile} from 'node:fs/promises';
import {randomBytes} from 'node:crypto';
import {WebSocketServer} from 'ws';
const files={'/':['public/index.html','text/html'],'/game.js':['public/game.js','text/javascript'],'/addons/loaders/GLTFLoader.js':['node_modules/three/examples/jsm/loaders/GLTFLoader.js','text/javascript'],'/addons/utils/SkeletonUtils.js':['node_modules/three/examples/jsm/utils/SkeletonUtils.js','text/javascript'],'/addons/utils/BufferGeometryUtils.js':['node_modules/three/examples/jsm/utils/BufferGeometryUtils.js','text/javascript'],'/three.js':['node_modules/three/build/three.module.js','text/javascript']};
const server=http.createServer(async(req,res)=>{
  const pathname=new URL(req.url,'http://localhost').pathname;
  const file=files[pathname] || (/^\/(operador|operadora)\.glb$/.test(pathname)?['public'+pathname,'model/gltf-binary']:null);
  if(!file){res.writeHead(404).end();return}
  try{res.writeHead(200,{'Content-Type':file[1]}).end(await readFile(new URL(file[0],import.meta.url)))}catch{res.end()}
});
const sockets=new WebSocketServer({server,maxPayload:4096});
const rooms=new Map();
const send=(socket,data)=>socket.send(JSON.stringify(data));
const weapons=[{ammo:30,damage:34,interval:125},{ammo:12,damage:42,interval:320},{ammo:6,damage:20,interval:620}];
function maze(){
  const walls=[[-61,0,2,124],[61,0,2,124],[0,-61,120,2],[0,61,120,2]];
  for(let x=-48;x<=48;x+=12)for(let z=-48;z<=48;z+=12){
    if((Math.abs(x+z)/12)%3===0)continue;
    const horizontal=Math.random()<.5;
    walls.push([x,z,horizontal?9:1.2,horizontal?1.2:9]);
  }
  return walls;
}
const collision=(walls,x,z,r)=>walls.some(([a,b,w,d])=>Math.abs(x-a)<w/2+r&&Math.abs(z-b)<d/2+r);
function broadcast(room,data){for(const p of room.players.values())send(p.socket,data)}
function lobby(room){broadcast(room,{type:'lobby',code:room.code,mode:room.mode,host:room.host,players:[...room.players.values()].map(p=>[p.id,p.name])})}
function rayBox(p,dx,dz,[x,z,w,d]){
  let low=0,high=100;
  for(const [o,v,min,max] of [[p.x,dx,x-w/2,x+w/2],[p.z,dz,z-d/2,z+d/2]]){
    if(Math.abs(v)<1e-8){if(o<min||o>max)return Infinity;continue}
    const a=(min-o)/v,b=(max-o)/v;
    low=Math.max(low,Math.min(a,b));high=Math.min(high,Math.max(a,b));
  }
  return high>=low?low:Infinity;
}
function shoot(room,p,now){
  const gun=weapons[p.slot];
  if(!p.input.fire||!p.ammo[p.slot]||now<p.next||p.reload)return;
  p.next=now+gun.interval;p.ammo[p.slot]--;
  const dx=-Math.sin(p.yaw),dz=-Math.cos(p.yaw);
  let limit=Math.min(95,...room.walls.map(w=>rayBox(p,dx,dz,w))),victim;
  for(const target of room.players.values()){
    if(target.team===p.team||target.hp<=0)continue;
    const x=target.x-p.x,z=target.z-p.z,along=x*dx+z*dz;
    const y=1.62+Math.tan(p.pitch)*along;
    if(along>0&&along<limit&&y>=0&&y<=1.85&&Math.abs(x*dz-z*dx)<.43){limit=along;victim=target}
  }
  if(victim)victim.hp=Math.max(0,victim.hp-gun.damage*(1.62+Math.tan(p.pitch)*limit>1.55?2:1));
  broadcast(room,{type:'shot',id:p.id,hit:Boolean(victim),x:p.x,z:p.z,egg:p.slot===2,dx,dz,limit,pitch:p.pitch});
}
function leave(p){const room=p.room;if(!room)return;room.players.delete(p.id);p.room=null;if(!room.players.size){rooms.delete(room.code);return}if(room.host===p.id)room.host=room.players.keys().next().value;lobby(room)}
sockets.on('connection',socket=>{
  const p={id:randomBytes(8).toString('hex'),socket,name:'Visitante'};
  send(socket,{type:'id',id:p.id});
  socket.on('error',()=>socket.close());
  socket.on('close',()=>leave(p));
  socket.on('message',raw=>{
    let m;try{m=JSON.parse(raw)}catch{return}if(!m||typeof m!=='object')return;
    if(m.type==='create'||m.type==='join'){
      const mode=[1,2,5].includes(m.mode)?m.mode:1;
      const code=m.type==='create'?randomBytes(4).toString('hex'):String(m.code).trim().toLowerCase();
      const room=m.type==='create'?{code,mode,host:p.id,players:new Map(),phase:'lobby'}:rooms.get(code);
      if(!room||room.phase!=='lobby'||room.players.size>=20){send(socket,{type:'error',message:'Sala indispon?vel'});return}
      leave(p);rooms.set(code,room);p.room=room;p.name=String(m.name||'Visitante').trim().slice(0,24)||'Visitante';room.players.set(p.id,p);lobby(room);return
    }
    const room=p.room;if(!room)return;
    if(m.type==='leave'){leave(p);return}
    if(m.type==='start'&&p.id===room.host&&room.phase==='lobby'){
      const count=room.players.size, teams=Math.max(2,Math.ceil(count/room.mode));
      if(count<2){send(socket,{type:'error',message:'Convide pelo menos mais um jogador'});return}
      room.walls=maze();room.phase='live';room.end=Date.now()+180000;let i=0;
      for(const player of room.players.values()){
        const team=i%teams,theta=team*2*Math.PI/teams;
        let x=Math.sin(theta)*54,z=Math.cos(theta)*54;
        const offset=Math.floor(i/teams)*1.6;x+=Math.cos(theta)*offset;z-=Math.sin(theta)*offset;
        if(collision(room.walls,x,z,.45)){x=Math.sin(theta)*56;z=Math.cos(theta)*56}
        Object.assign(player,{team,x,z,yaw:Math.atan2(x,z),pitch:0,hp:100,slot:0,ammo:weapons.map(gun=>gun.ammo),next:0,reload:0,input:{},last:0});i++;
      }
      broadcast(room,{type:'start',walls:room.walls,end:room.end});return
    }
    if(m.type==='voice'&&room.phase==='live'){
      const peer=room.players.get(m.to);
      if(peer&&peer!==p&&peer.team===p.team)send(peer.socket,{type:'voice',from:p.id,signal:m.signal});
      return;
    }
    if(m.type!=='input'||room.phase!=='live'||p.hp<=0)return;
    if(!Number.isFinite(m.yaw)||!Number.isFinite(m.pitch))return;
    p.yaw=m.yaw%(Math.PI*2);p.pitch=Math.max(-1.3,Math.min(1.3,m.pitch));
    if(Number.isInteger(m.slot)&&weapons[m.slot]&&p.slot!==m.slot){p.slot=m.slot;p.reload=0;p.next=Math.max(p.next,Date.now()+250)}
    if(m.reload&&!p.reload&&p.ammo[p.slot]<weapons[p.slot].ammo)p.reload=Date.now()+1450;
    p.input=m;p.last=Date.now();
  });
});
setInterval(()=>{
  const now=Date.now();
  for(const room of rooms.values()){
    if(room.phase!=='live')continue;
    for(const p of room.players.values()){
      if(!p.hp)continue;
      if(p.reload&&now>=p.reload){p.ammo[p.slot]=weapons[p.slot].ammo;p.reload=0}
      if(now-p.last>300)continue;
      const dx=Number(Boolean(p.input.right))-Number(Boolean(p.input.left)),dz=Number(Boolean(p.input.back))-Number(Boolean(p.input.forward));
      const step=(p.input.walk?2.5:5.4)/30/Math.max(1,Math.hypot(dx,dz));
      const x=p.x+(dx*Math.cos(p.yaw)+dz*Math.sin(p.yaw))*step,z=p.z+(-dx*Math.sin(p.yaw)+dz*Math.cos(p.yaw))*step;
      if(!collision(room.walls,x,p.z,.4))p.x=x;
      if(!collision(room.walls,p.x,z,.4))p.z=z;
      shoot(room,p,now);
    }
    const living=new Set([...room.players.values()].filter(p=>p.hp>0).map(p=>p.team));
    if(living.size<=1||now>=room.end){
      room.phase='lobby';broadcast(room,{type:'end',winner:living.size===1?[...living][0]:null});lobby(room);continue
    }
    const players=[...room.players.values()];
    for(const p of players)send(p.socket,{type:'state',x:p.x,z:p.z,hp:p.hp,team:p.team,ammo:p.ammo[p.slot],reload:!!p.reload,players:players.filter(q=>q!==p&&(q.team===p.team||Math.hypot(q.x-p.x,q.z-p.z)<48)).map(q=>[q.id,q.x,q.z,q.yaw,q.hp,q.team])});
  }
},1000/30).unref();
server.listen(Number(process.env.PORT||8080),process.env.HOST||'127.0.0.1',()=>console.log('Bacia T?tica online'));
