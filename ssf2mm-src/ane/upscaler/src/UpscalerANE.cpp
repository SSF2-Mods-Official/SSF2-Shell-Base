// UpscalerANE.cpp — Standalone Windows GPU Fullscreen Upscaler ANE for SSF2 Shell
// Uses Windows.Graphics.Capture (zero-copy GPU) + Direct3D 11 + HLSL Sharp-Bilinear / Nearest / RCAS.
// Compiles for both x86 (UpscalerANE.dll) and x64 (UpscalerANE64.dll) with MSVC 2022 + Windows SDK.

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <dwmapi.h>
#include <d3d11.h>
#include <dxgi1_2.h>
#include <d3dcompiler.h>
#include <inspectable.h>
#include <windows.graphics.capture.interop.h>
#include <windows.graphics.directx.direct3d11.interop.h>

#include <winrt/base.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Graphics.h>
#include <winrt/Windows.Graphics.Capture.h>
#include <winrt/Windows.Graphics.DirectX.h>
#include <winrt/Windows.Graphics.DirectX.Direct3D11.h>

#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>

#pragma comment(lib, "d3d11.lib")
#pragma comment(lib, "dxgi.lib")
#pragma comment(lib, "d3dcompiler.lib")
#pragma comment(lib, "dwmapi.lib")
#pragma comment(lib, "windowsapp.lib")
#pragma comment(lib, "user32.lib")

// ============================================================================
// Minimal Adobe AIR FRE C ABI (matches FlashRuntimeExtensions.h for x86 & x64)
// Resolved dynamically from "Adobe AIR.dll" so no static .lib is required.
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
typedef FREResult (*PFN_FRENewObjectFromUTF8)(uint32_t length, const uint8_t* value, FREObject* object);
typedef FREResult (*PFN_FREGetObjectAsUTF8)(FREObject object, uint32_t* length, const uint8_t** value);

} // extern "C"

static PFN_FRENewObjectFromBool  pFRENewObjectFromBool  = nullptr;
static PFN_FRENewObjectFromInt32 pFRENewObjectFromInt32 = nullptr;
static PFN_FREGetObjectAsInt32   pFREGetObjectAsInt32   = nullptr;
static PFN_FRENewObjectFromUTF8  pFRENewObjectFromUTF8  = nullptr;
static PFN_FREGetObjectAsUTF8    pFREGetObjectAsUTF8    = nullptr;

static void resolveFRE() {
    if (pFRENewObjectFromBool) return;
    HMODULE hAir = GetModuleHandleW(L"Adobe AIR.dll");
    if (!hAir) hAir = GetModuleHandleW(nullptr);
    if (!hAir) return;
    pFRENewObjectFromBool  = reinterpret_cast<PFN_FRENewObjectFromBool>(GetProcAddress(hAir, "FRENewObjectFromBool"));
    pFRENewObjectFromInt32 = reinterpret_cast<PFN_FRENewObjectFromInt32>(GetProcAddress(hAir, "FRENewObjectFromInt32"));
    pFREGetObjectAsInt32   = reinterpret_cast<PFN_FREGetObjectAsInt32>(GetProcAddress(hAir, "FREGetObjectAsInt32"));
    pFRENewObjectFromUTF8  = reinterpret_cast<PFN_FRENewObjectFromUTF8>(GetProcAddress(hAir, "FRENewObjectFromUTF8"));
    pFREGetObjectAsUTF8    = reinterpret_cast<PFN_FREGetObjectAsUTF8>(GetProcAddress(hAir, "FREGetObjectAsUTF8"));
}

static FREObject makeBool(bool v) {
    FREObject o = nullptr;
    if (pFRENewObjectFromBool) pFRENewObjectFromBool(v ? 1 : 0, &o);
    return o;
}

static FREObject makeString(const std::string& s) {
    FREObject o = nullptr;
    if (pFRENewObjectFromUTF8) {
        pFRENewObjectFromUTF8(static_cast<uint32_t>(s.size()), reinterpret_cast<const uint8_t*>(s.c_str()), &o);
    }
    return o;
}

// ============================================================================
// HLSL Shaders (Fullscreen triangle + Sharp Bilinear / Nearest / RCAS)
// ============================================================================
static const char* kVS = R"(
struct VSOut {
    float4 pos : SV_Position;
    float2 uv  : TEXCOORD0;
};
VSOut main(uint id : SV_VertexID) {
    VSOut o;
    float2 p = float2((id << 1) & 2, id & 2);
    o.pos = float4(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0, 0.0, 1.0);
    o.uv  = p;
    return o;
}
)";

static const char* kPS = R"(
Texture2D    srcTex    : register(t0);
SamplerState samLinear : register(s0);
SamplerState samPoint  : register(s1);

cbuffer Params : register(b0) {
    float4 uvCrop;     // (u0, v0, uWidth, vHeight)
    float4 texInfo;    // (texW, texH, dstW, dstH)
    float4 modeParams; // (mode: 0=sharpBilinear, 1=nearest, 2=rcas, sharpness, 0, 0)
};

float4 main(float4 pos : SV_Position, float2 uv : TEXCOORD0) : SV_Target {
    // Map [0..1] viewport UV into cropped client UV inside captured window texture
    float2 cropUV = uvCrop.xy + uv * uvCrop.zw;
    int mode = (int)(modeParams.x + 0.5);

    if (mode == 1) {
        // Pure nearest-neighbor (exact crisp pixels)
        return float4(srcTex.Sample(samPoint, cropUV).rgb, 1.0);
    }

    if (mode == 0) {
        // Sharp bilinear: anti-aliased crisp pixel edges at any scale
        float2 texel = cropUV * texInfo.xy;
        float2 fl    = floor(texel);
        float2 f     = texel - fl;
        float2 scale = max(texInfo.zw / max(uvCrop.zw * texInfo.xy, float2(1.0, 1.0)), float2(1.0, 1.0));
        float2 fSharp = clamp((f - 0.5) * scale + 0.5, 0.0, 1.0);
        float2 finalUV = (fl + fSharp) / texInfo.xy;
        return float4(srcTex.Sample(samLinear, finalUV).rgb, 1.0);
    }

    // Mode 2: RCAS (Contrast-Adaptive Sharpening on top of bilinear)
    float2 invTex = 1.0 / texInfo.xy;
    float3 c = srcTex.Sample(samLinear, cropUV).rgb;
    float3 n = srcTex.Sample(samLinear, cropUV + float2(0.0, -invTex.y)).rgb;
    float3 s = srcTex.Sample(samLinear, cropUV + float2(0.0,  invTex.y)).rgb;
    float3 w = srcTex.Sample(samLinear, cropUV + float2(-invTex.x, 0.0)).rgb;
    float3 e = srcTex.Sample(samLinear, cropUV + float2( invTex.x, 0.0)).rgb;

    float3 mn = min(c, min(min(n, s), min(w, e)));
    float3 mx = max(c, max(max(n, s), max(w, e)));
    float3 amp = clamp(min(mn, 1.0 - mx) / max(mx, 0.0001), 0.0, 1.0);
    float3 wt = -sqrt(amp) * modeParams.y; // sharpness ~ 0.18
    float3 outRGB = (c + (n + s + w + e) * wt) / (1.0 + 4.0 * wt);
    return float4(saturate(outRGB), 1.0);
}
)";

struct ShaderParams {
    float uvCrop[4];
    float texInfo[4];
    float modeParams[4];
};

// ============================================================================
// Upscaler Engine State
// ============================================================================
struct UpscalerState {
    std::mutex       mtx;
    std::atomic<bool> running{false};
    std::atomic<int>  mode{0}; // 0=SharpBilinear, 1=Nearest, 2=RCAS
    std::thread       worker;
    std::string       lastError;

    HWND targetHwnd   = nullptr;
    HWND overlayHwnd  = nullptr;

    // Viewport rect inside overlay (for accurate mouse forwarding)
    std::atomic<int> vpX{0};
    std::atomic<int> vpY{0};
    std::atomic<int> vpW{1};
    std::atomic<int> vpH{1};
};

static UpscalerState g_state;
static HINSTANCE     g_hInst = nullptr;

static void setError(const std::string& msg) {
    std::lock_guard<std::mutex> lk(g_state.mtx);
    g_state.lastError = msg;
}

struct FindHwndCtx {
    DWORD pid;
    HWND  best;
    int   bestArea;
};

static BOOL CALLBACK enumProc(HWND hwnd, LPARAM lp) {
    auto* ctx = reinterpret_cast<FindHwndCtx*>(lp);
    DWORD pid = 0;
    GetWindowThreadProcessId(hwnd, &pid);
    if (pid != ctx->pid) return TRUE;
    if (!IsWindowVisible(hwnd)) return TRUE;
    if (hwnd == g_state.overlayHwnd) return TRUE;
    if (GetWindow(hwnd, GW_OWNER) != nullptr) return TRUE;

    RECT rc{};
    if (!GetClientRect(hwnd, &rc)) return TRUE;
    int w = rc.right - rc.left;
    int h = rc.bottom - rc.top;
    if (w < 200 || h < 150) return TRUE;
    int area = w * h;
    if (area > ctx->bestArea) {
        ctx->bestArea = area;
        ctx->best = hwnd;
    }
    return TRUE;
}

static HWND findAirMainWindow() {
    FindHwndCtx ctx{ GetCurrentProcessId(), nullptr, 0 };
    EnumWindows(enumProc, reinterpret_cast<LPARAM>(&ctx));
    return ctx.best;
}

static void forwardMouseToTarget(UINT msg, WPARAM wp, LPARAM lp) {
    HWND target = g_state.targetHwnd;
    if (!target || !IsWindow(target)) return;

    int mx = static_cast<int>(static_cast<short>(LOWORD(lp)));
    int my = static_cast<int>(static_cast<short>(HIWORD(lp)));

    int vx = g_state.vpX.load();
    int vy = g_state.vpY.load();
    int vw = g_state.vpW.load();
    int vh = g_state.vpH.load();
    if (vw <= 0 || vh <= 0) return;

    RECT crc{};
    if (!GetClientRect(target, &crc)) return;
    int cw = crc.right - crc.left;
    int ch = crc.bottom - crc.top;
    if (cw <= 0 || ch <= 0) return;

    int tx = ((mx - vx) * cw) / vw;
    int ty = ((my - vy) * ch) / vh;
    if (tx < 0) tx = 0;
    if (ty < 0) ty = 0;
    if (tx >= cw) tx = cw - 1;
    if (ty >= ch) ty = ch - 1;

    PostMessageW(target, msg, wp, MAKELPARAM(tx, ty));
}

static LRESULT CALLBACK overlayWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
    case WM_MOUSEACTIVATE:
        return MA_NOACTIVATE;
    case WM_NCHITTEST:
        return HTCLIENT;
    case WM_MOUSEMOVE:
    case WM_LBUTTONDOWN:
    case WM_LBUTTONUP:
    case WM_RBUTTONDOWN:
    case WM_RBUTTONUP:
    case WM_MBUTTONDOWN:
    case WM_MBUTTONUP:
        forwardMouseToTarget(msg, wp, lp);
        return 0;
    case WM_SETCURSOR:
        SetCursor(LoadCursorW(nullptr, MAKEINTRESOURCEW(32512)));
        return TRUE;
    case WM_ERASEBKGND:
        return 1;
    default:
        return DefWindowProcW(hwnd, msg, wp, lp);
    }
}

static void computeClientCrop(HWND target, int texW, int texH, float outCrop[4]) {
    outCrop[0] = 0.0f;
    outCrop[1] = 0.0f;
    outCrop[2] = 1.0f;
    outCrop[3] = 1.0f;
    if (!target || texW <= 0 || texH <= 0) return;

    RECT frameRc{};
    if (FAILED(DwmGetWindowAttribute(target, DWMWA_EXTENDED_FRAME_BOUNDS, &frameRc, sizeof(frameRc)))) {
        if (!GetWindowRect(target, &frameRc)) return;
    }

    RECT clientRc{};
    if (!GetClientRect(target, &clientRc)) return;

    POINT tl{ clientRc.left, clientRc.top };
    POINT br{ clientRc.right, clientRc.bottom };
    ClientToScreen(target, &tl);
    ClientToScreen(target, &br);

    int offX = tl.x - frameRc.left;
    int offY = tl.y - frameRc.top;
    int cw   = br.x - tl.x;
    int ch   = br.y - tl.y;

    if (offX < 0) offX = 0;
    if (offY < 0) offY = 0;
    if (cw <= 0 || ch <= 0) return;
    if (offX + cw > texW) cw = texW - offX;
    if (offY + ch > texH) ch = texH - offY;
    if (cw <= 0 || ch <= 0) return;

    outCrop[0] = static_cast<float>(offX) / static_cast<float>(texW);
    outCrop[1] = static_cast<float>(offY) / static_cast<float>(texH);
    outCrop[2] = static_cast<float>(cw)   / static_cast<float>(texW);
    outCrop[3] = static_cast<float>(ch)   / static_cast<float>(texH);
}

static void renderThreadMain(HWND targetHwnd) {
    winrt::init_apartment(winrt::apartment_type::multi_threaded);

    HWND overlayHwnd = nullptr;
    ID3D11Device*           d3dDev   = nullptr;
    ID3D11DeviceContext*    d3dCtx   = nullptr;
    IDXGISwapChain1*        swapChain = nullptr;
    ID3D11RenderTargetView* rtv      = nullptr;
    ID3D11VertexShader*     vs       = nullptr;
    ID3D11PixelShader*      ps       = nullptr;
    ID3D11Buffer*           cb       = nullptr;
    ID3D11SamplerState*     samLin   = nullptr;
    ID3D11SamplerState*     samPt    = nullptr;

    auto cleanup = [&]() {
        if (samPt)    { samPt->Release(); samPt = nullptr; }
        if (samLin)   { samLin->Release(); samLin = nullptr; }
        if (cb)       { cb->Release(); cb = nullptr; }
        if (ps)       { ps->Release(); ps = nullptr; }
        if (vs)       { vs->Release(); vs = nullptr; }
        if (rtv)      { rtv->Release(); rtv = nullptr; }
        if (swapChain){ swapChain->Release(); swapChain = nullptr; }
        if (d3dCtx)   { d3dCtx->Release(); d3dCtx = nullptr; }
        if (d3dDev)   { d3dDev->Release(); d3dDev = nullptr; }
        if (overlayHwnd) {
            DestroyWindow(overlayHwnd);
            overlayHwnd = nullptr;
            g_state.overlayHwnd = nullptr;
        }
        winrt::uninit_apartment();
    };

    try {
        // 1. Find target monitor bounds
        HMONITOR hMon = MonitorFromWindow(targetHwnd, MONITOR_DEFAULTTONEAREST);
        MONITORINFO mi{};
        mi.cbSize = sizeof(mi);
        if (!GetMonitorInfoW(hMon, &mi)) {
            setError("GetMonitorInfoW failed");
            g_state.running = false;
            cleanup();
            return;
        }
        int monX = mi.rcMonitor.left;
        int monY = mi.rcMonitor.top;
        int monW = mi.rcMonitor.right - mi.rcMonitor.left;
        int monH = mi.rcMonitor.bottom - mi.rcMonitor.top;

        // 2. Register & create borderless topmost non-activating overlay window
        const wchar_t* kCls = L"SSF2UpscalerOverlayWnd";
        WNDCLASSEXW wc{};
        wc.cbSize        = sizeof(wc);
        wc.lpfnWndProc   = overlayWndProc;
        wc.hInstance     = g_hInst;
        wc.lpszClassName = kCls;
        RegisterClassExW(&wc);

        overlayHwnd = CreateWindowExW(
            WS_EX_TOPMOST | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW,
            kCls, L"SSF2 GPU Upscaler",
            WS_POPUP,
            monX, monY, monW, monH,
            nullptr, nullptr, g_hInst, nullptr);

        if (!overlayHwnd) {
            setError("CreateWindowExW failed");
            g_state.running = false;
            cleanup();
            return;
        }
        g_state.overlayHwnd = overlayHwnd;

        // 3. Create D3D11 device + SwapChain1
        D3D_FEATURE_LEVEL flOut{};
        HRESULT hr = D3D11CreateDevice(
            nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr,
            D3D11_CREATE_DEVICE_BGRA_SUPPORT,
            nullptr, 0, D3D11_SDK_VERSION,
            &d3dDev, &flOut, &d3dCtx);
        if (FAILED(hr)) {
            setError("D3D11CreateDevice failed");
            g_state.running = false;
            cleanup();
            return;
        }

        IDXGIDevice* dxgiDev = nullptr;
        hr = d3dDev->QueryInterface(__uuidof(IDXGIDevice), reinterpret_cast<void**>(&dxgiDev));
        IDXGIAdapter* adapter = nullptr;
        if (SUCCEEDED(hr)) hr = dxgiDev->GetAdapter(&adapter);
        IDXGIFactory2* factory = nullptr;
        if (SUCCEEDED(hr)) hr = adapter->GetParent(__uuidof(IDXGIFactory2), reinterpret_cast<void**>(&factory));
        if (adapter) adapter->Release();

        if (FAILED(hr) || !factory) {
            if (dxgiDev) dxgiDev->Release();
            setError("DXGI factory failed");
            g_state.running = false;
            cleanup();
            return;
        }

        DXGI_SWAP_CHAIN_DESC1 scd{};
        scd.Width       = static_cast<UINT>(monW);
        scd.Height      = static_cast<UINT>(monH);
        scd.Format      = DXGI_FORMAT_B8G8R8A8_UNORM;
        scd.SampleDesc.Count = 1;
        scd.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
        scd.BufferCount = 2;
        scd.SwapEffect  = DXGI_SWAP_EFFECT_FLIP_DISCARD;

        hr = factory->CreateSwapChainForHwnd(d3dDev, overlayHwnd, &scd, nullptr, nullptr, &swapChain);
        if (FAILED(hr)) {
            // Fallback for older Win10
            scd.SwapEffect = DXGI_SWAP_EFFECT_DISCARD;
            hr = factory->CreateSwapChainForHwnd(d3dDev, overlayHwnd, &scd, nullptr, nullptr, &swapChain);
        }
        factory->MakeWindowAssociation(overlayHwnd, DXGI_MWA_NO_ALT_ENTER);
        factory->Release();

        if (FAILED(hr)) {
            dxgiDev->Release();
            setError("CreateSwapChainForHwnd failed");
            g_state.running = false;
            cleanup();
            return;
        }

        ID3D11Texture2D* backBuf = nullptr;
        hr = swapChain->GetBuffer(0, __uuidof(ID3D11Texture2D), reinterpret_cast<void**>(&backBuf));
        if (SUCCEEDED(hr)) {
            hr = d3dDev->CreateRenderTargetView(backBuf, nullptr, &rtv);
            backBuf->Release();
        }
        if (FAILED(hr)) {
            dxgiDev->Release();
            setError("CreateRenderTargetView failed");
            g_state.running = false;
            cleanup();
            return;
        }

        // 4. Compile VS & PS
        ID3DBlob* vsBlob = nullptr;
        ID3DBlob* psBlob = nullptr;
        ID3DBlob* errBlob = nullptr;
        hr = D3DCompile(kVS, strlen(kVS), "vs", nullptr, nullptr, "main", "vs_4_0", 0, 0, &vsBlob, &errBlob);
        if (FAILED(hr)) {
            if (errBlob) { setError(std::string("VS: ") + static_cast<const char*>(errBlob->GetBufferPointer())); errBlob->Release(); }
            dxgiDev->Release();
            g_state.running = false;
            cleanup();
            return;
        }
        hr = D3DCompile(kPS, strlen(kPS), "ps", nullptr, nullptr, "main", "ps_4_0", 0, 0, &psBlob, &errBlob);
        if (FAILED(hr)) {
            if (errBlob) { setError(std::string("PS: ") + static_cast<const char*>(errBlob->GetBufferPointer())); errBlob->Release(); }
            vsBlob->Release();
            dxgiDev->Release();
            g_state.running = false;
            cleanup();
            return;
        }
        d3dDev->CreateVertexShader(vsBlob->GetBufferPointer(), vsBlob->GetBufferSize(), nullptr, &vs);
        d3dDev->CreatePixelShader(psBlob->GetBufferPointer(), psBlob->GetBufferSize(), nullptr, &ps);
        vsBlob->Release();
        psBlob->Release();

        D3D11_BUFFER_DESC cbd{};
        cbd.ByteWidth = sizeof(ShaderParams);
        cbd.Usage     = D3D11_USAGE_DYNAMIC;
        cbd.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
        cbd.CPUAccessFlags = D3D11_CPU_ACCESS_WRITE;
        d3dDev->CreateBuffer(&cbd, nullptr, &cb);

        D3D11_SAMPLER_DESC sd{};
        sd.AddressU = D3D11_TEXTURE_ADDRESS_CLAMP;
        sd.AddressV = D3D11_TEXTURE_ADDRESS_CLAMP;
        sd.AddressW = D3D11_TEXTURE_ADDRESS_CLAMP;
        sd.Filter   = D3D11_FILTER_MIN_MAG_MIP_LINEAR;
        d3dDev->CreateSamplerState(&sd, &samLin);
        sd.Filter   = D3D11_FILTER_MIN_MAG_MIP_POINT;
        d3dDev->CreateSamplerState(&sd, &samPt);

        // 5. Start Windows.Graphics.Capture for targetHwnd
        winrt::com_ptr<IInspectable> inspectableDevice;
        hr = CreateDirect3D11DeviceFromDXGIDevice(dxgiDev, inspectableDevice.put());
        dxgiDev->Release();
        if (FAILED(hr)) {
            setError("CreateDirect3D11DeviceFromDXGIDevice failed");
            g_state.running = false;
            cleanup();
            return;
        }
        auto winrtDevice = inspectableDevice.as<winrt::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice>();

        auto interop = winrt::get_activation_factory<
            winrt::Windows::Graphics::Capture::GraphicsCaptureItem,
            IGraphicsCaptureItemInterop>();

        winrt::Windows::Graphics::Capture::GraphicsCaptureItem item{ nullptr };
        hr = interop->CreateForWindow(
            targetHwnd,
            winrt::guid_of<ABI::Windows::Graphics::Capture::IGraphicsCaptureItem>(),
            winrt::put_abi(item));
        if (FAILED(hr) || !item) {
            setError("WGC CreateForWindow failed");
            g_state.running = false;
            cleanup();
            return;
        }

        auto capSize = item.Size();
        auto framePool = winrt::Windows::Graphics::Capture::Direct3D11CaptureFramePool::CreateFreeThreaded(
            winrtDevice,
            winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized,
            2,
            capSize);
        auto session = framePool.CreateCaptureSession(item);
        try { session.IsCursorCaptureEnabled(false); } catch (...) {}
        try {
            winrt::Windows::Graphics::Capture::GraphicsCaptureAccess::RequestAccessAsync(
                winrt::Windows::Graphics::Capture::GraphicsCaptureAccessKind::Borderless).get();
        } catch (...) {}
        try { session.IsBorderRequired(false); } catch (...) {}
        session.StartCapture();

        ShowWindow(overlayHwnd, SW_SHOWNOACTIVATE);
        SetWindowPos(overlayHwnd, HWND_TOPMOST, monX, monY, monW, monH, SWP_NOACTIVATE | SWP_SHOWWINDOW);
        bool overlayVisible = true;
        {
            char okBuf[160];
            std::snprintf(okBuf, sizeof(okBuf), "OK mon=%dx%d cap=%dx%d hwnd=%p", monW, monH, capSize.Width, capSize.Height, (void*)targetHwnd);
            setError(okBuf);
        }

        // 6. Main render loop
        while (g_state.running.load()) {
            // Pump overlay messages
            MSG msg{};
            while (PeekMessageW(&msg, overlayHwnd, 0, 0, PM_REMOVE)) {
                TranslateMessage(&msg);
                DispatchMessageW(&msg);
            }

            if (!IsWindow(targetHwnd)) {
                g_state.running = false;
                break;
            }

            // Auto-hide on Alt+Tab / focus loss (check process ID so AIR child windows don't trigger false hide)
            HWND fg = GetForegroundWindow();
            DWORD fgPid = 0;
            if (fg) GetWindowThreadProcessId(fg, &fgPid);
            bool shouldShow = (fgPid == GetCurrentProcessId()) && !IsIconic(targetHwnd);
            if (shouldShow != overlayVisible) {
                ShowWindow(overlayHwnd, shouldShow ? SW_SHOWNOACTIVATE : SW_HIDE);
                overlayVisible = shouldShow;
            }
            if (!overlayVisible) {
                Sleep(16);
                continue;
            }

            auto frame = framePool.TryGetNextFrame();
            if (!frame) {
                Sleep(2);
                continue;
            }

            auto contentSize = frame.ContentSize();
            if (contentSize.Width != capSize.Width || contentSize.Height != capSize.Height) {
                capSize = contentSize;
                if (capSize.Width > 0 && capSize.Height > 0) {
                    framePool.Recreate(
                        winrtDevice,
                        winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized,
                        2, capSize);
                }
            }

            auto surface = frame.Surface();
            auto access = surface.as<Windows::Graphics::DirectX::Direct3D11::IDirect3DDxgiInterfaceAccess>();
            ID3D11Texture2D* srcTex = nullptr;
            if (SUCCEEDED(access->GetInterface(__uuidof(ID3D11Texture2D), reinterpret_cast<void**>(&srcTex))) && srcTex) {
                D3D11_TEXTURE2D_DESC td{};
                srcTex->GetDesc(&td);

                ID3D11ShaderResourceView* srv = nullptr;
                if (SUCCEEDED(d3dDev->CreateShaderResourceView(srcTex, nullptr, &srv)) && srv) {
                    float crop[4];
                    computeClientCrop(targetHwnd, static_cast<int>(td.Width), static_cast<int>(td.Height), crop);

                    // Compute aspect-preserving letterbox viewport on monitor
                    float srcW = crop[2] * static_cast<float>(td.Width);
                    float srcH = crop[3] * static_cast<float>(td.Height);
                    float srcAspect = (srcH > 1.0f) ? (srcW / srcH) : (16.0f / 9.0f);
                    float monAspect = static_cast<float>(monW) / static_cast<float>(monH);

                    float dstW = static_cast<float>(monW);
                    float dstH = static_cast<float>(monH);
                    float dstX = 0.0f;
                    float dstY = 0.0f;
                    if (monAspect > srcAspect) {
                        dstW = dstH * srcAspect;
                        dstX = (static_cast<float>(monW) - dstW) * 0.5f;
                    } else {
                        dstH = dstW / srcAspect;
                        dstY = (static_cast<float>(monH) - dstH) * 0.5f;
                    }

                    g_state.vpX = static_cast<int>(dstX);
                    g_state.vpY = static_cast<int>(dstY);
                    g_state.vpW = static_cast<int>(dstW);
                    g_state.vpH = static_cast<int>(dstH);

                    const float clearCol[4] = { 0.0f, 0.0f, 0.0f, 1.0f };
                    d3dCtx->OMSetRenderTargets(1, &rtv, nullptr);
                    d3dCtx->ClearRenderTargetView(rtv, clearCol);

                    D3D11_VIEWPORT vp{};
                    vp.TopLeftX = dstX;
                    vp.TopLeftY = dstY;
                    vp.Width    = dstW;
                    vp.Height   = dstH;
                    vp.MaxDepth = 1.0f;
                    d3dCtx->RSSetViewports(1, &vp);

                    D3D11_MAPPED_SUBRESOURCE mapped{};
                    if (SUCCEEDED(d3dCtx->Map(cb, 0, D3D11_MAP_WRITE_DISCARD, 0, &mapped))) {
                        auto* p = reinterpret_cast<ShaderParams*>(mapped.pData);
                        p->uvCrop[0] = crop[0];
                        p->uvCrop[1] = crop[1];
                        p->uvCrop[2] = crop[2];
                        p->uvCrop[3] = crop[3];
                        p->texInfo[0] = static_cast<float>(td.Width);
                        p->texInfo[1] = static_cast<float>(td.Height);
                        p->texInfo[2] = dstW;
                        p->texInfo[3] = dstH;
                        p->modeParams[0] = static_cast<float>(g_state.mode.load());
                        p->modeParams[1] = 0.18f; // RCAS sharpness
                        p->modeParams[2] = 0.0f;
                        p->modeParams[3] = 0.0f;
                        d3dCtx->Unmap(cb, 0);
                    }

                    ID3D11SamplerState* sams[2] = { samLin, samPt };
                    d3dCtx->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
                    d3dCtx->IASetInputLayout(nullptr);
                    d3dCtx->VSSetShader(vs, nullptr, 0);
                    d3dCtx->PSSetShader(ps, nullptr, 0);
                    d3dCtx->PSSetConstantBuffers(0, 1, &cb);
                    d3dCtx->PSSetSamplers(0, 2, sams);
                    d3dCtx->PSSetShaderResources(0, 1, &srv);
                    d3dCtx->Draw(3, 0);

                    ID3D11ShaderResourceView* nullSrv[1] = { nullptr };
                    d3dCtx->PSSetShaderResources(0, 1, nullSrv);
                    srv->Release();
                }
                srcTex->Release();
            }

            swapChain->Present(1, 0);
            frame.Close();
        }

        session.Close();
        framePool.Close();
    } catch (const winrt::hresult_error& e) {
        char buf[256];
        std::snprintf(buf, sizeof(buf), "WinRT hr=0x%08X", static_cast<unsigned>(e.code()));
        setError(buf);
        g_state.running = false;
    } catch (...) {
        setError("Unknown exception in upscaler thread");
        g_state.running = false;
    }

    cleanup();
}

static void stopUpscalerInternal() {
    g_state.running = false;
    if (g_state.worker.joinable()) {
        g_state.worker.join();
    }
    g_state.targetHwnd = nullptr;
}

// ============================================================================
// FRE Exported Functions
// ============================================================================
static FREObject fnIsSupported(FREContext, void*, uint32_t, FREObject*) {
    resolveFRE();
    bool ok = false;
    // Run WinRT check on a short MTA thread so we never alter AIR's main-thread COM apartment
    std::thread([&ok]() {
        try {
            winrt::init_apartment(winrt::apartment_type::multi_threaded);
            ok = winrt::Windows::Graphics::Capture::GraphicsCaptureSession::IsSupported();
            winrt::uninit_apartment();
        } catch (...) {
            ok = false;
        }
    }).join();
    return makeBool(ok);
}

static FREObject fnStart(FREContext, void*, uint32_t argc, FREObject argv[]) {
    resolveFRE();
    if (argc >= 1 && pFREGetObjectAsInt32) {
        int32_t m = 0;
        if (pFREGetObjectAsInt32(argv[0], &m) == FRE_OK) {
            g_state.mode = m;
        }
    }
    if (g_state.running.load()) {
        return makeBool(true);
    }
    stopUpscalerInternal();

    HWND target = findAirMainWindow();
    if (!target) {
        setError("Could not locate SSF2 AIR window");
        return makeBool(false);
    }
    g_state.targetHwnd = target;
    g_state.running = true;
    g_state.worker = std::thread(renderThreadMain, target);
    return makeBool(true);
}

static FREObject fnStop(FREContext, void*, uint32_t, FREObject*) {
    resolveFRE();
    stopUpscalerInternal();
    return makeBool(true);
}

static FREObject fnSetMode(FREContext, void*, uint32_t argc, FREObject argv[]) {
    resolveFRE();
    if (argc >= 1 && pFREGetObjectAsInt32) {
        int32_t m = 0;
        if (pFREGetObjectAsInt32(argv[0], &m) == FRE_OK) {
            g_state.mode = m;
            return makeBool(true);
        }
    }
    return makeBool(false);
}

static FREObject fnIsActive(FREContext, void*, uint32_t, FREObject*) {
    resolveFRE();
    return makeBool(g_state.running.load());
}

static FREObject fnGetLastError(FREContext, void*, uint32_t, FREObject*) {
    resolveFRE();
    std::lock_guard<std::mutex> lk(g_state.mtx);
    return makeString(g_state.lastError);
}

#include "Mp4Recorder.h"
#include "Mp4CoverArt.h"

static FREObject fnStartRecording(FREContext, void*, uint32_t argc, FREObject argv[]) {
    resolveFRE();
    if (argc < 1 || !pFREGetObjectAsUTF8) return makeBool(false);
    uint32_t len = 0;
    const uint8_t* ptr = nullptr;
    if (pFREGetObjectAsUTF8(argv[0], &len, &ptr) != FRE_OK || !ptr || len == 0) {
        setRecError("Invalid output path");
        return makeBool(false);
    }
    std::string outPath(reinterpret_cast<const char*>(ptr), len);
    int32_t fps = 30;
    if (argc >= 2 && pFREGetObjectAsInt32) {
        pFREGetObjectAsInt32(argv[1], &fps);
    }
    int32_t bitrateKbps = 520;
    if (argc >= 3 && pFREGetObjectAsInt32) {
        pFREGetObjectAsInt32(argv[2], &bitrateKbps);
    }
    int32_t showBorder = 0;
    if (argc >= 4 && pFREGetObjectAsInt32) {
        pFREGetObjectAsInt32(argv[3], &showBorder);
    }
    stopRecordingInternal();
    HWND target = findAirMainWindow();
    if (!target) {
        setRecError("Could not locate SSF2 AIR window");
        return makeBool(false);
    }
    g_rec.running = true;
    g_rec.worker = std::thread(recordThreadMain, target, outPath, static_cast<int>(fps), static_cast<int>(bitrateKbps), showBorder != 0);
    return makeBool(true);
}

static FREObject fnStopRecording(FREContext, void*, uint32_t, FREObject*) {
    resolveFRE();
    stopRecordingInternal();
    return makeBool(true);
}

static FREObject fnIsRecording(FREContext, void*, uint32_t, FREObject*) {
    resolveFRE();
    return makeBool(g_rec.running.load());
}

static FREObject fnGetRecordInfo(FREContext, void*, uint32_t, FREObject*) {
    resolveFRE();
    std::lock_guard<std::mutex> lk(g_rec.mtx);
    char buf[256];
    std::snprintf(buf, sizeof(buf), "%s (frames=%d)", g_rec.lastError.c_str(), g_rec.framesWritten.load());
    return makeString(buf);
}

static FREObject fnEmbedCoverArt(FREContext, void*, uint32_t argc, FREObject argv[]) {
    resolveFRE();
    if (argc < 2 || !pFREGetObjectAsUTF8) return makeBool(false);
    uint32_t l1 = 0, l2 = 0;
    const uint8_t* p1 = nullptr;
    const uint8_t* p2 = nullptr;
    if (pFREGetObjectAsUTF8(argv[0], &l1, &p1) != FRE_OK || !p1 || l1 == 0) return makeBool(false);
    if (pFREGetObjectAsUTF8(argv[1], &l2, &p2) != FRE_OK || !p2 || l2 == 0) return makeBool(false);
    std::string mp4Path(reinterpret_cast<const char*>(p1), l1);
    std::string imgPath(reinterpret_cast<const char*>(p2), l2);
    bool isPng = (imgPath.size() >= 4 && (imgPath.substr(imgPath.size() - 4) == ".png" || imgPath.substr(imgPath.size() - 4) == ".PNG"));
    bool ok = embedMp4CoverArt(mp4Path, imgPath, isPng);
    return makeBool(ok);
}

static FRENamedFunction g_funcs[] = {
    { reinterpret_cast<const uint8_t*>("isSupported"),    nullptr, fnIsSupported    },
    { reinterpret_cast<const uint8_t*>("start"),          nullptr, fnStart          },
    { reinterpret_cast<const uint8_t*>("stop"),           nullptr, fnStop           },
    { reinterpret_cast<const uint8_t*>("setMode"),        nullptr, fnSetMode        },
    { reinterpret_cast<const uint8_t*>("isActive"),       nullptr, fnIsActive       },
    { reinterpret_cast<const uint8_t*>("getLastError"),   nullptr, fnGetLastError   },
    { reinterpret_cast<const uint8_t*>("startRecording"), nullptr, fnStartRecording },
    { reinterpret_cast<const uint8_t*>("stopRecording"),  nullptr, fnStopRecording  },
    { reinterpret_cast<const uint8_t*>("isRecording"),    nullptr, fnIsRecording    },
    { reinterpret_cast<const uint8_t*>("getRecordInfo"),  nullptr, fnGetRecordInfo  },
    { reinterpret_cast<const uint8_t*>("embedCoverArt"),  nullptr, fnEmbedCoverArt  }
};

static void contextInitializer(
    void*, const uint8_t*, FREContext,
    uint32_t* numFunctionsToSet,
    const FRENamedFunction** functionsToSet)
{
    resolveFRE();
    *numFunctionsToSet = static_cast<uint32_t>(sizeof(g_funcs) / sizeof(g_funcs[0]));
    *functionsToSet = g_funcs;
}

static void contextFinalizer(FREContext) {
    stopRecordingInternal();
    stopUpscalerInternal();
}

extern "C" {

__declspec(dllexport) void FREExtensionInitializer(
    void** extDataToSet,
    FREContextInitializer* ctxInitializerToSet,
    FREContextFinalizer* ctxFinalizerToSet)
{
    resolveFRE();
    *extDataToSet = nullptr;
    *ctxInitializerToSet = contextInitializer;
    *ctxFinalizerToSet = contextFinalizer;
}

__declspec(dllexport) void FREExtensionFinalizer(void*) {
    stopRecordingInternal();
    stopUpscalerInternal();
}

} // extern "C"

BOOL WINAPI DllMain(HINSTANCE hInst, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        g_hInst = hInst;
        DisableThreadLibraryCalls(hInst);
    } else if (reason == DLL_PROCESS_DETACH) {
        g_state.running = false;
    }
    return TRUE;
}
