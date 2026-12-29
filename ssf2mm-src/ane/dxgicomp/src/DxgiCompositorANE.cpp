// DxgiCompositorANE.cpp — Production Direct3D 11 + DXGI Flip-Model VSync Compositor ANE for SSF2 Shell
// - Phase 1 (Matches): 240Hz Hardware DXGI VSync + Sea of Stars Dynamic Lighting (projectile/hit lights, floor shadows)
//   + 4-Pass HDR Gaussian Bloom + GPU Sprite/Overlay Layer + Native C++ Collision Accelerator
// - Phase 2 (Menus / CSS / SSS / Pause / Results): Full-App Hardware DXGI Flip-Model Presentation with exact
//   SHOW_ALL 16:9 letterbox/pillarbox aspect preservation & automatic Windowed/Fullscreen/DPI ResizeBuffers!

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <shellapi.h>
#include <shobjidl.h>
#include <wincodec.h>
#include <d3d11.h>
#include <dxgi1_3.h>
#include <d3dcompiler.h>
#include <DirectXMath.h>
#include <wrl/client.h>

// Windows Graphics Capture (Zero-BitmapData.draw GPU-to-GPU capture of AIR's HWND!)
#include <unknwn.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Graphics.Capture.h>
#include <winrt/Windows.Graphics.DirectX.h>
#include <winrt/Windows.Graphics.DirectX.Direct3D11.h>
#include <windows.graphics.capture.interop.h>
#include <windows.graphics.directx.direct3d11.interop.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <map>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

#pragma comment(lib, "d3d11.lib")
#pragma comment(lib, "dxgi.lib")
#pragma comment(lib, "d3dcompiler.lib")
#pragma comment(lib, "windowscodecs.lib")
#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "user32.lib")
#pragma comment(lib, "shell32.lib")
#pragma comment(lib, "windowsapp.lib")

using Microsoft::WRL::ComPtr;
using namespace DirectX;

// ============================================================================
// Minimal Adobe AIR FRE C ABI (x86 & x64)
// ============================================================================
extern "C" {
typedef void* FREContext;
typedef void* FREObject;
typedef enum { FRE_OK = 0 } FREResult;
typedef enum {
    FRE_TYPE_OBJECT = 0,
    FRE_TYPE_NUMBER = 1,
    FRE_TYPE_STRING = 2,
    FRE_TYPE_BYTEARRAY = 3,
    FRE_TYPE_ARRAY = 4,
    FRE_TYPE_VECTOR = 5,
    FRE_TYPE_BITMAPDATA = 6,
    FRE_TYPE_BOOLEAN = 7,
    FRE_TYPE_NULL = 8
} FREObjectType;
typedef struct {
    uint32_t width, height, hasAlpha, isPremultiplied, lineStride32, isInvertedY;
    uint32_t* bits32;
} FREBitmapData2;
typedef struct { uint32_t length; uint8_t* bytes; } FREByteArray;
typedef FREObject (*FREFunction)(FREContext, void*, uint32_t, FREObject[]);
typedef struct { const uint8_t* name; void* functionData; FREFunction function; } FRENamedFunction;
typedef void (*FREContextInitializer)(void*, const uint8_t*, FREContext, uint32_t*, const FRENamedFunction**);
typedef void (*FREContextFinalizer)(FREContext);
typedef FREResult (*PFN_FREGetObjectType)(FREObject, FREObjectType*);
typedef FREResult (*PFN_FRENewObjectFromBool)(uint32_t, FREObject*);
typedef FREResult (*PFN_FRENewObjectFromInt32)(int32_t, FREObject*);
typedef FREResult (*PFN_FREGetObjectAsBool)(FREObject, uint32_t*);
typedef FREResult (*PFN_FREGetObjectAsInt32)(FREObject, int32_t*);
typedef FREResult (*PFN_FRENewObjectFromUTF8)(uint32_t, const uint8_t*, FREObject*);
typedef FREResult (*PFN_FREGetObjectAsUTF8)(FREObject, uint32_t*, const uint8_t**);
typedef FREResult (*PFN_FREAcquireBitmapData2)(FREObject, FREBitmapData2*);
typedef FREResult (*PFN_FREReleaseBitmapData)(FREObject);
typedef FREResult (*PFN_FREAcquireByteArray)(FREObject, FREByteArray*);
typedef FREResult (*PFN_FREReleaseByteArray)(FREObject);
}

static PFN_FREGetObjectType      pFREGetObjectType      = nullptr;
static PFN_FRENewObjectFromBool  pFRENewObjectFromBool  = nullptr;
static PFN_FRENewObjectFromInt32 pFRENewObjectFromInt32 = nullptr;
static PFN_FREGetObjectAsBool    pFREGetObjectAsBool    = nullptr;
static PFN_FREGetObjectAsInt32   pFREGetObjectAsInt32   = nullptr;
static PFN_FRENewObjectFromUTF8  pFRENewObjectFromUTF8  = nullptr;
static PFN_FREGetObjectAsUTF8    pFREGetObjectAsUTF8    = nullptr;
static PFN_FREAcquireBitmapData2 pFREAcquireBitmapData2 = nullptr;
static PFN_FREReleaseBitmapData  pFREReleaseBitmapData  = nullptr;
static PFN_FREAcquireByteArray   pFREAcquireByteArray   = nullptr;
static PFN_FREReleaseByteArray   pFREReleaseByteArray   = nullptr;

static void resolveFRE() {
    if (pFRENewObjectFromBool) return;
    HMODULE h = GetModuleHandleW(L"Adobe AIR.dll");
    if (!h) h = GetModuleHandleW(nullptr);
    if (!h) return;
    pFREGetObjectType      = reinterpret_cast<PFN_FREGetObjectType>(GetProcAddress(h, "FREGetObjectType"));
    pFRENewObjectFromBool  = reinterpret_cast<PFN_FRENewObjectFromBool>(GetProcAddress(h, "FRENewObjectFromBool"));
    pFRENewObjectFromInt32 = reinterpret_cast<PFN_FRENewObjectFromInt32>(GetProcAddress(h, "FRENewObjectFromInt32"));
    pFREGetObjectAsBool    = reinterpret_cast<PFN_FREGetObjectAsBool>(GetProcAddress(h, "FREGetObjectAsBool"));
    pFREGetObjectAsInt32   = reinterpret_cast<PFN_FREGetObjectAsInt32>(GetProcAddress(h, "FREGetObjectAsInt32"));
    pFRENewObjectFromUTF8  = reinterpret_cast<PFN_FRENewObjectFromUTF8>(GetProcAddress(h, "FRENewObjectFromUTF8"));
    pFREGetObjectAsUTF8    = reinterpret_cast<PFN_FREGetObjectAsUTF8>(GetProcAddress(h, "FREGetObjectAsUTF8"));
    pFREAcquireBitmapData2 = reinterpret_cast<PFN_FREAcquireBitmapData2>(GetProcAddress(h, "FREAcquireBitmapData2"));
    pFREReleaseBitmapData  = reinterpret_cast<PFN_FREReleaseBitmapData>(GetProcAddress(h, "FREReleaseBitmapData"));
    pFREAcquireByteArray   = reinterpret_cast<PFN_FREAcquireByteArray>(GetProcAddress(h, "FREAcquireByteArray"));
    pFREReleaseByteArray   = reinterpret_cast<PFN_FREReleaseByteArray>(GetProcAddress(h, "FREReleaseByteArray"));
}

static FREObject makeBool(bool v) { FREObject o = nullptr; if (pFRENewObjectFromBool) pFRENewObjectFromBool(v ? 1u : 0u, &o); return o; }
static FREObject makeInt(int32_t v) { FREObject o = nullptr; if (pFRENewObjectFromInt32) pFRENewObjectFromInt32(v, &o); return o; }
static FREObject makeStr(const std::string& s) { FREObject o = nullptr; if (pFRENewObjectFromUTF8) pFRENewObjectFromUTF8(static_cast<uint32_t>(s.size()), reinterpret_cast<const uint8_t*>(s.c_str()), &o); return o; }
static bool getBool(FREObject o, bool def = false) { uint32_t v = def ? 1u : 0u; if (o && pFREGetObjectAsBool && pFREGetObjectAsBool(o, &v) == FRE_OK) return v != 0; return def; }
static int32_t getInt(FREObject o, int32_t def = 0) { int32_t v = def; if (o && pFREGetObjectAsInt32 && pFREGetObjectAsInt32(o, &v) == FRE_OK) return v; return def; }
static std::string getStr(FREObject o) {
    if (!o || !pFREGetObjectAsUTF8) return {};
    uint32_t len = 0; const uint8_t* ptr = nullptr;
    if (pFREGetObjectAsUTF8(o, &len, &ptr) == FRE_OK && ptr && len > 0)
        return std::string(reinterpret_cast<const char*>(ptr), len);
    return {};
}

static void logAne(const std::string& msg) {
    char tmp[MAX_PATH] = {};
    if (GetTempPathA(MAX_PATH, tmp) == 0) return;
    std::ofstream f(std::string(tmp) + "dxgicomp_ane.log", std::ios::app);
    if (f) f << msg << "\n";
}

// ============================================================================
// HLSL Shaders: Full-Frame DXGI Present + Sea of Stars Match Lighting + 4-Pass HDR Bloom
// ============================================================================
static const char* kShadersHlsl = R"(
static const int MAX_LIGHTS = 8;
static const int MAX_SHADOWS = 4;

cbuffer SceneCB : register(b0) {
    float4 gViewport;       // x=logicalW (960), y=logicalH (540), z=timeSec, w=matchLightingOn (0=menu/clean, 1=match SeaOfStars)
    float4 gLightMeta;      // x=lightCount, y=shadowCount, z=bloomStrength, w=interpT
    float4 gLightPosRad[MAX_LIGHTS]; // xy=logicalPos, z=radius, w=intensity
    float4 gLightColor[MAX_LIGHTS];  // rgb=color, w=unused
    float4 gShadows[MAX_SHADOWS];    // x=footX, y=footY, z=radiusX, w=strength
};

cbuffer BloomCB : register(b1) {
    float4 gBloomParams; // x=1/W, y=1/H, z=threshold/strength, w=dirX
};

Texture2D gFrameTex : register(t0);
Texture2D gBloomTex : register(t1);
SamplerState gSamp  : register(s0);

struct VSOut { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; float2 scr : TEXCOORD1; };

VSOut FullVS(uint vid : SV_VertexID) {
    VSOut o;
    float2 p = float2((vid == 1) ? 3.0f : -1.0f, (vid == 2) ? -3.0f : 1.0f);
    o.pos = float4(p, 0.0f, 1.0f);
    o.uv  = float2(p.x * 0.5f + 0.5f, 0.5f - p.y * 0.5f);
    o.scr = o.uv * gViewport.xy;
    return o;
}

// Present + True Sharp Pixel-Edge Scaling (1:1 crisp at native res, sharp antialiased pixel edges when scaling!)
float3 samplePixelSharp(float2 uv) {
    float2 texSz = max(float2(1.0f, 1.0f), gViewport.xy);
    float2 texel = uv * texSz;
    float2 box = max(fwidth(texel), float2(1e-4f, 1e-4f));
    // If rendering 1:1 (or downscaling), sample directly with zero artificial edge warping
    if (box.x >= 0.92f && box.y >= 0.92f) {
        return gFrameTex.Sample(gSamp, uv).rgb;
    }
    // Sharp bilinear: snaps inside each source pixel and smoothly blends ONLY across the 1-screen-pixel boundary!
    float2 p = texel - 0.5f;
    float2 fl = floor(p);
    float2 fr = p - fl;
    float2 sharpFr = saturate((fr - 0.5f) / box + 0.5f);
    float2 sharpUv = (fl + sharpFr + 0.5f) / texSz;
    return gFrameTex.Sample(gSamp, sharpUv).rgb;
}

float4 FramePS(VSOut i) : SV_TARGET {
    float3 rgb = samplePixelSharp(i.uv);
    if (gViewport.w < 0.5f) {
        return float4(rgb, 1.0f);
    }

    // Subtle Sea of Stars match grading + dynamic colored point lights from projectiles & hits!
    float2 scr = i.scr;
    float3 lit = rgb;

    int nL = (int)gLightMeta.x;
    [unroll]
    for (int li = 0; li < MAX_LIGHTS; ++li) {
        if (li >= nL) break;
        float2 lp = gLightPosRad[li].xy;
        float rad = max(1.0f, gLightPosRad[li].z);
        float inten = gLightPosRad[li].w;
        float dist = length(scr - lp);
        float att = saturate(1.0f - dist / rad);
        float att2 = att * att;
        float halo = att2 * att;
        // Illuminate underlying stage/fighters + add soft volumetric glow halo!
        lit += rgb * gLightColor[li].rgb * (inten * att2 * 0.55f)
             + gLightColor[li].rgb * (inten * halo * 0.24f);
    }

    // Soft grounded fighter contact shadows (subtle darken under grounded feet)
    int nS = (int)gLightMeta.y;
    [unroll]
    for (int si = 0; si < MAX_SHADOWS; ++si) {
        if (si >= nS) break;
        float2 d = float2((scr.x - gShadows[si].x) / max(8.0f, gShadows[si].z),
                          (scr.y - gShadows[si].y) / 7.5f);
        float oval = smoothstep(1.0f, 0.15f, length(d));
        lit *= (1.0f - oval * gShadows[si].w * 0.38f);
    }

    return float4(lit, 1.0f);
}

// 4-Pass HDR Gaussian Bloom (subtle, clean bloom on fireballs/hitsparks/emissives during matches)
float4 BloomExtractPS(VSOut i) : SV_TARGET {
    float3 c = gFrameTex.Sample(gSamp, i.uv).rgb;
    float br = max(c.r, max(c.g, c.b));
    float soft = saturate((br - gBloomParams.z) / 0.30f);
    return float4(c * (soft * soft), 1.0f);
}

float4 BloomBlurPS(VSOut i) : SV_TARGET {
    float2 dir = (gBloomParams.w > 0.5f) ? float2(gBloomParams.x, 0.0f) : float2(0.0f, gBloomParams.y);
    static const float w[5] = { 0.227027f, 0.1945946f, 0.1216216f, 0.054054f, 0.016216f };
    float3 sum = gFrameTex.Sample(gSamp, i.uv).rgb * w[0];
    [unroll]
    for (int k = 1; k < 5; ++k) {
        float2 off = dir * (float)k * 2.0f;
        sum += gFrameTex.Sample(gSamp, i.uv + off).rgb * w[k];
        sum += gFrameTex.Sample(gSamp, i.uv - off).rgb * w[k];
    }
    return float4(sum, 1.0f);
}

float4 BloomCompositePS(VSOut i) : SV_TARGET {
    float3 base = gFrameTex.Sample(gSamp, i.uv).rgb;
    float3 bloom = gBloomTex.Sample(gSamp, i.uv).rgb;
    float3 col = base + bloom * gBloomParams.z;
    // Gentle filmic shoulder so bright blooms stay luminous without washing out UI/sprites
    col = col / (1.0f + max(float3(0,0,0), col - 0.85f) * 0.35f);
    return float4(saturate(col), 1.0f);
}

// Pillar 1: GPU Batched Sprite / Particle / Energy Orb Renderer (up to 4096 sprites in 1 draw call!)
struct GpuSprite {
    float x, y, rad, rot;
    float r, g, b, a;
    float glow, shape;
};
StructuredBuffer<GpuSprite> gSprites : register(t2);

struct SpriteVSOut {
    float4 pos : SV_POSITION;
    float2 local : TEXCOORD0;
    float4 col : COLOR0;
    float2 meta : TEXCOORD1; // x=glow, y=shape
};

SpriteVSOut SpriteVS(uint vid : SV_VertexID) {
    uint idx = vid / 6;
    uint corner = vid % 6;
    static const float2 kCorners[6] = {
        float2(-1,-1), float2(1,-1), float2(-1,1),
        float2(1,-1),  float2(1,1),  float2(-1,1)
    };
    GpuSprite s = gSprites[idx];
    float2 c = kCorners[corner];
    float cs = cos(s.rot), sn = sin(s.rot);
    float2 rOff = float2(c.x * cs - c.y * sn, c.x * sn + c.y * cs) * s.rad;
    float2 p = float2(s.x, s.y) + rOff;
    float2 ndc = float2((p.x / gViewport.x) * 2.0f - 1.0f, 1.0f - (p.y / gViewport.y) * 2.0f);
    SpriteVSOut o;
    o.pos = float4(ndc, 0.0f, 1.0f);
    o.local = c;
    o.col = float4(s.r, s.g, s.b, s.a);
    o.meta = float2(s.glow, s.shape);
    return o;
}

float4 SpritePS(SpriteVSOut i) : SV_TARGET {
    float d = length(i.local);
    if (d > 1.0f) discard;
    float core = smoothstep(0.42f, 0.08f, d);
    float ring = (i.meta.y > 0.5f) ? smoothstep(0.14f, 0.02f, abs(d - 0.78f)) * 0.85f : 0.0f;
    float aura = pow(saturate(1.0f - d), 2.1f);
    float alpha = saturate((aura * 0.72f + core * 0.95f + ring) * i.col.a);
    float3 rgb = lerp(i.col.rgb, float3(1.0f, 1.0f, 1.0f), core * 0.78f);
    // HDR emissive boost feeds directly into the 4-pass HDR Gaussian Bloom!
    rgb *= (1.0f + i.meta.x * (core * 1.4f + aura * 0.65f + ring * 0.9f));
    return float4(rgb, alpha);
}

// Pillar 1 Full Offload: Textured Fighter/Stage GPU Quad Renderer (replaces Flash MovieClip CPU rasterization!)
cbuffer TexSpriteCB : register(b2) {
    float4 gTexRect;  // x=left, y=top, z=width, w=height (in logical pixels)
    float4 gTexMeta;  // x=flipX (1 or -1), y=alpha, z=rotRad, w=unused
};
Texture2D gSpriteTex : register(t3);

struct TexVSOut { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; };
TexVSOut TexSpriteVS(uint vid : SV_VertexID) {
    static const float2 kUvs[6] = {
        float2(0,0), float2(1,0), float2(0,1),
        float2(1,0), float2(1,1), float2(0,1)
    };
    float2 uv = kUvs[vid % 6];
    float2 p = gTexRect.xy + uv * gTexRect.zw;
    float2 ndc = float2((p.x / gViewport.x) * 2.0f - 1.0f, 1.0f - (p.y / gViewport.y) * 2.0f);
    TexVSOut o;
    o.pos = float4(ndc, 0.0f, 1.0f);
    o.uv  = float2(gTexMeta.x < 0.0f ? (1.0f - uv.x) : uv.x, uv.y);
    return o;
}
float4 TexSpritePS(TexVSOut i) : SV_TARGET {
    float4 c = gSpriteTex.Sample(gSamp, i.uv);
    if (c.a < 0.02f) discard;
    return float4(c.rgb, c.a * gTexMeta.y);
}
)";

struct alignas(16) TexSpriteCBData { XMFLOAT4 rect; XMFLOAT4 meta; };
struct TexSpriteCmd { uint32_t texId; float x, y, w, h, flipX, alpha; };
struct CachedGpuTex {
    ComPtr<ID3D11Texture2D> tex;
    ComPtr<ID3D11ShaderResourceView> srv;
    uint32_t w = 0, h = 0;
    uint64_t lastUsed = 0;
};
struct PendingTexUpload { uint32_t id, w, h; std::vector<uint32_t> pixels; };

struct alignas(16) SceneCBData {
    XMFLOAT4 viewport;
    XMFLOAT4 lightMeta;
    XMFLOAT4 lightPosRad[8];
    XMFLOAT4 lightColor[8];
    XMFLOAT4 shadows[4];
};
struct alignas(16) BloomCBData { XMFLOAT4 params; };
struct PointLight { float x, y, radius, intensity, r, g, b; };
struct FloorShadow { float x, y, radiusX, strength; };
struct GpuSpriteCPU { float x, y, rad, rot, r, g, b, a, glow, shape; };
static const uint32_t MAX_GPU_SPRITES = 4096;

// ============================================================================
// Global State
// ============================================================================
static std::mutex gFrameMutex, gSwapMutex, gStatsMutex, gCapMutex;
static std::string gLastError;

static HWND gParentHwnd = nullptr, gOverlayHwnd = nullptr;
static int gLogicalW = 960, gLogicalH = 540;
static int gPhysW = 960, gPhysH = 540;
static int gBloomW = 240, gBloomH = 135;
static bool gIsWarp = false;

static ComPtr<ID3D11Device>             gDevice;
static ComPtr<ID3D11DeviceContext>      gContext;
static ComPtr<IDXGISwapChain2>          gSwapChain;
static UINT                             gSwapFlags = 0;
static HANDLE                           gFrameLatencyWaitable = nullptr;
static ComPtr<ID3D11RenderTargetView>   gBackBufferRTV, gSceneRTV, gBloomRTVA, gBloomRTVB;
static ComPtr<ID3D11Texture2D>          gSceneTex, gBloomTexA, gBloomTexB;
static ComPtr<ID3D11ShaderResourceView> gSceneSRV, gBloomSRVA, gBloomSRVB;

static ComPtr<ID3D11Texture2D>          gFrameTex;
static ComPtr<ID3D11ShaderResourceView> gFrameSRV;
static uint32_t                         gFrameTexW = 0, gFrameTexH = 0;
static std::vector<uint32_t>            gPendingPixels;
static uint32_t                         gPendingW = 0, gPendingH = 0;
static bool                             gPixelsDirty = false;
static bool                             gHasFrame = false;

static ComPtr<ID3D11VertexShader>       gFullVS, gSpriteVS, gTexSpriteVS;
static ComPtr<ID3D11PixelShader>        gFramePS, gBloomExtractPS, gBloomBlurPS, gBloomCompositePS, gSpritePS, gTexSpritePS;
static ComPtr<ID3D11Buffer>             gSceneCB, gBloomCB, gSpriteSB, gTexSpriteCB;
static ComPtr<ID3D11ShaderResourceView> gSpriteSRV;
static ComPtr<ID3D11SamplerState>       gSampler;
static ComPtr<ID3D11RasterizerState>    gRsNoCull;
static ComPtr<ID3D11BlendState>         gBlendOpaque, gBlendAlpha;

static std::vector<GpuSpriteCPU>        gPendingSprites;
static std::vector<TexSpriteCmd>        gPendingTexSprites;
static std::vector<PendingTexUpload>    gPendingTexUploads;
static std::map<uint32_t, CachedGpuTex> gTexCache;
static uint64_t                         gTexUseTick = 0;
static std::vector<PointLight>          gPrevLights, gCurrLights;
static std::vector<FloorShadow>         gPrevShadows, gCurrShadows;
static bool                             gMatchLightingOn = false;
static float                            gBloomStrength = 0.34f;
static std::chrono::steady_clock::time_point gLastTickTime;

static std::atomic<bool> gRunning{ false };
static std::atomic<bool> gOverlayVisible{ true };
static std::atomic<bool> gResizeNeeded{ false };
static std::atomic<int>  gTargetW{ 1280 }, gTargetH{ 720 };
static std::atomic<bool> gIsFullscreen{ false };
static std::atomic<bool> gToggleFsPending{ false };
static std::atomic<bool> gWantFsState{ false };
static std::atomic<int>  gInitState{ 0 }; // 0=pending, 1=ok, -1=fail
static RECT              gSavedWinRect = { 120, 80, 1416, 839 };
static RECT              gSavedAirRect = { 100, 100, 1082, 696 };
static LONG_PTR          gSavedAirStyle = 0;
static LONG_PTR          gSavedAirExStyle = 0;
static bool              gSavedAirStylesValid = false;
static std::thread       gRenderThread;

static double   gLastFps = 0, gAvgFrameMs = 0, gP95FrameMs = 0, gMaxFrameMs = 0;
static uint64_t gTotalPresents = 0, gTotalUploads = 0;
static uint32_t gResizeCount = 0;
static std::string gPendingCapturePath;
static bool gCaptureDone = false;

// Windows Graphics Capture (WGC) state — captures AIR's HWND directly on GPU (0ms Flash BitmapData.draw!)
static std::atomic<bool> gWgcActive{ false };
static winrt::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice gWgcDevice{ nullptr };
static winrt::Windows::Graphics::Capture::GraphicsCaptureItem         gWgcItem{ nullptr };
static winrt::Windows::Graphics::Capture::Direct3D11CaptureFramePool  gWgcPool{ nullptr };
static winrt::Windows::Graphics::Capture::GraphicsCaptureSession      gWgcSession{ nullptr };
static winrt::Windows::Graphics::SizeInt32                            gWgcLastSize{ 0, 0 };

static void setAirTaskbarVisible(bool vis) {
    if (!gParentHwnd || !IsWindow(gParentHwnd)) return;
    ComPtr<ITaskbarList> tbl;
    if (SUCCEEDED(CoCreateInstance(CLSID_TaskbarList, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&tbl))) && tbl) {
        if (SUCCEEDED(tbl->HrInit())) {
            if (vis) tbl->AddTab(gParentHwnd);
            else     tbl->DeleteTab(gParentHwnd);
        }
    }
}

static void syncAirBehindDisplay() {
    if (!gParentHwnd || !IsWindow(gParentHwnd) || !gOverlayHwnd || !IsWindow(gOverlayHwnd)) return;
    if (!gOverlayVisible.load()) return;
    if (IsIconic(gOverlayHwnd)) return;
    POINT pt = { 0, 0 };
    ClientToScreen(gOverlayHwnd, &pt);
    RECT cr{}; GetClientRect(gOverlayHwnd, &cr);
    // Cap hidden AIR window at 1280x720 (exact 2x of SSF2's 640x360 and 1/2x of 1440p!) so AIR's single-threaded
    // CPU rasterizer never drops frames in fullscreen while GPU samplePixelSharp upscales crisply!
    int cw = std::clamp(static_cast<int>(cr.right - cr.left), 320, 1280);
    int ch = std::clamp(static_cast<int>(cr.bottom - cr.top), 180, 720);
    // Keep AIR flush behind gOverlayHwnd and never larger than gOverlayHwnd so it NEVER peeks out!
    SetWindowPos(gParentHwnd, gOverlayHwnd, pt.x, pt.y, cw, ch,
        SWP_NOACTIVATE | SWP_SHOWWINDOW | SWP_ASYNCWINDOWPOS);
}

static void parkAirWindow(bool parkBehind) {
    if (!gParentHwnd || !IsWindow(gParentHwnd)) return;
    if (parkBehind) {
        if (!gSavedAirStylesValid) {
            GetWindowRect(gParentHwnd, &gSavedAirRect);
            gSavedAirStyle   = GetWindowLongPtrW(gParentHwnd, GWL_STYLE);
            gSavedAirExStyle = GetWindowLongPtrW(gParentHwnd, GWL_EXSTYLE);
            gSavedAirStylesValid = true;
        }
        SetWindowLongPtrW(gParentHwnd, GWL_STYLE, WS_POPUP | WS_VISIBLE);
        POINT pt = { 0, 0 };
        int cw = 1280, ch = 720;
        if (gOverlayHwnd && IsWindow(gOverlayHwnd)) {
            ClientToScreen(gOverlayHwnd, &pt);
            RECT cr{}; GetClientRect(gOverlayHwnd, &cr);
            cw = std::clamp(static_cast<int>(cr.right - cr.left), 320, 1280);
            ch = std::clamp(static_cast<int>(cr.bottom - cr.top), 180, 720);
        }
        SetWindowPos(gParentHwnd, gOverlayHwnd ? gOverlayHwnd : HWND_BOTTOM, pt.x, pt.y, cw, ch,
            SWP_NOACTIVATE | SWP_FRAMECHANGED | SWP_SHOWWINDOW | SWP_ASYNCWINDOWPOS);
        setAirTaskbarVisible(false);
    } else {
        if (!gSavedAirStylesValid) return; // Already in native windowed mode — never touch AIR's rect!
        SetWindowLongPtrW(gParentHwnd, GWL_STYLE, gSavedAirStyle | WS_VISIBLE);
        SetWindowLongPtrW(gParentHwnd, GWL_EXSTYLE, gSavedAirExStyle);
        gSavedAirStylesValid = false;
        setAirTaskbarVisible(true);
        int ax = gSavedAirRect.left;
        int ay = gSavedAirRect.top;
        int aw = std::max(656, static_cast<int>(gSavedAirRect.right - gSavedAirRect.left));
        int ah = std::max(399, static_cast<int>(gSavedAirRect.bottom - gSavedAirRect.top));
        SetWindowPos(gParentHwnd, HWND_TOP, ax, ay, aw, ah, SWP_FRAMECHANGED | SWP_SHOWWINDOW | SWP_ASYNCWINDOWPOS);
        SetForegroundWindow(gParentHwnd);
    }
}

static void shutdownWgcCapture() {
    gWgcActive.store(false);
    try { if (gWgcSession) gWgcSession.Close(); } catch (...) {}
    try { if (gWgcPool)    gWgcPool.Close();    } catch (...) {}
    gWgcSession = nullptr;
    gWgcPool    = nullptr;
    gWgcItem    = nullptr;
    gWgcDevice  = nullptr;
    gWgcLastSize = { 0, 0 };
}

static bool initWgcCapture() {
    if (!gDevice || !gParentHwnd || !IsWindow(gParentHwnd)) return false;
    try {
        try { winrt::init_apartment(winrt::apartment_type::multi_threaded); } catch (...) {}
        ComPtr<IDXGIDevice> dxgiDev;
        if (FAILED(gDevice.As(&dxgiDev))) return false;
        winrt::com_ptr<::IInspectable> insp;
        if (FAILED(CreateDirect3D11DeviceFromDXGIDevice(dxgiDev.Get(), insp.put()))) return false;
        gWgcDevice = insp.as<winrt::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice>();

        auto interop = winrt::get_activation_factory<winrt::Windows::Graphics::Capture::GraphicsCaptureItem, IGraphicsCaptureItemInterop>();
        HRESULT hrWgc = interop->CreateForWindow(
            gParentHwnd,
            winrt::guid_of<winrt::Windows::Graphics::Capture::GraphicsCaptureItem>(),
            winrt::put_abi(gWgcItem));
        if (FAILED(hrWgc)) {
            char buf[96]; std::snprintf(buf, sizeof(buf), "[wgc] CreateForWindow failed hr=0x%08X", static_cast<unsigned>(hrWgc));
            logAne(buf);
            return false;
        }
        auto sz = gWgcItem.Size();
        if (sz.Width <= 0 || sz.Height <= 0) sz = { 1280, 720 };
        gWgcLastSize = sz;
        gWgcPool = winrt::Windows::Graphics::Capture::Direct3D11CaptureFramePool::CreateFreeThreaded(
            gWgcDevice,
            winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized,
            2, sz);
        gWgcSession = gWgcPool.CreateCaptureSession(gWgcItem);
        try { gWgcSession.IsCursorCaptureEnabled(false); } catch (...) {}
        try { gWgcSession.IsBorderRequired(false); } catch (...) {}
        gWgcSession.StartCapture();
        gWgcActive.store(true);
        logAne("[wgc] OK GPU capture started (" + std::to_string(sz.Width) + "x" + std::to_string(sz.Height) + ")");
        return true;
    } catch (...) {
        logAne("[wgc] exception during init — falling back to BitmapData.draw");
        shutdownWgcCapture();
        return false;
    }
}

static bool pollWgcFrame() {
    if (!gWgcActive.load() || !gWgcPool || !gDevice || !gContext) return false;
    try {
        winrt::Windows::Graphics::Capture::Direct3D11CaptureFrame latest{ nullptr };
        while (auto f = gWgcPool.TryGetNextFrame()) {
            latest = std::move(f);
        }
        if (!latest) return false;

        auto contentSz = latest.ContentSize();
        if (contentSz.Width > 0 && contentSz.Height > 0 &&
            (contentSz.Width != gWgcLastSize.Width || contentSz.Height != gWgcLastSize.Height)) {
            gWgcLastSize = contentSz;
            gWgcPool.Recreate(
                gWgcDevice,
                winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized,
                2, contentSz);
        }

        auto surface = latest.Surface();
        auto access = surface.as<::Windows::Graphics::DirectX::Direct3D11::IDirect3DDxgiInterfaceAccess>();
        ComPtr<ID3D11Texture2D> srcTex;
        if (SUCCEEDED(access->GetInterface(IID_PPV_ARGS(&srcTex))) && srcTex) {
            D3D11_TEXTURE2D_DESC sd = {};
            srcTex->GetDesc(&sd);
            if (sd.Width >= 64 && sd.Height >= 64) {
                if (sd.Width != gFrameTexW || sd.Height != gFrameTexH || !gFrameTex) {
                    gFrameTex.Reset(); gFrameSRV.Reset();
                    D3D11_TEXTURE2D_DESC td = { sd.Width, sd.Height, 1, 1, sd.Format, {1,0},
                        D3D11_USAGE_DEFAULT, D3D11_BIND_SHADER_RESOURCE, 0, 0 };
                    if (SUCCEEDED(gDevice->CreateTexture2D(&td, nullptr, &gFrameTex))) {
                        gDevice->CreateShaderResourceView(gFrameTex.Get(), nullptr, &gFrameSRV);
                        gFrameTexW = sd.Width; gFrameTexH = sd.Height;
                        gLogicalW = static_cast<int>(sd.Width);
                        gLogicalH = static_cast<int>(sd.Height);
                    }
                }
                if (gFrameTex) {
                    gContext->CopyResource(gFrameTex.Get(), srcTex.Get());
                    gHasFrame = true;
                    { std::lock_guard<std::mutex> slk(gStatsMutex); gTotalUploads++; }
                    return true;
                }
            }
        }
    } catch (...) {}
    return false;
}

static void applyNativeFullscreen(HWND hwnd, bool fs) {
    if (!hwnd || !IsWindow(hwnd)) return;
    if (fs == gIsFullscreen.load()) return;
    if (fs) {
        // Save current windowed rect so exiting fullscreen returns cleanly to the exact same window!
        if (IsWindowVisible(hwnd) && !IsIconic(hwnd)) {
            RECT cur{};
            if (GetWindowRect(hwnd, &cur) && (cur.right - cur.left) >= 320 && (cur.bottom - cur.top) >= 180) {
                gSavedWinRect = cur;
            }
        }
        HMONITOR mon = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
        MONITORINFO mi = { sizeof(mi) };
        GetMonitorInfoW(mon, &mi);
        int mw = std::max(128, static_cast<int>(mi.rcMonitor.right - mi.rcMonitor.left));
        int mh = std::max(128, static_cast<int>(mi.rcMonitor.bottom - mi.rcMonitor.top));
        SetWindowLongPtrW(hwnd, GWL_STYLE, WS_POPUP | WS_VISIBLE);
        SetWindowPos(hwnd, HWND_TOP,
            mi.rcMonitor.left, mi.rcMonitor.top, mw, mh,
            SWP_FRAMECHANGED | SWP_SHOWWINDOW);
        gTargetW.store(mw); gTargetH.store(mh); gResizeNeeded.store(true);
        gIsFullscreen.store(true);
        gOverlayVisible.store(true);
        parkAirWindow(true);
        syncAirBehindDisplay();
        SetForegroundWindow(hwnd);
    } else {
        // Stay ALWAYS ON in DXGI — seamlessly switch our single DXGI window back to WS_OVERLAPPEDWINDOW!
        gIsFullscreen.store(false);
        gOverlayVisible.store(true);
        int wx = gSavedWinRect.left;
        int wy = gSavedWinRect.top;
        int ww = static_cast<int>(gSavedWinRect.right - gSavedWinRect.left);
        int wh = static_cast<int>(gSavedWinRect.bottom - gSavedWinRect.top);
        if (ww < 400 || wh < 260) {
            RECT wr = { 0, 0, 1280, 720 };
            AdjustWindowRectEx(&wr, WS_OVERLAPPEDWINDOW, FALSE, 0);
            ww = wr.right - wr.left; wh = wr.bottom - wr.top;
            int scrW = GetSystemMetrics(SM_CXSCREEN), scrH = GetSystemMetrics(SM_CYSCREEN);
            wx = std::max(0, (scrW - ww) / 2); wy = std::max(0, (scrH - wh) / 2);
        }
        SetWindowLongPtrW(hwnd, GWL_STYLE, WS_OVERLAPPEDWINDOW | WS_VISIBLE);
        SetWindowPos(hwnd, HWND_TOP, wx, wy, ww, wh, SWP_FRAMECHANGED | SWP_SHOWWINDOW);
        RECT cr{}; GetClientRect(hwnd, &cr);
        int cw = std::max(128, static_cast<int>(cr.right - cr.left));
        int ch = std::max(128, static_cast<int>(cr.bottom - cr.top));
        gTargetW.store(cw); gTargetH.store(ch); gResizeNeeded.store(true);
        parkAirWindow(true);
        syncAirBehindDisplay();
        SetForegroundWindow(hwnd);
    }
}

static LRESULT CALLBACK DisplayWndProc(HWND hwnd, UINT msg, WPARAM wParam, LPARAM lParam) {
    switch (msg) {
        case WM_ACTIVATE: {
            if (LOWORD(wParam) != WA_INACTIVE) {
                syncAirBehindDisplay();
            }
            return 0;
        }
        case WM_MOVE: {
            syncAirBehindDisplay();
            return 0;
        }
        case WM_SIZE: {
            if (wParam == SIZE_MINIMIZED) {
                if (gParentHwnd && IsWindow(gParentHwnd)) ShowWindowAsync(gParentHwnd, SW_MINIMIZE);
            } else {
                if (gParentHwnd && IsWindow(gParentHwnd) && IsIconic(gParentHwnd)) ShowWindowAsync(gParentHwnd, SW_SHOWNOACTIVATE);
                int nw = std::max(128, static_cast<int>(LOWORD(lParam)));
                int nh = std::max(128, static_cast<int>(HIWORD(lParam)));
                if (nw != gTargetW.load() || nh != gTargetH.load()) {
                    gTargetW.store(nw); gTargetH.store(nh);
                    gResizeNeeded.store(true);
                }
                syncAirBehindDisplay();
            }
            return 0;
        }
        case WM_CLOSE: {
            gRunning.store(false);
            if (gParentHwnd && IsWindow(gParentHwnd)) PostMessageW(gParentHwnd, WM_CLOSE, 0, 0);
            DestroyWindow(hwnd);
            return 0;
        }
        case WM_ERASEBKGND:
            return 1; // D3D11 owns the entire client area (no white flicker on resize!)
        case WM_KEYDOWN:
        case WM_SYSKEYDOWN: {
            bool ctrlDown = (GetKeyState(VK_CONTROL) & 0x8000) != 0;
            bool exitOnEsc = (wParam == VK_ESCAPE && gIsFullscreen.load());
            // Intercept ESC (while fullscreen), F11, Alt+Enter, AND SSF2's Ctrl+F atomically!
            if (exitOnEsc || wParam == VK_F11 || (msg == WM_SYSKEYDOWN && wParam == VK_RETURN) || (ctrlDown && wParam == 'F')) {
                bool wantFs = exitOnEsc ? false : !gIsFullscreen.load();
                applyNativeFullscreen(hwnd, wantFs);
                return 0;
            }
            if (gParentHwnd && IsWindow(gParentHwnd)) PostMessageW(gParentHwnd, msg, wParam, lParam);
            return 0;
        }
        case WM_KEYUP:
        case WM_SYSKEYUP:
        case WM_CHAR: {
            if (gParentHwnd && IsWindow(gParentHwnd)) PostMessageW(gParentHwnd, msg, wParam, lParam);
            return 0;
        }
        case WM_MOUSEMOVE:
        case WM_LBUTTONDOWN:
        case WM_LBUTTONUP:
        case WM_RBUTTONDOWN:
        case WM_RBUTTONUP:
        case WM_LBUTTONDBLCLK: {
            if (gParentHwnd && IsWindow(gParentHwnd)) {
                int mx = static_cast<short>(LOWORD(lParam));
                int my = static_cast<short>(HIWORD(lParam));
                int pw = std::max(1, gPhysW), ph = std::max(1, gPhysH);
                float targetA = static_cast<float>(gLogicalW) / static_cast<float>(gLogicalH);
                float winA = static_cast<float>(pw) / static_cast<float>(ph);
                float vx = 0.0f, vy = 0.0f, vw = static_cast<float>(pw), vh = static_cast<float>(ph);
                if (winA > targetA) { vw = ph * targetA; vx = (pw - vw) * 0.5f; }
                else                { vh = pw / targetA; vy = (ph - vh) * 0.5f; }
                float u = std::clamp((mx - vx) / std::max(1.0f, vw), 0.0f, 1.0f);
                float v = std::clamp((my - vy) / std::max(1.0f, vh), 0.0f, 1.0f);
                RECT acr{}; GetClientRect(gParentHwnd, &acr);
                int ax = static_cast<int>(u * std::max(1L, acr.right - acr.left));
                int ay = static_cast<int>(v * std::max(1L, acr.bottom - acr.top));
                PostMessageW(gParentHwnd, msg, wParam, MAKELPARAM(ax, ay));
            }
            return 0;
        }
        case WM_MOUSEWHEEL: {
            if (gParentHwnd && IsWindow(gParentHwnd)) PostMessageW(gParentHwnd, msg, wParam, lParam);
            return 0;
        }
        case WM_SETCURSOR:
            if (LOWORD(lParam) == HTCLIENT) { SetCursor(LoadCursorA(nullptr, IDC_ARROW)); return TRUE; }
            break;
    }
    return DefWindowProcW(hwnd, msg, wParam, lParam);
}

static HWND findAirMainWindow() {
    HWND h = GetActiveWindow();
    if (h && IsWindow(h)) return h;
    struct Ctx { DWORD pid; HWND best; } ctx{ GetCurrentProcessId(), nullptr };
    EnumWindows([](HWND hwnd, LPARAM lp) -> BOOL {
        auto* c = reinterpret_cast<Ctx*>(lp);
        DWORD pid = 0; GetWindowThreadProcessId(hwnd, &pid);
        if (pid == c->pid && IsWindowVisible(hwnd) && GetParent(hwnd) == nullptr) {
            RECT r{}; GetClientRect(hwnd, &r);
            if (r.right - r.left >= 200 && r.bottom - r.top >= 150) { c->best = hwnd; return FALSE; }
        }
        return TRUE;
    }, reinterpret_cast<LPARAM>(&ctx));
    return ctx.best;
}

static void createRenderTargets(int w, int h) {
    gBackBufferRTV.Reset();
    gSceneRTV.Reset(); gSceneSRV.Reset(); gSceneTex.Reset();
    gBloomRTVA.Reset(); gBloomSRVA.Reset(); gBloomTexA.Reset();
    gBloomRTVB.Reset(); gBloomSRVB.Reset(); gBloomTexB.Reset();

    ComPtr<ID3D11Texture2D> bb;
    if (SUCCEEDED(gSwapChain->GetBuffer(0, IID_PPV_ARGS(&bb))))
        gDevice->CreateRenderTargetView(bb.Get(), nullptr, &gBackBufferRTV);

    auto makeRT = [&](int rw, int rh, ComPtr<ID3D11Texture2D>& tx, ComPtr<ID3D11RenderTargetView>& rv, ComPtr<ID3D11ShaderResourceView>& sv) {
        D3D11_TEXTURE2D_DESC td = { static_cast<UINT>(rw), static_cast<UINT>(rh), 1, 1, DXGI_FORMAT_R16G16B16A16_FLOAT, {1,0}, D3D11_USAGE_DEFAULT, D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE, 0, 0 };
        if (SUCCEEDED(gDevice->CreateTexture2D(&td, nullptr, &tx))) {
            gDevice->CreateRenderTargetView(tx.Get(), nullptr, &rv);
            gDevice->CreateShaderResourceView(tx.Get(), nullptr, &sv);
        }
    };
    makeRT(w, h, gSceneTex, gSceneRTV, gSceneSRV);
    gBloomW = std::max(64, w / 4); gBloomH = std::max(64, h / 4);
    makeRT(gBloomW, gBloomH, gBloomTexA, gBloomRTVA, gBloomSRVA);
    makeRT(gBloomW, gBloomH, gBloomTexB, gBloomRTVB, gBloomSRVB);
}

static bool saveTextureToPng(ID3D11Texture2D* backBuf, const std::string& utf8Path) {
    D3D11_TEXTURE2D_DESC desc = {}; backBuf->GetDesc(&desc);
    desc.Usage = D3D11_USAGE_STAGING; desc.BindFlags = 0; desc.CPUAccessFlags = D3D11_CPU_ACCESS_READ; desc.MiscFlags = 0;
    ComPtr<ID3D11Texture2D> stg; if (FAILED(gDevice->CreateTexture2D(&desc, nullptr, &stg))) return false;
    gContext->CopyResource(stg.Get(), backBuf);
    D3D11_MAPPED_SUBRESOURCE mp = {}; if (FAILED(gContext->Map(stg.Get(), 0, D3D11_MAP_READ, 0, &mp))) return false;
    CoInitializeEx(nullptr, COINIT_MULTITHREADED); bool ok = false;
    {
        ComPtr<IWICImagingFactory> fac; ComPtr<IWICStream> st; ComPtr<IWICBitmapEncoder> enc; ComPtr<IWICBitmapFrameEncode> fr;
        int wl = MultiByteToWideChar(CP_UTF8, 0, utf8Path.c_str(), -1, nullptr, 0);
        std::wstring wo(wl > 0 ? wl - 1 : 0, L'\0'); if (wl > 0) MultiByteToWideChar(CP_UTF8, 0, utf8Path.c_str(), -1, wo.data(), wl);
        if (SUCCEEDED(CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&fac)))
            && SUCCEEDED(fac->CreateStream(&st)) && SUCCEEDED(st->InitializeFromFilename(wo.c_str(), GENERIC_WRITE))
            && SUCCEEDED(fac->CreateEncoder(GUID_ContainerFormatPng, nullptr, &enc)) && SUCCEEDED(enc->Initialize(st.Get(), WICBitmapEncoderNoCache))
            && SUCCEEDED(enc->CreateNewFrame(&fr, nullptr)) && SUCCEEDED(fr->Initialize(nullptr)) && SUCCEEDED(fr->SetSize(desc.Width, desc.Height))) {
            WICPixelFormatGUID pf = GUID_WICPixelFormat32bppBGRA; fr->SetPixelFormat(&pf);
            fr->WritePixels(desc.Height, mp.RowPitch, mp.RowPitch * desc.Height, static_cast<BYTE*>(mp.pData));
            fr->Commit(); enc->Commit(); ok = true;
        }
    }
    gContext->Unmap(stg.Get(), 0); return ok;
}

static bool envFlagOn(const char* name) {
    char buf[16] = {};
    DWORD n = GetEnvironmentVariableA(name, buf, sizeof(buf));
    return n > 0 && (buf[0] == '1' || buf[0] == 't' || buf[0] == 'T' || buf[0] == 'y' || buf[0] == 'Y');
}

static bool probeLowPowerGpu() {
    static int sCached = -1;
    if (sCached >= 0) return sCached != 0;
    if (envFlagOn("SSF2_LOW_GPU") || envFlagOn("SSF2_POTATO_WARP")) {
        logAne("[gpu] lowPowerGpu=true (forced via env var)");
        sCached = 1;
        return true;
    }
    bool lowPower = false;
    ComPtr<IDXGIFactory1> fac;
    if (SUCCEEDED(CreateDXGIFactory1(IID_PPV_ARGS(&fac)))) {
        ComPtr<IDXGIAdapter1> ad;
        if (SUCCEEDED(fac->EnumAdapters1(0, &ad))) {
            DXGI_ADAPTER_DESC1 desc = {};
            if (SUCCEEDED(ad->GetDesc1(&desc))) {
                size_t vramMb = static_cast<size_t>(desc.DedicatedVideoMemory / (1024ULL * 1024ULL));
                char nameUtf8[256] = {};
                WideCharToMultiByte(CP_UTF8, 0, desc.Description, -1, nameUtf8, sizeof(nameUtf8), nullptr, nullptr);
                std::string nm(nameUtf8);
                bool isSw = (desc.Flags & DXGI_ADAPTER_FLAG_SOFTWARE) != 0;
                bool isIntelIntegrated = (nm.find("Intel") != std::string::npos) &&
                    (nm.find("UHD") != std::string::npos || nm.find("HD Graphics") != std::string::npos || nm.find("Iris") != std::string::npos);
                lowPower = isSw || (vramMb <= 512) || isIntelIntegrated;
                logAne("[gpu] adapter='" + nm + "' vramMB=" + std::to_string(vramMb) + " lowPowerGpu=" + (lowPower ? "true" : "false"));
            }
        }
    }
    sCached = lowPower ? 1 : 0;
    return lowPower;
}

static bool initD3D11AndSwapChain(HWND targetHwnd, int w, int h) {
    D3D_FEATURE_LEVEL levels[] = { D3D_FEATURE_LEVEL_11_0, D3D_FEATURE_LEVEL_10_1 }; D3D_FEATURE_LEVEL outLvl;
    bool forceWarp = envFlagOn("SSF2_POTATO_WARP");
    HRESULT hr = E_FAIL;
    gIsWarp = false;
    if (!forceWarp) {
        hr = D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT, levels, _countof(levels), D3D11_SDK_VERSION, &gDevice, &outLvl, &gContext);
    }
    if (FAILED(hr)) { hr = D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_WARP, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT, levels, _countof(levels), D3D11_SDK_VERSION, &gDevice, &outLvl, &gContext); gIsWarp = true; }
    if (FAILED(hr)) { gLastError = "D3D11CreateDevice failed"; return false; }

    ComPtr<IDXGIDevice> dxgiDev; ComPtr<IDXGIAdapter> ad; ComPtr<IDXGIFactory2> fac;
    if (FAILED(gDevice.As(&dxgiDev)) || FAILED(dxgiDev->GetAdapter(&ad)) || FAILED(ad->GetParent(IID_PPV_ARGS(&fac)))) return false;

    DXGI_SWAP_CHAIN_DESC1 scd = {};
    scd.Width = static_cast<UINT>(w); scd.Height = static_cast<UINT>(h); scd.Format = DXGI_FORMAT_B8G8R8A8_UNORM;
    scd.SampleDesc.Count = 1; scd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT; scd.BufferCount = 2;
    scd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD; scd.Scaling = DXGI_SCALING_STRETCH; scd.AlphaMode = DXGI_ALPHA_MODE_IGNORE;
    scd.Flags = DXGI_SWAP_CHAIN_FLAG_FRAME_LATENCY_WAITABLE_OBJECT;
    ComPtr<IDXGISwapChain1> sc1;
    hr = fac->CreateSwapChainForHwnd(gDevice.Get(), targetHwnd, &scd, nullptr, nullptr, &sc1);
    if (FAILED(hr)) { scd.Flags = 0; hr = fac->CreateSwapChainForHwnd(gDevice.Get(), targetHwnd, &scd, nullptr, nullptr, &sc1); }
    if (FAILED(hr)) { gLastError = "CreateSwapChainForHwnd failed"; return false; }
    gSwapFlags = scd.Flags;
    if (SUCCEEDED(sc1.As(&gSwapChain)) && (scd.Flags & DXGI_SWAP_CHAIN_FLAG_FRAME_LATENCY_WAITABLE_OBJECT)) {
        gSwapChain->SetMaximumFrameLatency(1); gFrameLatencyWaitable = gSwapChain->GetFrameLatencyWaitableObject();
    } else sc1.As(&gSwapChain);

    createRenderTargets(w, h);

    auto comp = [](const char* entry, const char* tgt, ComPtr<ID3DBlob>& b) -> bool {
        ComPtr<ID3DBlob> err;
        if (FAILED(D3DCompile(kShadersHlsl, std::strlen(kShadersHlsl), "DxgiSSF2", nullptr, nullptr, entry, tgt, D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &b, &err))) {
            gLastError = err ? std::string(static_cast<const char*>(err->GetBufferPointer()), err->GetBufferSize()) : entry; return false;
        }
        return true;
    };
    ComPtr<ID3DBlob> b1, b2, b3, b4, b5, b6, b7, b8, b9;
    if (!comp("FullVS","vs_4_0",b1) || !comp("FramePS","ps_4_0",b2) || !comp("BloomExtractPS","ps_4_0",b3) || !comp("BloomBlurPS","ps_4_0",b4) || !comp("BloomCompositePS","ps_4_0",b5) || !comp("SpriteVS","vs_4_0",b6) || !comp("SpritePS","ps_4_0",b7) || !comp("TexSpriteVS","vs_4_0",b8) || !comp("TexSpritePS","ps_4_0",b9)) return false;
    gDevice->CreateVertexShader(b1->GetBufferPointer(), b1->GetBufferSize(), nullptr, &gFullVS);
    gDevice->CreatePixelShader(b2->GetBufferPointer(), b2->GetBufferSize(), nullptr, &gFramePS);
    gDevice->CreatePixelShader(b3->GetBufferPointer(), b3->GetBufferSize(), nullptr, &gBloomExtractPS);
    gDevice->CreatePixelShader(b4->GetBufferPointer(), b4->GetBufferSize(), nullptr, &gBloomBlurPS);
    gDevice->CreatePixelShader(b5->GetBufferPointer(), b5->GetBufferSize(), nullptr, &gBloomCompositePS);
    gDevice->CreateVertexShader(b6->GetBufferPointer(), b6->GetBufferSize(), nullptr, &gSpriteVS);
    gDevice->CreatePixelShader(b7->GetBufferPointer(), b7->GetBufferSize(), nullptr, &gSpritePS);
    gDevice->CreateVertexShader(b8->GetBufferPointer(), b8->GetBufferSize(), nullptr, &gTexSpriteVS);
    gDevice->CreatePixelShader(b9->GetBufferPointer(), b9->GetBufferSize(), nullptr, &gTexSpritePS);

    D3D11_BUFFER_DESC cbd2 = {}; cbd2.Usage = D3D11_USAGE_DEFAULT; cbd2.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
    cbd2.ByteWidth = sizeof(TexSpriteCBData); gDevice->CreateBuffer(&cbd2, nullptr, &gTexSpriteCB);

    D3D11_BUFFER_DESC sbd = {};
    sbd.ByteWidth = sizeof(GpuSpriteCPU) * MAX_GPU_SPRITES;
    sbd.Usage = D3D11_USAGE_DYNAMIC;
    sbd.BindFlags = D3D11_BIND_SHADER_RESOURCE;
    sbd.CPUAccessFlags = D3D11_CPU_ACCESS_WRITE;
    sbd.MiscFlags = D3D11_RESOURCE_MISC_BUFFER_STRUCTURED;
    sbd.StructureByteStride = sizeof(GpuSpriteCPU);
    if (SUCCEEDED(gDevice->CreateBuffer(&sbd, nullptr, &gSpriteSB))) {
        D3D11_SHADER_RESOURCE_VIEW_DESC srvd = {};
        srvd.Format = DXGI_FORMAT_UNKNOWN;
        srvd.ViewDimension = D3D11_SRV_DIMENSION_BUFFER;
        srvd.Buffer.FirstElement = 0;
        srvd.Buffer.NumElements = MAX_GPU_SPRITES;
        gDevice->CreateShaderResourceView(gSpriteSB.Get(), &srvd, &gSpriteSRV);
    }

    D3D11_BUFFER_DESC cbd = {}; cbd.Usage = D3D11_USAGE_DEFAULT; cbd.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
    cbd.ByteWidth = sizeof(SceneCBData); gDevice->CreateBuffer(&cbd, nullptr, &gSceneCB);
    cbd.ByteWidth = sizeof(BloomCBData); gDevice->CreateBuffer(&cbd, nullptr, &gBloomCB);

    D3D11_SAMPLER_DESC sd = {}; sd.Filter = D3D11_FILTER_MIN_MAG_MIP_LINEAR;
    sd.AddressU = sd.AddressV = sd.AddressW = D3D11_TEXTURE_ADDRESS_CLAMP;
    gDevice->CreateSamplerState(&sd, &gSampler);

    D3D11_RASTERIZER_DESC rd = {}; rd.FillMode = D3D11_FILL_SOLID; rd.CullMode = D3D11_CULL_NONE;
    gDevice->CreateRasterizerState(&rd, &gRsNoCull);

    D3D11_BLEND_DESC bd = {}; bd.RenderTarget[0].RenderTargetWriteMask = D3D11_COLOR_WRITE_ENABLE_ALL;
    gDevice->CreateBlendState(&bd, &gBlendOpaque);

    D3D11_BLEND_DESC abd = {};
    abd.RenderTarget[0].BlendEnable = TRUE;
    abd.RenderTarget[0].SrcBlend = D3D11_BLEND_SRC_ALPHA;
    abd.RenderTarget[0].DestBlend = D3D11_BLEND_INV_SRC_ALPHA;
    abd.RenderTarget[0].BlendOp = D3D11_BLEND_OP_ADD;
    abd.RenderTarget[0].SrcBlendAlpha = D3D11_BLEND_ONE;
    abd.RenderTarget[0].DestBlendAlpha = D3D11_BLEND_INV_SRC_ALPHA;
    abd.RenderTarget[0].BlendOpAlpha = D3D11_BLEND_OP_ADD;
    abd.RenderTarget[0].RenderTargetWriteMask = D3D11_COLOR_WRITE_ENABLE_ALL;
    gDevice->CreateBlendState(&abd, &gBlendAlpha);
    return true;
}

static void renderLoopThread() {
    // Extract the real SSF2.exe Smash Ball logo (both 32x32 taskbar and 16x16 title bar icons!)
    HICON hIconBig = nullptr, hIconSmall = nullptr;
    wchar_t exePath[MAX_PATH] = {};
    if (GetModuleFileNameW(nullptr, exePath, MAX_PATH) > 0) {
        ExtractIconExW(exePath, 0, &hIconBig, &hIconSmall, 1);
    }
    if (!hIconBig && gParentHwnd) hIconBig = reinterpret_cast<HICON>(GetClassLongPtrW(gParentHwnd, GCLP_HICON));
    if (!hIconSmall && gParentHwnd) hIconSmall = reinterpret_cast<HICON>(GetClassLongPtrW(gParentHwnd, GCLP_HICONSM));
    if (!hIconSmall) hIconSmall = hIconBig;

    // Create dedicated native Win32 + DXGI top-level window right on this thread (owns its own message pump!)
    static bool reg = false;
    if (!reg) {
        WNDCLASSEXW wc = { sizeof(wc) };
        wc.lpfnWndProc = DisplayWndProc;
        wc.hInstance = GetModuleHandleW(nullptr);
        wc.hCursor = LoadCursorA(nullptr, IDC_ARROW);
        wc.hIcon = hIconBig;
        wc.hIconSm = hIconSmall;
        wc.lpszClassName = L"SSF2DxgiNativeWindow";
        RegisterClassExW(&wc);
        reg = true;
    }

    // Match the exact default SSF2 AIR window size & position instead of forcing a bigger 1280x720 window!
    int initW = 640, initH = 360;
    int winX = 120, winY = 80, winW = 656, winH = 399;
    if (gParentHwnd && IsWindow(gParentHwnd)) {
        RECT airCr{}, airWr{};
        if (GetClientRect(gParentHwnd, &airCr) && (airCr.right - airCr.left) >= 320 && (airCr.bottom - airCr.top) >= 180) {
            initW = static_cast<int>(airCr.right - airCr.left);
            initH = static_cast<int>(airCr.bottom - airCr.top);
        }
        RECT adj = { 0, 0, initW, initH };
        AdjustWindowRectEx(&adj, WS_OVERLAPPEDWINDOW, FALSE, 0);
        winW = adj.right - adj.left;
        winH = adj.bottom - adj.top;
        if (GetWindowRect(gParentHwnd, &airWr) && (airWr.right - airWr.left) >= 320) {
            winX = airWr.left;
            winY = airWr.top;
        } else {
            int scrW = GetSystemMetrics(SM_CXSCREEN), scrH = GetSystemMetrics(SM_CYSCREEN);
            winX = std::max(0, (scrW - winW) / 2);
            winY = std::max(0, (scrH - winH) / 2);
        }
    } else {
        RECT wr = { 0, 0, initW, initH };
        AdjustWindowRectEx(&wr, WS_OVERLAPPEDWINDOW, FALSE, 0);
        winW = wr.right - wr.left; winH = wr.bottom - wr.top;
        int scrW = GetSystemMetrics(SM_CXSCREEN), scrH = GetSystemMetrics(SM_CYSCREEN);
        winX = std::max(0, (scrW - winW) / 2); winY = std::max(0, (scrH - winH) / 2);
    }

    // Create ONE unified visible DXGI window from boot (Windowed WS_OVERLAPPEDWINDOW) and silently park AIR behind it!
    gOverlayHwnd = CreateWindowExW(
        0, L"SSF2DxgiNativeWindow", L"Super Smash Flash 2 Beta",
        WS_OVERLAPPEDWINDOW | WS_VISIBLE,
        winX, winY, winW, winH, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
    if (!gOverlayHwnd) {
        gLastError = "CreateWindowExW failed";
        logAne("[attach] FAIL: " + gLastError);
        gInitState.store(-1);
        return;
    }
    if (hIconBig)   SendMessageW(gOverlayHwnd, WM_SETICON, ICON_BIG,   reinterpret_cast<LPARAM>(hIconBig));
    if (hIconSmall) SendMessageW(gOverlayHwnd, WM_SETICON, ICON_SMALL, reinterpret_cast<LPARAM>(hIconSmall));
    GetWindowRect(gOverlayHwnd, &gSavedWinRect);
    RECT cr{}; GetClientRect(gOverlayHwnd, &cr);
    gPhysW = std::max(128, static_cast<int>(cr.right - cr.left));
    gPhysH = std::max(128, static_cast<int>(cr.bottom - cr.top));
    gTargetW.store(gPhysW); gTargetH.store(gPhysH);

    if (!initD3D11AndSwapChain(gOverlayHwnd, gPhysW, gPhysH)) {
        logAne("[attach] FAIL: " + gLastError);
        DestroyWindow(gOverlayHwnd); gOverlayHwnd = nullptr;
        gInitState.store(-1);
        return;
    }

    // CRITICAL: Start WGC GPU capture BEFORE parkAirWindow(true) modifies AIR's style/taskbar tab!
    initWgcCapture();
    gOverlayVisible.store(true);
    parkAirWindow(true);
    syncAirBehindDisplay();
    SetForegroundWindow(gOverlayHwnd);
    logAne("[attach] OK Always-On Unified DXGI Window " + std::to_string(gPhysW) + "x" + std::to_string(gPhysH) + (gIsWarp ? " (WARP)" : " (HW)") + (gWgcActive.load() ? " [WGC-GPU]" : " [BMD-CPU]"));
    gInitState.store(1);

    auto startClock = std::chrono::steady_clock::now();
    auto prevPresent = startClock;
    std::vector<double> recentMs; recentMs.reserve(120);
    uint64_t loopTick = 0;

    while (gRunning.load()) {
        // Pump Win32 messages for our native DXGI window (title bar, drag, resize, F11, mouse/keyboard forwarding!)
        MSG msg;
        while (PeekMessageW(&msg, nullptr, 0, 0, PM_REMOVE)) {
            if (msg.message == WM_QUIT) { gRunning.store(false); break; }
            TranslateMessage(&msg);
            DispatchMessageW(&msg);
        }
        if (!gRunning.load()) break;

        if (gToggleFsPending.exchange(false)) {
            applyNativeFullscreen(gOverlayHwnd, gWantFsState.load());
        }

        if (!gOverlayVisible.load()) { Sleep(50); prevPresent = std::chrono::steady_clock::now(); continue; }

        // Handle pending ResizeBuffers safely on the render thread!
        bool didResize = false;
        if (gResizeNeeded.exchange(false)) {
            int nw = gTargetW.load(), nh = gTargetH.load();
            if (nw >= 128 && nh >= 128 && (nw != gPhysW || nh != gPhysH)) {
                std::lock_guard<std::mutex> swLk(gSwapMutex);
                gBackBufferRTV.Reset();
                gSceneRTV.Reset(); gSceneSRV.Reset(); gSceneTex.Reset();
                gBloomRTVA.Reset(); gBloomSRVA.Reset(); gBloomTexA.Reset();
                gBloomRTVB.Reset(); gBloomSRVB.Reset(); gBloomTexB.Reset();
                if (SUCCEEDED(gSwapChain->ResizeBuffers(0, static_cast<UINT>(nw), static_cast<UINT>(nh), DXGI_FORMAT_UNKNOWN, gSwapFlags))) {
                    gPhysW = nw; gPhysH = nh;
                    createRenderTargets(nw, nh);
                    gResizeCount++;
                    didResize = true;
                    logAne("[resize] OK " + std::to_string(nw) + "x" + std::to_string(nh) + " count=" + std::to_string(gResizeCount));
                }
            }
        }

        // Poll Windows Graphics Capture GPU-to-GPU frame (0ms Flash BitmapData.draw!)
        bool gotNewWgc = false;
        if (gWgcActive.load()) {
            gotNewWgc = pollWgcFrame();
        }

        // Upload latest Flash frame pixels if dirty (fallback when WGC is not active)
        std::vector<PointLight> prevL, currL;
        std::vector<FloorShadow> prevS, currS;
        bool matchLit = false;
        float bloomStr = 0.48f;
        bool hadDirtyPixels = false;
        bool hasPendingFx = false;
        std::chrono::steady_clock::time_point tickTime;
        {
            std::lock_guard<std::mutex> flk(gFrameMutex);
            hasPendingFx = !gPendingSprites.empty() || !gPendingTexSprites.empty();
            if (gPixelsDirty && gPendingW > 0 && gPendingH > 0 && gPendingPixels.size() >= static_cast<size_t>(gPendingW) * gPendingH) {
                hadDirtyPixels = true;
                if (gPendingW != gFrameTexW || gPendingH != gFrameTexH || !gFrameTex) {
                    gFrameTex.Reset(); gFrameSRV.Reset();
                    D3D11_TEXTURE2D_DESC td = { gPendingW, gPendingH, 1, 1, DXGI_FORMAT_B8G8R8A8_UNORM, {1,0}, D3D11_USAGE_DEFAULT, D3D11_BIND_SHADER_RESOURCE, 0, 0 };
                    if (SUCCEEDED(gDevice->CreateTexture2D(&td, nullptr, &gFrameTex))) {
                        gDevice->CreateShaderResourceView(gFrameTex.Get(), nullptr, &gFrameSRV);
                        gFrameTexW = gPendingW; gFrameTexH = gPendingH;
                    }
                }
                if (gFrameTex) {
                    gContext->UpdateSubresource(gFrameTex.Get(), 0, nullptr, gPendingPixels.data(), gPendingW * 4, 0);
                    gHasFrame = true;
                }
                gPixelsDirty = false;
            }
            prevL = gPrevLights; currL = gCurrLights;
            prevS = gPrevShadows; currS = gCurrShadows;
            matchLit = gMatchLightingOn;
            bloomStr = gBloomStrength;
            tickTime = gLastTickTime;
        }

        bool hasCapReq = false;
        { std::lock_guard<std::mutex> clk(gCapMutex); hasCapReq = !gPendingCapturePath.empty(); }
        if (!gHasFrame || !gFrameSRV) { Sleep(8); continue; }
        // Event-driven: only run D3D11 passes + Present when a new frame arrived, resized, screenshot requested, or FX active!
        if (!gotNewWgc && !hadDirtyPixels && !didResize && !hasCapReq && !hasPendingFx) {
            Sleep(4);
            continue;
        }
        if (gFrameLatencyWaitable) WaitForSingleObjectEx(gFrameLatencyWaitable, 33, TRUE);

        auto now = std::chrono::steady_clock::now();
        float timeSec = std::chrono::duration<float>(now - startClock).count();
        float interpT = static_cast<float>(std::clamp(std::chrono::duration<double, std::milli>(now - tickTime).count() / 33.3333, 0.0, 1.0));

        std::lock_guard<std::mutex> swLk(gSwapMutex);
        if (!gBackBufferRTV) continue;

        // Exact StageScaleMode.SHOW_ALL 16:9 letterbox/pillarbox viewport!
        float scale = std::min(static_cast<float>(gPhysW) / static_cast<float>(gLogicalW),
                               static_cast<float>(gPhysH) / static_cast<float>(gLogicalH));
        float vpW = std::max(1.0f, gLogicalW * scale);
        float vpH = std::max(1.0f, gLogicalH * scale);
        float vpX = (gPhysW - vpW) * 0.5f;
        float vpY = (gPhysH - vpH) * 0.5f;
        D3D11_VIEWPORT fullVp = { 0, 0, static_cast<float>(gPhysW), static_cast<float>(gPhysH), 0, 1 };
        D3D11_VIEWPORT gameVp = { vpX, vpY, vpW, vpH, 0, 1 };

        bool useBloom = matchLit && gSceneRTV && gBloomRTVA && gBloomRTVB && bloomStr > 0.02f;
        ID3D11RenderTargetView* target0 = useBloom ? gSceneRTV.Get() : gBackBufferRTV.Get();
        const float black[4] = { 0, 0, 0, 1 }, bf[4] = { 0, 0, 0, 0 };
        ID3D11ShaderResourceView* nullSrvs[2] = { nullptr, nullptr };
        gContext->PSSetShaderResources(0, 2, nullSrvs);
        gContext->OMSetRenderTargets(1, &target0, nullptr);
        gContext->ClearRenderTargetView(target0, black);
        gContext->RSSetState(gRsNoCull.Get());
        gContext->OMSetBlendState(gBlendOpaque.Get(), bf, 0xFFFFFFFF);
        gContext->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
        gContext->IASetInputLayout(nullptr);

        SceneCBData scb = {};
        scb.viewport = { static_cast<float>(gLogicalW), static_cast<float>(gLogicalH), timeSec, matchLit ? 1.0f : 0.0f };
        int nL = std::min<int>(8, static_cast<int>(currL.size()));
        int nS = std::min<int>(4, static_cast<int>(currS.size()));
        scb.lightMeta = { static_cast<float>(nL), static_cast<float>(nS), bloomStr, interpT };
        for (int i = 0; i < nL; ++i) {
            float lx = currL[i].x, ly = currL[i].y;
            if (i < static_cast<int>(prevL.size()) && std::abs(lx - prevL[i].x) < 160.0f) {
                lx = prevL[i].x + (lx - prevL[i].x) * interpT;
                ly = prevL[i].y + (ly - prevL[i].y) * interpT;
            }
            scb.lightPosRad[i] = { lx, ly, currL[i].radius, currL[i].intensity };
            scb.lightColor[i]  = { currL[i].r, currL[i].g, currL[i].b, 1.0f };
        }
        for (int i = 0; i < nS; ++i) {
            float sx = currS[i].x, sy = currS[i].y;
            if (i < static_cast<int>(prevS.size()) && std::abs(sx - prevS[i].x) < 160.0f) {
                sx = prevS[i].x + (sx - prevS[i].x) * interpT;
                sy = prevS[i].y + (sy - prevS[i].y) * interpT;
            }
            scb.shadows[i] = { sx, sy, currS[i].radiusX, currS[i].strength };
        }
        gContext->UpdateSubresource(gSceneCB.Get(), 0, nullptr, &scb, 0, 0);
        ID3D11Buffer* cbs[2] = { gSceneCB.Get(), gBloomCB.Get() };
        gContext->VSSetConstantBuffers(0, 2, cbs);
        gContext->PSSetConstantBuffers(0, 2, cbs);
        ID3D11SamplerState* samp = gSampler.Get();
        gContext->PSSetSamplers(0, 1, &samp);

        // Pass 1: Frame + RCAS Sharpening + Sea of Stars Match Lighting (into exact SHOW_ALL letterboxed rect!)
        gContext->RSSetViewports(1, &gameVp);
        gContext->VSSetShader(gFullVS.Get(), nullptr, 0);
        gContext->PSSetShader(gFramePS.Get(), nullptr, 0);
        ID3D11ShaderResourceView* fSrv = gFrameSRV.Get();
        gContext->PSSetShaderResources(0, 1, &fSrv);
        gContext->Draw(3, 0);

        // Pass 1.25: Flush queued GPU fighter/stage sprite texture uploads + draw offloaded GPU textured sprites!
        std::vector<PendingTexUpload> uploadsCopy;
        std::vector<TexSpriteCmd> texSpritesCopy;
        {
            std::lock_guard<std::mutex> flk(gFrameMutex);
            uploadsCopy.swap(gPendingTexUploads);
            texSpritesCopy = gPendingTexSprites;
        }
        for (const auto& up : uploadsCopy) {
            if (up.w == 0 || up.h == 0 || up.pixels.empty()) continue;
            // LRU eviction if VRAM cache exceeds 512 textures
            if (gTexCache.size() >= 512 && gTexCache.find(up.id) == gTexCache.end()) {
                auto oldest = gTexCache.begin();
                for (auto it = gTexCache.begin(); it != gTexCache.end(); ++it)
                    if (it->second.lastUsed < oldest->second.lastUsed) oldest = it;
                gTexCache.erase(oldest);
            }
            D3D11_TEXTURE2D_DESC td = {};
            td.Width = up.w; td.Height = up.h; td.MipLevels = 1; td.ArraySize = 1;
            td.Format = DXGI_FORMAT_B8G8R8A8_UNORM; td.SampleDesc.Count = 1;
            td.Usage = D3D11_USAGE_IMMUTABLE; td.BindFlags = D3D11_BIND_SHADER_RESOURCE;
            D3D11_SUBRESOURCE_DATA init = {}; init.pSysMem = up.pixels.data(); init.SysMemPitch = up.w * 4;
            CachedGpuTex ct; ct.w = up.w; ct.h = up.h; ct.lastUsed = ++gTexUseTick;
            if (SUCCEEDED(gDevice->CreateTexture2D(&td, &init, &ct.tex)) &&
                SUCCEEDED(gDevice->CreateShaderResourceView(ct.tex.Get(), nullptr, &ct.srv))) {
                gTexCache[up.id] = std::move(ct);
            }
        }
        if (!texSpritesCopy.empty() && gTexSpriteVS && gTexSpritePS && gTexSpriteCB) {
            float bf[4] = { 0, 0, 0, 0 };
            gContext->OMSetBlendState(gBlendAlpha.Get(), bf, 0xFFFFFFFF);
            gContext->VSSetShader(gTexSpriteVS.Get(), nullptr, 0);
            gContext->PSSetShader(gTexSpritePS.Get(), nullptr, 0);
            ID3D11Buffer* tcb = gTexSpriteCB.Get();
            gContext->VSSetConstantBuffers(2, 1, &tcb);
            gContext->PSSetConstantBuffers(2, 1, &tcb);
            for (const auto& cmd : texSpritesCopy) {
                auto it = gTexCache.find(cmd.texId);
                if (it == gTexCache.end() || !it->second.srv) continue;
                it->second.lastUsed = ++gTexUseTick;
                TexSpriteCBData d = { { cmd.x, cmd.y, cmd.w, cmd.h }, { cmd.flipX, cmd.alpha, 0.0f, 0.0f } };
                gContext->UpdateSubresource(gTexSpriteCB.Get(), 0, nullptr, &d, 0, 0);
                ID3D11ShaderResourceView* tsrv = it->second.srv.Get();
                gContext->PSSetShaderResources(3, 1, &tsrv);
                gContext->Draw(6, 0);
            }
            ID3D11ShaderResourceView* nullT = nullptr;
            gContext->PSSetShaderResources(3, 1, &nullT);
            gContext->OMSetBlendState(gBlendOpaque.Get(), bf, 0xFFFFFFFF);
            gContext->VSSetShader(gFullVS.Get(), nullptr, 0);
        }

        // Pass 1.5: GPU Batched Sprite / Particle / FX Layer (zero Flash DisplayList cost!)
        std::vector<GpuSpriteCPU> spritesCopy;
        {
            std::lock_guard<std::mutex> flk(gFrameMutex);
            spritesCopy = gPendingSprites;
        }
        if (!spritesCopy.empty() && gSpriteSB && gSpriteSRV && gSpriteVS && gSpritePS) {
            uint32_t nSp = static_cast<uint32_t>(std::min<size_t>(spritesCopy.size(), MAX_GPU_SPRITES));
            D3D11_MAPPED_SUBRESOURCE ms = {};
            if (SUCCEEDED(gContext->Map(gSpriteSB.Get(), 0, D3D11_MAP_WRITE_DISCARD, 0, &ms))) {
                std::memcpy(ms.pData, spritesCopy.data(), nSp * sizeof(GpuSpriteCPU));
                gContext->Unmap(gSpriteSB.Get(), 0);
                float bf[4] = { 0, 0, 0, 0 };
                gContext->OMSetBlendState(gBlendAlpha.Get(), bf, 0xFFFFFFFF);
                ID3D11ShaderResourceView* spSrv = gSpriteSRV.Get();
                gContext->VSSetShaderResources(2, 1, &spSrv);
                gContext->VSSetShader(gSpriteVS.Get(), nullptr, 0);
                gContext->PSSetShader(gSpritePS.Get(), nullptr, 0);
                gContext->Draw(nSp * 6, 0);
                ID3D11ShaderResourceView* nullSp = nullptr;
                gContext->VSSetShaderResources(2, 1, &nullSp);
                gContext->OMSetBlendState(gBlendOpaque.Get(), bf, 0xFFFFFFFF);
                gContext->VSSetShader(gFullVS.Get(), nullptr, 0);
            }
        }

        // Pass 2: 4-Pass HDR Gaussian Bloom (matches only, keeps menus razor-sharp!)
        if (useBloom) {
            D3D11_VIEWPORT bvp = { 0, 0, static_cast<float>(gBloomW), static_cast<float>(gBloomH), 0, 1 };
            gContext->RSSetViewports(1, &bvp);
            ID3D11RenderTargetView* rA = gBloomRTVA.Get(), *rB = gBloomRTVB.Get(), *bb = gBackBufferRTV.Get();
            ID3D11ShaderResourceView* sSc = gSceneSRV.Get(), *sA = gBloomSRVA.Get(), *sB = gBloomSRVB.Get();

            gContext->PSSetShaderResources(0, 2, nullSrvs); gContext->OMSetRenderTargets(1, &rA, nullptr); gContext->PSSetShaderResources(0, 1, &sSc);
            BloomCBData bcb = { { 1.0f / gBloomW, 1.0f / gBloomH, 0.84f, 0.0f } };
            gContext->UpdateSubresource(gBloomCB.Get(), 0, nullptr, &bcb, 0, 0);
            gContext->PSSetShader(gBloomExtractPS.Get(), nullptr, 0); gContext->Draw(3, 0);

            gContext->PSSetShaderResources(0, 2, nullSrvs); gContext->OMSetRenderTargets(1, &rB, nullptr); gContext->PSSetShaderResources(0, 1, &sA);
            bcb.params = { 1.0f / gBloomW, 1.0f / gBloomH, 0.0f, 1.0f }; gContext->UpdateSubresource(gBloomCB.Get(), 0, nullptr, &bcb, 0, 0);
            gContext->PSSetShader(gBloomBlurPS.Get(), nullptr, 0); gContext->Draw(3, 0);

            gContext->PSSetShaderResources(0, 2, nullSrvs); gContext->OMSetRenderTargets(1, &rA, nullptr); gContext->PSSetShaderResources(0, 1, &sB);
            bcb.params = { 1.0f / gBloomW, 1.0f / gBloomH, 0.0f, 0.0f }; gContext->UpdateSubresource(gBloomCB.Get(), 0, nullptr, &bcb, 0, 0);
            gContext->Draw(3, 0);

            gContext->PSSetShaderResources(0, 2, nullSrvs); gContext->RSSetViewports(1, &fullVp); gContext->OMSetRenderTargets(1, &bb, nullptr);
            ID3D11ShaderResourceView* cs[2] = { sSc, sA }; gContext->PSSetShaderResources(0, 2, cs);
            bcb.params = { 1.0f / gPhysW, 1.0f / gPhysH, bloomStr, 0.0f }; gContext->UpdateSubresource(gBloomCB.Get(), 0, nullptr, &bcb, 0, 0);
            gContext->PSSetShader(gBloomCompositePS.Get(), nullptr, 0); gContext->Draw(3, 0);
            gContext->PSSetShaderResources(0, 2, nullSrvs);
        }

        // Capture backbuffer PNG if requested by automated verification fixture!
        {
            std::string capPath;
            { std::lock_guard<std::mutex> clk(gCapMutex); if (!gPendingCapturePath.empty()) { capPath = gPendingCapturePath; gPendingCapturePath.clear(); } }
            if (!capPath.empty()) {
                ComPtr<ID3D11Texture2D> bb;
                if (SUCCEEDED(gSwapChain->GetBuffer(0, IID_PPV_ARGS(&bb)))) saveTextureToPng(bb.Get(), capPath);
                std::lock_guard<std::mutex> clk(gCapMutex); gCaptureDone = true;
            }
        }

        gSwapChain->Present(1, 0);

        auto afterP = std::chrono::steady_clock::now();
        double dt = std::chrono::duration<double, std::milli>(afterP - prevPresent).count(); prevPresent = afterP;
        if (dt > 0.5 && dt < 500.0) {
            recentMs.push_back(dt);
            if (recentMs.size() >= 60) {
                std::vector<double> srt = recentMs; std::sort(srt.begin(), srt.end());
                double sum = 0; for (double v : srt) sum += v;
                double avg = sum / srt.size(), p95 = srt[static_cast<size_t>(srt.size() * 0.95)], mx = srt.back();
                { std::lock_guard<std::mutex> slk(gStatsMutex); gAvgFrameMs = avg; gP95FrameMs = p95; gMaxFrameMs = mx; gLastFps = avg > 0.1 ? 1000.0 / avg : 0; }
                recentMs.clear();
            }
        }
        { std::lock_guard<std::mutex> slk(gStatsMutex); gTotalPresents++; }
        if (++loopTick == 60) {
            logAne("[present] OK 60 presents (" + std::to_string(gPhysW) + "x" + std::to_string(gPhysH) + ")");
        }
    }
    shutdownWgcCapture();
}

// ============================================================================
// FRE Functions
// ============================================================================
static FREObject fnAttachWindow(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (gRunning.load()) return makeBool(true);
    gLogicalW = argc >= 1 ? std::clamp(getInt(argv[0], 1280), 320, 3840) : 1280;
    gLogicalH = argc >= 2 ? std::clamp(getInt(argv[1], 720), 240, 2160) : 720;

    gParentHwnd = findAirMainWindow();
    if (!gParentHwnd) { gLastError = "Could not find SSF2 AIR HWND"; logAne("[attach] FAIL: no HWND"); return makeBool(false); }

    gInitState.store(0);
    gRunning.store(true);
    gRenderThread = std::thread(renderLoopThread);
    for (int i = 0; i < 400 && gInitState.load() == 0; ++i) Sleep(5);
    return makeBool(gInitState.load() == 1);
}

static FREObject fnSyncSize(FREContext, void*, uint32_t, FREObject[]) {
    return makeBool(gOverlayHwnd != nullptr);
}

static FREObject fnSetFullscreen(FREContext, void*, uint32_t argc, FREObject argv[]) {
    bool fs = argc >= 1 ? getBool(argv[0], !gIsFullscreen.load()) : !gIsFullscreen.load();
    gWantFsState.store(fs);
    gToggleFsPending.store(true);
    return makeBool(fs);
}

static FREObject fnIsFullscreen(FREContext, void*, uint32_t, FREObject[]) {
    return makeBool(gIsFullscreen.load());
}

static bool isFreType(FREObject o, FREObjectType want) {
    if (!o || !pFREGetObjectType) return false;
    FREObjectType t = FRE_TYPE_NULL;
    return pFREGetObjectType(o, &t) == FRE_OK && t == want;
}

static std::vector<float> readF(FREObject o) {
    std::vector<float> out;
    if (!isFreType(o, FRE_TYPE_BYTEARRAY) || !pFREAcquireByteArray || !pFREReleaseByteArray) return out;
    FREByteArray ba = {};
    if (pFREAcquireByteArray(o, &ba) == FRE_OK) {
        if (ba.bytes && ba.length >= 4) {
            size_t n = ba.length / 4; out.resize(n); std::memcpy(out.data(), ba.bytes, n * 4);
        }
        pFREReleaseByteArray(o); // CRITICAL: Always release even when length == 0, else AIR throws Error #3503!
    }
    return out;
}

static FREObject fnIsGpuCaptureActive(FREContext, void*, uint32_t, FREObject[]) {
    return makeBool(gWgcActive.load());
}

static FREObject fnPresentFrame(FREContext, void*, uint32_t argc, FREObject argv[]) {
    // argv[0]: BitmapData (optional/null when WGC GPU capture is active!)
    // argv[1]: lights ByteArray (7 floats/light: x,y,rad,inten,r,g,b)
    // argv[2]: shadows ByteArray (4 floats/shadow: x,y,radX,strength)
    // argv[3]: matchLightingOn (bool)
    auto ltA = (argc >= 2 && argv[1]) ? readF(argv[1]) : std::vector<float>{};
    auto shA = (argc >= 3 && argv[2]) ? readF(argv[2]) : std::vector<float>{};
    bool mLit = argc >= 4 ? getBool(argv[3], false) : false;

    if (argc < 1 || !isFreType(argv[0], FRE_TYPE_BITMAPDATA) || gWgcActive.load()) {
        // WGC GPU capture mode: only update lights/shadows, zero BitmapData copy!
        std::lock_guard<std::mutex> flk(gFrameMutex);
        gPrevLights = gCurrLights; gCurrLights.clear();
        for (size_t i = 0; i + 6 < ltA.size(); i += 7) gCurrLights.push_back({ ltA[i], ltA[i+1], ltA[i+2], ltA[i+3], ltA[i+4], ltA[i+5], ltA[i+6] });
        gPrevShadows = gCurrShadows; gCurrShadows.clear();
        for (size_t i = 0; i + 3 < shA.size(); i += 4) gCurrShadows.push_back({ shA[i], shA[i+1], shA[i+2], shA[i+3] });
        gMatchLightingOn = mLit;
        gLastTickTime = std::chrono::steady_clock::now();
        return makeBool(true);
    }

    if (!pFREAcquireBitmapData2 || !pFREReleaseBitmapData) return makeBool(false);

    FREBitmapData2 bmp = {};
    if (pFREAcquireBitmapData2(argv[0], &bmp) != FRE_OK) return makeBool(false);
    if (!bmp.bits32 || !bmp.width || !bmp.height) { pFREReleaseBitmapData(argv[0]); return makeBool(false); }

    {
        std::lock_guard<std::mutex> flk(gFrameMutex);
        size_t need = static_cast<size_t>(bmp.width) * bmp.height;
        if (gPendingPixels.size() != need) gPendingPixels.resize(need);
        for (uint32_t y = 0; y < bmp.height; ++y) {
            uint32_t sy = bmp.isInvertedY ? (bmp.height - 1 - y) : y;
            std::memcpy(gPendingPixels.data() + static_cast<size_t>(y) * bmp.width,
                        bmp.bits32 + static_cast<size_t>(sy) * bmp.lineStride32,
                        static_cast<size_t>(bmp.width) * 4);
        }
        gPendingW = bmp.width; gPendingH = bmp.height; gPixelsDirty = true;
        gLogicalW = static_cast<int>(bmp.width);
        gLogicalH = static_cast<int>(bmp.height);

        gPrevLights = std::move(gCurrLights); gCurrLights.clear();
        for (size_t i = 0; i + 6 < ltA.size(); i += 7)
            gCurrLights.push_back({ ltA[i], ltA[i+1], ltA[i+2], ltA[i+3], ltA[i+4], ltA[i+5], ltA[i+6] });

        gPrevShadows = std::move(gCurrShadows); gCurrShadows.clear();
        for (size_t i = 0; i + 3 < shA.size(); i += 4)
            gCurrShadows.push_back({ shA[i], shA[i+1], shA[i+2], shA[i+3] });

        gMatchLightingOn = mLit;
        gLastTickTime = std::chrono::steady_clock::now();
    }
    pFREReleaseBitmapData(argv[0]);
    { std::lock_guard<std::mutex> slk(gStatsMutex); gTotalUploads++; }
    return makeBool(true);
}

static FREObject fnSetOverlayVisible(FREContext, void*, uint32_t argc, FREObject argv[]) {
    bool v = argc >= 1 ? getBool(argv[0], true) : true;
    if (v == gOverlayVisible.load()) return makeBool(true);
    if (!v && gIsFullscreen.load()) {
        gWantFsState.store(false);
        gToggleFsPending.store(true);
        return makeBool(true);
    }
    gOverlayVisible.store(v);
    if (gOverlayHwnd) {
        if (v && !gIsFullscreen.load()) {
            SetWindowLongPtrW(gOverlayHwnd, GWL_STYLE, WS_OVERLAPPEDWINDOW | WS_VISIBLE);
            SetWindowPos(gOverlayHwnd, HWND_TOP, 120, 80, 1296, 759, SWP_FRAMECHANGED | SWP_SHOWWINDOW | SWP_ASYNCWINDOWPOS);
        } else if (!v) {
            ShowWindowAsync(gOverlayHwnd, SW_HIDE);
        }
    }
    parkAirWindow(v);
    return makeBool(true);
}

static FREObject fnCaptureFramePng(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (argc < 1) return makeBool(false);
    std::string p = getStr(argv[0]); if (p.empty()) return makeBool(false);
    { std::lock_guard<std::mutex> clk(gCapMutex); gCaptureDone = false; gPendingCapturePath = p; }
    for (int i = 0; i < 120; ++i) { Sleep(5); std::lock_guard<std::mutex> clk(gCapMutex); if (gCaptureDone) return makeBool(true); }
    return makeBool(false);
}

static FREObject fnGetStats(FREContext, void*, uint32_t, FREObject[]) {
    double fps, avg, p95, mx; uint64_t pres, ups; uint32_t resz;
    { std::lock_guard<std::mutex> slk(gStatsMutex); fps = gLastFps; avg = gAvgFrameMs; p95 = gP95FrameMs; mx = gMaxFrameMs; pres = gTotalPresents; ups = gTotalUploads; resz = gResizeCount; }
    char buf[256];
    std::snprintf(buf, sizeof(buf), "%s %.1fHz | avg %.2fms | p95 %.2fms | %dx%d (resizes=%u) | pres=%llu ups=%llu",
        gIsWarp ? "WARP" : "DXGI", fps, avg, p95, gPhysW, gPhysH, resz, static_cast<unsigned long long>(pres), static_cast<unsigned long long>(ups));
    return makeStr(buf);
}

static FREObject fnGetLastError(FREContext, void*, uint32_t, FREObject[]) { return makeStr(gLastError); }
static void shutdownEngine() { gRunning.store(false); gOverlayVisible.store(false); if (gRenderThread.joinable()) gRenderThread.detach(); }
static FREObject fnShutdown(FREContext, void*, uint32_t, FREObject[]) { shutdownEngine(); return makeBool(true); }

// Pillar 1: Submit GPU Sprite Batch (10 floats/sprite: x,y,rad,rot,r,g,b,a,glow,shape)
static FREObject fnSubmitSprites(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::vector<GpuSpriteCPU> next;
    if (argc >= 1 && argv[0]) {
        auto f = readF(argv[0]);
        size_t n = std::min<size_t>(f.size() / 10, MAX_GPU_SPRITES);
        next.resize(n);
        if (n > 0) std::memcpy(next.data(), f.data(), n * sizeof(GpuSpriteCPU));
    }
    {
        std::lock_guard<std::mutex> flk(gFrameMutex);
        gPendingSprites = std::move(next);
    }
    return makeInt(static_cast<int32_t>(gPendingSprites.size()));
}

// Pillar 2A: Native C++ Hitbox vs Hurtbox Solver (zero AS3 garbage, single FRE lock at a time!)
static FREObject fnSolveHitboxes(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (argc < 3 || !pFREAcquireByteArray || !pFREReleaseByteArray) return makeInt(0);
    auto H = readF(argv[0]);
    auto U = readF(argv[1]);
    size_t nH = H.size() / 6;
    size_t nU = U.size() / 6;
    if (nH == 0 || nU == 0) return makeInt(0);

    std::vector<float> out;
    out.reserve(256);
    size_t hits = 0;
    for (size_t i = 0; i < nH; ++i) {
        const float* h = H.data() + i * 6;
        float hOwner = h[0], hx = h[2], hy = h[3], hrx = h[4], hry = h[5];
        for (size_t j = 0; j < nU; ++j) {
            const float* u = U.data() + j * 6;
            if (hOwner == u[0]) continue;
            if (std::abs(hx - u[2]) <= (hrx + u[4]) && std::abs(hy - u[3]) <= (hry + u[5])) {
                out.push_back(static_cast<float>(i));
                out.push_back(static_cast<float>(j));
                out.push_back((hx + u[2]) * 0.5f);
                out.push_back((hy + u[3]) * 0.5f);
                ++hits;
            }
        }
    }
    FREByteArray ob = {};
    if (pFREAcquireByteArray(argv[2], &ob) == FRE_OK && ob.bytes) {
        size_t bytes = std::min<size_t>(out.size() * sizeof(float), ob.length);
        if (bytes > 0) std::memcpy(ob.bytes, out.data(), bytes);
        pFREReleaseByteArray(argv[2]);
    }
    return makeInt(static_cast<int32_t>(hits));
}

// Pillar 2B: Native C++ Stage Platform / Ground Raycast Solver (single FRE lock at a time!)
static FREObject fnSolveStageGround(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (argc < 3 || !pFREAcquireByteArray || !pFREReleaseByteArray) return makeInt(0);
    auto Q = readF(argv[0]);
    auto P = readF(argv[1]);
    size_t nQ = Q.size() / 3;
    size_t nP = P.size() / 4;
    std::vector<float> out(nQ * 2, 0.0f);
    int32_t landed = 0;
    for (size_t i = 0; i < nQ; ++i) {
        float x = Q[i*3+0], py = Q[i*3+1], cy = Q[i*3+2];
        int bestIdx = -1; float bestY = 1e9f;
        if (cy >= py) {
            for (size_t j = 0; j < nP; ++j) {
                float x1 = P[j*4+0], x2 = P[j*4+1], platY = P[j*4+2];
                if (x >= x1 && x <= x2 && py <= platY + 2.0f && cy >= platY - 1.0f && platY < bestY) {
                    bestY = platY; bestIdx = static_cast<int>(j);
                }
            }
        }
        out[i*2+0] = static_cast<float>(bestIdx);
        out[i*2+1] = bestIdx >= 0 ? bestY : cy;
        if (bestIdx >= 0) landed++;
    }
    FREByteArray ob = {};
    if (pFREAcquireByteArray(argv[2], &ob) == FRE_OK && ob.bytes) {
        size_t bytes = std::min<size_t>(out.size() * sizeof(float), ob.length);
        if (bytes > 0) std::memcpy(ob.bytes, out.data(), bytes);
        pFREReleaseByteArray(argv[2]);
    }
    return makeInt(landed);
}

// Pillar 3A: Native C++ In-Place Alt-Costume Palette Remap (single FRE lock at a time!)
static FREObject fnRemapBitmapPalette(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (argc < 2 || !pFREAcquireBitmapData2 || !pFREReleaseBitmapData || !pFREAcquireByteArray || !pFREReleaseByteArray) return makeBool(false);
    uint32_t table[256] = {};
    {
        FREByteArray lut = {};
        if (pFREAcquireByteArray(argv[1], &lut) != FRE_OK) return makeBool(false);
        if (!lut.bytes || lut.length < 1024) { pFREReleaseByteArray(argv[1]); return makeBool(false); }
        std::memcpy(table, lut.bytes, 1024);
        pFREReleaseByteArray(argv[1]);
    }
    FREBitmapData2 bmp = {};
    if (pFREAcquireBitmapData2(argv[0], &bmp) != FRE_OK) return makeBool(false);
    if (!bmp.bits32) { pFREReleaseBitmapData(argv[0]); return makeBool(false); }
    for (uint32_t y = 0; y < bmp.height; ++y) {
        uint32_t* row = bmp.bits32 + static_cast<size_t>(y) * bmp.lineStride32;
        for (uint32_t x = 0; x < bmp.width; ++x) {
            uint32_t px = row[x];
            uint32_t a = px & 0xFF000000u;
            if (a == 0) continue;
            uint32_t r = (px >> 16) & 0xFFu, g = (px >> 8) & 0xFFu, b = px & 0xFFu;
            uint32_t lum = (r * 77u + g * 150u + b * 29u) >> 8;
            row[x] = a | (table[lum] & 0x00FFFFFFu);
        }
    }
    pFREReleaseBitmapData(argv[0]);
    return makeBool(true);
}

// Pillar 3B: Background C++ Async File Loader (offloads disk I/O off AIR's main thread!)
struct AsyncJob { int status = 0; std::vector<uint8_t> data; };
static std::mutex gAsyncMutex;
static std::map<int32_t, AsyncJob> gAsyncJobs;

static FREObject fnAsyncReadFile(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (argc < 2) return makeBool(false);
    int32_t reqId = getInt(argv[0], 0);
    std::string path = getStr(argv[1]);
    if (path.empty()) return makeBool(false);
    { std::lock_guard<std::mutex> lk(gAsyncMutex); gAsyncJobs[reqId] = AsyncJob{ 0, {} }; }
    std::thread([reqId, path]() {
        std::ifstream f(path, std::ios::binary | std::ios::ate);
        AsyncJob res;
        if (!f.is_open()) {
            res.status = -1;
        } else {
            auto sz = f.tellg();
            f.seekg(0, std::ios::beg);
            res.data.resize(static_cast<size_t>(sz));
            if (sz > 0) f.read(reinterpret_cast<char*>(res.data.data()), sz);
            res.status = 1;
        }
        std::lock_guard<std::mutex> lk(gAsyncMutex);
        gAsyncJobs[reqId] = std::move(res);
    }).detach();
    return makeBool(true);
}

static FREObject fnPollAsyncRead(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (argc < 2 || !pFREAcquireByteArray || !pFREReleaseByteArray) return makeInt(-1);
    int32_t reqId = getInt(argv[0], 0);
    std::vector<uint8_t> payload;
    {
        std::lock_guard<std::mutex> lk(gAsyncMutex);
        auto it = gAsyncJobs.find(reqId);
        if (it == gAsyncJobs.end()) return makeInt(-1);
        if (it->second.status == 0) return makeInt(0); // still loading on background thread
        if (it->second.status < 0) { gAsyncJobs.erase(it); return makeInt(-1); }
        payload = std::move(it->second.data);
        gAsyncJobs.erase(it);
    }
    FREByteArray ob = {};
    if (pFREAcquireByteArray(argv[1], &ob) == FRE_OK) {
        if (ob.bytes) {
            size_t n = std::min<size_t>(payload.size(), ob.length);
            if (n > 0) std::memcpy(ob.bytes, payload.data(), n);
        }
        pFREReleaseByteArray(argv[1]);
    }
    return makeInt(static_cast<int32_t>(payload.size()));
}

// Pillar 1 Full Offload: Upload cached fighter/sprite BitmapData to VRAM texture (LRU cache up to 512)
static FREObject fnUploadSpriteTex(FREContext, void*, uint32_t argc, FREObject argv[]) {
    if (argc < 2 || !pFREAcquireBitmapData2 || !pFREReleaseBitmapData) return makeBool(false);
    uint32_t texId = static_cast<uint32_t>(getInt(argv[0], 0));
    FREBitmapData2 bmp = {};
    if (pFREAcquireBitmapData2(argv[1], &bmp) != FRE_OK) return makeBool(false);
    if (!bmp.bits32 || !bmp.width || !bmp.height) { pFREReleaseBitmapData(argv[1]); return makeBool(false); }

    PendingTexUpload up;
    up.id = texId; up.w = bmp.width; up.h = bmp.height;
    up.pixels.resize(static_cast<size_t>(bmp.width) * bmp.height);
    for (uint32_t y = 0; y < bmp.height; ++y) {
        uint32_t sy = bmp.isInvertedY ? (bmp.height - 1 - y) : y;
        std::memcpy(up.pixels.data() + static_cast<size_t>(y) * bmp.width,
                    bmp.bits32 + static_cast<size_t>(sy) * bmp.lineStride32,
                    static_cast<size_t>(bmp.width) * 4);
    }
    pFREReleaseBitmapData(argv[1]);
    {
        std::lock_guard<std::mutex> flk(gFrameMutex);
        gPendingTexUploads.push_back(std::move(up));
    }
    return makeBool(true);
}

// Pillar 1 Full Offload: Submit textured fighter/stage quads (7 floats/quad: texId, x, y, w, h, flipX, alpha)
static FREObject fnSubmitTexturedSprites(FREContext, void*, uint32_t argc, FREObject argv[]) {
    std::vector<TexSpriteCmd> next;
    if (argc >= 1 && argv[0]) {
        auto f = readF(argv[0]);
        size_t n = f.size() / 7;
        next.reserve(n);
        for (size_t i = 0; i < n; ++i) {
            next.push_back({ static_cast<uint32_t>(f[i*7+0]), f[i*7+1], f[i*7+2], f[i*7+3], f[i*7+4], f[i*7+5], f[i*7+6] });
        }
    }
    {
        std::lock_guard<std::mutex> flk(gFrameMutex);
        gPendingTexSprites = std::move(next);
    }
    return makeInt(static_cast<int32_t>(gPendingTexSprites.size()));
}

static FREObject fnIsLowPowerGpu(FREContext, void*, uint32_t, FREObject[]) {
    return makeBool(probeLowPowerGpu());
}

static const FRENamedFunction kFunctions[] = {
    { reinterpret_cast<const uint8_t*>("attachWindow"),          nullptr, fnAttachWindow },
    { reinterpret_cast<const uint8_t*>("syncSize"),              nullptr, fnSyncSize },
    { reinterpret_cast<const uint8_t*>("setFullscreen"),         nullptr, fnSetFullscreen },
    { reinterpret_cast<const uint8_t*>("isFullscreen"),          nullptr, fnIsFullscreen },
    { reinterpret_cast<const uint8_t*>("isGpuCaptureActive"),    nullptr, fnIsGpuCaptureActive },
    { reinterpret_cast<const uint8_t*>("isLowPowerGpu"),         nullptr, fnIsLowPowerGpu },
    { reinterpret_cast<const uint8_t*>("presentFrame"),          nullptr, fnPresentFrame },
    { reinterpret_cast<const uint8_t*>("submitSprites"),         nullptr, fnSubmitSprites },
    { reinterpret_cast<const uint8_t*>("uploadSpriteTex"),       nullptr, fnUploadSpriteTex },
    { reinterpret_cast<const uint8_t*>("submitTexturedSprites"), nullptr, fnSubmitTexturedSprites },
    { reinterpret_cast<const uint8_t*>("solveHitboxes"),         nullptr, fnSolveHitboxes },
    { reinterpret_cast<const uint8_t*>("solveStageGround"),      nullptr, fnSolveStageGround },
    { reinterpret_cast<const uint8_t*>("remapBitmapPalette"),    nullptr, fnRemapBitmapPalette },
    { reinterpret_cast<const uint8_t*>("asyncReadFile"),         nullptr, fnAsyncReadFile },
    { reinterpret_cast<const uint8_t*>("pollAsyncRead"),         nullptr, fnPollAsyncRead },
    { reinterpret_cast<const uint8_t*>("setOverlayVisible"),     nullptr, fnSetOverlayVisible },
    { reinterpret_cast<const uint8_t*>("captureFramePng"),       nullptr, fnCaptureFramePng },
    { reinterpret_cast<const uint8_t*>("getStats"),              nullptr, fnGetStats },
    { reinterpret_cast<const uint8_t*>("getLastError"),          nullptr, fnGetLastError },
    { reinterpret_cast<const uint8_t*>("shutdown"),              nullptr, fnShutdown }
};

static void ctxInit(void*, const uint8_t*, FREContext, uint32_t* n, const FRENamedFunction** f) { resolveFRE(); *n = _countof(kFunctions); *f = kFunctions; }
static void ctxFinal(FREContext) { shutdownEngine(); }
extern "C" __declspec(dllexport) void FREExtensionInitializer(void** d, FREContextInitializer* ci, FREContextFinalizer* cf) { resolveFRE(); *d = nullptr; *ci = ctxInit; *cf = ctxFinal; }
extern "C" __declspec(dllexport) void FREExtensionFinalizer(void*) { shutdownEngine(); }
