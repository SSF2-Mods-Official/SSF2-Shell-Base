// Mesh3DANE.cpp — Standalone Windows Direct3D 11 glTF/GLB Offscreen Renderer ANE for SSF2 Shell
// Renders 3D .glb stage models offscreen with 4x MSAA, 8x Anisotropic filtering, transparent background,
// and exact world-space off-axis perspective projection, blitting directly into AS3 BitmapData.
// Compiles for both x86 (Mesh3DANE.dll) and x64 (Mesh3DANE64.dll) with MSVC 2022 + Windows SDK.

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <wincodec.h>
#include <d3d11.h>
#include <d3dcompiler.h>
#include <DirectXMath.h>
#include <wrl/client.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <vector>

#pragma comment(lib, "d3d11.lib")
#pragma comment(lib, "d3dcompiler.lib")
#pragma comment(lib, "windowscodecs.lib")
#pragma comment(lib, "ole32.lib")

using Microsoft::WRL::ComPtr;
using namespace DirectX;

// ============================================================================
// Minimal Adobe AIR FRE C ABI (x86 & x64) — dynamically resolved from Adobe AIR.dll
// ============================================================================
extern "C" {

typedef void* FREContext;
typedef void* FREObject;

typedef enum {
    FRE_OK = 0,
    FRE_NO_SUCH_NAME = 1,
    FRE_INVALID_OBJECT = 2,
    FRE_TYPE_MISMATCH = 3,
    FRE_ACTIONSCRIPT_ERROR = 4,
    FRE_INVALID_ARGUMENT = 5,
    FRE_READ_ONLY = 6,
    FRE_WRONG_THREAD = 7,
    FRE_ILLEGAL_STATE = 8,
    FRE_INSUFFICIENT_MEMORY = 9
} FREResult;

typedef struct {
    uint32_t  width;
    uint32_t  height;
    uint32_t  hasAlpha;
    uint32_t  isPremultiplied;
    uint32_t  lineStride32;
    uint32_t* bits32;
    uint32_t  isInvertedY;
} FREBitmapData2;

typedef FREObject (*FREFunction)(FREContext ctx, void* functionData, uint32_t argc, FREObject argv[]);

typedef struct {
    const uint8_t* name;
    void*          functionData;
    FREFunction    function;
} FRENamedFunction;

typedef void (*FREContextInitializer)(
    void* extData,
    const uint8_t* ctxType,
    FREContext ctx,
    uint32_t* numFunctionsToSet,
    const FRENamedFunction** functionsToSet);

typedef void (*FREContextFinalizer)(FREContext ctx);

typedef FREResult (*PFN_FRENewObjectFromBool)(uint32_t value, FREObject* object);
typedef FREResult (*PFN_FRENewObjectFromInt32)(int32_t value, FREObject* object);
typedef FREResult (*PFN_FREGetObjectAsInt32)(FREObject object, int32_t* value);
typedef FREResult (*PFN_FREGetObjectAsDouble)(FREObject object, double* value);
typedef FREResult (*PFN_FRENewObjectFromUTF8)(uint32_t length, const uint8_t* value, FREObject* object);
typedef FREResult (*PFN_FREGetObjectAsUTF8)(FREObject object, uint32_t* length, const uint8_t** value);
typedef FREResult (*PFN_FREAcquireBitmapData2)(FREObject object, FREBitmapData2* descriptorToSet);
typedef FREResult (*PFN_FREInvalidateBitmapDataRect)(FREObject object, uint32_t x, uint32_t y, uint32_t width, uint32_t height);
typedef FREResult (*PFN_FREReleaseBitmapData)(FREObject object);

} // extern "C"

static PFN_FRENewObjectFromBool        pFRENewObjectFromBool        = nullptr;
static PFN_FRENewObjectFromInt32       pFRENewObjectFromInt32       = nullptr;
static PFN_FREGetObjectAsInt32         pFREGetObjectAsInt32         = nullptr;
static PFN_FREGetObjectAsDouble        pFREGetObjectAsDouble        = nullptr;
static PFN_FRENewObjectFromUTF8        pFRENewObjectFromUTF8        = nullptr;
static PFN_FREGetObjectAsUTF8          pFREGetObjectAsUTF8          = nullptr;
static PFN_FREAcquireBitmapData2       pFREAcquireBitmapData2       = nullptr;
static PFN_FREInvalidateBitmapDataRect pFREInvalidateBitmapDataRect = nullptr;
static PFN_FREReleaseBitmapData        pFREReleaseBitmapData        = nullptr;

static void resolveFRE() {
    if (pFRENewObjectFromBool) return;
    HMODULE hAir = GetModuleHandleW(L"Adobe AIR.dll");
    if (!hAir) hAir = GetModuleHandleW(nullptr);
    if (!hAir) return;
    pFRENewObjectFromBool        = reinterpret_cast<PFN_FRENewObjectFromBool>(GetProcAddress(hAir, "FRENewObjectFromBool"));
    pFRENewObjectFromInt32       = reinterpret_cast<PFN_FRENewObjectFromInt32>(GetProcAddress(hAir, "FRENewObjectFromInt32"));
    pFREGetObjectAsInt32         = reinterpret_cast<PFN_FREGetObjectAsInt32>(GetProcAddress(hAir, "FREGetObjectAsInt32"));
    pFREGetObjectAsDouble        = reinterpret_cast<PFN_FREGetObjectAsDouble>(GetProcAddress(hAir, "FREGetObjectAsDouble"));
    pFRENewObjectFromUTF8        = reinterpret_cast<PFN_FRENewObjectFromUTF8>(GetProcAddress(hAir, "FRENewObjectFromUTF8"));
    pFREGetObjectAsUTF8          = reinterpret_cast<PFN_FREGetObjectAsUTF8>(GetProcAddress(hAir, "FREGetObjectAsUTF8"));
    pFREAcquireBitmapData2       = reinterpret_cast<PFN_FREAcquireBitmapData2>(GetProcAddress(hAir, "FREAcquireBitmapData2"));
    pFREInvalidateBitmapDataRect = reinterpret_cast<PFN_FREInvalidateBitmapDataRect>(GetProcAddress(hAir, "FREInvalidateBitmapDataRect"));
    pFREReleaseBitmapData        = reinterpret_cast<PFN_FREReleaseBitmapData>(GetProcAddress(hAir, "FREReleaseBitmapData"));
}

static FREObject makeBool(bool v) {
    FREObject o = nullptr;
    if (pFRENewObjectFromBool) pFRENewObjectFromBool(v ? 1u : 0u, &o);
    return o;
}
static FREObject makeInt(int32_t v) {
    FREObject o = nullptr;
    if (pFRENewObjectFromInt32) pFRENewObjectFromInt32(v, &o);
    return o;
}
static FREObject makeStr(const std::string& s) {
    FREObject o = nullptr;
    if (pFRENewObjectFromUTF8) pFRENewObjectFromUTF8(static_cast<uint32_t>(s.size()), reinterpret_cast<const uint8_t*>(s.c_str()), &o);
    return o;
}
static int32_t getInt(FREObject o, int32_t def = 0) {
    int32_t v = def;
    if (o && pFREGetObjectAsInt32 && pFREGetObjectAsInt32(o, &v) == FRE_OK) return v;
    return def;
}
static double getDouble(FREObject o, double def = 0.0) {
    double v = def;
    if (o && pFREGetObjectAsDouble && pFREGetObjectAsDouble(o, &v) == FRE_OK) return v;
    return def;
}
static std::string getStr(FREObject o) {
    if (!o || !pFREGetObjectAsUTF8) return {};
    uint32_t len = 0;
    const uint8_t* ptr = nullptr;
    if (pFREGetObjectAsUTF8(o, &len, &ptr) == FRE_OK && ptr && len > 0)
        return std::string(reinterpret_cast<const char*>(ptr), len);
    return {};
}

// ============================================================================
// Tiny self-contained JSON parser for glTF 2.0 JSON chunk
// ============================================================================
struct JVal {
    enum Type { Null, Bool, Num, Str, Arr, Obj } type = Null;
    bool b = false;
    double n = 0.0;
    std::string s;
    std::vector<JVal> a;
    std::map<std::string, JVal> o;

    const JVal* get(const std::string& k) const {
        if (type != Obj) return nullptr;
        auto it = o.find(k);
        return it == o.end() ? nullptr : &it->second;
    }
    int asInt(int def = 0) const { return type == Num ? static_cast<int>(n) : def; }
    float asFloat(float def = 0.0f) const { return type == Num ? static_cast<float>(n) : def; }
    std::string asStr(const std::string& def = "") const { return type == Str ? s : def; }
    bool asBool(bool def = false) const { return type == Bool ? b : def; }
};

struct JsonParser {
    const char* p;
    const char* end;

    void skipWs() {
        while (p < end && (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n')) ++p;
    }

    JVal parse() {
        skipWs();
        if (p >= end) return {};
        char c = *p;
        if (c == '{') return parseObj();
        if (c == '[') return parseArr();
        if (c == '"') return parseStrVal();
        if (c == 't' && end - p >= 4 && std::memcmp(p, "true", 4) == 0) { p += 4; JVal v; v.type = JVal::Bool; v.b = true; return v; }
        if (c == 'f' && end - p >= 5 && std::memcmp(p, "false", 5) == 0) { p += 5; JVal v; v.type = JVal::Bool; v.b = false; return v; }
        if (c == 'n' && end - p >= 4 && std::memcmp(p, "null", 4) == 0) { p += 4; return {}; }
        return parseNum();
    }

    std::string parseString() {
        std::string out;
        if (p < end && *p == '"') ++p;
        while (p < end && *p != '"') {
            if (*p == '\\' && p + 1 < end) {
                ++p;
                char e = *p++;
                switch (e) {
                    case '"': out.push_back('"'); break;
                    case '\\': out.push_back('\\'); break;
                    case '/': out.push_back('/'); break;
                    case 'b': out.push_back('\b'); break;
                    case 'f': out.push_back('\f'); break;
                    case 'n': out.push_back('\n'); break;
                    case 'r': out.push_back('\r'); break;
                    case 't': out.push_back('\t'); break;
                    case 'u': if (end - p >= 4) p += 4; break;
                    default: out.push_back(e); break;
                }
            } else {
                out.push_back(*p++);
            }
        }
        if (p < end && *p == '"') ++p;
        return out;
    }

    JVal parseStrVal() {
        JVal v; v.type = JVal::Str; v.s = parseString(); return v;
    }

    JVal parseNum() {
        char* next = nullptr;
        double d = std::strtod(p, &next);
        if (next && next > p) p = next;
        else if (p < end) ++p;
        JVal v; v.type = JVal::Num; v.n = d; return v;
    }

    JVal parseArr() {
        JVal v; v.type = JVal::Arr;
        ++p; // '['
        skipWs();
        while (p < end && *p != ']') {
            v.a.push_back(parse());
            skipWs();
            if (p < end && *p == ',') ++p;
            skipWs();
        }
        if (p < end && *p == ']') ++p;
        return v;
    }

    JVal parseObj() {
        JVal v; v.type = JVal::Obj;
        ++p; // '{'
        skipWs();
        while (p < end && *p != '}') {
            skipWs();
            if (p >= end || *p != '"') break;
            std::string key = parseString();
            skipWs();
            if (p < end && *p == ':') ++p;
            v.o[key] = parse();
            skipWs();
            if (p < end && *p == ',') ++p;
            skipWs();
        }
        if (p < end && *p == '}') ++p;
        return v;
    }
};

// ============================================================================
// D3D11 Shaders & Vertex Format
// ============================================================================
struct Vertex3D {
    float px, py, pz;
    float nx, ny, nz;
    float u, v;
    float cr, cg, cb, ca;
};

struct alignas(16) ConstantBufferData {
    XMFLOAT4X4 worldViewProj;
    XMFLOAT4X4 world;
    XMFLOAT4   baseColorFactor;
    XMFLOAT4   emissiveFactor; // xyz = emissive, w = alphaCutoff
    XMFLOAT4   flags;          // x = hasBaseTex, y = hasEmissiveTex, z = alphaMode (0=opaque,1=mask,2=blend), w = spriteMode
    XMFLOAT4   anim;           // x = timeSec, y = fxType (0=norm,1=scrollV,2=water,3=sparkle,4=refl), z = twilight, w = 0
};

static const char* kHlslShader = R"(
cbuffer CB : register(b0) {
    float4x4 gWVP;
    float4x4 gWorld;
    float4   gBaseColor;
    float4   gEmissive;
    float4   gFlags;
    float4   gAnim;
};

Texture2D gBaseTex     : register(t0);
Texture2D gEmissiveTex : register(t1);
SamplerState gSamp     : register(s0);

struct VSIn {
    float3 pos : POSITION;
    float3 nrm : NORMAL;
    float2 uv  : TEXCOORD0;
    float4 col : COLOR0;
};

struct PSIn {
    float4 pos  : SV_POSITION;
    float3 wnrm : TEXCOORD0;
    float2 uv   : TEXCOORD1;
    float4 col  : COLOR0;
    float3 wpos : TEXCOORD2;
};

PSIn VSMain(VSIn i) {
    PSIn o;
    float3 p = i.pos;
    if (gAnim.y > 4.5f && gAnim.y < 5.5f) {
        // fx=5: quantized 8fps hand-drawn 3D boiling-line wobble
        float bt = floor(gAnim.x * 8.0f);
        float h1 = frac(sin(dot(floor(p * 4.0f) + bt * 1.37f, float3(12.9898f, 78.233f, 37.719f))) * 43758.5453f);
        float h2 = frac(sin(dot(floor(p * 4.0f) + bt * 2.19f, float3(93.989f, 67.345f, 11.135f))) * 24634.6345f);
        p.x += (h1 - 0.5f) * 0.045f;
        p.y += (h2 - 0.5f) * 0.045f;
    }
    o.pos  = mul(float4(p, 1.0f), gWVP);
    o.wnrm = normalize(mul(float4(i.nrm, 0.0f), gWorld).xyz);
    o.wpos = mul(float4(p, 1.0f), gWorld).xyz;
    o.uv   = i.uv;
    o.col  = i.col;
    return o;
}

float4 PSMain(PSIn i) : SV_TARGET {
    if (gFlags.w > 0.5f) {
        // Unlit premultiplied 3D sprite cutout (Paper Mario / Game & Watch pause plane)
        float4 sp = gBaseTex.Sample(gSamp, i.uv);
        if (sp.a < 0.05f) discard;
        return sp;
    }

    float t = gAnim.x;
    float fx = gAnim.y;
    float2 uv = i.uv;
    if (fx > 0.5f && fx < 1.5f) {
        // fx=1: flowing waterfall / spout vertical UV scroll
        uv.y -= t * 0.75f;
    } else if (fx > 1.5f && fx < 2.5f) {
        // fx=2: shimmering reflective fountain water surface
        uv.x += sin(t * 1.4f + i.wpos.z * 0.8f) * 0.012f;
        uv.y += cos(t * 1.1f + i.wpos.x * 0.8f) * 0.012f;
    } else if (fx > 2.5f && fx < 3.5f) {
        // fx=3: rising glowing water spray / sparkles
        uv.y += t * 0.45f;
    }

    float4 baseCol = gBaseColor * i.col;
    if (gFlags.x > 0.5f) {
        baseCol *= gBaseTex.Sample(gSamp, uv);
    }

    if (fx > 2.5f && fx < 3.5f) {
        // Soft glowing cyan-white water mist / sparkles (eliminates harsh gray bubble discs)
        float lum = dot(baseCol.rgb, float3(0.3f, 0.59f, 0.11f));
        float pulse = 0.72f + 0.28f * sin(t * 4.5f + i.wpos.x * 2.1f + i.wpos.y * 3.0f);
        float a = saturate(baseCol.a * lum * 0.55f * pulse);
        if (a < 0.03f) discard;
        float3 glowRgb = lerp(float3(0.62f, 0.88f, 1.0f), float3(1.0f, 0.96f, 1.0f), lum);
        return float4(glowRgb * a, a);
    }

    if (gFlags.z > 0.5f && gFlags.z < 1.5f) {
        if (baseCol.a < gEmissive.w) discard;
        baseCol.a = 1.0f;
    } else if (gFlags.z < 0.5f) {
        baseCol.a = 1.0f;
    }

    float3 N = normalize(i.wnrm);
    float3 L1 = normalize(float3(0.35f, 0.80f, 0.48f));
    float3 L2 = normalize(float3(-0.55f, 0.30f, -0.78f));
    float ndl1 = saturate(dot(N, L1));
    float ndl2 = saturate(dot(N, L2));
    float hemi = 0.5f + 0.5f * N.y;

    float3 lit;
    if (gAnim.z > 0.5f) {
        // Dreamy Melee Fountain of Dreams twilight lighting: indigo/violet shadows + warm Star Rod point glow + specular
        float3 skyAmb = lerp(float3(0.24f, 0.18f, 0.42f), float3(0.46f, 0.44f, 0.68f), hemi);
        float3 keyCol = float3(0.95f, 0.92f, 1.05f) * (0.34f * ndl1) + float3(0.65f, 0.75f, 1.0f) * (0.16f * ndl2);
        // Star Rod fountain point light at (0, 2.3, -1.8)
        float3 toStar = float3(0.0f, 2.3f, -1.8f) - i.wpos;
        float distSq = dot(toStar, toStar) + 3.5f;
        float atten = saturate(8.5f / distSq);
        float3 starGlow = float3(0.55f, 0.88f, 1.0f) * atten * (0.55f + 0.15f * sin(t * 2.4f));
        lit = baseCol.rgb * (skyAmb + keyCol + starGlow);
        // Specular sheen on water & waterfalls
        if ((fx > 0.5f && fx < 2.5f) || fx > 3.5f) {
            float3 V = normalize(float3(0.0f, 3.0f, 18.0f) - i.wpos);
            float3 H = normalize(L1 + V);
            float spec = pow(saturate(dot(N, H)), 28.0f);
            lit += float3(0.75f, 0.92f, 1.0f) * spec * 0.45f;
        }
        if (fx > 1.5f && fx < 2.5f) {
            // Translucent water surface so mirrored reflection underneath shines through
            float shimmer = 0.08f * sin(t * 3.0f + i.wpos.x * 1.8f - i.wpos.z * 1.5f);
            lit = saturate(lit + float3(0.06f, 0.12f, 0.18f) + shimmer);
            baseCol.a *= 0.62f;
        } else if (fx > 3.5f) {
            // Mirrored reflection tint underneath water
            lit *= float3(0.72f, 0.82f, 1.05f);
            baseCol.a *= 0.68f;
        }
    } else {
        lit = baseCol.rgb * (0.34f + 0.18f * hemi + 0.36f * ndl1 + 0.14f * ndl2);
        // Play-plane vs background visual readability:
        // 1) Crisp top-edge highlight on walkable play-plane floors (|z| < 2.2) so standable ledges pop immediately
        float playMask = 1.0f - smoothstep(2.0f, 3.0f, abs(i.wpos.z));
        float topRim = saturate((N.y - 0.70f) / 0.30f) * playMask;
        lit += (baseCol.rgb * 0.14f + float3(0.08f, 0.09f, 0.11f)) * topRim;
        // 2) Atmospheric depth separation on deep background 3D props (z < -2.8) so scenery clearly recedes behind play plane
        float bgFade = smoothstep(-2.6f, -5.2f, i.wpos.z);
        if (bgFade > 0.001f) {
            float lumBg = dot(lit, float3(0.299f, 0.587f, 0.114f));
            float3 mutedBg = lerp(lit, float3(lumBg, lumBg, lumBg), 0.38f * bgFade);
            mutedBg *= (1.0f - 0.32f * bgFade);
            lit = lerp(mutedBg, float3(0.16f, 0.21f, 0.31f), 0.24f * bgFade);
        }
    }

    float3 em = gEmissive.rgb;
    if (gFlags.y > 0.5f) {
        em *= gEmissiveTex.Sample(gSamp, uv).rgb;
    }
    float3 finalRgb = saturate(lit + em);
    // Premultiply RGB by alpha for Flash BitmapData (isPremultiplied = true)
    return float4(finalRgb * baseCol.a, baseCol.a);
}
)";

// ============================================================================
// Scene & D3D11 State
// ============================================================================
struct GpuPrimitive {
    ComPtr<ID3D11Buffer> vb;
    ComPtr<ID3D11Buffer> ib;
    UINT indexCount = 0;
    DXGI_FORMAT indexFmt = DXGI_FORMAT_R32_UINT;
    int materialIdx = -1;
};

struct GpuMaterial {
    XMFLOAT4 baseColor = { 1, 1, 1, 1 };
    XMFLOAT3 emissive  = { 0, 0, 0 };
    float alphaCutoff  = 0.5f;
    int alphaMode      = 0; // 0=OPAQUE, 1=MASK, 2=BLEND
    bool doubleSided   = false;
    int baseTexIdx     = -1;
    int emissiveTexIdx = -1;
    int fxType         = 0; // 0=normal, 1=scrollV, 2=water, 3=sparkle, 4=refl
};

struct SceneDrawItem {
    int meshIdx = -1;
    int nodeIdx = -1;
    XMFLOAT4X4 worldMat;
};

struct CustomDrawBatch {
    GpuPrimitive prim;
    ComPtr<ID3D11ShaderResourceView> tex;
    XMFLOAT4 baseColor = { 1, 1, 1, 1 };
    XMFLOAT3 emissive  = { 0, 0, 0 };
    int fxType = 0;
    int shapeId = -1;
    XMFLOAT3 offset = { 0, 0, 0 };
};

struct Scene3D {
    int width = 960;
    int height = 540;
    UINT msaaSamples = 1;
    ComPtr<ID3D11Texture2D>          rtMsaaTex;
    ComPtr<ID3D11Texture2D>          rtTex;
    ComPtr<ID3D11RenderTargetView>   rtv;
    ComPtr<ID3D11Texture2D>          dsTex;
    ComPtr<ID3D11DepthStencilView>   dsv;
    ComPtr<ID3D11Texture2D>          stagingTex[2];
    int                              stagingWriteIdx = 0;
    bool                             hasPrevStaging = false;

    std::vector<ComPtr<ID3D11ShaderResourceView>> textures;
    std::vector<GpuMaterial>                      materials;
    std::vector<std::vector<GpuPrimitive>>        meshes;
    std::vector<SceneDrawItem>                    drawItems;
    std::vector<XMFLOAT3>                         meshMins;
    std::vector<XMFLOAT3>                         meshMaxs;
    XMFLOAT3                                      sceneMin = { -1, -1, -1 };
    XMFLOAT3                                      sceneMax = {  1,  1,  1 };
    bool                                          loggedFirstRender = false;
    float                                         orbitYawDeg = 0.0f;
    float                                         orbitPitchDeg = 0.0f;
    float                                         animTime = 0.0f;
    bool                                          twilightLighting = false;
    std::map<int, XMFLOAT3>                       nodeOffsets;
    ComPtr<ID3D11ShaderResourceView>              spriteSrv;
    ComPtr<ID3D11Buffer>                          spriteVb;
    ComPtr<ID3D11Buffer>                          spriteIb;
    bool                                          hasSpritePlane = false;
    bool                                          hasTint = false;
    XMFLOAT3                                      tintRgb = { 0.04f, 0.14f, 0.94f };
    bool                                          hasCustomBoxes = false;
    GpuPrimitive                                  customFill;
    GpuPrimitive                                  customInk;
    std::vector<CustomDrawBatch>                  customBatches;
    float                                         lastCx = 0.0f;
    float                                         lastTopY = 0.0f;
    float                                         lastCz = 0.0f;
    float                                         lastModelW = 1.0f;
    bool                                          hasLastFrameRef = false;
};

static void logAne(const std::string& msg) {
    char tmp[MAX_PATH] = {};
    if (GetTempPathA(MAX_PATH, tmp) == 0) return;
    std::string p = std::string(tmp) + "mesh3d_ane.log";
    std::ofstream f(p, std::ios::app);
    if (f) f << msg << "\n";
}

static std::mutex gMutex;
static std::string gLastError;
static ComPtr<ID3D11Device>            gDevice;
static ComPtr<ID3D11DeviceContext>     gContext;
static ComPtr<ID3D11VertexShader>      gVS;
static ComPtr<ID3D11PixelShader>       gPS;
static ComPtr<ID3D11InputLayout>       gLayout;
static ComPtr<ID3D11Buffer>            gCB;
static ComPtr<ID3D11SamplerState>      gSampler;
static ComPtr<ID3D11SamplerState>      gSamplerPoint;
static ComPtr<ID3D11RasterizerState>   gRsCull;
static ComPtr<ID3D11RasterizerState>   gRsNoCull;
static ComPtr<ID3D11BlendState>        gBlendOpaque;
static ComPtr<ID3D11BlendState>        gBlendAlpha;
static ComPtr<ID3D11DepthStencilState> gDsOpaque;
static ComPtr<ID3D11DepthStencilState> gDsAlpha;
static std::map<int, std::unique_ptr<Scene3D>> gScenes;
static std::map<std::string, ComPtr<ID3D11ShaderResourceView>> gMatTexCache;
static int gNextHandle = 1;
static bool gMeshLowPowerGpu = false;

static bool meshEnvFlag(const char* name) {
    char buf[16] = {};
    DWORD n = GetEnvironmentVariableA(name, buf, sizeof(buf));
    return n > 0 && (buf[0] == '1' || buf[0] == 't' || buf[0] == 'T' || buf[0] == 'y' || buf[0] == 'Y');
}

static bool ensureD3D11() {
    if (gDevice && gContext) return true;

    D3D_FEATURE_LEVEL levels[] = { D3D_FEATURE_LEVEL_11_0, D3D_FEATURE_LEVEL_10_1, D3D_FEATURE_LEVEL_10_0 };
    D3D_FEATURE_LEVEL outLevel = D3D_FEATURE_LEVEL_11_0;
    bool forceWarp = meshEnvFlag("SSF2_POTATO_WARP");
    HRESULT hr = E_FAIL;
    bool isWarp = false;
    if (!forceWarp) {
        hr = D3D11CreateDevice(
            nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, 0,
            levels, _countof(levels), D3D11_SDK_VERSION,
            &gDevice, &outLevel, &gContext);
    }
    if (FAILED(hr)) {
        hr = D3D11CreateDevice(
            nullptr, D3D_DRIVER_TYPE_WARP, nullptr, 0,
            levels, _countof(levels), D3D11_SDK_VERSION,
            &gDevice, &outLevel, &gContext);
        isWarp = true;
    }
    if (FAILED(hr)) {
        gLastError = "D3D11CreateDevice failed";
        return false;
    }
    gMeshLowPowerGpu = isWarp || meshEnvFlag("SSF2_LOW_GPU");
    if (!gMeshLowPowerGpu) {
        ComPtr<IDXGIDevice> dxDev;
        ComPtr<IDXGIAdapter> ad;
        if (SUCCEEDED(gDevice.As(&dxDev)) && SUCCEEDED(dxDev->GetAdapter(&ad))) {
            DXGI_ADAPTER_DESC desc = {};
            if (SUCCEEDED(ad->GetDesc(&desc))) {
                size_t vramMb = static_cast<size_t>(desc.DedicatedVideoMemory / (1024ULL * 1024ULL));
                if (vramMb <= 512) gMeshLowPowerGpu = true;
            }
        }
    }

    ComPtr<ID3DBlob> vsBlob, psBlob, errBlob;
    hr = D3DCompile(kHlslShader, std::strlen(kHlslShader), "Stage3D", nullptr, nullptr, "VSMain", "vs_4_0", D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &vsBlob, &errBlob);
    if (FAILED(hr)) {
        gLastError = errBlob ? std::string(static_cast<const char*>(errBlob->GetBufferPointer()), errBlob->GetBufferSize()) : "VS compile failed";
        return false;
    }
    hr = D3DCompile(kHlslShader, std::strlen(kHlslShader), "Stage3D", nullptr, nullptr, "PSMain", "ps_4_0", D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &psBlob, &errBlob);
    if (FAILED(hr)) {
        gLastError = errBlob ? std::string(static_cast<const char*>(errBlob->GetBufferPointer()), errBlob->GetBufferSize()) : "PS compile failed";
        return false;
    }

    gDevice->CreateVertexShader(vsBlob->GetBufferPointer(), vsBlob->GetBufferSize(), nullptr, &gVS);
    gDevice->CreatePixelShader(psBlob->GetBufferPointer(), psBlob->GetBufferSize(), nullptr, &gPS);

    D3D11_INPUT_ELEMENT_DESC ied[] = {
        { "POSITION",  0, DXGI_FORMAT_R32G32B32_FLOAT,    0, 0,  D3D11_INPUT_PER_VERTEX_DATA, 0 },
        { "NORMAL",    0, DXGI_FORMAT_R32G32B32_FLOAT,    0, 12, D3D11_INPUT_PER_VERTEX_DATA, 0 },
        { "TEXCOORD",  0, DXGI_FORMAT_R32G32_FLOAT,       0, 24, D3D11_INPUT_PER_VERTEX_DATA, 0 },
        { "COLOR",     0, DXGI_FORMAT_R32G32B32A32_FLOAT, 0, 32, D3D11_INPUT_PER_VERTEX_DATA, 0 }
    };
    gDevice->CreateInputLayout(ied, _countof(ied), vsBlob->GetBufferPointer(), vsBlob->GetBufferSize(), &gLayout);

    D3D11_BUFFER_DESC cbd = {};
    cbd.ByteWidth = sizeof(ConstantBufferData);
    cbd.Usage = D3D11_USAGE_DEFAULT;
    cbd.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
    gDevice->CreateBuffer(&cbd, nullptr, &gCB);

    D3D11_SAMPLER_DESC sd = {};
    sd.Filter = D3D11_FILTER_ANISOTROPIC;
    sd.MaxAnisotropy = 8;
    sd.AddressU = D3D11_TEXTURE_ADDRESS_WRAP;
    sd.AddressV = D3D11_TEXTURE_ADDRESS_WRAP;
    sd.AddressW = D3D11_TEXTURE_ADDRESS_WRAP;
    sd.MaxLOD = D3D11_FLOAT32_MAX;
    gDevice->CreateSamplerState(&sd, &gSampler);

    D3D11_SAMPLER_DESC sdp = {};
    sdp.Filter = D3D11_FILTER_MIN_MAG_MIP_POINT;
    sdp.AddressU = D3D11_TEXTURE_ADDRESS_CLAMP;
    sdp.AddressV = D3D11_TEXTURE_ADDRESS_CLAMP;
    sdp.AddressW = D3D11_TEXTURE_ADDRESS_CLAMP;
    sdp.MaxLOD = D3D11_FLOAT32_MAX;
    gDevice->CreateSamplerState(&sdp, &gSamplerPoint);

    D3D11_RASTERIZER_DESC rd = {};
    rd.FillMode = D3D11_FILL_SOLID;
    rd.CullMode = D3D11_CULL_BACK;
    rd.FrontCounterClockwise = TRUE; // glTF is CCW right-handed
    rd.DepthClipEnable = TRUE;
    rd.MultisampleEnable = TRUE;
    gDevice->CreateRasterizerState(&rd, &gRsCull);
    rd.CullMode = D3D11_CULL_NONE;
    gDevice->CreateRasterizerState(&rd, &gRsNoCull);

    D3D11_BLEND_DESC bd = {};
    bd.RenderTarget[0].RenderTargetWriteMask = D3D11_COLOR_WRITE_ENABLE_ALL;
    gDevice->CreateBlendState(&bd, &gBlendOpaque);
    bd.RenderTarget[0].BlendEnable = TRUE;
    bd.RenderTarget[0].SrcBlend = D3D11_BLEND_ONE; // shader outputs premultiplied RGB
    bd.RenderTarget[0].DestBlend = D3D11_BLEND_INV_SRC_ALPHA;
    bd.RenderTarget[0].BlendOp = D3D11_BLEND_OP_ADD;
    bd.RenderTarget[0].SrcBlendAlpha = D3D11_BLEND_ONE;
    bd.RenderTarget[0].DestBlendAlpha = D3D11_BLEND_INV_SRC_ALPHA;
    bd.RenderTarget[0].BlendOpAlpha = D3D11_BLEND_OP_ADD;
    gDevice->CreateBlendState(&bd, &gBlendAlpha);

    D3D11_DEPTH_STENCIL_DESC dsd = {};
    dsd.DepthEnable = TRUE;
    dsd.DepthWriteMask = D3D11_DEPTH_WRITE_MASK_ALL;
    dsd.DepthFunc = D3D11_COMPARISON_LESS_EQUAL;
    gDevice->CreateDepthStencilState(&dsd, &gDsOpaque);
    dsd.DepthWriteMask = D3D11_DEPTH_WRITE_MASK_ZERO;
    gDevice->CreateDepthStencilState(&dsd, &gDsAlpha);

    return true;
}

static ComPtr<ID3D11ShaderResourceView> decodeImageWic(const uint8_t* bytes, size_t size) {
    if (!bytes || size == 0) return nullptr;
    CoInitializeEx(nullptr, COINIT_MULTITHREADED);

    ComPtr<IWICImagingFactory> factory;
    if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory))))
        return nullptr;

    ComPtr<IWICStream> stream;
    if (FAILED(factory->CreateStream(&stream))) return nullptr;
    if (FAILED(stream->InitializeFromMemory(const_cast<BYTE*>(bytes), static_cast<DWORD>(size)))) return nullptr;

    ComPtr<IWICBitmapDecoder> decoder;
    if (FAILED(factory->CreateDecoderFromStream(stream.Get(), nullptr, WICDecodeMetadataCacheOnDemand, &decoder))) return nullptr;

    ComPtr<IWICBitmapFrameDecode> frame;
    if (FAILED(decoder->GetFrame(0, &frame))) return nullptr;

    ComPtr<IWICFormatConverter> conv;
    if (FAILED(factory->CreateFormatConverter(&conv))) return nullptr;
    if (FAILED(conv->Initialize(frame.Get(), GUID_WICPixelFormat32bppRGBA, WICBitmapDitherTypeNone, nullptr, 0.0, WICBitmapPaletteTypeCustom)))
        return nullptr;

    UINT w = 0, h = 0;
    conv->GetSize(&w, &h);
    if (w == 0 || h == 0) return nullptr;

    std::vector<uint8_t> pixels(static_cast<size_t>(w) * h * 4);
    if (FAILED(conv->CopyPixels(nullptr, w * 4, static_cast<UINT>(pixels.size()), pixels.data())))
        return nullptr;

    D3D11_TEXTURE2D_DESC td = {};
    td.Width = w;
    td.Height = h;
    td.MipLevels = 0;
    td.ArraySize = 1;
    td.Format = DXGI_FORMAT_R8G8B8A8_UNORM;
    td.SampleDesc.Count = 1;
    td.Usage = D3D11_USAGE_DEFAULT;
    td.BindFlags = D3D11_BIND_SHADER_RESOURCE | D3D11_BIND_RENDER_TARGET;
    td.MiscFlags = D3D11_RESOURCE_MISC_GENERATE_MIPS;

    ComPtr<ID3D11Texture2D> tex;
    if (FAILED(gDevice->CreateTexture2D(&td, nullptr, &tex))) return nullptr;
    gContext->UpdateSubresource(tex.Get(), 0, nullptr, pixels.data(), w * 4, 0);

    ComPtr<ID3D11ShaderResourceView> srv;
    if (FAILED(gDevice->CreateShaderResourceView(tex.Get(), nullptr, &srv))) return nullptr;
    gContext->GenerateMips(srv.Get());
    return srv;
}

// Helper to read float elements from a glTF accessor
struct AccessorView {
    const uint8_t* base = nullptr;
    size_t count = 0;
    size_t stride = 0;
    int componentType = 5126; // 5126=FLOAT, 5123=USHORT, 5125=UINT, 5121=UBYTE
    int numComps = 1;
    bool normalized = false;

    float readFloat(size_t idx, int comp) const {
        if (!base || idx >= count || comp >= numComps) return 0.0f;
        const uint8_t* p = base + idx * stride;
        switch (componentType) {
            case 5126: { float f; std::memcpy(&f, p + comp * 4, 4); return f; }
            case 5123: { uint16_t u; std::memcpy(&u, p + comp * 2, 2); return normalized ? (u / 65535.0f) : static_cast<float>(u); }
            case 5121: { uint8_t u = p[comp]; return normalized ? (u / 255.0f) : static_cast<float>(u); }
            case 5122: { int16_t s; std::memcpy(&s, p + comp * 2, 2); return normalized ? std::max(-1.0f, s / 32767.0f) : static_cast<float>(s); }
            case 5125: { uint32_t u; std::memcpy(&u, p + comp * 4, 4); return static_cast<float>(u); }
            default: return 0.0f;
        }
    }

    uint32_t readUInt(size_t idx) const {
        if (!base || idx >= count) return 0;
        const uint8_t* p = base + idx * stride;
        switch (componentType) {
            case 5125: { uint32_t u; std::memcpy(&u, p, 4); return u; }
            case 5123: { uint16_t u; std::memcpy(&u, p, 2); return u; }
            case 5121: return p[0];
            default: return 0;
        }
    }
};

static AccessorView makeAccessorView(const JVal& root, int accIdx, const uint8_t* bin, size_t binLen) {
    AccessorView av;
    auto* accs = root.get("accessors");
    auto* bvs = root.get("bufferViews");
    if (!accs || !bvs || accIdx < 0 || static_cast<size_t>(accIdx) >= accs->a.size()) return av;
    const JVal& acc = accs->a[accIdx];
    int bvIdx = acc.get("bufferView") ? acc.get("bufferView")->asInt(-1) : -1;
    if (bvIdx < 0 || static_cast<size_t>(bvIdx) >= bvs->a.size()) return av;
    const JVal& bv = bvs->a[bvIdx];

    av.count = static_cast<size_t>(acc.get("count") ? acc.get("count")->asInt(0) : 0);
    av.componentType = acc.get("componentType") ? acc.get("componentType")->asInt(5126) : 5126;
    av.normalized = acc.get("normalized") ? acc.get("normalized")->asBool(false) : false;
    std::string tStr = acc.get("type") ? acc.get("type")->asStr("SCALAR") : "SCALAR";
    if (tStr == "VEC2") av.numComps = 2;
    else if (tStr == "VEC3") av.numComps = 3;
    else if (tStr == "VEC4") av.numComps = 4;
    else av.numComps = 1;

    size_t compBytes = (av.componentType == 5126 || av.componentType == 5125) ? 4 :
                       (av.componentType == 5123 || av.componentType == 5122) ? 2 : 1;
    size_t bvOff = static_cast<size_t>(bv.get("byteOffset") ? bv.get("byteOffset")->asInt(0) : 0);
    size_t accOff = static_cast<size_t>(acc.get("byteOffset") ? acc.get("byteOffset")->asInt(0) : 0);
    size_t bvStride = static_cast<size_t>(bv.get("byteStride") ? bv.get("byteStride")->asInt(0) : 0);
    av.stride = bvStride > 0 ? bvStride : (compBytes * av.numComps);

    size_t totalOff = bvOff + accOff;
    if (totalOff < binLen) av.base = bin + totalOff;
    return av;
}

static XMMATRIX nodeLocalMatrix(const JVal& node) {
    if (auto* m = node.get("matrix"); m && m->type == JVal::Arr && m->a.size() == 16) {
        XMFLOAT4X4 fm;
        float* dst = &fm._11;
        for (int i = 0; i < 16; ++i) dst[i] = m->a[i].asFloat();
        return XMLoadFloat4x4(&fm);
    }
    XMVECTOR t = XMVectorZero();
    XMVECTOR r = XMQuaternionIdentity();
    XMVECTOR s = XMVectorSet(1, 1, 1, 0);
    if (auto* tv = node.get("translation"); tv && tv->a.size() >= 3)
        t = XMVectorSet(tv->a[0].asFloat(), tv->a[1].asFloat(), tv->a[2].asFloat(), 0);
    if (auto* rv = node.get("rotation"); rv && rv->a.size() >= 4)
        r = XMVectorSet(rv->a[0].asFloat(), rv->a[1].asFloat(), rv->a[2].asFloat(), rv->a[3].asFloat());
    if (auto* sv = node.get("scale"); sv && sv->a.size() >= 3)
        s = XMVectorSet(sv->a[0].asFloat(1), sv->a[1].asFloat(1), sv->a[2].asFloat(1), 0);
    return XMMatrixScalingFromVector(s) * XMMatrixRotationQuaternion(r) * XMMatrixTranslationFromVector(t);
}

static void collectNodeDraws(const JVal& nodesArr, int nodeIdx, const XMMATRIX& parentMat, std::vector<SceneDrawItem>& out) {
    if (nodeIdx < 0 || static_cast<size_t>(nodeIdx) >= nodesArr.a.size()) return;
    const JVal& node = nodesArr.a[nodeIdx];
    XMMATRIX world = nodeLocalMatrix(node) * parentMat;
    if (auto* mesh = node.get("mesh")) {
        SceneDrawItem item;
        item.meshIdx = mesh->asInt(-1);
        item.nodeIdx = nodeIdx;
        XMStoreFloat4x4(&item.worldMat, world);
        if (item.meshIdx >= 0) out.push_back(item);
    }
    if (auto* ch = node.get("children"); ch && ch->type == JVal::Arr) {
        for (const auto& c : ch->a)
            collectNodeDraws(nodesArr, c.asInt(-1), world, out);
    }
}

static int loadGlbInternal(const std::string& utf8Path, int width, int height) {
    if (!ensureD3D11()) return -1;
    width = std::clamp(width, 64, 1920);
    height = std::clamp(height, 64, 1080);

    // Convert UTF-8 path to wide string
    int wlen = MultiByteToWideChar(CP_UTF8, 0, utf8Path.c_str(), -1, nullptr, 0);
    std::wstring wpath(wlen > 0 ? wlen - 1 : 0, L'\0');
    if (wlen > 0) MultiByteToWideChar(CP_UTF8, 0, utf8Path.c_str(), -1, wpath.data(), wlen);

    std::ifstream f(wpath, std::ios::binary | std::ios::ate);
    if (!f) { gLastError = "Failed to open GLB: " + utf8Path; return -1; }
    size_t fileSize = static_cast<size_t>(f.tellg());
    if (fileSize < 28) { gLastError = "GLB too small"; return -1; }
    std::vector<uint8_t> data(fileSize);
    f.seekg(0);
    f.read(reinterpret_cast<char*>(data.data()), fileSize);

    uint32_t magic = 0, version = 0;
    std::memcpy(&magic, data.data(), 4);
    std::memcpy(&version, data.data() + 4, 4);
    if (magic != 0x46546C67u || version != 2u) { gLastError = "Not a glTF 2.0 binary (.glb)"; return -1; }

    const char* jsonPtr = nullptr; size_t jsonLen = 0;
    const uint8_t* binPtr = nullptr; size_t binLen = 0;
    size_t pos = 12;
    while (pos + 8 <= fileSize) {
        uint32_t cLen = 0, cType = 0;
        std::memcpy(&cLen, data.data() + pos, 4);
        std::memcpy(&cType, data.data() + pos + 4, 4);
        pos += 8;
        if (pos + cLen > fileSize) break;
        if (cType == 0x4E4F534Au) { jsonPtr = reinterpret_cast<const char*>(data.data() + pos); jsonLen = cLen; }
        else if (cType == 0x004E4942u) { binPtr = data.data() + pos; binLen = cLen; }
        pos += cLen;
    }
    if (!jsonPtr || !binPtr) { gLastError = "Missing JSON or BIN chunk in GLB"; return -1; }

    JsonParser jp{ jsonPtr, jsonPtr + jsonLen };
    JVal root = jp.parse();

    auto scene = std::make_unique<Scene3D>();
    scene->width = width;
    scene->height = height;

    // Adaptive MSAA: 1x on low-power iGPUs/WARP (zero MSAA resolve stall!), 2x on heavy GLBs (>40 prims like FoD 3D), 4x on dedicated GPUs
    size_t totalPrims = 0;
    if (auto* meshesArr = root.get("meshes"); meshesArr && meshesArr->type == JVal::Arr) {
        for (const auto& m : meshesArr->a) {
            if (auto* ps = m.get("primitives"); ps && ps->type == JVal::Arr) totalPrims += ps->a.size();
        }
    }
    UINT wantSamples = gMeshLowPowerGpu ? 1u : (totalPrims > 40 ? 2u : 4u);
    UINT msaaQuality = 0;
    UINT samples = 1;
    if (wantSamples > 1 && SUCCEEDED(gDevice->CheckMultisampleQualityLevels(DXGI_FORMAT_B8G8R8A8_UNORM, wantSamples, &msaaQuality)) && msaaQuality > 0) {
        samples = wantSamples;
    }
    scene->msaaSamples = samples;

    D3D11_TEXTURE2D_DESC rtd = {};
    rtd.Width = width;
    rtd.Height = height;
    rtd.MipLevels = 1;
    rtd.ArraySize = 1;
    rtd.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    rtd.SampleDesc.Count = 1;
    rtd.Usage = D3D11_USAGE_DEFAULT;
    rtd.BindFlags = D3D11_BIND_RENDER_TARGET;
    if (FAILED(gDevice->CreateTexture2D(&rtd, nullptr, &scene->rtTex))) { gLastError = "Create RT failed"; return -1; }

    if (samples > 1) {
        D3D11_TEXTURE2D_DESC msaaDesc = rtd;
        msaaDesc.SampleDesc.Count = samples;
        msaaDesc.SampleDesc.Quality = 0;
        if (SUCCEEDED(gDevice->CreateTexture2D(&msaaDesc, nullptr, &scene->rtMsaaTex))) {
            gDevice->CreateRenderTargetView(scene->rtMsaaTex.Get(), nullptr, &scene->rtv);
        } else {
            scene->msaaSamples = 1;
            gDevice->CreateRenderTargetView(scene->rtTex.Get(), nullptr, &scene->rtv);
        }
    } else {
        gDevice->CreateRenderTargetView(scene->rtTex.Get(), nullptr, &scene->rtv);
    }

    D3D11_TEXTURE2D_DESC dsd = rtd;
    dsd.SampleDesc.Count = scene->msaaSamples;
    dsd.Format = DXGI_FORMAT_D24_UNORM_S8_UINT;
    dsd.BindFlags = D3D11_BIND_DEPTH_STENCIL;
    gDevice->CreateTexture2D(&dsd, nullptr, &scene->dsTex);
    gDevice->CreateDepthStencilView(scene->dsTex.Get(), nullptr, &scene->dsv);

    D3D11_TEXTURE2D_DESC stg = rtd;
    stg.Usage = D3D11_USAGE_STAGING;
    stg.BindFlags = 0;
    stg.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    gDevice->CreateTexture2D(&stg, nullptr, &scene->stagingTex[0]);
    gDevice->CreateTexture2D(&stg, nullptr, &scene->stagingTex[1]);

    // 1. Decode images -> SRVs
    std::vector<ComPtr<ID3D11ShaderResourceView>> imageSrvs;
    if (auto* imgs = root.get("images"); imgs && imgs->type == JVal::Arr) {
        auto* bvs = root.get("bufferViews");
        for (const auto& img : imgs->a) {
            ComPtr<ID3D11ShaderResourceView> srv;
            int bvIdx = img.get("bufferView") ? img.get("bufferView")->asInt(-1) : -1;
            if (bvs && bvIdx >= 0 && static_cast<size_t>(bvIdx) < bvs->a.size()) {
                const JVal& bv = bvs->a[bvIdx];
                size_t off = static_cast<size_t>(bv.get("byteOffset") ? bv.get("byteOffset")->asInt(0) : 0);
                size_t len = static_cast<size_t>(bv.get("byteLength") ? bv.get("byteLength")->asInt(0) : 0);
                if (off + len <= binLen) srv = decodeImageWic(binPtr + off, len);
            }
            imageSrvs.push_back(srv);
        }
    }

    // 2. Map textures -> image SRVs
    if (auto* texs = root.get("textures"); texs && texs->type == JVal::Arr) {
        for (const auto& t : texs->a) {
            int src = t.get("source") ? t.get("source")->asInt(-1) : -1;
            if (src >= 0 && static_cast<size_t>(src) < imageSrvs.size())
                scene->textures.push_back(imageSrvs[src]);
            else
                scene->textures.push_back(nullptr);
        }
    }

    // 3. Parse materials
    if (auto* mats = root.get("materials"); mats && mats->type == JVal::Arr) {
        for (const auto& m : mats->a) {
            GpuMaterial gm;
            gm.doubleSided = m.get("doubleSided") ? m.get("doubleSided")->asBool(false) : false;
            std::string am = m.get("alphaMode") ? m.get("alphaMode")->asStr("OPAQUE") : "OPAQUE";
            if (am == "MASK") gm.alphaMode = 1;
            else if (am == "BLEND") gm.alphaMode = 2;
            if (auto* ac = m.get("alphaCutoff")) gm.alphaCutoff = ac->asFloat(0.5f);
            if (auto* pbr = m.get("pbrMetallicRoughness")) {
                if (auto* bcf = pbr->get("baseColorFactor"); bcf && bcf->a.size() >= 4)
                    gm.baseColor = { bcf->a[0].asFloat(1), bcf->a[1].asFloat(1), bcf->a[2].asFloat(1), bcf->a[3].asFloat(1) };
                if (auto* bct = pbr->get("baseColorTexture"); bct && bct->get("index"))
                    gm.baseTexIdx = bct->get("index")->asInt(-1);
            }
            if (auto* ef = m.get("emissiveFactor"); ef && ef->a.size() >= 3)
                gm.emissive = { ef->a[0].asFloat(), ef->a[1].asFloat(), ef->a[2].asFloat() };
            if (auto* et = m.get("emissiveTexture"); et && et->get("index"))
                gm.emissiveTexIdx = et->get("index")->asInt(-1);
            if (auto* nm = m.get("name"); nm && nm->type == JVal::Str) {
                const std::string& ms = nm->s;
                if (ms.rfind("fx_scrollv_", 0) == 0) { gm.fxType = 1; scene->twilightLighting = true; }
                else if (ms.rfind("fx_water_", 0) == 0) { gm.fxType = 2; gm.alphaMode = 2; scene->twilightLighting = true; }
                else if (ms.rfind("fx_sparkle_", 0) == 0) { gm.fxType = 3; gm.alphaMode = 2; scene->twilightLighting = true; }
                else if (ms.rfind("fx_refl_", 0) == 0) { gm.fxType = 4; gm.alphaMode = 2; scene->twilightLighting = true; }
                else if (ms.rfind("fx_boil_", 0) == 0) { gm.fxType = 5; }
                else if (ms.rfind("fx_twilight_", 0) == 0) { scene->twilightLighting = true; }
            }
            scene->materials.push_back(gm);
        }
    }

    // 4. Build meshes
    if (auto* meshes = root.get("meshes"); meshes && meshes->type == JVal::Arr) {
        for (const auto& mesh : meshes->a) {
            std::vector<GpuPrimitive> prims;
            XMFLOAT3 mMin = { 1e9f, 1e9f, 1e9f };
            XMFLOAT3 mMax = { -1e9f, -1e9f, -1e9f };
            if (auto* ps = mesh.get("primitives"); ps && ps->type == JVal::Arr) {
                for (const auto& pr : ps->a) {
                    auto* attrs = pr.get("attributes");
                    if (!attrs || !attrs->get("POSITION")) continue;
                    auto posV = makeAccessorView(root, attrs->get("POSITION")->asInt(-1), binPtr, binLen);
                    if (posV.count == 0) continue;
                    auto nrmV = attrs->get("NORMAL")     ? makeAccessorView(root, attrs->get("NORMAL")->asInt(-1), binPtr, binLen)     : AccessorView{};
                    auto uvV  = attrs->get("TEXCOORD_0") ? makeAccessorView(root, attrs->get("TEXCOORD_0")->asInt(-1), binPtr, binLen) : AccessorView{};
                    auto colV = attrs->get("COLOR_0")    ? makeAccessorView(root, attrs->get("COLOR_0")->asInt(-1), binPtr, binLen)    : AccessorView{};

                    std::vector<Vertex3D> verts(posV.count);
                    for (size_t i = 0; i < posV.count; ++i) {
                        verts[i].px = posV.readFloat(i, 0);
                        verts[i].py = posV.readFloat(i, 1);
                        verts[i].pz = posV.readFloat(i, 2);
                        mMin.x = std::min(mMin.x, verts[i].px); mMax.x = std::max(mMax.x, verts[i].px);
                        mMin.y = std::min(mMin.y, verts[i].py); mMax.y = std::max(mMax.y, verts[i].py);
                        mMin.z = std::min(mMin.z, verts[i].pz); mMax.z = std::max(mMax.z, verts[i].pz);
                        if (nrmV.count > i) {
                            verts[i].nx = nrmV.readFloat(i, 0);
                            verts[i].ny = nrmV.readFloat(i, 1);
                            verts[i].nz = nrmV.readFloat(i, 2);
                        } else {
                            verts[i].nx = 0; verts[i].ny = 1; verts[i].nz = 0;
                        }
                        if (uvV.count > i) {
                            verts[i].u = uvV.readFloat(i, 0);
                            verts[i].v = uvV.readFloat(i, 1);
                        } else {
                            verts[i].u = 0; verts[i].v = 0;
                        }
                        if (colV.count > i) {
                            verts[i].cr = colV.readFloat(i, 0);
                            verts[i].cg = colV.readFloat(i, 1);
                            verts[i].cb = colV.readFloat(i, 2);
                            verts[i].ca = colV.numComps >= 4 ? colV.readFloat(i, 3) : 1.0f;
                        } else {
                            verts[i].cr = 1; verts[i].cg = 1; verts[i].cb = 1; verts[i].ca = 1;
                        }
                    }

                    std::vector<uint32_t> indices;
                    if (auto* indAcc = pr.get("indices")) {
                        auto indV = makeAccessorView(root, indAcc->asInt(-1), binPtr, binLen);
                        indices.resize(indV.count);
                        for (size_t i = 0; i < indV.count; ++i) indices[i] = indV.readUInt(i);
                    } else {
                        indices.resize(posV.count);
                        for (size_t i = 0; i < posV.count; ++i) indices[i] = static_cast<uint32_t>(i);
                    }
                    if (indices.empty()) continue;

                    GpuPrimitive gp;
                    gp.indexCount = static_cast<UINT>(indices.size());
                    gp.materialIdx = pr.get("material") ? pr.get("material")->asInt(-1) : -1;

                    D3D11_BUFFER_DESC vbd = {};
                    vbd.ByteWidth = static_cast<UINT>(verts.size() * sizeof(Vertex3D));
                    vbd.Usage = D3D11_USAGE_IMMUTABLE;
                    vbd.BindFlags = D3D11_BIND_VERTEX_BUFFER;
                    D3D11_SUBRESOURCE_DATA vsd = { verts.data(), 0, 0 };
                    gDevice->CreateBuffer(&vbd, &vsd, &gp.vb);

                    D3D11_BUFFER_DESC ibd = {};
                    ibd.ByteWidth = static_cast<UINT>(indices.size() * sizeof(uint32_t));
                    ibd.Usage = D3D11_USAGE_IMMUTABLE;
                    ibd.BindFlags = D3D11_BIND_INDEX_BUFFER;
                    D3D11_SUBRESOURCE_DATA isd = { indices.data(), 0, 0 };
                    gDevice->CreateBuffer(&ibd, &isd, &gp.ib);

                    if (gp.vb && gp.ib) prims.push_back(std::move(gp));
                }
            }
            scene->meshes.push_back(std::move(prims));
            scene->meshMins.push_back(mMin);
            scene->meshMaxs.push_back(mMax);
        }
    }

    // 5. Collect scene draw list from node hierarchy & compute world-space AABB
    if (auto* nodesArr = root.get("nodes"); nodesArr && nodesArr->type == JVal::Arr) {
        int sceneIdx = root.get("scene") ? root.get("scene")->asInt(0) : 0;
        auto* scenesArr = root.get("scenes");
        if (scenesArr && scenesArr->type == JVal::Arr && sceneIdx >= 0 && static_cast<size_t>(sceneIdx) < scenesArr->a.size()) {
            if (auto* sNodes = scenesArr->a[sceneIdx].get("nodes"); sNodes && sNodes->type == JVal::Arr) {
                for (const auto& n : sNodes->a)
                    collectNodeDraws(*nodesArr, n.asInt(-1), XMMatrixIdentity(), scene->drawItems);
            }
        }
        if (scene->drawItems.empty()) {
            for (size_t i = 0; i < nodesArr->a.size(); ++i)
                collectNodeDraws(*nodesArr, static_cast<int>(i), XMMatrixIdentity(), scene->drawItems);
        }
    }

    XMFLOAT3 sMin = { 1e9f, 1e9f, 1e9f };
    XMFLOAT3 sMax = { -1e9f, -1e9f, -1e9f };
    bool hasBounds = false;
    for (const auto& di : scene->drawItems) {
        if (di.meshIdx < 0 || static_cast<size_t>(di.meshIdx) >= scene->meshMins.size()) continue;
        XMFLOAT3 lo = scene->meshMins[di.meshIdx];
        XMFLOAT3 hi = scene->meshMaxs[di.meshIdx];
        if (lo.x > hi.x) continue;
        XMMATRIX wm = XMLoadFloat4x4(&di.worldMat);
        for (int c = 0; c < 8; ++c) {
            XMVECTOR pt = XMVectorSet((c & 1) ? hi.x : lo.x, (c & 2) ? hi.y : lo.y, (c & 4) ? hi.z : lo.z, 1.0f);
            XMVECTOR wp = XMVector3TransformCoord(pt, wm);
            XMFLOAT3 p; XMStoreFloat3(&p, wp);
            sMin.x = std::min(sMin.x, p.x); sMax.x = std::max(sMax.x, p.x);
            sMin.y = std::min(sMin.y, p.y); sMax.y = std::max(sMax.y, p.y);
            sMin.z = std::min(sMin.z, p.z); sMax.z = std::max(sMax.z, p.z);
            hasBounds = true;
        }
    }
    if (hasBounds) { scene->sceneMin = sMin; scene->sceneMax = sMax; }

    int handle = gNextHandle++;
    char buf[512];
    std::snprintf(buf, sizeof(buf), "[loadGlb] handle=%d path=%s meshes=%zu draws=%zu tex=%zu aabb=(%.2f,%.2f,%.2f)-(%.2f,%.2f,%.2f)",
        handle, utf8Path.c_str(), scene->meshes.size(), scene->drawItems.size(), scene->textures.size(),
        scene->sceneMin.x, scene->sceneMin.y, scene->sceneMin.z, scene->sceneMax.x, scene->sceneMax.y, scene->sceneMax.z);
    logAne(buf);
    gScenes[handle] = std::move(scene);
    gLastError.clear();
    return handle;
}

static bool renderSceneToStaging(
    Scene3D& scene,
    float camX, float camY, float camZ,
    float lookX, float lookY, float lookZ,
    float fovDeg,
    float offX, float offY, float offZ,
    float scX, float scY, float scZ)
{
    if (!gContext) return false;

    const float clearColor[4] = { 0, 0, 0, 0 };
    gContext->ClearRenderTargetView(scene.rtv.Get(), clearColor);
    gContext->ClearDepthStencilView(scene.dsv.Get(), D3D11_CLEAR_DEPTH | D3D11_CLEAR_STENCIL, 1.0f, 0);

    ID3D11RenderTargetView* rtv = scene.rtv.Get();
    gContext->OMSetRenderTargets(1, &rtv, scene.dsv.Get());

    D3D11_VIEWPORT vp = { 0, 0, static_cast<float>(scene.width), static_cast<float>(scene.height), 0.0f, 1.0f };
    gContext->RSSetViewports(1, &vp);
    gContext->IASetInputLayout(gLayout.Get());
    gContext->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
    gContext->VSSetShader(gVS.Get(), nullptr, 0);
    gContext->PSSetShader(gPS.Get(), nullptr, 0);
    ID3D11Buffer* cb = gCB.Get();
    gContext->VSSetConstantBuffers(0, 1, &cb);
    gContext->PSSetConstantBuffers(0, 1, &cb);
    ID3D11SamplerState* samp = gSampler.Get();
    gContext->PSSetSamplers(0, 1, &samp);

    float aspect = static_cast<float>(scene.width) / std::max(1.0f, static_cast<float>(scene.height));
    float fovRad = XMConvertToRadians(std::clamp(fovDeg, 15.0f, 120.0f));

    XMMATRIX view;
    XMMATRIX proj;
    if (camZ < -0.5f) {
        // World-space 1:1 terrain lock mode (off-axis shift-lens perspective):
        //   camX  = camX_ssf2 - platCenterX
        //   camY  = camY_ssf2 - floorY  (SSF2 +Y is down)
        //   -camZ = platWidth_ssf2      (maps 1:1 to model's X width)
        //   lookX = camW_ssf2, lookY = camH_ssf2, lookZ = eyeLiftFactor
        float cx = (std::abs(offX) > 1e-4f) ? offX : ((scene.sceneMin.x + scene.sceneMax.x) * 0.5f * scX);
        float topY = (std::abs(offY) > 1e-4f) ? offY : (scene.sceneMax.y * scY);
        float cz = (std::abs(offZ) > 1e-4f) ? offZ : ((scene.sceneMin.z + scene.sceneMax.z) * 0.5f * scZ);
        float modelW = std::max(0.1f, (scene.sceneMax.x - scene.sceneMin.x) * std::abs(scX));
        scene.lastCx = cx;
        scene.lastTopY = topY;
        scene.lastCz = cz;
        scene.lastModelW = modelW;
        scene.hasLastFrameRef = true;
        float halfH = std::max(0.1f, (scene.sceneMax.y - scene.sceneMin.y) * 0.5f * std::abs(scY));
        float halfD = std::max(0.1f, (scene.sceneMax.z - scene.sceneMin.z) * 0.5f * std::abs(scZ));
        float platW = std::max(1.0f, -camZ);
        float S = modelW / platW;
        float worldCamW = std::max(1.0f, lookX) * S;
        float worldCamH = std::max(1.0f, lookY) * S;
        float tanHalf = std::tan(fovRad * 0.5f);
        float D = std::max(halfD * 1.4f, (worldCamH * 0.5f) / std::max(0.05f, tanHalf));
        float camX3 = cx + camX * S;
        float camY3 = topY - camY * S;
        // Elevation scales with camera distance D so telephoto FOV keeps a true ~9-11 deg Smash top-deck angle
        float elevSlope = (lookZ > 0.01f ? lookZ * 0.40f : 0.18f);
        float eyeLift = D * elevSlope;
        float eyeY = camY3 + eyeLift;
        float nearP = std::max(0.05f, D * 0.02f);
        float farP  = std::max(500.0f, D * 20.0f);
        float nOverD = nearP / D;
        float pLeft   = (-worldCamW * 0.5f) * nOverD;
        float pRight  = ( worldCamW * 0.5f) * nOverD;
        float pBottom = (-worldCamH * 0.5f - eyeLift) * nOverD;
        float pTop    = ( worldCamH * 0.5f - eyeLift) * nOverD;
        view = XMMatrixLookAtRH(
            XMVectorSet(camX3, eyeY, cz + D, 1),
            XMVectorSet(camX3, eyeY, cz, 1),
            XMVectorSet(0, 1, 0, 0));
        proj = XMMatrixPerspectiveOffCenterRH(pLeft, pRight, pBottom, pTop, nearP, farP);
        if (std::abs(scene.orbitYawDeg) > 0.01f || std::abs(scene.orbitPitchDeg) > 0.01f) {
            float yawRad = XMConvertToRadians(std::clamp(scene.orbitYawDeg, -70.0f, 70.0f));
            float pitchRad = XMConvertToRadians(std::clamp(scene.orbitPitchDeg, -35.0f, 50.0f));
            XMMATRIX orbitMat = XMMatrixTranslation(-camX3, -camY3, -cz)
                * XMMatrixRotationY(-yawRad)
                * XMMatrixRotationX(pitchRad)
                * XMMatrixTranslation(camX3, camY3, cz);
            view = orbitMat * view;
        }
    } else {
        float effCamX = camX, effCamY = camY, effCamZ = camZ;
        float effLookX = lookX, effLookY = lookY, effLookZ = lookZ;
        if (camZ <= 0.0f) {
            float cx = (scene.sceneMin.x + scene.sceneMax.x) * 0.5f * scX + offX;
            float cy = (scene.sceneMin.y + scene.sceneMax.y) * 0.5f * scY + offY;
            float cz = (scene.sceneMin.z + scene.sceneMax.z) * 0.5f * scZ + offZ;
            float halfW = std::max(0.1f, (scene.sceneMax.x - scene.sceneMin.x) * 0.5f * std::abs(scX));
            float halfH = std::max(0.1f, (scene.sceneMax.y - scene.sceneMin.y) * 0.5f * std::abs(scY));
            float halfD = std::max(0.1f, (scene.sceneMax.z - scene.sceneMin.z) * 0.5f * std::abs(scZ));
            float tanHalf = std::tan(fovRad * 0.5f);
            float distW = halfW / std::max(0.05f, tanHalf * aspect);
            float distH = halfH / std::max(0.05f, tanHalf);
            float zoom = lookZ > 0.1f ? lookZ : 1.0f;
            float dist = (std::max(distW, distH) * 1.15f + halfD) * zoom;
            effLookX = cx + camX * halfW * 0.55f;
            effLookY = cy + halfH * 0.45f + camY * halfH * 0.45f;
            effLookZ = cz;
            effCamX = effLookX + camX * halfW * 0.15f;
            effCamY = effLookY + halfH * 0.70f;
            effCamZ = cz + dist * 0.95f;
        }
        float nearP = std::max(0.05f, std::abs(effCamZ - effLookZ) * 0.01f);
        float farP  = std::max(500.0f, std::abs(effCamZ - effLookZ) * 20.0f);
        view = XMMatrixLookAtRH(
            XMVectorSet(effCamX, effCamY, effCamZ, 1),
            XMVectorSet(effLookX, effLookY, effLookZ, 1),
            XMVectorSet(0, 1, 0, 0));
        proj = XMMatrixPerspectiveFovRH(fovRad, aspect, nearP, farP);
    }
    XMMATRIX modelRoot = (camZ < -0.5f)
        ? XMMatrixScaling(scX, scY, scZ)
        : (XMMatrixScaling(scX, scY, scZ) * XMMatrixTranslation(offX, offY, offZ));
    XMMATRIX vpMat = view * proj;

    // Pass 0 = Opaque/Mask, Pass 1 = Alpha Blend
    for (int pass = 0; pass < 2; ++pass) {
        const float blendFactor[4] = { 0, 0, 0, 0 };
        gContext->OMSetBlendState(pass == 0 ? gBlendOpaque.Get() : gBlendAlpha.Get(), blendFactor, 0xFFFFFFFF);
        gContext->OMSetDepthStencilState(pass == 0 ? gDsOpaque.Get() : gDsAlpha.Get(), 0);

        if (!scene.customBatches.empty()) {
            if (pass == 0) {
                gContext->RSSetState(gRsNoCull.Get());
                UINT stride = sizeof(Vertex3D), offset = 0;
                for (const auto& cb : scene.customBatches) {
                    if (!cb.prim.vb || !cb.prim.ib || cb.prim.indexCount == 0) continue;
                    XMMATRIX world = XMMatrixTranslation(cb.offset.x, cb.offset.y, cb.offset.z);
                    XMMATRIX wvp = world * vpMat;
                    ID3D11ShaderResourceView* srvs[2] = { cb.tex.Get(), nullptr };
                    gContext->PSSetShaderResources(0, 2, srvs);
                    ConstantBufferData cbd = {};
                    XMStoreFloat4x4(&cbd.worldViewProj, XMMatrixTranspose(wvp));
                    XMStoreFloat4x4(&cbd.world, XMMatrixTranspose(world));
                    if (scene.hasTint && cb.fxType != 5) {
                        cbd.baseColorFactor = { scene.tintRgb.x, scene.tintRgb.y, scene.tintRgb.z, cb.baseColor.w };
                        cbd.emissiveFactor = { scene.tintRgb.x * 0.25f, scene.tintRgb.y * 0.25f, scene.tintRgb.z * 0.25f, 0.5f };
                    } else {
                        cbd.baseColorFactor = cb.baseColor;
                        cbd.emissiveFactor = { cb.emissive.x, cb.emissive.y, cb.emissive.z, 0.5f };
                    }
                    cbd.flags = { srvs[0] ? 1.0f : 0.0f, 0.0f, 0.0f, 0.0f };
                    cbd.anim  = { scene.animTime, static_cast<float>(cb.fxType), 0.0f, 0.0f };
                    gContext->UpdateSubresource(gCB.Get(), 0, nullptr, &cbd, 0, 0);
                    ID3D11Buffer* vb = cb.prim.vb.Get();
                    gContext->IASetVertexBuffers(0, 1, &vb, &stride, &offset);
                    gContext->IASetIndexBuffer(cb.prim.ib.Get(), cb.prim.indexFmt, 0);
                    gContext->DrawIndexed(cb.prim.indexCount, 0, 0);
                }
            }
            continue;
        }

        if (scene.hasCustomBoxes) {
            if (pass == 0) {
                XMMATRIX world = XMMatrixIdentity();
                XMMATRIX wvp = world * vpMat;
                ID3D11ShaderResourceView* srvs[2] = { nullptr, nullptr };
                gContext->PSSetShaderResources(0, 2, srvs);
                gContext->RSSetState(gRsNoCull.Get());
                UINT stride = sizeof(Vertex3D), offset = 0;

                if (scene.customFill.vb && scene.customFill.ib && scene.customFill.indexCount > 0) {
                    ConstantBufferData cbd = {};
                    XMStoreFloat4x4(&cbd.worldViewProj, XMMatrixTranspose(wvp));
                    XMStoreFloat4x4(&cbd.world, XMMatrixTranspose(world));
                    XMFLOAT3 col = scene.hasTint ? scene.tintRgb : XMFLOAT3{ 0.04f, 0.14f, 0.94f };
                    cbd.baseColorFactor = { col.x, col.y, col.z, 1.0f };
                    cbd.emissiveFactor = { col.x * 0.28f, col.y * 0.28f, col.z * 0.28f, 0.5f };
                    cbd.flags = { 0.0f, 0.0f, 0.0f, 0.0f };
                    cbd.anim  = { scene.animTime, 0.0f, 0.0f, 0.0f };
                    gContext->UpdateSubresource(gCB.Get(), 0, nullptr, &cbd, 0, 0);
                    ID3D11Buffer* vb = scene.customFill.vb.Get();
                    gContext->IASetVertexBuffers(0, 1, &vb, &stride, &offset);
                    gContext->IASetIndexBuffer(scene.customFill.ib.Get(), scene.customFill.indexFmt, 0);
                    gContext->DrawIndexed(scene.customFill.indexCount, 0, 0);
                }
                if (scene.customInk.vb && scene.customInk.ib && scene.customInk.indexCount > 0) {
                    ConstantBufferData cbd = {};
                    XMStoreFloat4x4(&cbd.worldViewProj, XMMatrixTranspose(wvp));
                    XMStoreFloat4x4(&cbd.world, XMMatrixTranspose(world));
                    cbd.baseColorFactor = { 0.02f, 0.02f, 0.02f, 1.0f };
                    cbd.emissiveFactor = { 0.0f, 0.0f, 0.0f, 0.5f };
                    cbd.flags = { 0.0f, 0.0f, 0.0f, 0.0f };
                    cbd.anim  = { scene.animTime, 5.0f, 0.0f, 0.0f };
                    gContext->UpdateSubresource(gCB.Get(), 0, nullptr, &cbd, 0, 0);
                    ID3D11Buffer* vb = scene.customInk.vb.Get();
                    gContext->IASetVertexBuffers(0, 1, &vb, &stride, &offset);
                    gContext->IASetIndexBuffer(scene.customInk.ib.Get(), scene.customInk.indexFmt, 0);
                    gContext->DrawIndexed(scene.customInk.indexCount, 0, 0);
                }
            }
            continue;
        }

        int lastCullMode = -1;
        for (const auto& di : scene.drawItems) {
            if (di.meshIdx < 0 || static_cast<size_t>(di.meshIdx) >= scene.meshes.size()) continue;
            XMMATRIX world = XMLoadFloat4x4(&di.worldMat);
            if (auto oit = scene.nodeOffsets.find(di.nodeIdx); oit != scene.nodeOffsets.end()) {
                world = world * XMMatrixTranslation(oit->second.x, oit->second.y, oit->second.z);
            }
            world = world * modelRoot;
            XMMATRIX wvp = world * vpMat;

            for (const auto& pr : scene.meshes[di.meshIdx]) {
                GpuMaterial gm;
                if (pr.materialIdx >= 0 && static_cast<size_t>(pr.materialIdx) < scene.materials.size())
                    gm = scene.materials[pr.materialIdx];

                bool isBlend = (gm.alphaMode == 2);
                if ((pass == 0 && isBlend) || (pass == 1 && !isBlend)) continue;

                int wantCull = gm.doubleSided ? 0 : 1;
                if (wantCull != lastCullMode) {
                    gContext->RSSetState(gm.doubleSided ? gRsNoCull.Get() : gRsCull.Get());
                    lastCullMode = wantCull;
                }

                bool applyTint = scene.hasTint && gm.fxType != 5;
                ID3D11ShaderResourceView* srvs[2] = { nullptr, nullptr };
                if (!applyTint && gm.baseTexIdx >= 0 && static_cast<size_t>(gm.baseTexIdx) < scene.textures.size())
                    srvs[0] = scene.textures[gm.baseTexIdx].Get();
                if (!applyTint && gm.emissiveTexIdx >= 0 && static_cast<size_t>(gm.emissiveTexIdx) < scene.textures.size())
                    srvs[1] = scene.textures[gm.emissiveTexIdx].Get();
                gContext->PSSetShaderResources(0, 2, srvs);

                ConstantBufferData cbd = {};
                XMStoreFloat4x4(&cbd.worldViewProj, XMMatrixTranspose(wvp));
                XMStoreFloat4x4(&cbd.world, XMMatrixTranspose(world));
                if (applyTint) {
                    cbd.baseColorFactor = { scene.tintRgb.x, scene.tintRgb.y, scene.tintRgb.z, gm.baseColor.w };
                    cbd.emissiveFactor = { scene.tintRgb.x * 0.28f, scene.tintRgb.y * 0.28f, scene.tintRgb.z * 0.28f, gm.alphaCutoff };
                } else {
                    cbd.baseColorFactor = gm.baseColor;
                    cbd.emissiveFactor = { gm.emissive.x, gm.emissive.y, gm.emissive.z, gm.alphaCutoff };
                }
                cbd.flags = { srvs[0] ? 1.0f : 0.0f, srvs[1] ? 1.0f : 0.0f, static_cast<float>(gm.alphaMode), 0.0f };
                cbd.anim  = { scene.animTime, static_cast<float>(gm.fxType), scene.twilightLighting ? 1.0f : 0.0f, 0.0f };
                gContext->UpdateSubresource(gCB.Get(), 0, nullptr, &cbd, 0, 0);

                UINT stride = sizeof(Vertex3D), offset = 0;
                ID3D11Buffer* vb = pr.vb.Get();
                gContext->IASetVertexBuffers(0, 1, &vb, &stride, &offset);
                gContext->IASetIndexBuffer(pr.ib.Get(), pr.indexFmt, 0);
                gContext->DrawIndexed(pr.indexCount, 0, 0);
            }
        }
    }

    // Pass 2 = Unlit 3D Sprite Cutout Plane (Paper Mario / Game & Watch fighters in Pause orbit, with real Z-buffer occlusion!)
    if (scene.hasSpritePlane && scene.spriteSrv && scene.spriteVb && scene.spriteIb) {
        const float blendFactor[4] = { 0, 0, 0, 0 };
        gContext->OMSetBlendState(gBlendAlpha.Get(), blendFactor, 0xFFFFFFFF);
        gContext->OMSetDepthStencilState(gDsOpaque.Get(), 0);
        gContext->RSSetState(gRsNoCull.Get());
        ID3D11SamplerState* ptSamp = gSamplerPoint.Get();
        gContext->PSSetSamplers(0, 1, &ptSamp);
        ID3D11ShaderResourceView* srvs[2] = { scene.spriteSrv.Get(), nullptr };
        gContext->PSSetShaderResources(0, 2, srvs);

        ConstantBufferData cbd = {};
        XMStoreFloat4x4(&cbd.worldViewProj, XMMatrixTranspose(vpMat));
        XMStoreFloat4x4(&cbd.world, XMMatrixTranspose(XMMatrixIdentity()));
        cbd.baseColorFactor = { 1, 1, 1, 1 };
        cbd.emissiveFactor = { 0, 0, 0, 0.05f };
        cbd.flags = { 1.0f, 0.0f, 0.0f, 1.0f }; // flags.w = 1 -> unlit premultiplied cutout
        gContext->UpdateSubresource(gCB.Get(), 0, nullptr, &cbd, 0, 0);

        UINT stride = sizeof(Vertex3D), offset = 0;
        ID3D11Buffer* vb = scene.spriteVb.Get();
        gContext->IASetVertexBuffers(0, 1, &vb, &stride, &offset);
        gContext->IASetIndexBuffer(scene.spriteIb.Get(), DXGI_FORMAT_R32_UINT, 0);
        gContext->DrawIndexed(6, 0, 0);
        gContext->PSSetSamplers(0, 1, &samp);
    }

    if (scene.msaaSamples > 1 && scene.rtMsaaTex) {
        gContext->ResolveSubresource(scene.rtTex.Get(), 0, scene.rtMsaaTex.Get(), 0, DXGI_FORMAT_B8G8R8A8_UNORM);
    }
    int writeIdx = scene.stagingWriteIdx & 1;
    gContext->CopyResource(scene.stagingTex[writeIdx].Get(), scene.rtTex.Get());
    return true;
}

static bool renderSceneInternal(
    Scene3D& scene,
    FREObject bitmapObj,
    float camX, float camY, float camZ,
    float lookX, float lookY, float lookZ,
    float fovDeg,
    float offX, float offY, float offZ,
    float scX, float scY, float scZ)
{
    if (!pFREAcquireBitmapData2 || !pFREReleaseBitmapData) return false;
    if (!renderSceneToStaging(scene, camX, camY, camZ, lookX, lookY, lookZ, fovDeg, offX, offY, offZ, scX, scY, scZ))
        return false;

    int writeIdx = scene.stagingWriteIdx & 1;
    // Always read back the CURRENT frame's staging buffer synchronously (zero-frame camera lag!).
    // Ping-ponging (1 - writeIdx) or D3D11_MAP_FLAG_DO_NOT_WAIT causes the 3D stage projection
    // to lag or freeze behind Flash's camera, making 3D stages detach/slide like a 2D background.
    int readIdx = writeIdx;
    scene.stagingWriteIdx = 1 - writeIdx;
    scene.hasPrevStaging = true;

    D3D11_MAPPED_SUBRESOURCE mapped = {};
    HRESULT hrMap = gContext->Map(scene.stagingTex[readIdx].Get(), 0, D3D11_MAP_READ, 0u, &mapped);
    if (FAILED(hrMap))
        return false;

    FREBitmapData2 bmp = {};
    FREResult fr = pFREAcquireBitmapData2(bitmapObj, &bmp);
    if (fr == FRE_OK && bmp.bits32) {
        int copyW = std::min<int>(scene.width, static_cast<int>(bmp.width));
        int copyH = std::min<int>(scene.height, static_cast<int>(bmp.height));
        const uint8_t* srcBase = static_cast<const uint8_t*>(mapped.pData);
        for (int y = 0; y < copyH; ++y) {
            int dstY = bmp.isInvertedY ? y : (copyH - 1 - y);
            std::memcpy(bmp.bits32 + static_cast<size_t>(dstY) * bmp.lineStride32,
                        srcBase + static_cast<size_t>(y) * mapped.RowPitch,
                        static_cast<size_t>(copyW) * 4);
        }
        if (pFREInvalidateBitmapDataRect)
            pFREInvalidateBitmapDataRect(bitmapObj, 0, 0, static_cast<uint32_t>(copyW), static_cast<uint32_t>(copyH));
        pFREReleaseBitmapData(bitmapObj);
        if (!scene.loggedFirstRender) {
            scene.loggedFirstRender = true;
            char buf[256];
            std::snprintf(buf, sizeof(buf), "[render] OK %dx%d msaa=%u invY=%u", copyW, copyH, scene.msaaSamples, bmp.isInvertedY);
            logAne(buf);
        }
    }

    gContext->Unmap(scene.stagingTex[readIdx].Get(), 0);
    return fr == FRE_OK;
}

// Standalone verification export: renders a GLB to a PNG on disk using the exact same D3D11 pipeline
extern "C" __declspec(dllexport) int __stdcall Stage3D_RenderToPng(
    const char* glbUtf8Path, const char* outPngUtf8Path, int w, int h, float fovDeg,
    float offX, float offY, float offZ, float scX, float scY, float scZ)
{
    std::lock_guard<std::mutex> lk(gMutex);
    int handle = loadGlbInternal(glbUtf8Path ? glbUtf8Path : "", w, h);
    if (handle <= 0) return -1;
    auto& scene = *gScenes[handle];
    if (!renderSceneToStaging(scene, 0, 0, 0, 0, 0, 1.0f, fovDeg, offX, offY, offZ, scX, scY, scZ)) {
        gScenes.erase(handle);
        return -2;
    }

    D3D11_MAPPED_SUBRESOURCE mapped = {};
    if (FAILED(gContext->Map(scene.stagingTex[0].Get(), 0, D3D11_MAP_READ, 0, &mapped))) {
        gScenes.erase(handle);
        return -3;
    }

    CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    int rc = 0;
    {
        ComPtr<IWICImagingFactory> factory;
        ComPtr<IWICStream> stream;
        ComPtr<IWICBitmapEncoder> encoder;
        ComPtr<IWICBitmapFrameEncode> frame;
        int wlen = MultiByteToWideChar(CP_UTF8, 0, outPngUtf8Path, -1, nullptr, 0);
        std::wstring wout(wlen > 0 ? wlen - 1 : 0, L'\0');
        if (wlen > 0) MultiByteToWideChar(CP_UTF8, 0, outPngUtf8Path, -1, wout.data(), wlen);

        if (SUCCEEDED(CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory)))
            && SUCCEEDED(factory->CreateStream(&stream))
            && SUCCEEDED(stream->InitializeFromFilename(wout.c_str(), GENERIC_WRITE))
            && SUCCEEDED(factory->CreateEncoder(GUID_ContainerFormatPng, nullptr, &encoder))
            && SUCCEEDED(encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache))
            && SUCCEEDED(encoder->CreateNewFrame(&frame, nullptr))
            && SUCCEEDED(frame->Initialize(nullptr))
            && SUCCEEDED(frame->SetSize(scene.width, scene.height)))
        {
            WICPixelFormatGUID pf = GUID_WICPixelFormat32bppBGRA;
            frame->SetPixelFormat(&pf);
            frame->WritePixels(scene.height, mapped.RowPitch, mapped.RowPitch * scene.height, static_cast<BYTE*>(mapped.pData));
            frame->Commit();
            encoder->Commit();
        } else {
            rc = -4;
        }
    }
    gContext->Unmap(scene.stagingTex[0].Get(), 0);
    gScenes.erase(handle);
    return rc;
}

// ============================================================================
// FRE Exported Functions
// ============================================================================
static FREObject fnIsSupported(FREContext, void*, uint32_t, FREObject[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    return makeBool(ensureD3D11());
}

static FREObject fnGetLastError(FREContext, void*, uint32_t, FREObject[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    return makeStr(gLastError);
}

static FREObject fnLoadGlb(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 1) { gLastError = "loadGlb requires path"; return makeInt(-1); }
    std::string path = getStr(argv[0]);
    int w = argc >= 2 ? getInt(argv[1], 640) : 640;
    int h = argc >= 3 ? getInt(argv[2], 360) : 360;
    return makeInt(loadGlbInternal(path, w, h));
}

static FREObject fnRender(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 2) return makeBool(false);
    int handle = getInt(argv[0], -1);
    auto it = gScenes.find(handle);
    if (it == gScenes.end()) return makeBool(false);

    float camX  = argc > 2  ? static_cast<float>(getDouble(argv[2],  0.0))  : 0.0f;
    float camY  = argc > 3  ? static_cast<float>(getDouble(argv[3],  0.35)) : 0.35f;
    float camZ  = argc > 4  ? static_cast<float>(getDouble(argv[4],  3.2))  : 3.2f;
    float lookX = argc > 5  ? static_cast<float>(getDouble(argv[5],  0.0))  : 0.0f;
    float lookY = argc > 6  ? static_cast<float>(getDouble(argv[6],  0.0))  : 0.0f;
    float lookZ = argc > 7  ? static_cast<float>(getDouble(argv[7],  0.0))  : 0.0f;
    float fov   = argc > 8  ? static_cast<float>(getDouble(argv[8],  55.0)) : 55.0f;
    float offX  = argc > 9  ? static_cast<float>(getDouble(argv[9],  0.0))  : 0.0f;
    float offY  = argc > 10 ? static_cast<float>(getDouble(argv[10], 0.0))  : 0.0f;
    float offZ  = argc > 11 ? static_cast<float>(getDouble(argv[11], 0.0))  : 0.0f;
    float scX   = argc > 12 ? static_cast<float>(getDouble(argv[12], 1.0))  : 1.0f;
    float scY   = argc > 13 ? static_cast<float>(getDouble(argv[13], 1.0))  : 1.0f;
    float scZ   = argc > 14 ? static_cast<float>(getDouble(argv[14], 1.0))  : 1.0f;

    return makeBool(renderSceneInternal(*it->second, argv[1], camX, camY, camZ, lookX, lookY, lookZ, fov, offX, offY, offZ, scX, scY, scZ));
}

static FREObject fnSetOrbit(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 3) return makeBool(false);
    int handle = getInt(argv[0], -1);
    auto it = gScenes.find(handle);
    if (it == gScenes.end()) return makeBool(false);
    it->second->orbitYawDeg = static_cast<float>(getDouble(argv[1], 0.0));
    it->second->orbitPitchDeg = static_cast<float>(getDouble(argv[2], 0.0));
    return makeBool(true);
}

static FREObject fnSetSpritePlane(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 9 || !gDevice || !pFREAcquireBitmapData2 || !pFREReleaseBitmapData) return makeBool(false);
    int handle = getInt(argv[0], -1);
    auto it = gScenes.find(handle);
    if (it == gScenes.end()) return makeBool(false);
    Scene3D& scene = *it->second;

    float leftSsf2    = static_cast<float>(getDouble(argv[2], 0.0));
    float topSsf2     = static_cast<float>(getDouble(argv[3], 0.0));
    float rightSsf2   = static_cast<float>(getDouble(argv[4], 0.0));
    float bottomSsf2  = static_cast<float>(getDouble(argv[5], 0.0));
    float platCenterX = static_cast<float>(getDouble(argv[6], 0.0));
    float floorY      = static_cast<float>(getDouble(argv[7], 0.0));
    float platW       = std::max(1.0f, static_cast<float>(getDouble(argv[8], 350.0)));

    FREBitmapData2 bmp = {};
    if (pFREAcquireBitmapData2(argv[1], &bmp) != FRE_OK || !bmp.bits32 || bmp.width == 0 || bmp.height == 0) {
        return makeBool(false);
    }

    int w = static_cast<int>(bmp.width);
    int h = static_cast<int>(bmp.height);
    std::vector<uint32_t> rows(static_cast<size_t>(w) * h);
    for (int y = 0; y < h; ++y) {
        int srcY = bmp.isInvertedY ? y : (h - 1 - y);
        std::memcpy(rows.data() + static_cast<size_t>(y) * w,
                    bmp.bits32 + static_cast<size_t>(srcY) * bmp.lineStride32,
                    static_cast<size_t>(w) * 4);
    }
    pFREReleaseBitmapData(argv[1]);

    D3D11_TEXTURE2D_DESC td = {};
    td.Width = static_cast<UINT>(w);
    td.Height = static_cast<UINT>(h);
    td.MipLevels = 1;
    td.ArraySize = 1;
    td.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    td.SampleDesc.Count = 1;
    td.Usage = D3D11_USAGE_IMMUTABLE;
    td.BindFlags = D3D11_BIND_SHADER_RESOURCE;
    D3D11_SUBRESOURCE_DATA init = { rows.data(), static_cast<UINT>(w * 4), 0 };

    ComPtr<ID3D11Texture2D> tex;
    ComPtr<ID3D11ShaderResourceView> srv;
    if (FAILED(gDevice->CreateTexture2D(&td, &init, &tex)) || FAILED(gDevice->CreateShaderResourceView(tex.Get(), nullptr, &srv))) {
        return makeBool(false);
    }

    float cx = scene.hasLastFrameRef ? scene.lastCx : ((scene.sceneMin.x + scene.sceneMax.x) * 0.5f);
    float topY = scene.hasLastFrameRef ? scene.lastTopY : scene.sceneMax.y;
    float cz = scene.hasLastFrameRef ? scene.lastCz : ((scene.sceneMin.z + scene.sceneMax.z) * 0.5f);
    float modelW = scene.hasLastFrameRef ? scene.lastModelW : std::max(0.1f, scene.sceneMax.x - scene.sceneMin.x);
    float S = modelW / platW;

    float x0 = cx + (leftSsf2 - platCenterX) * S;
    float x1 = cx + (rightSsf2 - platCenterX) * S;
    float y0 = topY - (topSsf2 - floorY) * S;
    float y1 = topY - (bottomSsf2 - floorY) * S;

    Vertex3D verts[4] = {
        { x0, y0, cz, 0, 0, 1, 0.0f, 0.0f, 1, 1, 1, 1 },
        { x1, y0, cz, 0, 0, 1, 1.0f, 0.0f, 1, 1, 1, 1 },
        { x1, y1, cz, 0, 0, 1, 1.0f, 1.0f, 1, 1, 1, 1 },
        { x0, y1, cz, 0, 0, 1, 0.0f, 1.0f, 1, 1, 1, 1 }
    };
    uint32_t inds[6] = { 0, 1, 2, 0, 2, 3 };

    D3D11_BUFFER_DESC vbd = {};
    vbd.ByteWidth = sizeof(verts);
    vbd.Usage = D3D11_USAGE_IMMUTABLE;
    vbd.BindFlags = D3D11_BIND_VERTEX_BUFFER;
    D3D11_SUBRESOURCE_DATA vsd = { verts, 0, 0 };

    D3D11_BUFFER_DESC ibd = {};
    ibd.ByteWidth = sizeof(inds);
    ibd.Usage = D3D11_USAGE_IMMUTABLE;
    ibd.BindFlags = D3D11_BIND_INDEX_BUFFER;
    D3D11_SUBRESOURCE_DATA isd = { inds, 0, 0 };

    ComPtr<ID3D11Buffer> vb, ib;
    if (FAILED(gDevice->CreateBuffer(&vbd, &vsd, &vb)) || FAILED(gDevice->CreateBuffer(&ibd, &isd, &ib))) {
        return makeBool(false);
    }

    scene.spriteSrv = srv;
    scene.spriteVb = vb;
    scene.spriteIb = ib;
    scene.hasSpritePlane = true;
    return makeBool(true);
}

static FREObject fnClearSpritePlane(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 1) return makeBool(false);
    auto it = gScenes.find(getInt(argv[0], -1));
    if (it == gScenes.end()) return makeBool(false);
    it->second->spriteSrv.Reset();
    it->second->spriteVb.Reset();
    it->second->spriteIb.Reset();
    it->second->hasSpritePlane = false;
    return makeBool(true);
}

static FREObject fnSetAnimTime(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 2) return makeBool(false);
    auto it = gScenes.find(getInt(argv[0], -1));
    if (it == gScenes.end()) return makeBool(false);
    it->second->animTime = static_cast<float>(getDouble(argv[1], 0.0));
    return makeBool(true);
}

static FREObject fnSetNodeOffset(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 5) return makeBool(false);
    auto it = gScenes.find(getInt(argv[0], -1));
    if (it == gScenes.end()) return makeBool(false);
    int nodeIdx = getInt(argv[1], -1);
    if (nodeIdx < 0) return makeBool(false);
    it->second->nodeOffsets[nodeIdx] = {
        static_cast<float>(getDouble(argv[2], 0.0)),
        static_cast<float>(getDouble(argv[3], 0.0)),
        static_cast<float>(getDouble(argv[4], 0.0))
    };
    return makeBool(true);
}

static FREObject fnSetTint(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 4) return makeBool(false);
    auto it = gScenes.find(getInt(argv[0], -1));
    if (it == gScenes.end()) return makeBool(false);
    float r = static_cast<float>(getDouble(argv[1], -1.0));
    float g = static_cast<float>(getDouble(argv[2], -1.0));
    float b = static_cast<float>(getDouble(argv[3], -1.0));
    if (r < 0.0f) {
        it->second->hasTint = false;
    } else {
        it->second->hasTint = true;
        it->second->tintRgb = { std::clamp(r, 0.0f, 1.0f), std::clamp(g, 0.0f, 1.0f), std::clamp(b, 0.0f, 1.0f) };
    }
    return makeBool(true);
}

static void appendBoxGeom(
    std::vector<Vertex3D>& verts, std::vector<uint32_t>& inds,
    float x0, float y0, float z0, float x1, float y1, float z1, int segs)
{
    auto addQuad = [&](XMFLOAT3 p0, XMFLOAT3 p1, XMFLOAT3 p2, XMFLOAT3 p3, XMFLOAT3 n) {
        int s = std::max(1, segs);
        uint32_t base = static_cast<uint32_t>(verts.size());
        for (int iy = 0; iy <= s; ++iy) {
            float fy = static_cast<float>(iy) / s;
            for (int ix = 0; ix <= s; ++ix) {
                float fx = static_cast<float>(ix) / s;
                auto lerp3 = [](XMFLOAT3 a, XMFLOAT3 b, float t) {
                    return XMFLOAT3{ a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t };
                };
                XMFLOAT3 top = lerp3(p0, p1, fx);
                XMFLOAT3 bot = lerp3(p3, p2, fx);
                XMFLOAT3 p = lerp3(top, bot, fy);
                verts.push_back({ p.x, p.y, p.z, n.x, n.y, n.z, fx, fy, 1, 1, 1, 1 });
            }
        }
        int row = s + 1;
        for (int iy = 0; iy < s; ++iy) {
            for (int ix = 0; ix < s; ++ix) {
                uint32_t a = base + iy * row + ix;
                uint32_t b = a + 1;
                uint32_t c = a + row + 1;
                uint32_t d = a + row;
                inds.push_back(a); inds.push_back(b); inds.push_back(c);
                inds.push_back(a); inds.push_back(c); inds.push_back(d);
            }
        }
    };
    addQuad({ x0, y1, z0 }, { x1, y1, z0 }, { x1, y1, z1 }, { x0, y1, z1 }, {  0,  1,  0 }); // top
    addQuad({ x0, y0, z1 }, { x1, y0, z1 }, { x1, y0, z0 }, { x0, y0, z0 }, {  0, -1,  0 }); // bottom
    addQuad({ x0, y1, z1 }, { x1, y1, z1 }, { x1, y0, z1 }, { x0, y0, z1 }, {  0,  0,  1 }); // front
    addQuad({ x1, y1, z0 }, { x0, y1, z0 }, { x0, y0, z0 }, { x1, y0, z0 }, {  0,  0, -1 }); // back
    addQuad({ x1, y1, z1 }, { x1, y1, z0 }, { x1, y0, z0 }, { x1, y0, z1 }, {  1,  0,  0 }); // right
    addQuad({ x0, y1, z0 }, { x0, y1, z1 }, { x0, y0, z1 }, { x0, y0, z0 }, { -1,  0,  0 }); // left
}

static bool uploadPrim(GpuPrimitive& out, const std::vector<Vertex3D>& verts, const std::vector<uint32_t>& inds) {
    out = {};
    if (verts.empty() || inds.empty() || !gDevice) return false;
    D3D11_BUFFER_DESC vbd = {};
    vbd.ByteWidth = static_cast<UINT>(verts.size() * sizeof(Vertex3D));
    vbd.Usage = D3D11_USAGE_IMMUTABLE;
    vbd.BindFlags = D3D11_BIND_VERTEX_BUFFER;
    D3D11_SUBRESOURCE_DATA vsd = { verts.data(), 0, 0 };
    if (FAILED(gDevice->CreateBuffer(&vbd, &vsd, &out.vb))) return false;

    D3D11_BUFFER_DESC ibd = {};
    ibd.ByteWidth = static_cast<UINT>(inds.size() * sizeof(uint32_t));
    ibd.Usage = D3D11_USAGE_IMMUTABLE;
    ibd.BindFlags = D3D11_BIND_INDEX_BUFFER;
    D3D11_SUBRESOURCE_DATA isd = { inds.data(), 0, 0 };
    if (FAILED(gDevice->CreateBuffer(&ibd, &isd, &out.ib))) return false;

    out.indexCount = static_cast<UINT>(inds.size());
    out.indexFmt = DXGI_FORMAT_R32_UINT;
    return true;
}

static FREObject fnSetCustomBoxes(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 5 || !gDevice) return makeBool(false);
    auto it = gScenes.find(getInt(argv[0], -1));
    if (it == gScenes.end()) return makeBool(false);
    Scene3D& scene = *it->second;

    std::string spec = getStr(argv[1]);
    if (spec.empty()) {
        scene.hasCustomBoxes = false;
        scene.customFill = {};
        scene.customInk = {};
        return makeBool(true);
    }

    float platCenterX = static_cast<float>(getDouble(argv[2], 0.0));
    float floorY      = static_cast<float>(getDouble(argv[3], 62.0));
    float platW       = std::max(1.0f, static_cast<float>(getDouble(argv[4], 469.0)));

    float cx = scene.hasLastFrameRef ? scene.lastCx : ((scene.sceneMin.x + scene.sceneMax.x) * 0.5f);
    float topY = scene.hasLastFrameRef ? scene.lastTopY : 0.0f;
    float cz = scene.hasLastFrameRef ? scene.lastCz : ((scene.sceneMin.z + scene.sceneMax.z) * 0.5f);
    float modelW = scene.hasLastFrameRef ? scene.lastModelW : std::max(0.1f, scene.sceneMax.x - scene.sceneMin.x);
    float S = modelW / platW;
    float t = 0.085f; // bold black marker outline thickness

    std::vector<Vertex3D> fillV, inkV;
    std::vector<uint32_t> fillI, inkI;

    size_t pos = 0;
    while (pos < spec.size()) {
        size_t semi = spec.find(';', pos);
        std::string item = (semi == std::string::npos) ? spec.substr(pos) : spec.substr(pos, semi - pos);
        pos = (semi == std::string::npos) ? spec.size() : semi + 1;
        if (item.empty()) continue;

        float vals[5] = { 0, 0, 0, 0, 120.0f };
        int vi = 0;
        size_t cpos = 0;
        while (vi < 5 && cpos < item.size()) {
            size_t cm = item.find(',', cpos);
            std::string tok = (cm == std::string::npos) ? item.substr(cpos) : item.substr(cpos, cm - cpos);
            cpos = (cm == std::string::npos) ? item.size() : cm + 1;
            try { vals[vi++] = std::stof(tok); } catch (...) {}
        }
        if (vi < 4) continue;

        float x0 = cx + (std::min(vals[0], vals[2]) - platCenterX) * S;
        float x1 = cx + (std::max(vals[0], vals[2]) - platCenterX) * S;
        float y1 = topY - (std::min(vals[1], vals[3]) - floorY) * S;
        float y0 = topY - (std::max(vals[1], vals[3]) - floorY) * S;
        float halfD = std::max(16.0f, vals[4]) * 0.5f * S;
        float z0 = cz - halfD;
        float z1 = cz + halfD;
        if (x1 - x0 < 0.05f || y1 - y0 < 0.05f) continue;

        appendBoxGeom(fillV, fillI, x0, y0, z0, x1, y1, z1, 2);

        // 12 bold 3D black marker outline beams around box edges
        float ox0 = x0 - t, ox1 = x1 + t, oy0 = y0 - t, oy1 = y1 + t, oz0 = z0 - t, oz1 = z1 + t;
        // 4 X-edges
        appendBoxGeom(inkV, inkI, ox0, y1 - t * 0.4f, z1 - t * 0.4f, ox1, oy1, oz1, 3);
        appendBoxGeom(inkV, inkI, ox0, y1 - t * 0.4f, oz0, ox1, oy1, z0 + t * 0.4f, 3);
        appendBoxGeom(inkV, inkI, ox0, oy0, z1 - t * 0.4f, ox1, y0 + t * 0.4f, oz1, 3);
        appendBoxGeom(inkV, inkI, ox0, oy0, oz0, ox1, y0 + t * 0.4f, z0 + t * 0.4f, 3);
        // 4 Y-edges
        appendBoxGeom(inkV, inkI, ox0, oy0, z1 - t * 0.4f, x0 + t * 0.4f, oy1, oz1, 2);
        appendBoxGeom(inkV, inkI, x1 - t * 0.4f, oy0, z1 - t * 0.4f, ox1, oy1, oz1, 2);
        appendBoxGeom(inkV, inkI, ox0, oy0, oz0, x0 + t * 0.4f, oy1, z0 + t * 0.4f, 2);
        appendBoxGeom(inkV, inkI, x1 - t * 0.4f, oy0, oz0, ox1, oy1, z0 + t * 0.4f, 2);
        // 4 Z-edges
        appendBoxGeom(inkV, inkI, ox0, y1 - t * 0.4f, oz0, x0 + t * 0.4f, oy1, oz1, 2);
        appendBoxGeom(inkV, inkI, x1 - t * 0.4f, y1 - t * 0.4f, oz0, ox1, oy1, oz1, 2);
        appendBoxGeom(inkV, inkI, ox0, oy0, oz0, x0 + t * 0.4f, y0 + t * 0.4f, oz1, 2);
        appendBoxGeom(inkV, inkI, x1 - t * 0.4f, oy0, oz0, ox1, y0 + t * 0.4f, oz1, 2);
    }

    if (fillV.empty()) {
        scene.hasCustomBoxes = false;
        return makeBool(false);
    }
    bool ok1 = uploadPrim(scene.customFill, fillV, fillI);
    bool ok2 = uploadPrim(scene.customInk, inkV, inkI);
    scene.hasCustomBoxes = ok1 && ok2;
    return makeBool(scene.hasCustomBoxes);
}

static ComPtr<ID3D11ShaderResourceView> createRgbaTexSrv(const std::vector<uint8_t>& rgba, int w, int h) {
    if (!gDevice || rgba.size() < static_cast<size_t>(w) * h * 4) return nullptr;
    D3D11_TEXTURE2D_DESC td = {};
    td.Width = static_cast<UINT>(w);
    td.Height = static_cast<UINT>(h);
    td.MipLevels = 0;
    td.ArraySize = 1;
    td.Format = DXGI_FORMAT_R8G8B8A8_UNORM;
    td.SampleDesc.Count = 1;
    td.Usage = D3D11_USAGE_DEFAULT;
    td.BindFlags = D3D11_BIND_SHADER_RESOURCE | D3D11_BIND_RENDER_TARGET;
    td.MiscFlags = D3D11_RESOURCE_MISC_GENERATE_MIPS;
    ComPtr<ID3D11Texture2D> tex;
    if (FAILED(gDevice->CreateTexture2D(&td, nullptr, &tex))) return nullptr;
    gContext->UpdateSubresource(tex.Get(), 0, nullptr, rgba.data(), static_cast<UINT>(w * 4), 0);
    D3D11_SHADER_RESOURCE_VIEW_DESC srvd = {};
    srvd.Format = td.Format;
    srvd.ViewDimension = D3D11_SRV_DIMENSION_TEXTURE2D;
    srvd.Texture2D.MipLevels = static_cast<UINT>(-1);
    ComPtr<ID3D11ShaderResourceView> srv;
    if (FAILED(gDevice->CreateShaderResourceView(tex.Get(), &srvd, &srv))) return nullptr;
    gContext->GenerateMips(srv.Get());
    return srv;
}

static ComPtr<ID3D11ShaderResourceView> loadWicFileTex(const std::string& path) {
    std::wstring wpath;
    int len = MultiByteToWideChar(CP_UTF8, 0, path.c_str(), -1, nullptr, 0);
    if (len <= 1) return nullptr;
    wpath.resize(len - 1);
    MultiByteToWideChar(CP_UTF8, 0, path.c_str(), -1, wpath.data(), len);

    CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    ComPtr<IWICImagingFactory> fac;
    if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&fac)))) return nullptr;
    ComPtr<IWICBitmapDecoder> dec;
    if (FAILED(fac->CreateDecoderFromFilename(wpath.c_str(), nullptr, GENERIC_READ, WICDecodeMetadataCacheOnLoad, &dec))) return nullptr;
    ComPtr<IWICBitmapFrameDecode> frame;
    if (FAILED(dec->GetFrame(0, &frame))) return nullptr;
    ComPtr<IWICFormatConverter> conv;
    if (FAILED(fac->CreateFormatConverter(&conv))) return nullptr;
    if (FAILED(conv->Initialize(frame.Get(), GUID_WICPixelFormat32bppRGBA, WICBitmapDitherTypeNone, nullptr, 0.0, WICBitmapPaletteTypeCustom))) return nullptr;
    UINT w = 0, h = 0;
    conv->GetSize(&w, &h);
    if (w == 0 || h == 0 || w > 2048 || h > 2048) return nullptr;
    std::vector<uint8_t> rgba(static_cast<size_t>(w) * h * 4);
    if (FAILED(conv->CopyPixels(nullptr, w * 4, static_cast<UINT>(rgba.size()), rgba.data()))) return nullptr;
    return createRgbaTexSrv(rgba, static_cast<int>(w), static_cast<int>(h));
}

static ComPtr<ID3D11ShaderResourceView> getMaterialTexture(const std::string& matName) {
    if (matName.empty() || matName == "squiggle" || matName == "solid") return nullptr;
    auto it = gMatTexCache.find(matName);
    if (it != gMatTexCache.end()) return it->second;

    if (matName.rfind("file:", 0) == 0) {
        auto srv = loadWicFileTex(matName.substr(5));
        if (srv) gMatTexCache[matName] = srv;
        return srv;
    }

    const int S = 64;
    std::vector<uint8_t> px(S * S * 4, 255);
    auto setPx = [&](int x, int y, int r, int g, int b) {
        size_t i = (static_cast<size_t>(y) * S + x) * 4;
        px[i + 0] = static_cast<uint8_t>(std::clamp(r, 0, 255));
        px[i + 1] = static_cast<uint8_t>(std::clamp(g, 0, 255));
        px[i + 2] = static_cast<uint8_t>(std::clamp(b, 0, 255));
        px[i + 3] = 255;
    };
    auto hash2 = [](int x, int y) -> int {
        int h = x * 374761393 + y * 668265263;
        h = (h ^ (h >> 13)) * 1274126177;
        return (h ^ (h >> 16)) & 255;
    };
    for (int y = 0; y < S; ++y) {
        for (int x = 0; x < S; ++x) {
            int n = hash2(x, y) % 24 - 12;
            if (matName == "grass") {
                if (y < 14 + (hash2(x / 2, 0) % 5)) setPx(x, y, 42 + n, 178 + n, 68 + n);
                else setPx(x, y, 128 + n, 84 + n, 52 + n);
            } else if (matName == "wood") {
                int seam = (y % 16 == 0) ? -34 : 0;
                int grain = static_cast<int>(std::sin(x * 0.25f + (y / 16) * 2.1f) * 10);
                setPx(x, y, 168 + grain + seam + n / 2, 108 + grain + seam + n / 2, 58 + seam + n / 3);
            } else if (matName == "stone") {
                int row = y / 16;
                int bx = (x + (row % 2) * 16) % 32;
                int mortar = (y % 16 == 0 || bx == 0) ? -38 : 0;
                setPx(x, y, 122 + mortar + n, 130 + mortar + n, 144 + mortar + n);
            } else if (matName == "metal") {
                int grid = (x % 16 == 0 || y % 16 == 0) ? -28 : 0;
                int rivet = ((x % 16 == 3 || x % 16 == 13) && (y % 16 == 3 || y % 16 == 13)) ? 26 : 0;
                setPx(x, y, 148 + grid + rivet + n / 3, 160 + grid + rivet + n / 3, 176 + grid + rivet + n / 3);
            } else if (matName == "ice") {
                int streak = ((x + y) % 18 < 3) ? 30 : 0;
                setPx(x, y, 145 + streak + n / 3, 224 + streak + n / 3, 252 + n / 4);
            } else if (matName == "lava") {
                int v = static_cast<int>((std::sin(x * 0.2f) * std::cos(y * 0.2f)) * 45);
                setPx(x, y, 235 + v / 2, 85 + std::max(0, v) + n / 2, 18 + std::max(0, v / 2));
            } else if (matName == "glass") {
                int sheen = ((x * 2 + y) % 32 < 5) ? 35 : 0;
                setPx(x, y, 175 + sheen, 228 + sheen, 250);
            } else {
                setPx(x, y, 180 + n, 185 + n, 195 + n);
            }
        }
    }
    auto srv = createRgbaTexSrv(px, S, S);
    if (srv) gMatTexCache[matName] = srv;
    return srv;
}

static bool pointInTri2D(XMFLOAT2 p, XMFLOAT2 a, XMFLOAT2 b, XMFLOAT2 c) {
    auto cross = [](XMFLOAT2 u, XMFLOAT2 v, XMFLOAT2 w) {
        return (v.x - u.x) * (w.y - u.y) - (v.y - u.y) * (w.x - u.x);
    };
    float c1 = cross(a, b, p), c2 = cross(b, c, p), c3 = cross(c, a, p);
    bool hasNeg = (c1 < 0) || (c2 < 0) || (c3 < 0);
    bool hasPos = (c1 > 0) || (c2 > 0) || (c3 > 0);
    return !(hasNeg && hasPos);
}

static std::vector<uint32_t> earClipTriangulate(const std::vector<XMFLOAT2>& poly) {
    std::vector<uint32_t> out;
    size_t n = poly.size();
    if (n < 3) return out;
    std::vector<uint32_t> idx(n);
    for (size_t i = 0; i < n; ++i) idx[i] = static_cast<uint32_t>(i);
    // Ensure CCW winding
    double area2 = 0.0;
    for (size_t i = 0; i < n; ++i) {
        const auto& a = poly[i];
        const auto& b = poly[(i + 1) % n];
        area2 += static_cast<double>(a.x) * b.y - static_cast<double>(b.x) * a.y;
    }
    if (area2 < 0.0) std::reverse(idx.begin(), idx.end());

    int guard = static_cast<int>(n * n + 16);
    while (idx.size() > 3 && guard-- > 0) {
        bool clipped = false;
        size_t m = idx.size();
        for (size_t i = 0; i < m; ++i) {
            uint32_t ia = idx[(i + m - 1) % m], ib = idx[i], ic = idx[(i + 1) % m];
            XMFLOAT2 a = poly[ia], b = poly[ib], c = poly[ic];
            float cross = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
            if (cross <= 1e-6f) continue;
            bool anyInside = false;
            for (size_t j = 0; j < m; ++j) {
                uint32_t ij = idx[j];
                if (ij == ia || ij == ib || ij == ic) continue;
                if (pointInTri2D(poly[ij], a, b, c)) { anyInside = true; break; }
            }
            if (!anyInside) {
                out.push_back(ia); out.push_back(ib); out.push_back(ic);
                idx.erase(idx.begin() + i);
                clipped = true;
                break;
            }
        }
        if (!clipped) break;
    }
    if (idx.size() == 3) {
        out.push_back(idx[0]); out.push_back(idx[1]); out.push_back(idx[2]);
    }
    return out;
}

static FREObject fnCreateBlankScene(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (!ensureD3D11()) return makeInt(-1);
    int w = argc > 0 ? std::clamp(getInt(argv[0], 960), 64, 1920) : 960;
    int h = argc > 1 ? std::clamp(getInt(argv[1], 540), 64, 1080) : 540;
    auto scene = std::make_unique<Scene3D>();
    scene->width = w;
    scene->height = h;
    scene->sceneMin = { -6.0f, -2.5f, -2.0f };
    scene->sceneMax = {  6.0f,  4.5f,  2.0f };
    scene->lastCx = 0.0f;
    scene->lastTopY = 0.0f;
    scene->lastCz = 0.0f;
    scene->lastModelW = 12.0f;
    scene->hasLastFrameRef = true;

    UINT msaaQuality = 0, samples = 1;
    if (SUCCEEDED(gDevice->CheckMultisampleQualityLevels(DXGI_FORMAT_B8G8R8A8_UNORM, 4, &msaaQuality)) && msaaQuality > 0) {
        samples = 4;
    }
    scene->msaaSamples = samples;
    D3D11_TEXTURE2D_DESC rtd = {};
    rtd.Width = static_cast<UINT>(w);
    rtd.Height = static_cast<UINT>(h);
    rtd.MipLevels = 1;
    rtd.ArraySize = 1;
    rtd.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    rtd.SampleDesc.Count = 1;
    rtd.Usage = D3D11_USAGE_DEFAULT;
    rtd.BindFlags = D3D11_BIND_RENDER_TARGET;
    if (FAILED(gDevice->CreateTexture2D(&rtd, nullptr, &scene->rtTex))) return makeInt(-1);
    if (samples > 1) {
        D3D11_TEXTURE2D_DESC msaaDesc = rtd;
        msaaDesc.SampleDesc.Count = samples;
        if (SUCCEEDED(gDevice->CreateTexture2D(&msaaDesc, nullptr, &scene->rtMsaaTex))) {
            gDevice->CreateRenderTargetView(scene->rtMsaaTex.Get(), nullptr, &scene->rtv);
        } else {
            scene->msaaSamples = 1;
            gDevice->CreateRenderTargetView(scene->rtTex.Get(), nullptr, &scene->rtv);
        }
    } else {
        gDevice->CreateRenderTargetView(scene->rtTex.Get(), nullptr, &scene->rtv);
    }
    D3D11_TEXTURE2D_DESC dsd = rtd;
    dsd.SampleDesc.Count = scene->msaaSamples;
    dsd.Format = DXGI_FORMAT_D24_UNORM_S8_UINT;
    dsd.BindFlags = D3D11_BIND_DEPTH_STENCIL;
    gDevice->CreateTexture2D(&dsd, nullptr, &scene->dsTex);
    gDevice->CreateDepthStencilView(scene->dsTex.Get(), nullptr, &scene->dsv);
    D3D11_TEXTURE2D_DESC stg = rtd;
    stg.Usage = D3D11_USAGE_STAGING;
    stg.BindFlags = 0;
    stg.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    gDevice->CreateTexture2D(&stg, nullptr, &scene->stagingTex[0]);
    gDevice->CreateTexture2D(&stg, nullptr, &scene->stagingTex[1]);

    int handle = gNextHandle++;
    gScenes[handle] = std::move(scene);
    return makeInt(handle);
}

static void appendOrientedBeam(
    std::vector<Vertex3D>& verts, std::vector<uint32_t>& inds,
    XMFLOAT3 p0, XMFLOAT3 p1, float t, int segs)
{
    XMVECTOR v0 = XMLoadFloat3(&p0);
    XMVECTOR v1 = XMLoadFloat3(&p1);
    XMVECTOR d = v1 - v0;
    float len = XMVectorGetX(XMVector3Length(d));
    if (len < 1e-4f) return;
    XMVECTOR dir = d / len;
    // Extend slightly past endpoints so corners miter cleanly
    v0 = v0 - dir * (t * 0.7f);
    v1 = v1 + dir * (t * 0.7f);

    XMVECTOR ref = (std::abs(XMVectorGetZ(dir)) < 0.9f) ? XMVectorSet(0, 0, 1, 0) : XMVectorSet(0, 1, 0, 0);
    XMVECTOR u = XMVector3Normalize(XMVector3Cross(dir, ref)) * t;
    XMVECTOR v = XMVector3Normalize(XMVector3Cross(dir, u)) * t;

    XMVECTOR offs[4] = { -u - v, u - v, u + v, -u + v };
    int s = std::max(1, segs);
    uint32_t base = static_cast<uint32_t>(verts.size());
    for (int i = 0; i <= s; ++i) {
        float f = static_cast<float>(i) / s;
        XMVECTOR c = XMVectorLerp(v0, v1, f);
        for (int k = 0; k < 4; ++k) {
            XMFLOAT3 pt, nrm;
            XMStoreFloat3(&pt, c + offs[k]);
            XMStoreFloat3(&nrm, XMVector3Normalize(offs[k]));
            verts.push_back({ pt.x, pt.y, pt.z, nrm.x, nrm.y, nrm.z, f, k * 0.25f, 1, 1, 1, 1 });
        }
    }
    for (int i = 0; i < s; ++i) {
        uint32_t r0 = base + i * 4;
        uint32_t r1 = base + (i + 1) * 4;
        for (int k = 0; k < 4; ++k) {
            uint32_t kn = (k + 1) & 3;
            inds.push_back(r0 + k); inds.push_back(r1 + k); inds.push_back(r1 + kn);
            inds.push_back(r0 + k); inds.push_back(r1 + kn); inds.push_back(r0 + kn);
        }
    }
}

static FREObject fnSetCustomScene(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 5 || !gDevice) return makeBool(false);
    auto it = gScenes.find(getInt(argv[0], -1));
    if (it == gScenes.end()) return makeBool(false);
    Scene3D& scene = *it->second;

    std::string spec = getStr(argv[1]);
    scene.customBatches.clear();
    if (spec.empty()) return makeBool(true);

    float platCenterX = static_cast<float>(getDouble(argv[2], 0.0));
    float floorY      = static_cast<float>(getDouble(argv[3], 62.0));
    float platW       = std::max(1.0f, static_cast<float>(getDouble(argv[4], 469.0)));

    float cx = scene.hasLastFrameRef ? scene.lastCx : 0.0f;
    float topY = scene.hasLastFrameRef ? scene.lastTopY : 0.0f;
    float cz = scene.hasLastFrameRef ? scene.lastCz : 0.0f;
    float modelW = scene.hasLastFrameRef ? scene.lastModelW : 12.0f;
    float S = modelW / platW;
    float uvScale = 0.45f;

    std::vector<Vertex3D> inkV;
    std::vector<uint32_t> inkI;

    int shapeIdx = 0;
    size_t pos = 0;
    while (pos < spec.size()) {
        size_t nl = spec.find('\n', pos);
        std::string line = (nl == std::string::npos) ? spec.substr(pos) : spec.substr(pos, nl - pos);
        pos = (nl == std::string::npos) ? spec.size() : nl + 1;
        if (line.empty()) continue;
        int curShapeId = shapeIdx++;
        std::vector<Vertex3D> shapeInkV;
        std::vector<uint32_t> shapeInkI;

        // Format: matName|z0|z1|outline|r,g,b|x0,y0;x1,y1;...
        std::vector<std::string> cols;
        size_t p0 = 0;
        while (p0 <= line.size()) {
            size_t bar = line.find('|', p0);
            cols.push_back(bar == std::string::npos ? line.substr(p0) : line.substr(p0, bar - p0));
            if (bar == std::string::npos) break;
            p0 = bar + 1;
        }
        if (cols.size() < 6) continue;

        std::string matName = cols[0];
        float z0Ssf2 = 0.0f, z1Ssf2 = 120.0f;
        int outline = 0;
        try { z0Ssf2 = std::stof(cols[1]); } catch (...) {}
        try { z1Ssf2 = std::stof(cols[2]); } catch (...) {}
        try { outline = std::stoi(cols[3]); } catch (...) {}

        float cr = 1.0f, cg = 1.0f, cb = 1.0f;
        {
            size_t c1 = cols[4].find(','), c2 = (c1 == std::string::npos) ? std::string::npos : cols[4].find(',', c1 + 1);
            if (c1 != std::string::npos && c2 != std::string::npos) {
                try {
                    cr = std::clamp(std::stof(cols[4].substr(0, c1)), 0.0f, 1.0f);
                    cg = std::clamp(std::stof(cols[4].substr(c1 + 1, c2 - c1 - 1)), 0.0f, 1.0f);
                    cb = std::clamp(std::stof(cols[4].substr(c2 + 1)), 0.0f, 1.0f);
                } catch (...) {}
            }
        }

        std::vector<XMFLOAT2> poly;
        size_t pp = 0;
        const std::string& pstr = cols[5];
        while (pp < pstr.size()) {
            size_t sc = pstr.find(';', pp);
            std::string pt = (sc == std::string::npos) ? pstr.substr(pp) : pstr.substr(pp, sc - pp);
            pp = (sc == std::string::npos) ? pstr.size() : sc + 1;
            size_t cm = pt.find(',');
            if (cm == std::string::npos) continue;
            try {
                float sx = std::stof(pt.substr(0, cm));
                float sy = std::stof(pt.substr(cm + 1));
                poly.push_back({ cx + (sx - platCenterX) * S, topY - (sy - floorY) * S });
            } catch (...) {}
        }
        if (poly.size() < 3) continue;

        float wz0 = cz + z0Ssf2 * S;
        float wz1 = cz + z1Ssf2 * S;
        if (wz1 < wz0) std::swap(wz0, wz1);
        if (wz1 - wz0 < 0.05f) { wz0 -= 0.4f; wz1 += 0.4f; }

        auto tris = earClipTriangulate(poly);
        if (tris.empty()) continue;

        // Optional columns: [6]=texFaces (all|front|top|top_front), [7]=texFit (stretch|tile), [8]=baseMat
        std::string texFaces = (cols.size() >= 7 && !cols[6].empty()) ? cols[6] : "all";
        std::string texFit   = (cols.size() >= 8 && !cols[7].empty()) ? cols[7] : "tile";
        std::string baseMat  = (cols.size() >= 9 && !cols[8].empty()) ? cols[8] : "solid";
        bool stretchUv = (texFit == "stretch");
        bool isCustomTex = (matName.rfind("file:", 0) == 0);
        bool splitFaces = isCustomTex && (texFaces == "front" || texFaces == "top" || texFaces == "top_front");

        float minPx = poly[0].x, maxPx = poly[0].x, minPy = poly[0].y, maxPy = poly[0].y;
        for (const auto& p : poly) {
            minPx = std::min(minPx, p.x); maxPx = std::max(maxPx, p.x);
            minPy = std::min(minPy, p.y); maxPy = std::max(maxPy, p.y);
        }
        float spanX = std::max(1e-3f, maxPx - minPx);
        float spanY = std::max(1e-3f, maxPy - minPy);

        std::vector<Vertex3D> verts, altVerts;
        std::vector<uint32_t> inds, altInds;
        auto pickBuf = [&](bool useTex, std::vector<Vertex3D>*& ov, std::vector<uint32_t>*& oi) {
            if (!splitFaces || useTex) { ov = &verts; oi = &inds; }
            else { ov = &altVerts; oi = &altInds; }
        };

        // Front (+Z) face
        {
            bool frontTex = !splitFaces || (texFaces == "front" || texFaces == "top_front");
            std::vector<Vertex3D>* tv; std::vector<uint32_t>* ti;
            pickBuf(frontTex, tv, ti);
            uint32_t fBase = static_cast<uint32_t>(tv->size());
            for (const auto& p : poly) {
                float u = (frontTex && stretchUv) ? ((p.x - minPx) / spanX) : (p.x * uvScale);
                float v = (frontTex && stretchUv) ? ((maxPy - p.y) / spanY) : (-p.y * uvScale);
                tv->push_back({ p.x, p.y, wz1, 0, 0, 1, u, v, 1, 1, 1, 1 });
            }
            for (size_t i = 0; i + 2 < tris.size(); i += 3) {
                ti->push_back(fBase + tris[i]);
                ti->push_back(fBase + tris[i + 1]);
                ti->push_back(fBase + tris[i + 2]);
            }
        }

        // Back (-Z) face
        {
            bool backTex = !splitFaces;
            std::vector<Vertex3D>* tv; std::vector<uint32_t>* ti;
            pickBuf(backTex, tv, ti);
            uint32_t bBase = static_cast<uint32_t>(tv->size());
            for (const auto& p : poly) {
                float u = (backTex && stretchUv) ? ((p.x - minPx) / spanX) : (p.x * uvScale);
                float v = (backTex && stretchUv) ? ((maxPy - p.y) / spanY) : (-p.y * uvScale);
                tv->push_back({ p.x, p.y, wz0, 0, 0, -1, u, v, 1, 1, 1, 1 });
            }
            for (size_t i = 0; i + 2 < tris.size(); i += 3) {
                ti->push_back(bBase + tris[i]);
                ti->push_back(bBase + tris[i + 2]);
                ti->push_back(bBase + tris[i + 1]);
            }
        }

        // Side & top walls around polygon perimeter
        size_t pn = poly.size();
        for (size_t i = 0; i < pn; ++i) {
            XMFLOAT2 a = poly[i];
            XMFLOAT2 b = poly[(i + 1) % pn];
            float dx = b.x - a.x, dy = b.y - a.y;
            float len = std::max(1e-4f, std::sqrt(dx * dx + dy * dy));
            float nx = dy / len, ny = -dx / len;
            bool isTopFace = (ny > 0.55f);
            bool wallTex = !splitFaces || (isTopFace && (texFaces == "top" || texFaces == "top_front"));
            std::vector<Vertex3D>* tv; std::vector<uint32_t>* ti;
            pickBuf(wallTex, tv, ti);
            uint32_t sBase = static_cast<uint32_t>(tv->size());
            float u1 = (wallTex && stretchUv) ? 1.0f : (len * uvScale);
            float v1 = (wallTex && stretchUv) ? 1.0f : ((wz1 - wz0) * uvScale);
            tv->push_back({ a.x, a.y, wz1, nx, ny, 0, 0, 0, 1, 1, 1, 1 });
            tv->push_back({ b.x, b.y, wz1, nx, ny, 0, u1, 0, 1, 1, 1, 1 });
            tv->push_back({ b.x, b.y, wz0, nx, ny, 0, u1, v1, 1, 1, 1, 1 });
            tv->push_back({ a.x, a.y, wz0, nx, ny, 0, 0, v1, 1, 1, 1, 1 });
            ti->push_back(sBase + 0); ti->push_back(sBase + 1); ti->push_back(sBase + 2);
            ti->push_back(sBase + 0); ti->push_back(sBase + 2); ti->push_back(sBase + 3);

            if (outline != 0) {
                float t = 0.052f;
                int segs = std::clamp(static_cast<int>(len * 1.5f), 1, 5);
                appendOrientedBeam(shapeInkV, shapeInkI, { a.x, a.y, wz1 }, { b.x, b.y, wz1 }, t, segs);
                appendOrientedBeam(shapeInkV, shapeInkI, { a.x, a.y, wz0 }, { b.x, b.y, wz0 }, t, segs);
                appendOrientedBeam(shapeInkV, shapeInkI, { a.x, a.y, wz0 }, { a.x, a.y, wz1 }, t, 1);
            }
        }

        if (!verts.empty()) {
            CustomDrawBatch batch;
            if (uploadPrim(batch.prim, verts, inds)) {
                batch.tex = getMaterialTexture(matName);
                batch.baseColor = { cr, cg, cb, 1.0f };
                if (matName == "lava") batch.emissive = { 0.55f, 0.18f, 0.02f };
                else if (matName == "squiggle") batch.emissive = { cr * 0.25f, cg * 0.25f, cb * 0.25f };
                else batch.emissive = { 0.05f, 0.05f, 0.05f };
                batch.fxType = 0;
                batch.shapeId = curShapeId;
                scene.customBatches.push_back(std::move(batch));
            }
        }
        if (!altVerts.empty()) {
            CustomDrawBatch altBatch;
            if (uploadPrim(altBatch.prim, altVerts, altInds)) {
                altBatch.tex = getMaterialTexture(baseMat);
                altBatch.baseColor = { cr, cg, cb, 1.0f };
                altBatch.emissive = { 0.04f, 0.04f, 0.04f };
                altBatch.fxType = 0;
                altBatch.shapeId = curShapeId;
                scene.customBatches.push_back(std::move(altBatch));
            }
        }
        if (!shapeInkV.empty()) {
            CustomDrawBatch inkBatch;
            if (uploadPrim(inkBatch.prim, shapeInkV, shapeInkI)) {
                inkBatch.baseColor = { 0.02f, 0.02f, 0.02f, 1.0f };
                inkBatch.emissive = { 0.0f, 0.0f, 0.0f };
                inkBatch.fxType = 5;
                inkBatch.shapeId = curShapeId;
                scene.customBatches.push_back(std::move(inkBatch));
            }
        }
    }

    return makeBool(!scene.customBatches.empty());
}

static FREObject fnSetCustomBatchOffset(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc < 5) return makeBool(false);
    auto it = gScenes.find(getInt(argv[0], -1));
    if (it == gScenes.end()) return makeBool(false);
    int sid = getInt(argv[1], -1);
    float dx = static_cast<float>(getDouble(argv[2], 0.0));
    float dy = static_cast<float>(getDouble(argv[3], 0.0));
    float dz = static_cast<float>(getDouble(argv[4], 0.0));
    for (auto& cb : it->second->customBatches) {
        if (cb.shapeId == sid) cb.offset = { dx, dy, dz };
    }
    return makeBool(true);
}

static FREObject fnUnload(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::lock_guard<std::mutex> lk(gMutex);
    if (argc >= 1) gScenes.erase(getInt(argv[0], -1));
    return makeBool(true);
}

static const FRENamedFunction kFunctions[] = {
    { reinterpret_cast<const uint8_t*>("isSupported"),      nullptr, fnIsSupported },
    { reinterpret_cast<const uint8_t*>("getLastError"),     nullptr, fnGetLastError },
    { reinterpret_cast<const uint8_t*>("loadGlb"),          nullptr, fnLoadGlb },
    { reinterpret_cast<const uint8_t*>("render"),           nullptr, fnRender },
    { reinterpret_cast<const uint8_t*>("setOrbit"),         nullptr, fnSetOrbit },
    { reinterpret_cast<const uint8_t*>("setSpritePlane"),   nullptr, fnSetSpritePlane },
    { reinterpret_cast<const uint8_t*>("clearSpritePlane"), nullptr, fnClearSpritePlane },
    { reinterpret_cast<const uint8_t*>("setAnimTime"),      nullptr, fnSetAnimTime },
    { reinterpret_cast<const uint8_t*>("setNodeOffset"),    nullptr, fnSetNodeOffset },
    { reinterpret_cast<const uint8_t*>("setTint"),          nullptr, fnSetTint },
    { reinterpret_cast<const uint8_t*>("setCustomBoxes"),   nullptr, fnSetCustomBoxes },
    { reinterpret_cast<const uint8_t*>("createBlankScene"),     nullptr, fnCreateBlankScene },
    { reinterpret_cast<const uint8_t*>("setCustomScene"),       nullptr, fnSetCustomScene },
    { reinterpret_cast<const uint8_t*>("setCustomBatchOffset"), nullptr, fnSetCustomBatchOffset },
    { reinterpret_cast<const uint8_t*>("unload"),               nullptr, fnUnload }
};

static void ctxInit(void*, const uint8_t*, FREContext, uint32_t* numFunctionsToSet, const FRENamedFunction** functionsToSet) {
    resolveFRE();
    *numFunctionsToSet = _countof(kFunctions);
    *functionsToSet = kFunctions;
}

static void ctxFinal(FREContext) {
    std::lock_guard<std::mutex> lk(gMutex);
    gScenes.clear();
}

extern "C" __declspec(dllexport) void FREExtensionInitializer(
    void** extDataToSet,
    FREContextInitializer* ctxInitializerToSet,
    FREContextFinalizer* ctxFinalizerToSet)
{
    resolveFRE();
    *extDataToSet = nullptr;
    *ctxInitializerToSet = ctxInit;
    *ctxFinalizerToSet = ctxFinal;
}

extern "C" __declspec(dllexport) void FREExtensionFinalizer(void*) {
    std::lock_guard<std::mutex> lk(gMutex);
    gScenes.clear();
    gDevice.Reset();
    gContext.Reset();
}
