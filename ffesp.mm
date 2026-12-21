// language: ObjC++17, file: ffesp.mm, target: iOS 12+ arm64 dylib (Theos/clang)
// Free Fire v1.28.0 internal panel: square handle toggle, ESP2D, skeleton, chams, wallhack, HP, ally-aware colors
// *RVA table + slots extracted from THIS build via Il2CppDumper 6.7.46 — version-locked to v1.28.0*
// *every il2cpp call ABI-verified by capstone disassembly: instance x0=this + args from x1; static x0=0 + args from x1;
//  HFA structs (Vector3/Color) one member per v-register (s0..), method ptr in the register the wrapper reads*

#import <UIKit/UIKit.h>
#import <QuartzCore/CADisplayLink.h>
#include <mach-o/dyld.h>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cmath>
#include <string>
#include <vector>
#include <unordered_map>

// ---------------------------------------------------------------------------
// ABI structs (AAPCS64 HFA: passed and returned in s0..sN)
// ---------------------------------------------------------------------------
typedef struct { float x, y, z; } Vector3;   // s0 s1 s2
typedef struct { float r, g, b, a; } Color;   // s0 s1 s2 s3

// ---------------------------------------------------------------------------
// RVAs — offsets from image base 0x100000000 (Free Fire v1.28.0 only)
// ---------------------------------------------------------------------------
namespace rva {
// COW.GameFacade
constexpr uintptr_t GetLocalPlayerOrObServer = 0x69776C; // static () -> Player*
constexpr uintptr_t IsSameTeam               = 0x697C78; // static (Player*, Player*) -> bool
// COW.GamePlay.Player / AttackableEntity
constexpr uintptr_t get_CurHP                = 0x91F494; // (Player*) -> int
constexpr uintptr_t get_MaxHP                = 0x910AF8; // (Player*) -> int
// UnityEngine core
constexpr uintptr_t Camera_get_main          = 0x124D8B0; // static () -> Camera*
constexpr uintptr_t Camera_WorldToScreenPoint= 0x124D434; // (Camera*, Vector3) -> Vector3
constexpr uintptr_t Screen_get_width         = 0x129C094; // static () -> int
constexpr uintptr_t Screen_get_height        = 0x129C0EC; // static () -> int
constexpr uintptr_t Component_get_transform  = 0x1251F4C; // (Component*) -> Transform*
constexpr uintptr_t Component_get_gameObject = 0x1251FB0; // (Component*) -> GameObject*
constexpr uintptr_t Transform_get_position   = 0x12B0914; // (Transform*) -> Vector3
// generic instantiations (MethodInfo* supplied from ScriptMetadataMethod slots)
constexpr uintptr_t FindObjectsOfType_Player = 0x16F1348; // static (MethodInfo*) -> Player[]     slot 0x384CAB0
constexpr uintptr_t GetComponentInChildren_Animator = 0x16EE33C; // (this, MethodInfo*) -> Animator*   slot 0x3847278
constexpr uintptr_t GetBoneTransform         = 0x1246A30; // (Animator*, int HumanBodyBones) -> Transform*
constexpr uintptr_t GetComponentsInChildren_SMR_bool = 0x16F08A8; // (GameObject*, bool, MethodInfo*) -> SMR[]  slot 0x385F150
// non-generic fallback
constexpr uintptr_t FindObjectsOfType_Type   = 0x128DE90; // static (Type*) -> Object[]
constexpr uintptr_t GetTypeFromHandle       = 0x146708C; // static (Il2CppType*) -> Type*
// renderer / material
constexpr uintptr_t Renderer_get_materials  = 0x1298248; // (Renderer*) -> Material[]
constexpr uintptr_t Material_get_shader     = 0x127ABE0; // (Material*) -> Shader*
constexpr uintptr_t Material_set_shader     = 0x127AC44; // (Material*, Shader*)
constexpr uintptr_t Material_GetColor       = 0x127AD08; // (Material*, string) -> Color
constexpr uintptr_t Material_SetColor       = 0x127ADD4; // (Material*, string, Color)
constexpr uintptr_t Material_SetInt         = 0x127BE48; // (Material*, string, int)  — fallback path, see README
constexpr uintptr_t Shader_Find             = 0x129DBA4; // static (string) -> Shader*
}

// ---------------------------------------------------------------------------
// __DATA slots — runtime pointers after il2cpp init (dereference at use)
// ---------------------------------------------------------------------------
namespace slot {
constexpr uintptr_t M_FindObjectsOfType_Player    = 0x384CAB0; // MethodInfo* FindObjectsOfType<Player>
constexpr uintptr_t M_GetComponentInChildren_Anim = 0x3847278; // MethodInfo* GetComponentInChildren<Animator>
constexpr uintptr_t M_GetComponentsInChildren_SMR = 0x385F150; // MethodInfo* GetComponentsInChildren<SMR>(bool)
constexpr uintptr_t TI_Player    = 0x383B670; // Il2CppClass* COW.GamePlay.Player
constexpr uintptr_t TI_string    = 0x3835A90; // Il2CppClass* string
constexpr uintptr_t S_Color      = 0x386A718; // Il2CppString* "_Color"
constexpr uintptr_t S_GUIText    = 0x386F5E8; // Il2CppString* "GUI/Text Shader" — ZTest Always hardcoded
constexpr uintptr_t S_ZWrite     = 0x386DF88; // Il2CppString* "_ZWrite" (fallback)
constexpr uintptr_t S_InternalColored = 0x386DF78; // Il2CppString* "Hidden/Internal-Colored" (fallback)
}

// ---------------------------------------------------------------------------
// function pointer types — parameter order encodes the verified ABI
// ---------------------------------------------------------------------------
typedef void*     (*fn_obj)      (void*);
typedef void*     (*fn_obj_obj)  (void*, void*);
typedef int       (*fn_int)      (void*);
typedef Vector3   (*fn_vec3)     (void*);
typedef Vector3   (*fn_w2s)      (void*, Vector3);
typedef Color     (*fn_color2)   (void*, void*);
typedef void      (*fn_v_obj)    (void*, void*);
typedef void      (*fn_v_str_col)(void*, void*, Color);
typedef void*     (*fn_s1)       (void*, void*);        // static: x0=0, x1=arg
typedef void*     (*fn_s2)       (void*, void*, void*); // static: x0=0, x1=a, x2=b
typedef void*     (*fn_g_foo)    (void*, void*);        // static generic: x0=0, x1=MethodInfo*
typedef void*     (*fn_g_i1m)    (void*, void*);        // instance generic: x0=this, x1=MethodInfo*
typedef void*     (*fn_g_ibm)    (void*, int, void*);   // instance generic bool: x0=this, w1, x2=MethodInfo*

// ---------------------------------------------------------------------------
// game-side state
// ---------------------------------------------------------------------------
static uintptr_t g_base = 0;
static bool      g_ready = false;

static bool g_esp    = true;   // ESP2D boxes
static bool g_skel   = true;   // skeleton lines
static bool g_chams  = false;  // tint through walls (red = enemy, blue = ally)
static bool g_wall   = false;  // see through walls, original colors
static bool g_hp     = true;   // hp bar

static void *g_guiShader = nullptr;

static inline void *base_add(uintptr_t r)   { return (void*)(g_base + r); }
static inline void *slot_deref(uintptr_t s) { return *(void**)(g_base + s); }

// Il2CppArray: obj(0x10) + bounds(0x8) + max_length(int32 @0x18) + pad + data(@0x20)
static void **array_elems(void *arr, int *count) {
    if (!arr) { *count = 0; return nullptr; }
    int32_t n = *(int32_t*)((uint8_t*)arr + 0x18);
    if (n < 0 || n > 1024) { *count = 0; return nullptr; }
    *count = n;
    return (void**)((uint8_t*)arr + 0x20);
}

// AttackableEntity.IsDead — ldrb w0,[x0,#0x44] verified
static inline bool player_dead(void *p) { return *((uint8_t*)p + 0x44) != 0; }

// ---------------------------------------------------------------------------
// game call wrappers
// ---------------------------------------------------------------------------
static void *G_local_player() {
    return ((fn_s1)base_add(rva::GetLocalPlayerOrObServer))(0, 0);
}
static bool G_is_same_team(void *a, void *b) {
    return ((fn_s2)base_add(rva::IsSameTeam))(0, a, b) != 0;
}
static int G_cur_hp(void *p)  { return ((fn_int)base_add(rva::get_CurHP))(p); }
static int G_max_hp(void *p)  { return ((fn_int)base_add(rva::get_MaxHP))(p); }
static void *G_camera()       { return ((fn_s1)base_add(rva::Camera_get_main))(0, 0); }
static Vector3 G_w2s(void *cam, Vector3 w) { return ((fn_w2s)base_add(rva::Camera_WorldToScreenPoint))(cam, w); }
static int G_screen_w()       { return ((fn_int)base_add(rva::Screen_get_width))(0); }
static int G_screen_h()       { return ((fn_int)base_add(rva::Screen_get_height))(0); }
static void *G_transform(void *c)  { return ((fn_obj)base_add(rva::Component_get_transform))(c); }
static void *G_gameObject(void *c) { return ((fn_obj)base_add(rva::Component_get_gameObject))(c); }
static Vector3 G_position(void *t) { return ((fn_vec3)base_add(rva::Transform_get_position))(t); }

static void **G_players(int *n) {
    // primary: generic MethodInfo slot (same load the game's own callers do)
    void *m = slot_deref(slot::M_FindObjectsOfType_Player);
    void *arr = nullptr;
    if (m) arr = ((fn_g_foo)base_add(rva::FindObjectsOfType_Player))(0, m);
    // fallback: Player_TypeInfo -> byval_arg(+0x20) -> GetTypeFromHandle -> FindObjectsOfType(Type)
    if (!arr) {
        void *klass = slot_deref(slot::TI_Player);
        if (klass) {
            void *tyh = *(void**)((uint8_t*)klass + 0x20);
            void *type = tyh ? ((fn_s1)base_add(rva::GetTypeFromHandle))(0, tyh) : nullptr;
            if (type) arr = ((fn_s1)base_add(rva::FindObjectsOfType_Type))(0, type);
        }
    }
    return array_elems(arr, n);
}

static void *G_animator(void *player) {
    void *m = slot_deref(slot::M_GetComponentInChildren_Anim);
    if (!m || !player) return nullptr;
    return ((fn_g_i1m)base_add(rva::GetComponentInChildren_Animator))(player, m);
}
static void *G_bone(void *anim, int bone) {
    if (!anim) return nullptr;
    typedef void* (*f)(void*, int);
    return ((f)base_add(rva::GetBoneTransform))(anim, bone);
}
static void **G_smrs(void *go, int *n) {
    void *m = slot_deref(slot::M_GetComponentsInChildren_SMR);
    if (!m || !go) { *n = 0; return nullptr; }
    void *arr = ((fn_g_ibm)base_add(rva::GetComponentsInChildren_SMR_bool))(go, 0, m);
    return array_elems(arr, n);
}
static void **G_materials(void *smr, int *n) {
    if (!smr) { *n = 0; return nullptr; }
    return array_elems(((fn_obj)base_add(rva::Renderer_get_materials))(smr), n);
}
static void *G_mat_shader(void *mat) { return ((fn_obj)base_add(rva::Material_get_shader))(mat); }
static void  G_mat_set_shader(void *mat, void *sh) { ((fn_obj_obj)base_add(rva::Material_set_shader))(mat, sh); }
static Color G_mat_get_color(void *mat, void *str) { return ((fn_color2)base_add(rva::Material_GetColor))(mat, str); }
static void  G_mat_set_color(void *mat, void *str, Color c) { ((fn_v_str_col)base_add(rva::Material_SetColor))(mat, str, c); }
static void *G_shader_find(void *str) { return ((fn_s1)base_add(rva::Shader_Find))(0, str); }

// ---------------------------------------------------------------------------
// chams / wallhack — in-place material edit, save & restore, no managed alloc
// ---------------------------------------------------------------------------
struct MatState {
    void *origShader;
    Color origColor;
    bool swapped;
    bool tinted;
};
static std::unordered_map<void*, MatState> g_mats;

static const Color kEnemyTint = {1.00f, 0.05f, 0.05f, 1.f};
static const Color kAllyTint  = {0.15f, 0.45f, 1.00f, 1.f};

static void G_apply_materials(void *player, Color tint) {
    bool want_swap = (g_wall || g_chams) && g_guiShader;
    bool want_tint = g_chams;
    if (!want_swap && !want_tint) {
        if (g_mats.empty()) return;   // nothing tracked, nothing to restore
    }
    if (g_mats.size() > 2048) g_mats.clear(); // departed players: dead entries

    void *go = G_gameObject(player);
    if (!go) return;
    int ns = 0;
    void **smrs = G_smrs(go, &ns);
    void *colorStr = slot_deref(slot::S_Color);

    for (int i = 0; i < ns; i++) {
        int nm = 0;
        void **mats = G_materials(smrs[i], &nm);
        for (int j = 0; j < nm; j++) {
            void *mat = mats[j];
            if (!mat) continue;
            auto it = g_mats.find(mat);
            if (want_swap || want_tint) {
                if (it == g_mats.end()) {
                    MatState st{};
                    st.origShader = G_mat_shader(mat);
                    st.origColor  = colorStr ? G_mat_get_color(mat, colorStr) : Color{1,1,1,1};
                    it = g_mats.emplace(mat, st).first;
                }
                MatState &st = it->second;
                if (want_swap && !st.swapped && g_guiShader) {
                    G_mat_set_shader(mat, g_guiShader);
                    st.swapped = true;
                }
                if (want_tint && !st.tinted && colorStr) {
                    G_mat_set_color(mat, colorStr, tint);
                    st.tinted = true;
                }
            }
            if (it != g_mats.end()) {
                MatState &st = it->second;
                if (!want_swap && st.swapped && st.origShader) {
                    G_mat_set_shader(mat, st.origShader);
                    st.swapped = false;
                }
                if (!want_tint && st.tinted && colorStr) {
                    G_mat_set_color(mat, colorStr, st.origColor);
                    st.tinted = false;
                }
                if (!st.swapped && !st.tinted) g_mats.erase(it);
            }
        }
    }
}

// ---------------------------------------------------------------------------
// projection buffers (UIKit coords — y down)
// ---------------------------------------------------------------------------
struct FFBox  { float x, y, w, h, hp, dist; int ally; };
struct FFLine { float x1, y1, x2, y2; int ally; };
static std::vector<FFBox>  g_boxes;
static std::vector<FFLine> g_lines;

// HumanBodyBones (verified against dump): Hips0 Spine7 Head10 LUA13 LLA15 LH17 RUA14 RRA16 RH18
//                                       LUL1 LLL3 LF5 RUL2 RLL4 RF6
static const int kBoneIds[15] = {0, 7, 10, 13, 15, 17, 14, 16, 18, 1, 3, 5, 2, 4, 6};
static const int kSeg[14][2] = {
    {0,1},{1,2},              // hips-spine, spine-head
    {1,3},{3,4},{4,5},        // left arm
    {1,6},{6,7},{7,8},        // right arm
    {0,9},{9,10},{10,11},     // left leg
    {0,12},{12,13},{13,14}    // right leg
};

struct BonePt { bool ok; float x, y; };

static void G_tick() {
    @autoreleasepool {
        void *cam = G_camera();
        if (!cam) return;
        int uw = G_screen_w(), uh = G_screen_h();
        if (uw <= 0 || uh <= 0) return;

        CGRect bounds = [UIScreen mainScreen].bounds;
        float sx = bounds.size.width  / (float)uw;
        float sy = bounds.size.height / (float)uh;
        float W  = bounds.size.width, H = bounds.size.height;

        g_boxes.clear();
        g_lines.clear();

        void *local = G_local_player();
        Vector3 localPos{0,0,0};
        bool haveLocal = false;
        if (local) {
            void *lt = G_transform(local);
            if (lt) { localPos = G_position(lt); haveLocal = true; }
        }

        int np = 0;
        void **players = G_players(&np);
        for (int i = 0; i < np; i++) {
            void *p = players[i];
            if (!p || p == local) continue;
            if (player_dead(p)) continue;

            // ally detection — game's own IsSameTeam, allies drawn blue, enemies red
            int ally = (local && G_is_same_team(local, p)) ? 1 : 0;

            void *tr = G_transform(p);
            if (!tr) continue;
            Vector3 feet = G_position(tr);

            // skeleton bones (Animator in children)
            void *anim = G_animator(p);
            BonePt bone[15];
            Vector3 boneW[15];
            bool haveBones = false;
            if (anim) {
                haveBones = true;
                for (int b = 0; b < 15; b++) {
                    void *bt = G_bone(anim, kBoneIds[b]);
                    boneW[b] = bt ? G_position(bt) : Vector3{0,0,0};
                    bone[b].ok = false;
                    if (!bt) continue;
                    Vector3 s = G_w2s(cam, boneW[b]);
                    if (s.z <= 0.1f) continue;
                    bone[b].ok = true;
                    bone[b].x = s.x * sx;
                    bone[b].y = H - s.y * sy;
                }
            }

            // box: head top (bone Head if available) / feet bottom (root transform)
            Vector3 headW;
            if (haveBones && bone[2].ok) headW = boneW[2];
            else { headW.x = feet.x; headW.y = feet.y + 1.8f; headW.z = feet.z; }

            Vector3 sFeet = G_w2s(cam, feet);
            Vector3 sHead = G_w2s(cam, headW);
            if (sFeet.z <= 0.1f || sHead.z <= 0.1f) continue;

            float fx = sFeet.x * sx, fy = H - sFeet.y * sy;
            float hx = sHead.x * sx, hy = H - sHead.y * sy;
            float top = fminf(fy, hy), bot = fmaxf(fy, hy);
            float boxH = bot - top;
            if (boxH < 6.f) continue;
            float boxW = boxH * 0.45f;
            float boxX = (fx + hx) * 0.5f - boxW * 0.5f;

            float dist = 0.f;
            if (haveLocal) {
                float dx = feet.x - localPos.x, dy = feet.y - localPos.y, dz = feet.z - localPos.z;
                dist = sqrtf(dx*dx + dy*dy + dz*dz);
            }

            bool onScreen = !(boxX + boxW < 0 || boxX > W || bot < 0 || top > H);
            if (onScreen && g_esp) {
                float hp = 0.f;
                if (g_hp) {
                    int mx = G_max_hp(p);
                    hp = mx > 0 ? (float)G_cur_hp(p) / (float)mx : 0.f;
                    if (hp < 0) hp = 0; if (hp > 1) hp = 1;
                }
                g_boxes.push_back(FFBox{boxX, top, boxW, boxH, hp, dist, ally});
            }
            if (onScreen && g_skel && haveBones) {
                for (int s = 0; s < 14; s++) {
                    const BonePt &a = bone[kSeg[s][0]];
                    const BonePt &b = bone[kSeg[s][1]];
                    if (a.ok && b.ok) g_lines.push_back(FFLine{a.x, a.y, b.x, b.y, ally});
                }
            }

            if (g_wall || g_chams) G_apply_materials(p, ally ? kAllyTint : kEnemyTint);
        }
        // restore pass — toggles off, materials still tracked on live players
        if (!g_wall && !g_chams && !g_mats.empty()) {
            for (int i = 0; i < np; i++) {
                if (players[i] && players[i] != local) G_apply_materials(players[i], kEnemyTint);
            }
        }
    }
}

// ---------------------------------------------------------------------------
// overlay UI — pass-through window, square handle, panel, double-tap stealth
// ---------------------------------------------------------------------------
@interface FFDrawView : UIView
- (void)ffFrame:(CADisplayLink *)dl;
- (void)ffHandleTap:(UITapGestureRecognizer *)gr;
- (void)ffHandlePan:(UIPanGestureRecognizer *)gr;
- (void)ffPanelToggle:(UIButton *)sender;
- (void)ffDoubleTap:(UITapGestureRecognizer *)gr;
@end

@interface FFWindow : UIWindow
@property (nonatomic, weak) UIView *panel;
@property (nonatomic, weak) UIView *handle;
@end

static FFWindow     *g_window = nil;
static FFDrawView   *g_draw   = nil;
static UIView       *g_panel  = nil;
static UIButton     *g_handle = nil;
static CADisplayLink *g_link  = nil;
static int           g_frame  = 0;

static void FFSetButton(UIButton *b, BOOL on) {
    b.backgroundColor = on ? [UIColor colorWithRed:0.13 green:0.75 blue:0.30 alpha:0.92]
                           : [UIColor colorWithWhite:0.12 alpha:0.80];
}

@implementation FFDrawView

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx || !g_ready) return;

    // skeleton — green = enemy, cyan = ally
    if (!g_lines.empty()) {
        CGContextSetLineWidth(ctx, 2.0f);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (const FFLine &l : g_lines) {
            if (l.ally) CGContextSetRGBStrokeColor(ctx, 0.35f, 0.85f, 1.00f, 0.95f);
            else        CGContextSetRGBStrokeColor(ctx, 0.20f, 1.00f, 0.42f, 0.95f);
            CGContextMoveToPoint(ctx, l.x1, l.y1);
            CGContextAddLineToPoint(ctx, l.x2, l.y2);
            CGContextStrokePath(ctx);
        }
    }

    NSDictionary *textAttr = @{
        NSFontAttributeName: [UIFont boldSystemFontOfSize:11.f],
        NSForegroundColorAttributeName: [UIColor whiteColor],
        NSBackgroundColorAttributeName: [UIColor colorWithWhite:0.f alpha:0.55f],
    };

    for (const FFBox &b : g_boxes) {
        CGRect r = CGRectMake(b.x, b.y, b.w, b.h);

        // box — red = enemy, blue = ally
        if (b.ally) CGContextSetRGBStrokeColor(ctx, 0.20f, 0.55f, 1.00f, 0.95f);
        else        CGContextSetRGBStrokeColor(ctx, 1.00f, 0.23f, 0.19f, 0.95f);
        CGContextSetLineWidth(ctx, 1.5f);
        CGContextStrokeRect(ctx, r);

        // hp bar (right side of box)
        if (g_hp && b.hp > 0.f) {
            float barX = CGRectGetMaxX(r) + 3.f;
            float fill = b.h * b.hp;
            CGContextSetRGBFillColor(ctx, 0.15f, 0.15f, 0.15f, 0.8f);
            CGContextFillRect(ctx, CGRectMake(barX, r.origin.y, 4.f, r.size.height));
            if (b.ally) CGContextSetRGBFillColor(ctx, 0.25f, 0.60f, 1.00f, 0.95f);
            else {
                float gr = 1.f - b.hp, gg = b.hp;
                CGContextSetRGBFillColor(ctx, gr, gg, 0.1f, 0.95f);
            }
            CGContextFillRect(ctx, CGRectMake(barX, r.origin.y + (r.size.height - fill), 4.f, fill));
        }

        // distance below box
        if (b.dist > 0.f) {
            char buf[32];
            snprintf(buf, sizeof(buf), "%.0fm", b.dist);
            NSString *s = [NSString stringWithUTF8String:buf];
            CGSize ts = [s sizeWithAttributes:textAttr];
            [s drawAtPoint:CGPointMake(r.origin.x + r.size.width * 0.5f - ts.width * 0.5f,
                                       CGRectGetMaxY(r) + 2.f)
            withAttributes:textAttr];
        }
    }
}

// CADisplayLink pump — 30 Hz game-state tick / 60 Hz redraw
- (void)ffFrame:(CADisplayLink *)dl {
    (void)dl;
    if (!g_ready) return;
    if ((g_frame++ & 3) != 0) return; // a cada 4 frames (~15 Hz em vez de 30 Hz)
    G_tick();
    [self setNeedsDisplay];
}

// square handle: tap = open/close the panel
- (void)ffHandleTap:(UITapGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateEnded || !g_panel || !g_window) return;
    if (g_panel.hidden) {
        CGRect hf = g_handle.frame;
        CGFloat W = g_window.bounds.size.width, H = g_window.bounds.size.height;
        CGFloat px = hf.origin.x;
        CGFloat py = CGRectGetMaxY(hf) + 6.f;
        if (px + 96.f > W - 4.f) px = W - 4.f - 96.f;
        if (px < 4.f) px = 4.f;
        if (py + 262.f > H - 4.f) py = hf.origin.y - 262.f - 6.f;   // flip above when no room below
        if (py < 4.f) py = 4.f;
        g_panel.frame = CGRectMake(px, py, 96.f, 262.f);
        g_panel.hidden = NO;
        FFSetButton(g_handle, YES);
    } else {
        g_panel.hidden = YES;
        FFSetButton(g_handle, NO);
    }
}

// square handle: drag moves handle and (if open) panel together
- (void)ffHandlePan:(UIPanGestureRecognizer *)gr {
    if (!g_window || !g_handle) return;
    CGPoint t = [gr translationInView:g_window];
    CGPoint old = g_handle.center;
    CGPoint hc = CGPointMake(old.x + t.x, old.y + t.y);
    CGFloat W = g_window.bounds.size.width, H = g_window.bounds.size.height;
    hc.x = fmaxf(24.f, fminf(hc.x, W - 24.f));
    hc.y = fmaxf(24.f, fminf(hc.y, H - 24.f));
    g_handle.center = hc;
    CGPoint applied = CGPointMake(hc.x - old.x, hc.y - old.y);   // clamp-adjusted delta
    if (g_panel && !g_panel.hidden) {
        CGPoint pc = g_panel.center;
        pc.x += applied.x; pc.y += applied.y;
        pc.x = fmaxf(g_panel.bounds.size.width  * 0.5f, fminf(pc.x, W - g_panel.bounds.size.width  * 0.5f));
        pc.y = fmaxf(g_panel.bounds.size.height * 0.5f, fminf(pc.y, H - g_panel.bounds.size.height * 0.5f));
        g_panel.center = pc;
    }
    [gr setTranslation:CGPointZero inView:g_window];
}

// panel toggles
- (void)ffPanelToggle:(UIButton *)sender {
    BOOL on = !sender.isSelected;
    sender.selected = on;
    switch (sender.tag) {
        case 0: g_esp   = on; break;
        case 1: g_skel  = on; break;
        case 2: g_chams = on; break;
        case 3: g_wall  = on; break;
        case 4: g_hp    = on; break;
    }
    FFSetButton(sender, on);
}

// double-tap on the game area: whole overlay vanishes / comes back (handle only, panel closed)
- (void)ffDoubleTap:(UITapGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateRecognized || !g_window) return;
    if (g_window.hidden) {
        g_window.hidden = NO;
        g_panel.hidden = YES;
        FFSetButton(g_handle, NO);
    } else {
        g_window.hidden = YES;
    }
}

@end

@implementation FFWindow
// touches outside the panel/handle fall through to the game untouched
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *v = [super hitTest:point withEvent:event];
    if (!v || v == self) return nil;
    if (self.handle && [v isDescendantOfView:self.handle]) return v;
    if (self.panel  && [v isDescendantOfView:self.panel ]) return v;
    return nil;
}
@end

static void FFInstall(UIWindow *gameWindow) {
    CGRect screen = [UIScreen mainScreen].bounds;

    g_window = [[FFWindow alloc] initWithFrame:screen];
    g_window.windowLevel = UIWindowLevelAlert + 10;   // above game UI, key status stays with Unity
    g_window.backgroundColor = [UIColor clearColor];
    g_window.userInteractionEnabled = YES;

    g_draw = [[FFDrawView alloc] initWithFrame:screen];
    g_draw.backgroundColor = [UIColor clearColor];
    g_draw.userInteractionEnabled = NO;
    g_draw.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [g_window addSubview:g_draw];

    // panel — starts closed; the square is the only thing on screen at boot
    g_panel = [[UIView alloc] initWithFrame:CGRectMake(8, 110, 96, 262)];
    g_panel.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.72];
    g_panel.layer.cornerRadius = 10.f;
    g_panel.clipsToBounds = YES;
    g_panel.hidden = YES;
    g_window.panel = g_panel;
    [g_window addSubview:g_panel];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 96, 26)];
    title.text = @"FF ESP";
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont boldSystemFontOfSize:13.f];
    title.textAlignment = NSTextAlignmentCenter;
    title.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.5];
    [g_panel addSubview:title];

    NSArray *labels = @[@"ESP2D", @"SKEL", @"CHAMS", @"WH", @"HP"];
    BOOL initial[5] = {true, true, false, false, true};
    for (NSInteger i = 0; i < (NSInteger)labels.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(6, 30 + i * 45, 84, 40);
        [b setTitle:labels[i] forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont boldSystemFontOfSize:12.f];
        b.layer.cornerRadius = 6.f;
        b.tag = i;
        b.selected = initial[i];
        [b addTarget:g_draw action:@selector(ffPanelToggle:) forControlEvents:UIControlEventTouchUpInside];
        [g_panel addSubview:b];
        FFSetButton(b, initial[i]);
    }

    // square handle — top-right, draggable, tap toggles panel
    g_handle = [UIButton buttonWithType:UIButtonTypeSystem];
    g_handle.frame = CGRectMake(screen.size.width - 52.f, 54.f, 44.f, 44.f);
    [g_handle setTitle:@"FF" forState:UIControlStateNormal];
    [g_handle setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    g_handle.titleLabel.font = [UIFont boldSystemFontOfSize:15.f];
    g_handle.layer.cornerRadius = 10.f;
    g_handle.layer.borderWidth = 1.f;
    g_handle.layer.borderColor = [UIColor colorWithWhite:1.f alpha:0.25f].CGColor;
    FFSetButton(g_handle, NO);
    g_window.handle = g_handle;
    [g_window addSubview:g_handle];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:g_draw action:@selector(ffHandleTap:)];
    [g_handle addGestureRecognizer:tap];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:g_draw action:@selector(ffHandlePan:)];
    [g_handle addGestureRecognizer:pan];

    // double-tap detector lives on the GAME window: sees pure game-area taps only,
    // never eats them (cancelsTouchesInView = NO) — panel/handle taps are on our
    // window, so fiddling with the panel can never trigger the hide
    UITapGestureRecognizer *dt = [[UITapGestureRecognizer alloc] initWithTarget:g_draw action:@selector(ffDoubleTap:)];
    dt.numberOfTapsRequired = 2;
    dt.cancelsTouchesInView = NO;
    [gameWindow addGestureRecognizer:dt];

    g_window.hidden = NO;   // never makeKeyAndVisible — Unity keeps key status

    g_link = [CADisplayLink displayLinkWithTarget:g_draw selector:@selector(ffFrame:)];
    [g_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

// ---------------------------------------------------------------------------
// bootstrap — constructor runs at dylib load, poll until UIKit + il2cpp live
// ---------------------------------------------------------------------------
static void FFWaitAndInstall(int attempt) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        @autoreleasepool {
            if (!g_base) {
                uintptr_t hdr = (uintptr_t)_dyld_get_image_header(0);
                if (!hdr) { if (attempt < 60) FFWaitAndInstall(attempt + 1); return; }
                g_base = hdr;   // image 0 = freefireth, base = preferred 0x100000000 + slide
            }
            UIWindow *key = [UIApplication sharedApplication].keyWindow;
            bool slotsLive = slot_deref(slot::M_FindObjectsOfType_Player) != nullptr;
            // apenas ativar o overlay se o jogador já estiver em partida (hp > 0)
            void *localPlayer = G_local_player();
            bool playerAlive = (localPlayer && G_cur_hp(localPlayer) > 0);
            if (key && slotsLive && playerAlive && key != (id)g_window) {
                if (!g_guiShader) {
                    void *nameStr = slot_deref(slot::S_GUIText);
                    if (nameStr) g_guiShader = G_shader_find(nameStr);
                }
                FFInstall(key);
                g_ready = true;
                NSLog(@"[ffesp] installed @ base 0x%lx", (unsigned long)g_base);
                return;
            }
            if (attempt < 60) FFWaitAndInstall(attempt + 1);
            else NSLog(@"[ffesp] init timeout (keyWindow=%p slotsLive=%d)", key, slotsLive);
        }
    });
}

__attribute__((constructor)) static void ffesp_boot() {
    dispatch_async(dispatch_get_main_queue(), ^{ FFWaitAndInstall(0); });
}
