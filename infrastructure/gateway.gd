extends SceneTree
# DTLS terminates here. Each session gets its own loopback port.
var listener:=UDPServer.new()
var server:=DTLSServer.new()
var clients:Array[Dictionary]=[]
var next_window:=0
var handshakes:=0

func _initialize():
	Engine.max_fps=90
	var key:=CryptoKey.new()
	var cert:=X509Certificate.new()
	var folder:=OS.get_environment("BACIA_KEYS")
	if key.load(folder+"/server.key")!=OK or cert.load(folder+"/bacia.crt")!=OK:
		quit(1)
		return
	if server.setup(TLSOptions.server(key,cert))!=OK or listener.listen(7001,OS.get_environment("BACIA_BIND"))!=OK:
		quit(2)
		return
	print("Bacia DTLS gateway ready")

func _process(_delta):
	var now:=Time.get_ticks_msec()
	if now>=next_window:
		next_window=now+1000
		handshakes=0
	listener.poll()
	for n in 16:
		if not listener.is_connection_available():break
		var raw:=listener.take_connection()
		if clients.size()>=24 or handshakes>=8:continue
		handshakes+=1
		var peer:=server.take_connection(raw)
		if peer==null:continue
		var local:=PacketPeerUDP.new()
		if local.connect_to_host("127.0.0.1",7000)!=OK:continue
		clients.append({"dtls":peer,"udp":local,"last":now,"budget":2.0,"stamp":now})
	for i in range(clients.size()-1,-1,-1):
		var c:=clients[i]
		var peer:PacketPeerDTLS=c.dtls
		var local:PacketPeerUDP=c.udp
		peer.poll()
		var status:=peer.get_status()
		if now-c.last>7000 or status not in [PacketPeerDTLS.STATUS_CONNECTED,PacketPeerDTLS.STATUS_HANDSHAKING]:
			clients.remove_at(i)
			continue
		if status!=PacketPeerDTLS.STATUS_CONNECTED:continue
		c.budget=minf(6,c.budget+0.075*(now-c.stamp))
		c.stamp=now
		for n in 8:
			if peer.get_available_packet_count()==0:break
			var data:=peer.get_packet()
			if data.size()>=7 and data.size()<=326 and data.decode_u32(0) in [0x01025342,0x03025342,0x04025342] and c.budget>=1:
				c.budget-=1
				c.last=now
				local.put_packet(data)
		for n in 12:
			if local.get_available_packet_count()==0:break
			var data:=local.get_packet()
			if data.size()<=1200:peer.put_packet(data)
	return false
