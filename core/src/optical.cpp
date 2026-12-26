// TotalTeca 2026 – lectores ópticos (ver optical.hpp).
#include "totalteca/optical.hpp"
#include "totalteca/idioma.hpp"

#include <array>
#include <cstdio>
#include <map>
#include <mutex>

#include "totalteca/hashing.hpp"
#include "totalteca/usb_drive.hpp"

#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <initguid.h>  // antes de winioctl.h: define GUID_DEVINTERFACE_DISK
#include <winioctl.h>
#include <setupapi.h>
#include <cfgmgr32.h>
#endif

namespace totalteca {

std::vector<AudioTrack> audio_tracks_from_toc(const std::vector<TocEntry>& toc) {
    std::vector<AudioTrack> out;
    for (size_t i = 0; i + 1 < toc.size(); ++i) {
        const auto& t = toc[i];
        if (t.data) continue;
        const auto& next = toc[i + 1];
        int64_t fin = next.lba;
        // CD Extra: entre la última pista de audio y la sesión de datos hay final de sesión,
        // principio de la siguiente y pausa (6750 + 4500 + 150 sectores).
        if (next.data && next.track != 0xAA) fin -= 11400;
        if (fin <= t.lba) continue;
        out.push_back({t.track, fin - t.lba});
    }
    return out;
}

std::string musicbrainz_disc_id(const std::vector<TocEntry>& toc) {
    // Pistas de audio y final del audio (lead-out o principio de la sesión de datos - 11 400).
    int primera = 0, ultima = 0;
    int64_t fin = 0;
    int64_t desplaz[100] = {};
    for (size_t i = 0; i + 1 < toc.size(); ++i) {
        const auto& t = toc[i];
        if (t.data || t.track < 1 || t.track > 99) continue;
        if (primera == 0) primera = t.track;
        ultima = t.track;
        desplaz[t.track] = t.lba + 150;
        const auto& sig = toc[i + 1];
        fin = sig.lba + 150 - ((sig.data && sig.track != 0xAA) ? 11400 : 0);
    }
    if (primera == 0 || fin <= 0) return "";
    desplaz[0] = fin;
    char texto[4 + 100 * 8 + 1];
    std::snprintf(texto, 5, "%02X%02X", primera, ultima);
    for (int i = 0; i < 100; ++i)
        std::snprintf(texto + 4 + i * 8, 9, "%08X", static_cast<unsigned>(i == 0 || (i >= primera && i <= ultima) ? desplaz[i] : 0));
    Sha1 h;
    h.update(texto, 4 + 100 * 8);
    const auto d = h.finish();
    // Base64 con «.», «_» y «-» en lugar de «+», «/» y «=».
    static const char* abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._";
    std::string out;
    for (size_t i = 0; i < d.size(); i += 3) {
        const uint32_t v = (d[i] << 16) | ((i + 1 < d.size() ? d[i + 1] : 0) << 8) | (i + 2 < d.size() ? d[i + 2] : 0);
        out += abc[(v >> 18) & 63];
        out += abc[(v >> 12) & 63];
        out += i + 1 < d.size() ? abc[(v >> 6) & 63] : '-';
        out += i + 2 < d.size() ? abc[v & 63] : '-';
    }
    return out;
}

std::string windows_audio_serial(const std::vector<TocEntry>& toc) {
    // Como CDROM_Audio_GetSerial de Wine (lo que hace CDFS de Windows): direcciones MSF (LBA + 150).
    std::vector<TocEntry> pistas;
    const TocEntry* final_ = nullptr;
    for (auto& t : toc) {
        if (t.track == 0xAA) final_ = &t;
        else pistas.push_back(t);
    }
    if (pistas.empty() || !final_) return {};
    auto msf = [](int64_t lba) {
        const int64_t f = lba + 150;
        return std::array<uint32_t, 3>{static_cast<uint32_t>(f / (60 * 75)), static_cast<uint32_t>(f / 75 % 60),
                                       static_cast<uint32_t>(f % 75)};
    };
    uint32_t serie = 0;
    for (auto& t : pistas) {
        auto m = msf(t.lba);
        serie += (m[0] << 16) | (m[1] << 8) | m[2];
    }
    if (pistas.size() < 3) {
        const uint32_t magia = msf(pistas.front().lba)[2];
        serie += magia + static_cast<uint32_t>((final_->lba + 150) - (pistas.front().lba + 150));
    }
    char buf[16];
    std::snprintf(buf, sizeof buf, "%08X", serie);
    return buf;
}

namespace {
std::mutex g_tocs_mutex;
std::map<std::string, std::vector<TocEntry>> g_tocs;

bool toc_virtual(const std::string& root, std::vector<TocEntry>& out) {
    std::lock_guard<std::mutex> lock(g_tocs_mutex);
    auto it = g_tocs.find(root);
    if (it == g_tocs.end()) return false;
    out = it->second;
    return true;
}
}  // namespace

void set_virtual_toc(const std::string& root, const std::vector<TocEntry>& toc) {
    std::lock_guard<std::mutex> lock(g_tocs_mutex);
    if (toc.empty()) g_tocs.erase(root);
    else g_tocs[root] = toc;
}

std::string profile_name(int p) {
    switch (p) {
        case 0x08: return "CD-ROM";
        case 0x09: return "CD-R";
        case 0x0A: return "CD-RW";
        case 0x10: return "DVD-ROM";
        case 0x11: return "DVD-R";
        case 0x12: return "DVD-RAM";
        case 0x13:
        case 0x14: return "DVD-RW";
        case 0x15:
        case 0x16: return "DVD-R DL";
        case 0x1A: return "DVD+RW";
        case 0x1B: return "DVD+R";
        case 0x2A: return "DVD+RW DL";
        case 0x2B: return "DVD+R DL";
        case 0x40: return "BD-ROM";
        case 0x41:
        case 0x42: return "BD-R";
        case 0x43: return "BD-RE";
        default: return "";
    }
}

int64_t blank_capacity(int p) {
    if (p == 0x09 || p == 0x0A) return 700000000LL;
    if (p == 0x15 || p == 0x16 || p == 0x2A || p == 0x2B) return 8500000000LL;
    if (p >= 0x11 && p <= 0x1B) return 4700000000LL;
    if (p >= 0x41 && p <= 0x43) return 25000000000LL;
    return 0;
}

#ifdef _WIN32

namespace {

std::wstring dispositivo(const std::string& root) {
    // "E:\" → "\\.\E:"
    std::wstring d = L"\\\\.\\";
    d += static_cast<wchar_t>(root.empty() ? L'?' : root[0]);
    d += L':';
    return d;
}

struct Manejador {
    HANDLE h = INVALID_HANDLE_VALUE;
    explicit Manejador(HANDLE x) : h(x) {}
    ~Manejador() {
        if (h != INVALID_HANDLE_VALUE) CloseHandle(h);
    }
    bool ok() const { return h != INVALID_HANDLE_VALUE; }
};

// Sin la ventana «No hay ningún disco en la unidad» mientras dure.
struct SinVentanasDeError {
    DWORD antes = 0;
    SinVentanasDeError() { SetThreadErrorMode(SEM_FAILCRITICALERRORS | SEM_NOOPENFILEERRORBOX, &antes); }
    ~SinVentanasDeError() { SetThreadErrorMode(antes, nullptr); }
};

HANDLE abrir(const std::string& root, DWORD acceso) {
    return CreateFileW(dispositivo(root).c_str(), acceso, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING,
                       0, nullptr);
}

constexpr DWORD kReadToc = CTL_CODE(FILE_DEVICE_CD_ROM, 0x0000, METHOD_BUFFERED, FILE_READ_ACCESS);
constexpr DWORD kGetConfiguration = CTL_CODE(FILE_DEVICE_CD_ROM, 0x0016, METHOD_BUFFERED, FILE_READ_ACCESS);
constexpr DWORD kCheckVerify2 = CTL_CODE(IOCTL_STORAGE_BASE, 0x0200, METHOD_BUFFERED, FILE_ANY_ACCESS);

bool hay_disco(const std::string& root) {
    Manejador h(abrir(root, FILE_READ_ATTRIBUTES));
    if (!h.ok()) return false;
    DWORD n = 0;
    return DeviceIoControl(h.h, kCheckVerify2, nullptr, 0, nullptr, 0, &n, nullptr) != 0;
}

int perfil_actual(const std::string& root) {
    Manejador h(abrir(root, GENERIC_READ));
    if (!h.ok()) return 0;
    struct {
        DWORD feature;   // 0 = lista de perfiles (solo interesa la cabecera)
        DWORD request;   // 2 = una sola característica
        PVOID reserved[2];
    } in{0, 2, {nullptr, nullptr}};
    unsigned char out[64] = {};
    DWORD n = 0;
    if (!DeviceIoControl(h.h, kGetConfiguration, &in, sizeof in, out, sizeof out, &n, nullptr) || n < 8) return 0;
    return (out[6] << 8) | out[7];
}

}  // namespace

std::vector<TocEntry> read_toc(const std::string& root) {
    std::vector<TocEntry> toc;
    if (toc_virtual(root, toc)) return toc;
    SinVentanasDeError sin;
    Manejador h(abrir(root, GENERIC_READ));
    if (!h.ok()) return toc;
    unsigned char buf[4 + 100 * 8] = {};
    DWORD n = 0;
    if (!DeviceIoControl(h.h, kReadToc, nullptr, 0, buf, sizeof buf, &n, nullptr) || n < 4) return toc;
    const int primera = buf[2], ultima = buf[3];
    const int pistas = ultima - primera + 2;  // y el final del disco
    for (int i = 0; i < pistas && 4 + (i + 1) * 8 <= static_cast<int>(n); ++i) {
        const unsigned char* t = buf + 4 + i * 8;
        TocEntry e;
        e.data = (t[1] & 0x04) != 0;
        e.track = t[2];
        e.lba = (static_cast<int64_t>(t[5]) * 60 + t[6]) * 75 + t[7] - 150;
        toc.push_back(e);
    }
    return toc;
}

std::vector<OpticalDrive> optical_drives() {
    std::vector<OpticalDrive> out;
    SinVentanasDeError sin;
    const DWORD mascara = GetLogicalDrives();
    for (int i = 0; i < 26; ++i) {
        if (!(mascara & (1u << i))) continue;
        std::string root = std::string(1, static_cast<char>('A' + i)) + ":\\";
        std::wstring wroot(root.begin(), root.end());
        if (GetDriveTypeW(wroot.c_str()) != DRIVE_CDROM) continue;
        OpticalDrive d;
        d.root = root;
        d.media = hay_disco(root);
        if (d.media) {
            d.profile = perfil_actual(root);
            wchar_t label[MAX_PATH + 1] = {}, fs[MAX_PATH + 1] = {};
            DWORD serie = 0, largo = 0, flags = 0;
            const bool con_volumen =
                GetVolumeInformationW(wroot.c_str(), label, MAX_PATH, &serie, &largo, &flags, fs, MAX_PATH) != 0;
            if (con_volumen) {
                int len = WideCharToMultiByte(CP_UTF8, 0, label, -1, nullptr, 0, nullptr, nullptr);
                std::string l(len > 0 ? len - 1 : 0, '\0');
                if (len > 1) WideCharToMultiByte(CP_UTF8, 0, label, -1, l.data(), len, nullptr, nullptr);
                d.label = l;
            }
            auto toc = read_toc(root);
            for (auto& t : toc)
                if (t.track != 0xAA && t.data) d.data_tracks = true;
            for (auto& a : audio_tracks_from_toc(toc)) {
                ++d.audio_tracks;
                d.audio_ms += a.duration_ms();
            }
            d.blank = !con_volumen && d.audio_tracks == 0;
            d.readable = con_volumen || d.audio_tracks > 0;
        }
        out.push_back(d);
    }
    return out;
}

namespace {

// Quitar con seguridad: pedir a Windows que expulse el dispositivo USB que contiene el volumen.
std::string quitar_dispositivo(const std::string& root) {
    STORAGE_DEVICE_NUMBER numero{};
    {
        Manejador h(abrir(root, 0));
        if (!h.ok()) return tr("No se puede acceder a la unidad.");
        DWORD n = 0;
        if (!DeviceIoControl(h.h, IOCTL_STORAGE_GET_DEVICE_NUMBER, nullptr, 0, &numero, sizeof numero, &n, nullptr))
            return tr("Windows no da el número de dispositivo de la unidad.");
    }
    const GUID* clase = &GUID_DEVINTERFACE_DISK;
    HDEVINFO lista = SetupDiGetClassDevsW(clase, nullptr, nullptr, DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
    if (lista == INVALID_HANDLE_VALUE) return tr("No se pueden listar los discos del equipo.");
    std::string error = tr("No se encuentra el dispositivo de la unidad.");
    DEVINST encontrado = 0;
    SP_DEVICE_INTERFACE_DATA interfaz{};
    interfaz.cbSize = sizeof interfaz;
    for (DWORD i = 0; SetupDiEnumDeviceInterfaces(lista, nullptr, clase, i, &interfaz); ++i) {
        DWORD tam = 0;
        SetupDiGetDeviceInterfaceDetailW(lista, &interfaz, nullptr, 0, &tam, nullptr);
        std::vector<unsigned char> mem(tam);
        auto* detalle = reinterpret_cast<SP_DEVICE_INTERFACE_DETAIL_DATA_W*>(mem.data());
        detalle->cbSize = sizeof(SP_DEVICE_INTERFACE_DETAIL_DATA_W);
        SP_DEVINFO_DATA info{};
        info.cbSize = sizeof info;
        if (!SetupDiGetDeviceInterfaceDetailW(lista, &interfaz, detalle, tam, nullptr, &info)) continue;
        STORAGE_DEVICE_NUMBER otro{};
        {
            // El disco se cierra enseguida: si siguiera abierto al pedir que se quite, Windows
            // se negaría por culpa del propio TotalTeca.
            Manejador h(CreateFileW(detalle->DevicePath, 0, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
                                    OPEN_EXISTING, 0, nullptr));
            if (!h.ok()) continue;
            DWORD n = 0;
            if (!DeviceIoControl(h.h, IOCTL_STORAGE_GET_DEVICE_NUMBER, nullptr, 0, &otro, sizeof otro, &n, nullptr))
                continue;
        }
        if (otro.DeviceNumber != numero.DeviceNumber || otro.DeviceType != numero.DeviceType) continue;
        encontrado = info.DevInst;
        break;
    }
    SetupDiDestroyDeviceInfoList(lista);
    if (!encontrado) return error;
    // Se pide al dispositivo USB (el padre del disco); si no lo hay, al propio disco.
    DEVINST padre = 0;
    if (CM_Get_Parent(&padre, encontrado, 0) != CR_SUCCESS) padre = encontrado;
    PNP_VETO_TYPE veto = PNP_VetoTypeUnknown;
    wchar_t motivo[MAX_PATH] = {};
    // Varios intentos: el Explorador u otro programa puede soltar la unidad un momento después.
    for (int intento = 0; intento < 3; ++intento) {
        veto = PNP_VetoTypeUnknown;
        motivo[0] = 0;
        if (CM_Request_Device_EjectW(padre, &veto, motivo, MAX_PATH, 0) == CR_SUCCESS && veto == PNP_VetoTypeUnknown)
            return "";
        Sleep(700);
    }
    std::string quien;
    if (veto == PNP_VetoOutstandingOpen || veto == PNP_VetoTypeUnknown) {
        // A veces Windows dice el programa (p. ej. «explorer.exe»); si es una ruta de dispositivo, no.
        std::wstring m(motivo);
        if (!m.empty() && m.find(L'\\') == std::wstring::npos && m.find(L'#') == std::wstring::npos)
        {
            std::string nombre;
            for (wchar_t c : m) nombre += c < 128 ? static_cast<char>(c) : '?';
            quien = " (" + nombre + ")";
        }
    }
    switch (veto) {
        case PNP_VetoOutstandingOpen:
            return tr("Windows no deja quitarla: hay archivos o carpetas de la unidad abiertos en otro programa") + quien +
                   tr(". Ciérralos e inténtalo otra vez.");
        case PNP_VetoNonDisableable:
        case PNP_VetoIllegalDeviceRequest:
            return tr("Windows no permite quitar esta unidad con seguridad (puede que sea un disco del sistema).");
        default:
            return tr("Windows no deja quitarla ahora") + quien +
                   tr(": puede que algún programa esté usando la unidad. Ciérralo e inténtalo otra vez.");
    }
}

}  // namespace

std::string eject_drive(const std::string& root) {
    if (root.size() < 2 || root[1] != ':') return tr("Unidad no válida.");
    SinVentanasDeError sin;
    std::wstring wroot{static_cast<wchar_t>(root[0]), L':', L'\\'};
    const UINT tipo = GetDriveTypeW(wroot.c_str());
    if (tipo == DRIVE_CDROM) {
        Manejador h(abrir(root, GENERIC_READ));
        if (!h.ok()) return tr("No se puede acceder al lector.");
        DWORD n = 0;
        // Si hay disco, se desmonta antes para que Windows no siga usándolo.
        DeviceIoControl(h.h, FSCTL_LOCK_VOLUME, nullptr, 0, nullptr, 0, &n, nullptr);
        DeviceIoControl(h.h, FSCTL_DISMOUNT_VOLUME, nullptr, 0, nullptr, 0, &n, nullptr);
        PREVENT_MEDIA_REMOVAL pmr{FALSE};
        DeviceIoControl(h.h, IOCTL_STORAGE_MEDIA_REMOVAL, &pmr, sizeof pmr, nullptr, 0, &n, nullptr);
        if (!DeviceIoControl(h.h, IOCTL_STORAGE_EJECT_MEDIA, nullptr, 0, nullptr, 0, &n, nullptr))
            return tr("El lector no se ha abierto: puede que algún programa esté usando el disco.");
        return "";
    }
    if (tipo == DRIVE_REMOVABLE || tipo == DRIVE_FIXED) return quitar_dispositivo(root);
    return tr("Esta unidad no se puede expulsar desde TotalTeca.");
}

#else  // Linux: solo entorno de desarrollo

std::vector<TocEntry> read_toc(const std::string& root) {
    std::vector<TocEntry> toc;
    toc_virtual(root, toc);
    return toc;
}
// Fuera de Windows (Android), los lectores de CD/DVD/Blu-ray conectados por USB (usb_drive.hpp).
std::vector<OpticalDrive> optical_drives() { return usb_optical_drives(); }
std::string eject_drive(const std::string& root) {
    const std::string r = usb_eject(root);
    if (r != "?") return r;
    return tr("Expulsar unidades solo está disponible en Windows.");
}

#endif

}  // namespace totalteca
