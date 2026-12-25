#pragma once
// Mp4CoverArt.h — Lossless ISO BMFF / MP4 cover-art (covr) atom injector.
// Appends moov -> udta -> meta -> (hdlr + ilst -> covr -> data) onto a finalized
// Media Foundation MP4 (where moov is at the end of the file, so mdat chunk offsets
// stay 100% untouched!). Windows Explorer immediately displays this image as the MP4 thumbnail.

#include <cstdint>
#include <cstdio>
#include <fstream>
#include <string>
#include <vector>

static void pushBE32(std::vector<uint8_t>& buf, uint32_t v) {
    buf.push_back(static_cast<uint8_t>((v >> 24) & 0xFF));
    buf.push_back(static_cast<uint8_t>((v >> 16) & 0xFF));
    buf.push_back(static_cast<uint8_t>((v >>  8) & 0xFF));
    buf.push_back(static_cast<uint8_t>((v      ) & 0xFF));
}

static uint32_t readBE32(const uint8_t* p) {
    return (static_cast<uint32_t>(p[0]) << 24) |
           (static_cast<uint32_t>(p[1]) << 16) |
           (static_cast<uint32_t>(p[2]) <<  8) |
           (static_cast<uint32_t>(p[3]));
}

static uint64_t readBE64(const uint8_t* p) {
    return (static_cast<uint64_t>(readBE32(p)) << 32) | static_cast<uint64_t>(readBE32(p + 4));
}

static std::vector<uint8_t> makeBox(const char fourcc[4], const std::vector<uint8_t>& payload) {
    std::vector<uint8_t> out;
    out.reserve(8 + payload.size());
    pushBE32(out, static_cast<uint32_t>(8 + payload.size()));
    out.insert(out.end(), fourcc, fourcc + 4);
    out.insert(out.end(), payload.begin(), payload.end());
    return out;
}

static bool embedMp4CoverArt(const std::string& mp4PathUtf8, const std::string& imgPathUtf8, bool isPng) {
    std::wstring wMp4 = utf8ToWide(mp4PathUtf8);
    std::wstring wImg = utf8ToWide(imgPathUtf8);

    // 1. Read cover image bytes
    std::ifstream imgIn(wImg.c_str(), std::ios::binary | std::ios::ate);
    if (!imgIn) return false;
    std::streamsize imgSize = imgIn.tellg();
    if (imgSize <= 0 || imgSize > 4 * 1024 * 1024) return false;
    imgIn.seekg(0, std::ios::beg);
    std::vector<uint8_t> imgBytes(static_cast<size_t>(imgSize));
    if (!imgIn.read(reinterpret_cast<char*>(imgBytes.data()), imgSize)) return false;
    imgIn.close();

    // 2. Build udta -> meta -> (hdlr + ilst -> covr -> data)
    // data box: 4 bytes type (13=JPEG, 14=PNG) + 4 bytes locale (0) + image bytes
    std::vector<uint8_t> dataPayload;
    dataPayload.reserve(8 + imgBytes.size());
    pushBE32(dataPayload, isPng ? 14u : 13u);
    pushBE32(dataPayload, 0u);
    dataPayload.insert(dataPayload.end(), imgBytes.begin(), imgBytes.end());
    auto dataBox = makeBox("data", dataPayload);
    auto covrBox = makeBox("covr", dataBox);
    auto ilstBox = makeBox("ilst", covrBox);

    // hdlr full-box for iTunes metadata ('mdir' / 'appl')
    std::vector<uint8_t> hdlrPayload;
    pushBE32(hdlrPayload, 0u); // version + flags
    pushBE32(hdlrPayload, 0u); // pre_defined
    const char mdir[4] = {'m','d','i','r'};
    const char appl[4] = {'a','p','p','l'};
    hdlrPayload.insert(hdlrPayload.end(), mdir, mdir + 4);
    hdlrPayload.insert(hdlrPayload.end(), appl, appl + 4);
    pushBE32(hdlrPayload, 0u);
    pushBE32(hdlrPayload, 0u);
    hdlrPayload.push_back(0); // null-terminated empty name
    auto hdlrBox = makeBox("hdlr", hdlrPayload);

    // meta full-box: 4 zero bytes (version+flags) + hdlr + ilst
    std::vector<uint8_t> metaPayload;
    pushBE32(metaPayload, 0u);
    metaPayload.insert(metaPayload.end(), hdlrBox.begin(), hdlrBox.end());
    metaPayload.insert(metaPayload.end(), ilstBox.begin(), ilstBox.end());
    auto metaBox = makeBox("meta", metaPayload);
    auto udtaBox = makeBox("udta", metaBox);

    // 3. Locate top-level 'moov' box at end of MP4
    std::fstream mp4(wMp4.c_str(), std::ios::binary | std::ios::in | std::ios::out);
    if (!mp4) return false;
    mp4.seekg(0, std::ios::end);
    uint64_t fileSize = static_cast<uint64_t>(mp4.tellg());
    if (fileSize < 16) return false;

    uint64_t pos = 0;
    uint64_t moovPos = 0;
    uint64_t moovSize = 0;
    bool moovFound = false;
    bool moovIs64 = false;

    while (pos + 8 <= fileSize) {
        mp4.seekg(static_cast<std::streamoff>(pos), std::ios::beg);
        uint8_t hdr[16]{};
        if (!mp4.read(reinterpret_cast<char*>(hdr), 8)) break;
        uint64_t sz = readBE32(hdr);
        bool is64 = false;
        if (sz == 1) {
            if (!mp4.read(reinterpret_cast<char*>(hdr + 8), 8)) break;
            sz = readBE64(hdr + 8);
            is64 = true;
        } else if (sz == 0) {
            sz = fileSize - pos;
        }
        if (sz < 8 || pos + sz > fileSize) break;
        if (hdr[4] == 'm' && hdr[5] == 'o' && hdr[6] == 'o' && hdr[7] == 'v') {
            moovPos = pos;
            moovSize = sz;
            moovIs64 = is64;
            moovFound = true;
        }
        pos += sz;
    }

    // Only append in-place when moov is the final top-level box (always true for IMFSinkWriter MP4s)
    if (!moovFound || moovPos + moovSize != fileSize || moovIs64) {
        return false;
    }

    uint64_t newMoovSize = moovSize + static_cast<uint64_t>(udtaBox.size());
    if (newMoovSize > 0xFFFFFFFFull) return false;

    // Append udta at EOF
    mp4.seekp(0, std::ios::end);
    mp4.write(reinterpret_cast<const char*>(udtaBox.data()), static_cast<std::streamsize>(udtaBox.size()));

    // Patch moov 4-byte BE size header
    uint8_t newSzBytes[4] = {
        static_cast<uint8_t>((newMoovSize >> 24) & 0xFF),
        static_cast<uint8_t>((newMoovSize >> 16) & 0xFF),
        static_cast<uint8_t>((newMoovSize >>  8) & 0xFF),
        static_cast<uint8_t>((newMoovSize      ) & 0xFF)
    };
    mp4.seekp(static_cast<std::streamoff>(moovPos), std::ios::beg);
    mp4.write(reinterpret_cast<const char*>(newSzBytes), 4);
    mp4.flush();
    return mp4.good();
}
