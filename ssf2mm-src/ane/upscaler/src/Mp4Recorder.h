#pragma once
// Mp4Recorder.h — Background Windows.Graphics.Capture + Media Foundation H.264/AAC MP4 Recorder.
// Runs completely on its own background thread (0ms added to Flash/AIR main thread).

#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <mferror.h>
#include <codecapi.h>
#include <mmdeviceapi.h>
#include <audioclient.h>

#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

#pragma comment(lib, "mfplat.lib")
#pragma comment(lib, "mfreadwrite.lib")
#pragma comment(lib, "mfuuid.lib")
#pragma comment(lib, "ole32.lib")

struct Mp4RecorderState {
    std::mutex        mtx;
    std::atomic<bool> running{false};
    std::thread       worker;
    std::string       lastError;
    std::atomic<int>  framesWritten{0};
};

static Mp4RecorderState g_rec;

static void setRecError(const std::string& msg) {
    std::lock_guard<std::mutex> lk(g_rec.mtx);
    g_rec.lastError = msg;
}

static std::wstring utf8ToWide(const std::string& s) {
    if (s.empty()) return std::wstring();
    int len = MultiByteToWideChar(CP_UTF8, 0, s.c_str(), static_cast<int>(s.size()), nullptr, 0);
    std::wstring w(len, L'\0');
    MultiByteToWideChar(CP_UTF8, 0, s.c_str(), static_cast<int>(s.size()), &w[0], len);
    return w;
}

static void computeClientRectInTex(HWND target, int texW, int texH, int& outOffX, int& outOffY, int& outW, int& outH) {
    outOffX = 0; outOffY = 0; outW = texW; outH = texH;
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

    int ox = tl.x - frameRc.left;
    int oy = tl.y - frameRc.top;
    int cw = br.x - tl.x;
    int ch = br.y - tl.y;
    if (ox < 0) ox = 0;
    if (oy < 0) oy = 0;
    if (cw <= 0 || ch <= 0) return;
    if (ox + cw > texW) cw = texW - ox;
    if (oy + ch > texH) ch = texH - oy;
    if (cw < 16 || ch < 16) return;

    outOffX = ox;
    outOffY = oy;
    outW = cw;
    outH = ch;
}

static const char* kRecVS = R"(
struct VSOut { float4 pos : SV_Position; float2 uv : TEXCOORD0; };
VSOut main(uint id : SV_VertexID) {
    VSOut o;
    float2 p = float2((id << 1) & 2, id & 2);
    o.pos = float4(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0, 0.0, 1.0);
    o.uv  = p;
    return o;
}
)";

static const char* kRecPS = R"(
Texture2D    srcTex    : register(t0);
SamplerState samLinear : register(s0);
cbuffer CropCB : register(b0) { float4 uvCrop; };
float4 main(float4 pos : SV_Position, float2 uv : TEXCOORD0) : SV_Target {
    return float4(srcTex.Sample(samLinear, uvCrop.xy + uv * uvCrop.zw).rgb, 1.0);
}
)";

static void recordThreadMain(HWND targetHwnd, std::string outPathUtf8, int targetFps, int videoBitrateKbps, bool showBorder) {
    SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_BELOW_NORMAL);
    winrt::init_apartment(winrt::apartment_type::multi_threaded);
    bool mfInit = SUCCEEDED(MFStartup(MF_VERSION));

    ID3D11Device*           d3dDev   = nullptr;
    ID3D11DeviceContext*    d3dCtx   = nullptr;
    ID3D11Texture2D*        rtTex    = nullptr;
    ID3D11RenderTargetView* rtView   = nullptr;
    ID3D11Texture2D*        staging  = nullptr;
    ID3D11VertexShader*     recVS    = nullptr;
    ID3D11PixelShader*      recPS    = nullptr;
    ID3D11Buffer*           recCB    = nullptr;
    ID3D11SamplerState*     recSam   = nullptr;
    IMFSinkWriter*          writer   = nullptr;

    // Optional WASAPI loopback audio
    IMMDeviceEnumerator* devEnum  = nullptr;
    IMMDevice*           audioDev = nullptr;
    IAudioClient*        audioCli = nullptr;
    IAudioCaptureClient* audioCap = nullptr;
    WAVEFORMATEX*        mixFmt   = nullptr;
    bool                 hasAudio = false;
    DWORD                videoIdx = 0;
    DWORD                audioIdx = 0;
    bool                 writerBegun = false;

    auto cleanup = [&]() {
        if (audioCli) { audioCli->Stop(); }
        if (writer) {
            if (writerBegun) {
                writer->Finalize();
            }
            writer->Release();
            writer = nullptr;
        }
        if (audioCap) { audioCap->Release(); audioCap = nullptr; }
        if (audioCli) { audioCli->Release(); audioCli = nullptr; }
        if (audioDev) { audioDev->Release(); audioDev = nullptr; }
        if (devEnum)  { devEnum->Release();  devEnum = nullptr; }
        if (mixFmt)   { CoTaskMemFree(mixFmt); mixFmt = nullptr; }
        if (recSam)   { recSam->Release();  recSam = nullptr; }
        if (recCB)    { recCB->Release();   recCB = nullptr; }
        if (recPS)    { recPS->Release();   recPS = nullptr; }
        if (recVS)    { recVS->Release();   recVS = nullptr; }
        if (rtView)   { rtView->Release();  rtView = nullptr; }
        if (rtTex)    { rtTex->Release();   rtTex = nullptr; }
        if (staging)  { staging->Release(); staging = nullptr; }
        if (d3dCtx)   { d3dCtx->Release();   d3dCtx = nullptr; }
        if (d3dDev)   { d3dDev->Release();   d3dDev = nullptr; }
        if (mfInit)   { MFShutdown(); }
        winrt::uninit_apartment();
    };

    if (!mfInit) {
        setRecError("MFStartup failed");
        g_rec.running = false;
        cleanup();
        return;
    }

    try {
        if (targetFps < 15) targetFps = 30;
        if (targetFps > 60) targetFps = 60;
        if (videoBitrateKbps < 200) videoBitrateKbps = 700; // Discord Standard default (~6x more bits/pixel at 640x360)
        if (videoBitrateKbps > 12000) videoBitrateKbps = 12000;
        UINT32 audioBytesPerSec = (videoBitrateKbps <= 900) ? 12000 : 24000; // 96 kbps AAC for Discord, 192 kbps for High

        // 1. D3D11 device for WGC
        D3D_FEATURE_LEVEL flOut{};
        HRESULT hr = D3D11CreateDevice(
            nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr,
            D3D11_CREATE_DEVICE_BGRA_SUPPORT,
            nullptr, 0, D3D11_SDK_VERSION,
            &d3dDev, &flOut, &d3dCtx);
        if (FAILED(hr)) {
            setRecError("Recorder D3D11CreateDevice failed");
            g_rec.running = false;
            cleanup();
            return;
        }

        IDXGIDevice* dxgiDev = nullptr;
        hr = d3dDev->QueryInterface(__uuidof(IDXGIDevice), reinterpret_cast<void**>(&dxgiDev));
        winrt::com_ptr<IInspectable> inspectableDev;
        if (SUCCEEDED(hr)) hr = CreateDirect3D11DeviceFromDXGIDevice(dxgiDev, inspectableDev.put());
        if (dxgiDev) dxgiDev->Release();
        if (FAILED(hr)) {
            setRecError("Recorder CreateDirect3D11DeviceFromDXGIDevice failed");
            g_rec.running = false;
            cleanup();
            return;
        }
        auto winrtDev = inspectableDev.as<winrt::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice>();

        // 2. WGC CaptureItem for targetHwnd
        auto interop = winrt::get_activation_factory<
            winrt::Windows::Graphics::Capture::GraphicsCaptureItem,
            IGraphicsCaptureItemInterop>();
        winrt::Windows::Graphics::Capture::GraphicsCaptureItem item{ nullptr };
        hr = interop->CreateForWindow(
            targetHwnd,
            winrt::guid_of<ABI::Windows::Graphics::Capture::IGraphicsCaptureItem>(),
            winrt::put_abi(item));
        if (FAILED(hr) || !item) {
            setRecError("Recorder WGC CreateForWindow failed");
            g_rec.running = false;
            cleanup();
            return;
        }

        auto capSize = item.Size();
        auto framePool = winrt::Windows::Graphics::Capture::Direct3D11CaptureFramePool::CreateFreeThreaded(
            winrtDev,
            winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized,
            2, capSize);
        auto session = framePool.CreateCaptureSession(item);
        try { session.IsCursorCaptureEnabled(false); } catch (...) {}
        if (!showBorder) {
            try {
                winrt::Windows::Graphics::Capture::GraphicsCaptureAccess::RequestAccessAsync(
                    winrt::Windows::Graphics::Capture::GraphicsCaptureAccessKind::Borderless).get();
            } catch (...) {}
        }
        try { session.IsBorderRequired(showBorder); } catch (...) {}
        session.StartCapture();

        // Wait up to 2s for first frame to know exact cropped video dimensions
        winrt::Windows::Graphics::Capture::Direct3D11CaptureFrame firstFrame{ nullptr };
        for (int tries = 0; tries < 200 && g_rec.running.load(); tries++) {
            firstFrame = framePool.TryGetNextFrame();
            if (firstFrame) break;
            Sleep(10);
        }
        if (!firstFrame) {
            session.Close();
            framePool.Close();
            setRecError("Timed out waiting for first WGC frame");
            g_rec.running = false;
            cleanup();
            return;
        }

        int offX = 0, offY = 0, encW = 640, encH = 360;
        {
            auto surf = firstFrame.Surface();
            auto acc  = surf.as<Windows::Graphics::DirectX::Direct3D11::IDirect3DDxgiInterfaceAccess>();
            ID3D11Texture2D* t0 = nullptr;
            if (SUCCEEDED(acc->GetInterface(__uuidof(ID3D11Texture2D), reinterpret_cast<void**>(&t0))) && t0) {
                D3D11_TEXTURE2D_DESC td{};
                t0->GetDesc(&td);
                computeClientRectInTex(targetHwnd, static_cast<int>(td.Width), static_cast<int>(td.Height), offX, offY, encW, encH);
                t0->Release();
            }
        }
        firstFrame.Close();

        // Discord mode (<=900 kbps): downscale to native 640x360 for ~6x higher bits/pixel sharpness.
        // High mode (901..4999 kbps): cap at 1280x720.
        // Max mode (>=5000 kbps): keep full native window resolution (no cap).
        if (videoBitrateKbps <= 900) {
            encW = 640;
            encH = 360;
        } else if (videoBitrateKbps < 5000 && (encW > 1280 || encH > 720)) {
            float sc = std::min(1280.0f / static_cast<float>(encW), 720.0f / static_cast<float>(encH));
            encW = static_cast<int>(encW * sc);
            encH = static_cast<int>(encH * sc);
        }

        // H.264 requires even width & height
        encW &= ~1;
        encH &= ~1;
        if (encW < 64) encW = 64;
        if (encH < 64) encH = 64;

        // 3. Create GPU render target (for clean downscale/crop) + staging texture (encW x encH BGRA)
        D3D11_TEXTURE2D_DESC rtDesc{};
        rtDesc.Width     = static_cast<UINT>(encW);
        rtDesc.Height    = static_cast<UINT>(encH);
        rtDesc.MipLevels = 1;
        rtDesc.ArraySize = 1;
        rtDesc.Format    = DXGI_FORMAT_B8G8R8A8_UNORM;
        rtDesc.SampleDesc.Count = 1;
        rtDesc.Usage     = D3D11_USAGE_DEFAULT;
        rtDesc.BindFlags = D3D11_BIND_RENDER_TARGET;
        hr = d3dDev->CreateTexture2D(&rtDesc, nullptr, &rtTex);
        if (SUCCEEDED(hr)) hr = d3dDev->CreateRenderTargetView(rtTex, nullptr, &rtView);

        ID3DBlob* vsB = nullptr;
        ID3DBlob* psB = nullptr;
        if (SUCCEEDED(hr)) hr = D3DCompile(kRecVS, strlen(kRecVS), "rvs", nullptr, nullptr, "main", "vs_4_0", 0, 0, &vsB, nullptr);
        if (SUCCEEDED(hr)) hr = D3DCompile(kRecPS, strlen(kRecPS), "rps", nullptr, nullptr, "main", "ps_4_0", 0, 0, &psB, nullptr);
        if (SUCCEEDED(hr)) {
            d3dDev->CreateVertexShader(vsB->GetBufferPointer(), vsB->GetBufferSize(), nullptr, &recVS);
            d3dDev->CreatePixelShader(psB->GetBufferPointer(), psB->GetBufferSize(), nullptr, &recPS);
        }
        if (vsB) vsB->Release();
        if (psB) psB->Release();

        D3D11_BUFFER_DESC cbd{};
        cbd.ByteWidth = 16;
        cbd.Usage = D3D11_USAGE_DYNAMIC;
        cbd.BindFlags = D3D11_BIND_CONSTANT_BUFFER;
        cbd.CPUAccessFlags = D3D11_CPU_ACCESS_WRITE;
        if (SUCCEEDED(hr)) hr = d3dDev->CreateBuffer(&cbd, nullptr, &recCB);

        D3D11_SAMPLER_DESC sdesc{};
        sdesc.AddressU = D3D11_TEXTURE_ADDRESS_CLAMP;
        sdesc.AddressV = D3D11_TEXTURE_ADDRESS_CLAMP;
        sdesc.AddressW = D3D11_TEXTURE_ADDRESS_CLAMP;
        sdesc.Filter   = D3D11_FILTER_MIN_MAG_MIP_LINEAR;
        if (SUCCEEDED(hr)) hr = d3dDev->CreateSamplerState(&sdesc, &recSam);

        D3D11_TEXTURE2D_DESC stDesc{};
        stDesc.Width     = static_cast<UINT>(encW);
        stDesc.Height    = static_cast<UINT>(encH);
        stDesc.MipLevels = 1;
        stDesc.ArraySize = 1;
        stDesc.Format    = DXGI_FORMAT_B8G8R8A8_UNORM;
        stDesc.SampleDesc.Count = 1;
        stDesc.Usage     = D3D11_USAGE_STAGING;
        stDesc.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
        if (SUCCEEDED(hr)) hr = d3dDev->CreateTexture2D(&stDesc, nullptr, &staging);
        if (FAILED(hr)) {
            session.Close(); framePool.Close();
            setRecError("CreateTexture2D/downscale setup failed");
            g_rec.running = false;
            cleanup();
            return;
        }

        // 4. Create IMFSinkWriter with hardware transforms enabled
        IMFAttributes* attrs = nullptr;
        MFCreateAttributes(&attrs, 2);
        if (attrs) {
            attrs->SetUINT32(MF_READWRITE_ENABLE_HARDWARE_TRANSFORMS, TRUE);
            attrs->SetUINT32(MF_LOW_LATENCY, FALSE);
        }
        std::wstring wPath = utf8ToWide(outPathUtf8);
        hr = MFCreateSinkWriterFromURL(wPath.c_str(), nullptr, attrs, &writer);
        if (attrs) attrs->Release();
        if (FAILED(hr) || !writer) {
            session.Close(); framePool.Close();
            char buf[128]; std::snprintf(buf, sizeof(buf), "MFCreateSinkWriterFromURL hr=0x%08X", static_cast<unsigned>(hr));
            setRecError(buf);
            g_rec.running = false;
            cleanup();
            return;
        }

        // 5. Video Stream 0: H.264 High Profile (CABAC + 8x8 transforms for sharp low-bitrate quality)
        IMFMediaType* outVid = nullptr;
        MFCreateMediaType(&outVid);
        outVid->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
        outVid->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_H264);
        outVid->SetUINT32(MF_MT_MPEG2_PROFILE, eAVEncH264VProfile_High);
        outVid->SetUINT32(MF_MT_AVG_BITRATE, static_cast<UINT32>(videoBitrateKbps) * 1000);
        outVid->SetUINT32(MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive);
        MFSetAttributeSize(outVid, MF_MT_FRAME_SIZE, static_cast<UINT32>(encW), static_cast<UINT32>(encH));
        MFSetAttributeRatio(outVid, MF_MT_FRAME_RATE, static_cast<UINT32>(targetFps), 1);
        MFSetAttributeRatio(outVid, MF_MT_PIXEL_ASPECT_RATIO, 1, 1);
        hr = writer->AddStream(outVid, &videoIdx);
        outVid->Release();

        if (SUCCEEDED(hr)) {
            IMFMediaType* inVid = nullptr;
            MFCreateMediaType(&inVid);
            inVid->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
            inVid->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_RGB32);
            inVid->SetUINT32(MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive);
            inVid->SetUINT32(MF_MT_DEFAULT_STRIDE, static_cast<UINT32>(encW * 4)); // positive = top-down
            MFSetAttributeSize(inVid, MF_MT_FRAME_SIZE, static_cast<UINT32>(encW), static_cast<UINT32>(encH));
            MFSetAttributeRatio(inVid, MF_MT_FRAME_RATE, static_cast<UINT32>(targetFps), 1);
            MFSetAttributeRatio(inVid, MF_MT_PIXEL_ASPECT_RATIO, 1, 1);
            hr = writer->SetInputMediaType(videoIdx, inVid, nullptr);
            inVid->Release();
        }
        if (FAILED(hr)) {
            session.Close(); framePool.Close();
            char buf[128]; std::snprintf(buf, sizeof(buf), "Video stream setup hr=0x%08X", static_cast<unsigned>(hr));
            setRecError(buf);
            g_rec.running = false;
            cleanup();
            return;
        }

        // 6. Optional Audio Stream 1: WASAPI loopback -> AAC (graceful fallback if unavailable)
        UINT32 audioSampleRate = 48000;
        UINT32 audioChannels   = 2;
        bool   audioIsFloat    = true;
        UINT32 audioBitsPerSample = 32;
        if (SUCCEEDED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&devEnum))) &&
            SUCCEEDED(devEnum->GetDefaultAudioEndpoint(eRender, eConsole, &audioDev)) &&
            SUCCEEDED(audioDev->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, reinterpret_cast<void**>(&audioCli))) &&
            SUCCEEDED(audioCli->GetMixFormat(&mixFmt)) && mixFmt)
        {
            audioSampleRate = mixFmt->nSamplesPerSec;
            audioChannels   = (mixFmt->nChannels >= 2) ? 2 : 1;
            audioBitsPerSample = mixFmt->wBitsPerSample;
            audioIsFloat = (mixFmt->wFormatTag == WAVE_FORMAT_IEEE_FLOAT);
            if (mixFmt->wFormatTag == WAVE_FORMAT_EXTENSIBLE) {
                auto* ext = reinterpret_cast<WAVEFORMATEXTENSIBLE*>(mixFmt);
                audioIsFloat = IsEqualGUID(ext->SubFormat, KSDATAFORMAT_SUBTYPE_IEEE_FLOAT);
            }

            if ((audioSampleRate == 48000 || audioSampleRate == 44100) &&
                SUCCEEDED(audioCli->Initialize(AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK, 10000000, 0, mixFmt, nullptr)) &&
                SUCCEEDED(audioCli->GetService(__uuidof(IAudioCaptureClient), reinterpret_cast<void**>(&audioCap))))
            {
                IMFMediaType* outAud = nullptr;
                MFCreateMediaType(&outAud);
                outAud->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
                outAud->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_AAC);
                outAud->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
                outAud->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, audioSampleRate);
                outAud->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS, audioChannels);
                outAud->SetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND, audioBytesPerSec);

                IMFMediaType* inAud = nullptr;
                MFCreateMediaType(&inAud);
                inAud->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
                inAud->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
                inAud->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
                inAud->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, audioSampleRate);
                inAud->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS, audioChannels);
                inAud->SetUINT32(MF_MT_AUDIO_BLOCK_ALIGNMENT, audioChannels * 2);
                inAud->SetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND, audioSampleRate * audioChannels * 2);

                if (SUCCEEDED(writer->AddStream(outAud, &audioIdx)) &&
                    SUCCEEDED(writer->SetInputMediaType(audioIdx, inAud, nullptr)) &&
                    SUCCEEDED(audioCli->Start()))
                {
                    hasAudio = true;
                }
                outAud->Release();
                inAud->Release();
            }
        }

        hr = writer->BeginWriting();
        if (FAILED(hr)) {
            session.Close(); framePool.Close();
            char buf[128]; std::snprintf(buf, sizeof(buf), "BeginWriting hr=0x%08X", static_cast<unsigned>(hr));
            setRecError(buf);
            g_rec.running = false;
            cleanup();
            return;
        }
        writerBegun = true;
        g_rec.framesWritten = 0;

        {
            char okBuf[160];
            std::snprintf(okBuf, sizeof(okBuf), "REC %dx%d@%dfps %dkbps audio=%s", encW, encH, targetFps, videoBitrateKbps, hasAudio ? "AAC" : "off");
            setRecError(okBuf);
        }

        LARGE_INTEGER qpf{}, qpcStart{};
        QueryPerformanceFrequency(&qpf);
        QueryPerformanceCounter(&qpcStart);

        const LONGLONG frameDur100ns = 10000000LL / targetFps;
        LONGLONG lastVidTs = -frameDur100ns;
        bool gotFirstVisibleFrame = false;
        std::vector<int16_t> pcmBuf;

        // 7. Main capture + encode loop
        while (g_rec.running.load()) {
            if (!IsWindow(targetHwnd)) {
                g_rec.running = false;
                break;
            }

            LARGE_INTEGER now{};
            QueryPerformanceCounter(&now);
            LONGLONG ts100ns = static_cast<LONGLONG>((static_cast<double>(now.QuadPart - qpcStart.QuadPart) * 10000000.0) / static_cast<double>(qpf.QuadPart));

            // Drain WASAPI loopback audio packets (discard while waiting for first non-black video frame)
            if (hasAudio && audioCap) {
                UINT32 pktLen = 0;
                while (SUCCEEDED(audioCap->GetNextPacketSize(&pktLen)) && pktLen > 0) {
                    BYTE*  aData = nullptr;
                    UINT32 nFrames = 0;
                    DWORD  flags = 0;
                    if (SUCCEEDED(audioCap->GetBuffer(&aData, &nFrames, &flags, nullptr, nullptr))) {
                        if (nFrames > 0 && gotFirstVisibleFrame) {
                            UINT32 srcCh = mixFmt->nChannels;
                            pcmBuf.resize(static_cast<size_t>(nFrames) * audioChannels);
                            if (flags & AUDCLNT_BUFFERFLAGS_SILENT) {
                                std::memset(pcmBuf.data(), 0, pcmBuf.size() * sizeof(int16_t));
                            } else if (audioIsFloat && audioBitsPerSample == 32) {
                                const float* f = reinterpret_cast<const float*>(aData);
                                for (UINT32 i = 0; i < nFrames; i++) {
                                    for (UINT32 c = 0; c < audioChannels; c++) {
                                        float s = f[i * srcCh + std::min(c, srcCh - 1)];
                                        if (s > 1.0f) s = 1.0f;
                                        if (s < -1.0f) s = -1.0f;
                                        pcmBuf[i * audioChannels + c] = static_cast<int16_t>(s * 32767.0f);
                                    }
                                }
                            } else if (audioBitsPerSample == 16) {
                                const int16_t* p16 = reinterpret_cast<const int16_t*>(aData);
                                for (UINT32 i = 0; i < nFrames; i++) {
                                    for (UINT32 c = 0; c < audioChannels; c++) {
                                        pcmBuf[i * audioChannels + c] = p16[i * srcCh + std::min(c, srcCh - 1)];
                                    }
                                }
                            } else {
                                std::memset(pcmBuf.data(), 0, pcmBuf.size() * sizeof(int16_t));
                            }

                            DWORD byteLen = static_cast<DWORD>(pcmBuf.size() * sizeof(int16_t));
                            IMFMediaBuffer* abuf = nullptr;
                            if (SUCCEEDED(MFCreateMemoryBuffer(byteLen, &abuf))) {
                                BYTE* dst = nullptr;
                                if (SUCCEEDED(abuf->Lock(&dst, nullptr, nullptr))) {
                                    std::memcpy(dst, pcmBuf.data(), byteLen);
                                    abuf->Unlock();
                                    abuf->SetCurrentLength(byteLen);
                                    IMFSample* asamp = nullptr;
                                    if (SUCCEEDED(MFCreateSample(&asamp))) {
                                        asamp->AddBuffer(abuf);
                                        asamp->SetSampleTime(ts100ns);
                                        asamp->SetSampleDuration(static_cast<LONGLONG>(nFrames) * 10000000LL / audioSampleRate);
                                        writer->WriteSample(audioIdx, asamp);
                                        asamp->Release();
                                    }
                                }
                                abuf->Release();
                            }
                        }
                        audioCap->ReleaseBuffer(nFrames);
                    } else {
                        break;
                    }
                }
            }

            // Grab latest WGC video frame
            auto frame = framePool.TryGetNextFrame();
            if (!frame) {
                Sleep(4);
                continue;
            }

            // Pace to ~targetFps (drop redundant bursts if WGC delivers >targetFps)
            if (ts100ns - lastVidTs < (frameDur100ns * 7) / 10) {
                frame.Close();
                continue;
            }

            auto surf = frame.Surface();
            auto acc  = surf.as<Windows::Graphics::DirectX::Direct3D11::IDirect3DDxgiInterfaceAccess>();
            ID3D11Texture2D* srcTex = nullptr;
            if (SUCCEEDED(acc->GetInterface(__uuidof(ID3D11Texture2D), reinterpret_cast<void**>(&srcTex))) && srcTex) {
                D3D11_TEXTURE2D_DESC td{};
                srcTex->GetDesc(&td);

                int curOffX = offX, curOffY = offY, curW = encW, curH = encH;
                computeClientRectInTex(targetHwnd, static_cast<int>(td.Width), static_cast<int>(td.Height), curOffX, curOffY, curW, curH);

                ID3D11ShaderResourceView* srcSrv = nullptr;
                if (curW > 0 && curH > 0 && SUCCEEDED(d3dDev->CreateShaderResourceView(srcTex, nullptr, &srcSrv)) && srcSrv) {
                    // GPU crop + smooth bilinear downscale into encW x encH render target
                    D3D11_MAPPED_SUBRESOURCE cbMap{};
                    if (SUCCEEDED(d3dCtx->Map(recCB, 0, D3D11_MAP_WRITE_DISCARD, 0, &cbMap))) {
                        float* c = reinterpret_cast<float*>(cbMap.pData);
                        c[0] = static_cast<float>(curOffX) / static_cast<float>(td.Width);
                        c[1] = static_cast<float>(curOffY) / static_cast<float>(td.Height);
                        c[2] = static_cast<float>(curW)    / static_cast<float>(td.Width);
                        c[3] = static_cast<float>(curH)    / static_cast<float>(td.Height);
                        d3dCtx->Unmap(recCB, 0);
                    }
                    D3D11_VIEWPORT rvp{ 0.0f, 0.0f, static_cast<float>(encW), static_cast<float>(encH), 0.0f, 1.0f };
                    d3dCtx->OMSetRenderTargets(1, &rtView, nullptr);
                    d3dCtx->RSSetViewports(1, &rvp);
                    d3dCtx->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
                    d3dCtx->IASetInputLayout(nullptr);
                    d3dCtx->VSSetShader(recVS, nullptr, 0);
                    d3dCtx->PSSetShader(recPS, nullptr, 0);
                    d3dCtx->PSSetConstantBuffers(0, 1, &recCB);
                    d3dCtx->PSSetSamplers(0, 1, &recSam);
                    d3dCtx->PSSetShaderResources(0, 1, &srcSrv);
                    d3dCtx->Draw(3, 0);
                    ID3D11ShaderResourceView* nullSrv[1] = { nullptr };
                    d3dCtx->PSSetShaderResources(0, 1, nullSrv);
                    srcSrv->Release();

                    d3dCtx->CopyResource(staging, rtTex);

                    D3D11_MAPPED_SUBRESOURCE map{};
                    if (SUCCEEDED(d3dCtx->Map(staging, 0, D3D11_MAP_READ, 0, &map))) {
                        const BYTE* src = reinterpret_cast<const BYTE*>(map.pData);

                        // Skip leading all-black fade/load frames so the MP4 opens directly on gameplay
                        if (!gotFirstVisibleFrame) {
                            bool anyNonBlack = false;
                            for (int sy = 1; sy <= 4 && !anyNonBlack; sy++) {
                                int py = (encH * sy) / 5;
                                const BYTE* row = src + py * map.RowPitch;
                                for (int sx = 1; sx <= 4; sx++) {
                                    int px = (encW * sx) / 5;
                                    const BYTE* p = row + px * 4;
                                    if (p[0] > 10 || p[1] > 10 || p[2] > 10) {
                                        anyNonBlack = true;
                                        break;
                                    }
                                }
                            }
                            if (!anyNonBlack) {
                                d3dCtx->Unmap(staging, 0);
                                srcTex->Release();
                                frame.Close();
                                continue;
                            }
                            // Reset timeline to t=0 on the very first real visible frame
                            gotFirstVisibleFrame = true;
                            QueryPerformanceCounter(&qpcStart);
                            ts100ns = 0;
                            lastVidTs = -frameDur100ns;
                        }

                        DWORD rowBytes = static_cast<DWORD>(encW * 4);
                        DWORD totalBytes = rowBytes * static_cast<DWORD>(encH);
                        IMFMediaBuffer* vbuf = nullptr;
                        if (SUCCEEDED(MFCreateMemoryBuffer(totalBytes, &vbuf))) {
                            BYTE* dst = nullptr;
                            if (SUCCEEDED(vbuf->Lock(&dst, nullptr, nullptr))) {
                                for (int y = 0; y < encH; y++) {
                                    std::memcpy(dst + y * rowBytes, src + y * map.RowPitch, rowBytes);
                                }
                                vbuf->Unlock();
                                vbuf->SetCurrentLength(totalBytes);

                                IMFSample* vsamp = nullptr;
                                if (SUCCEEDED(MFCreateSample(&vsamp))) {
                                    vsamp->AddBuffer(vbuf);
                                    vsamp->SetSampleTime(ts100ns);
                                    vsamp->SetSampleDuration(frameDur100ns);
                                    if (SUCCEEDED(writer->WriteSample(videoIdx, vsamp))) {
                                        g_rec.framesWritten++;
                                        lastVidTs = ts100ns;
                                    }
                                    vsamp->Release();
                                }
                            }
                            vbuf->Release();
                        }
                        d3dCtx->Unmap(staging, 0);
                    }
                }
                srcTex->Release();
            }
            frame.Close();
        }

        session.Close();
        framePool.Close();
    } catch (const winrt::hresult_error& e) {
        char buf[160];
        std::snprintf(buf, sizeof(buf), "Recorder WinRT hr=0x%08X", static_cast<unsigned>(e.code()));
        setRecError(buf);
        g_rec.running = false;
    } catch (...) {
        setRecError("Recorder unknown exception");
        g_rec.running = false;
    }

    cleanup();
}

static void stopRecordingInternal() {
    g_rec.running = false;
    if (g_rec.worker.joinable()) {
        g_rec.worker.join();
    }
}
