extends Node
var net
var nearby:=false
var mic:AudioStreamPlayer
var capture:AudioEffectCapture
var output:Dictionary={}
var line:LineEdit
var status:Label
var message:Label
var until:=0
var speaker:=""
var speaking_until:=0
var channel:=-1
var muted:Dictionary={}
var levels:=[1.0,1.0]

func adjust(key:int):
	var index:=int(key==KEY_F8)
	levels[index]=fmod(levels[index]+0.25,1.25)
	message.text=("Equipe" if index==0 else "Proximidade")+" · volume %d%%"%int(levels[index]*100)
	until=Time.get_ticks_msec()+2500

func setup(layer):
	status=Label.new()
	message=Label.new()
	line=LineEdit.new()
	for node in [status,message,line]:
		layer.add_child(node)
		node.position=Vector2(453,25)
		node.size=Vector2(795,38)
		node.add_theme_color_override("font_shadow_color",Color.BLACK)
	status.position.y=130
	message.position.y=160
	message.clip_text=true
	line.position.y=194
	line.placeholder_text="Equipe · Enter envia, Esc cancela"
	line.max_length=80
	line.hide()
	line.text_submitted.connect(submit)

func submit(text:String):
	if text.begins_with("/mute "):
		var id:=int(text.trim_prefix("/mute "))
		if id>=1 and id<=100:
			muted[id]=not muted.get(id,false)
			message.text="#%d "%id+("silenciado" if muted[id] else "reativado")
			until=Time.get_ticks_msec()+2500
	elif not text.strip_edges().is_empty():
		var data:=text.to_utf8_buffer()
		if data.size()>160:
			line.text=""
			line.placeholder_text="Mensagem longa demais · limite de 160 bytes"
			return
		send(3,0,data)
	line.clear()
	line.release_focus()
	line.hide()

func send(kind:int,mode:int,data:PackedByteArray):
	if not net.connected():return
	var packet:=PackedByteArray([66,83,2,kind,mode,0])
	packet.append_array(data)
	net.transport_peer().put_packet(packet)

func toggle_mic():
	if mic:
		mic.stop()
		mic.queue_free()
		mic=null
		capture.clear_buffer()
		return
	if not capture:
		var bus:=AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus,"Microfone")
		AudioServer.set_bus_mute(bus,true)
		capture=AudioEffectCapture.new()
		AudioServer.add_bus_effect(bus,capture)
	mic=AudioStreamPlayer.new()
	add_child(mic)
	mic.bus="Microfone"
	mic.stream=AudioStreamMicrophone.new()
	mic.play()

func _process(_dt):
	if not net:return
	var now:=Time.get_ticks_msec()
	if now>until:message.text=""
	var mode:=-1
	if mic and not line.visible and DisplayServer.window_is_focused():
		if Input.is_key_pressed(KEY_H):
			if nearby:mode=1
		elif Input.is_key_pressed(KEY_T):mode=0
	if mode!=channel:
		channel=mode
		if capture:capture.clear_buffer()
	status.text="Y  Chat   M  Mic %s   P  Proximidade %s"%["ON" if mic else "OFF","ON" if nearby else "OFF"]
	if channel==1:status.text="Inimigos próximos podem ouvir"
	if channel==0:status.text="Falando com a equipe"
	if now<speaking_until:status.text+="   •   "+speaker
	if not mic:return
	if channel<0:
		capture.clear_buffer()
		return
	var count:=int(AudioServer.get_mix_rate()*0.04)
	if capture.can_get_buffer(count):
		var frames:=capture.get_buffer(count)
		var data:=PackedByteArray()
		data.resize(320)
		for i in 320:
			data[i]=clampi(128+int(frames[int(i*count/320.0)].x*127),0,255)
		send(4,channel,data)

func receive(b:PackedByteArray):
	var id:=int(b[5])
	if muted.get(id,false):return
	if b[3]==3:
		message.text="Equipe · #%d   "%id+b.slice(6).get_string_from_utf8()
		until=Time.get_ticks_msec()+7000
		return
	if b.size()!=326 or b[4]>1 or (b[4] and not nearby):return
	if not output.has(id):
		var player:=AudioStreamPlayer.new()
		var generator:=AudioStreamGenerator.new()
		generator.mix_rate=8000
		generator.buffer_length=0.24
		player.stream=generator
		add_child(player)
		player.play()
		output[id]=player
	var stream:AudioStreamGeneratorPlayback=output[id].get_stream_playback()
	if not stream or stream.get_frames_available()<320:return
	speaker=("#%d · "%id)+("Perto" if b[4] else "Equipe")
	speaking_until=Time.get_ticks_msec()+350
	var gain:=Vector2.ONE
	if b[4] and net.state.has(id):
		var diff:Vector3=net.state[id].pos-net.pos
		var pan:=diff.normalized().dot(get_viewport().get_camera_3d().basis.x)
		gain=Vector2(1.0-maxf(pan,0),1.0+minf(pan,0))*clampf(1.0-diff.length()/20.0,0,1)
	gain*=float(levels[b[4]])
	for i in 320:stream.push_frame(gain*((int(b[i+6])-128)/128.0))
