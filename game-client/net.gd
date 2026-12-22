extends RefCounted
var udp:=BaciaClient.new()
var seq:=0
var tick:=-1
var pending:Array[Dictionary]=[]
var pos:=Vector3.ZERO
var velocity:=Vector3.ZERO
var smooth_error:=Vector3.ZERO
var state:Dictionary={}
var header:=PackedByteArray()
var loot:Array[Dictionary]=[]
var effects:Array[Dictionary]=[]
var last_received:=0
var previous:=0

const HOST="186.202.102.242"
var transport:=PacketPeerUDP.new()
var secure:PacketPeerDTLS
var online:=false
var connecting:=0
var walls:Array
func connect_game(port:int,blocks:Array,remote:bool):
	walls=blocks
	online=remote
	if not online:
		transport.connect_to_host("127.0.0.1",port)
		udp.open(transport,blocks)
		return
	connecting=Time.get_ticks_msec()
	transport=PacketPeerUDP.new()
	transport.connect_to_host(HOST,7001)
	secure=PacketPeerDTLS.new()
	var cert:=X509Certificate.new()
	if cert.load_from_string(FileAccess.get_file_as_string("res://bacia.crt"))!=OK:return
	secure.connect_to_peer(transport,"bacia.game",TLSOptions.client(cert))
	udp.open(secure,blocks)

func connected()->bool:
	if not online:return true
	secure.poll()
	if secure.get_status()==PacketPeerDTLS.STATUS_CONNECTED:
		if Time.get_ticks_msec()-maxi(last_received,connecting)<9500:return true
	if Time.get_ticks_msec()-connecting>10000:connect_game(7001,walls,true)
	return false

func send(axes:Vector2,yaw:float,pitch:float,keys:int,role:int,target:int,item:int):
	if not connected():return
	seq+=1
	var b:=PackedByteArray()
	b.resize(22)
	b.encode_u32(0,0x01025342)
	b.encode_u32(4,seq)
	b.encode_s8(8,int(axes.x))
	b.encode_s8(9,int(axes.y))
	b.encode_s16(10,int(yaw*10000))
	b.encode_s16(12,int(pitch*10000))
	b.encode_u16(14,keys)
	b[16]=role
	b[17]=target
	b.encode_u32(18,item)
	udp.send(b)
	if header.size()>0 and header[12]==1 and state[header[8]].life==0:
		var speed:=3.0 if keys&4 and header[31]==0 else (8.0 if keys&1024 and state[header[8]].stamina>0 else 6.0)
		if header[30]:speed*=0.55
		var motion:=Vector3(axes.x,0,axes.y).normalized().rotated(Vector3.UP,yaw)*speed
		var cmd:={"seq":seq,"motion":motion,"jump":bool(keys&1) and not previous&1}
		pending.append(cmd)
		if pending.size()>90:pending.pop_front()
		advance(cmd)
	previous=keys

func advance(cmd:Dictionary):
	var result:=udp.predict(pos,velocity,cmd.motion,cmd.jump)
	pos=result[0]
	velocity=result[1]

func xyz(b:PackedByteArray,i:int)->Vector3:
	return Vector3(b.decode_s16(i),b.decode_s16(i+2),b.decode_s16(i+4))*0.01

func receive()->bool:
	if not connected():return false
	var updated:=false
	for packet_index in 32:
		var b:=udp.poll()
		if b.is_empty():break
		if b[3]!=2:
			communication.emit(b)
			continue
		var now:=Time.get_ticks_msec()
		var t:=b.decode_u32(4)
		if t<=tick and now-last_received<1500 and not (header.size()>0 and header[12]==2 and b[12]==0):continue
		tick=t
		last_received=now
		updated=true
		header=b.slice(0,32)
		state.clear()
		var k:=32
		for i in b[9]:
			state[b[k]]={"team":b[k+1],"role":b[k+2],"life":b[k+3],"ack":b.decode_u32(k+4),"pos":xyz(b,k+8),"vel":xyz(b,k+14),"yaw":b.decode_s16(k+20)*0.0001,"pitch":b.decode_s16(k+22)*0.0001,"hp":b[k+24],"stamina":b[k+25],"mana":b[k+26],"flags":b[k+27]}
			k+=28
		loot.clear()
		for i in b[10]:
			loot.append({"id":b.decode_u32(k),"pos":xyz(b,k+4),"kind":b[k+10],"tier":b[k+11]})
			k+=12
		effects.clear()
		for i in b[11]:
			effects.append({"pos":xyz(b,k),"kind":b[k+6]})
			k+=8
		var me:Dictionary=state[b[8]]
		var old:=pos+smooth_error
		pos=me.pos
		velocity=me.vel
		if me.life!=0 or b[12]!=1:pending.clear()
		while pending.size()>0 and pending[0].seq<=me.ack:pending.pop_front()
		for cmd in pending:advance(cmd)
		smooth_error=old-pos if old.distance_to(pos)<1.5 else Vector3.ZERO
	return updated

signal communication(packet:PackedByteArray)
func transport_peer()->PacketPeer:
	return secure if online else transport
