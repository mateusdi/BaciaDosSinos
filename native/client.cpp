#include <godot_cpp/classes/packet_peer_udp.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

class BaciaClient : public RefCounted {
    GDCLASS(BaciaClient, RefCounted)
    Ref<PacketPeer> socket;
    std::vector<AABB> blocks;

    static float ground(Vector3 p) {
        if (std::abs(p.x) > 3) return 0;
        const float z = std::abs(p.z);
        if (z <= 6) return 2;
        if (z >= 14) return 0;
        return p.z < 0 ? std::floor((14-z)*2)/8 : (14-z)/4;
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("open", "peer", "walls"), &BaciaClient::open);
        ClassDB::bind_method(D_METHOD("send", "bytes"), &BaciaClient::send);
        ClassDB::bind_method(D_METHOD("poll"), &BaciaClient::poll);
        ClassDB::bind_method(D_METHOD("predict", "pos", "velocity", "motion", "jump"), &BaciaClient::predict);
    }
public:
    Error open(Ref<PacketPeer> peer, const Array &walls) {
        socket=peer;
        blocks.clear();
        for (int i = 0; i < walls.size(); ++i) blocks.push_back(walls[i]);
        return socket.is_valid() ? OK : ERR_INVALID_PARAMETER;
    }

    Error send(const PackedByteArray &bytes) {
        if (socket.is_null() || bytes.size()!=22) return ERR_INVALID_PARAMETER;
        return socket->put_packet(bytes);
    }

    PackedByteArray poll() {
        if (socket.is_null()) return {};
        for (int i=0; i<32 && socket->get_available_packet_count()>0; ++i) {
            auto b = socket->get_packet();
            if (b.size()>=7 && b.size()<=326 && b[0]==66 && b[1]==83 && b[2]==2 && (b[3]==3 || b[3]==4)) return b;
            if (b.size()<32 || b.size()>1200 || b.decode_u32(0)!=0x02025342) continue;
            if (b[9]<1 || b[9]>16 || b[10]>18 || b[11]>34 || b[12]>2) continue;
            if (b.size()!=32+28*b[9]+12*b[10]+8*b[11] || b[32]!=b[8]) continue;
            bool has_camera=false, valid=true;
            for (int j=0; j<b[9]; ++j) {
                int offset=32+j*28;
                has_camera |= b[offset]==b[14];
                valid &= b[offset+2]>=1 && b[offset+2]<=5;
            }
            if (valid && has_camera) return b;
        }
        return {};
    }

    // Mirror the server's axis order, fixed timestep and stair threshold.
    PackedVector3Array predict(Vector3 p, Vector3 v, Vector3 motion, bool jump) const {
        bool grounded = p.y <= ground(p)+0.001f;
        if (grounded && jump) v.y=7;
        v.y-=0.6f;
        const auto before=p;
        for (const auto axis : {0,2}) {
            auto next=p;
            next[axis]=std::clamp(p[axis]+motion[axis]/30.f,-48.f,48.f);
            if (ground(next)>p.y+0.26f) continue;
            const AABB body(next-Vector3(0.38f,0,0.38f),Vector3(0.76f,1.8f,0.76f));
            if (std::none_of(blocks.begin(),blocks.end(),[&](const AABB &b){return body.intersects(b);})) p=next;
        }
        p.y+=v.y/30.f;
        if (p.y<=ground(p) || (grounded && !jump && p.y-ground(p)<0.26f)) {
            p.y=ground(p);
            v.y=0;
        }
        v.x=(p.x-before.x)*30;
        v.z=(p.z-before.z)*30;
        PackedVector3Array result;
        result.push_back(p);
        result.push_back(v);
        return result;
    }
};

static void initialize(ModuleInitializationLevel level) {
    if (level==MODULE_INITIALIZATION_LEVEL_SCENE) ClassDB::register_class<BaciaClient>();
}
static void terminate_module(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT bacia_init(GDExtensionInterfaceGetProcAddress proc, GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
    GDExtensionBinding::InitObject obj(proc,library,init);
    obj.register_initializer(initialize);
    obj.register_terminator(terminate_module);
    obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return obj.init();
}
