// TotalTeca 2026 – pruebas de los lectores de CD/DVD por USB: el protocolo Bulk-Only con un dispositivo simulado
// (CBW, datos por trozos, CSW, REQUEST SENSE, extremo atascado) y el lector entero con imágenes de disco.
#include <zlib.h>

#include <cstdio>
#include <cstring>
#include <deque>
#include <iostream>
#include <string>
#include <vector>

#include "totalteca/optical.hpp"
#include "totalteca/scanner.hpp"
#include "totalteca/usb_drive.hpp"

using namespace totalteca;

static int fallos = 0;
#define CHECK(x)                                                  \
    do {                                                          \
        if (!(x)) {                                               \
            ++fallos;                                             \
            std::cerr << "FALLO " << __LINE__ << ": " #x << "\n"; \
        }                                                         \
    } while (0)

// Descomprime tests/discos/<nombre>.gz a un archivo temporal.
static std::string imagen(const std::string& nombre) {
    const std::string dest = "tt_lector_usb_" + nombre;
    gzFile g = gzopen((std::string(TT_FUENTES) + "/../tests/discos/" + nombre + ".gz").c_str(), "rb");
    std::FILE* f = std::fopen(dest.c_str(), "wb");
    if (!g || !f) return "";
    char buf[65536];
    int n;
    while ((n = gzread(g, buf, sizeof buf)) > 0) std::fwrite(buf, 1, static_cast<size_t>(n), f);
    gzclose(g);
    std::fclose(f);
    return dest;
}

// Dispositivo USB de almacenamiento simulado: recibe CBW, responde con datos y CSW como lo haría el lector.
struct Dispositivo {
    std::unique_ptr<ScsiTransport> dentro;
    std::deque<uint8_t> salida;  // lo que el dispositivo tiene para mandar (datos y CSW)
    uint8_t sense[3] = {};
    int ordenes = 0, atascar_datos = 0, clear_halts = 0, resets = 0;
    std::vector<uint8_t> pendiente;  // datos que manda el ordenador (no se usan)

    UsbBulk bulk() {
        UsbBulk b;
        b.max_chunk = 4096;  // trozos pequeños para probar que se juntan
        b.out = [this](uint8_t* buf, uint32_t len, int, bool*) {
            if (len == 31 && std::memcmp(buf, "USBC", 4) == 0) cbw(buf);
            return static_cast<int>(len);
        };
        b.in = [this](uint8_t* buf, uint32_t len, int, bool* stall) {
            if (atascar_datos > 0 && salida.size() > 13) {
                // El dispositivo atasca el extremo en lugar de mandar los datos: solo queda el CSW.
                --atascar_datos;
                salida.erase(salida.begin(), salida.end() - 13);
                if (stall) *stall = true;
                return -1;
            }
            uint32_t n = 0;
            while (n < len && !salida.empty()) {
                buf[n++] = salida.front();
                salida.pop_front();
                if (salida.size() == 13 && n < len && len != 13) break;  // paquete corto antes del CSW
            }
            return static_cast<int>(n);
        };
        b.clear_halt = [this](bool) { ++clear_halts; };
        b.reset = [this]() { ++resets; };
        return b;
    }

    void cbw(const uint8_t* c) {
        ++ordenes;
        uint32_t tag, len;
        std::memcpy(&tag, c + 4, 4);
        std::memcpy(&len, c + 8, 4);
        const bool in = c[12] & 0x80;
        std::vector<uint8_t> datos(len);
        int r;
        if (c[15] == 0x03) {  // REQUEST SENSE: el motivo del último fallo
            std::fill(datos.begin(), datos.end(), 0);
            if (len >= 14) datos[2] = sense[0], datos[12] = sense[1], datos[13] = sense[2];
            r = 0;
        } else {
            r = dentro->command(c + 15, c[14], len ? datos.data() : nullptr, len, in, 1000, sense);
        }
        uint32_t enviados = 0;
        if (in && r == 0) {
            salida.insert(salida.end(), datos.begin(), datos.end());
            enviados = len;
        }
        uint8_t csw[13] = {'U', 'S', 'B', 'S'};
        std::memcpy(csw + 4, &tag, 4);
        const uint32_t resto = len - enviados;
        std::memcpy(csw + 8, &resto, 4);
        csw[12] = r == 0 ? 0 : 1;
        salida.insert(salida.end(), csw, csw + 13);
    }
};

int main() {
    const std::string joliet = imagen("joliet.iso");
    CHECK(!joliet.empty());
    {  // Protocolo Bulk-Only: INQUIRY, lectura por trozos, fallo con REQUEST SENSE y extremo atascado.
        Dispositivo dev;
        dev.dentro = image_scsi_transport(joliet);
        auto t = bulk_only_transport(dev.bulk());
        uint8_t inq[6] = {0x12, 0, 0, 0, 36, 0}, buf[36], sense[3];
        CHECK(t->command(inq, 6, buf, 36, true, 1000, sense) == 0);
        CHECK((buf[0] & 0x1F) == 5 && std::memcmp(buf + 8, "TOTALTEC", 8) == 0);
        std::vector<uint8_t> sectores(16 * 2048);
        uint8_t leer[10] = {0x28, 0, 0, 0, 0, 16, 0, 0, 16, 0};  // 16 sectores desde el 16: el PVD primero
        CHECK(t->command(leer, 10, sectores.data(), 16 * 2048, true, 1000, sense) == 0);
        CHECK(std::memcmp(sectores.data() + 1, "CD001", 5) == 0);
        uint8_t raro[6] = {0xEE, 0, 0, 0, 0, 0};
        CHECK(t->command(raro, 6, nullptr, 0, false, 1000, sense) == 1);
        CHECK(sense[0] == 5 && sense[1] == 0x20);  // ILLEGAL REQUEST, orden no válida
        dev.atascar_datos = 1;
        CHECK(t->command(inq, 6, buf, 36, true, 1000, sense) == 0);
        CHECK(dev.clear_halts == 1 && dev.resets == 0);
    }
    {  // Lector con un CD de datos (por el protocolo simulado).
        Dispositivo dev;
        dev.dentro = image_scsi_transport(joliet);
        auto info = attach_usb_drive("/lector-usb/3", bulk_only_transport(dev.bulk()));
        CHECK(info.optical && info.vendor == "TOTALTEC" && info.product == "IMAGEN DE PRUEBA");
        auto l = usb_optical_drives();
        CHECK(l.size() == 1);
        if (!l.empty()) {
            CHECK(l[0].root == "/lector-usb/3" && l[0].media && !l[0].blank && l[0].readable);
            CHECK(l[0].label == "PRUEBA ISO" && l[0].audio_tracks == 0 && l[0].data_tracks);
            CHECK(l[0].name == "TOTALTEC IMAGEN DE PRUEBA");
        }
        auto v = volume_of("/lector-usb/3");
        CHECK(v.label == "PRUEBA ISO" && v.media_type == 1 && v.filesystem == "CDFS" && v.serial.size() == 8);
        CHECK(scan("/lector-usb/3").entries.size() == 7);
#ifndef _WIN32
        // Fuera de Windows (Android) los lectores USB son los únicos; en Windows salen los del sistema.
        CHECK(optical_drives().size() == 1);
#endif
        CHECK(usb_drive_name("/lector-usb/3") == "TOTALTEC IMAGEN DE PRUEBA");
        // Mirar otra vez no vuelve a leer el disco.
        const int antes = dev.ordenes;
        usb_optical_drives();
        CHECK(dev.ordenes - antes <= 2);
        // Expulsar: sin disco.
#ifndef _WIN32
        CHECK(eject_drive("/lector-usb/3").empty());
#else
        CHECK(usb_eject("/lector-usb/3").empty());  // En Windows, eject_drive es para las letras de unidad.
#endif
        auto l2 = usb_optical_drives();
        CHECK(l2.size() == 1 && !l2[0].media && !l2[0].readable);
        CHECK(volume_of("/lector-usb/3").label != "PRUEBA ISO");
        detach_usb_drive("/lector-usb/3");
        CHECK(usb_optical_drives().empty());
        CHECK(usb_eject("/lector-usb/3") == "?");
    }
    {  // CD de audio: pistas, «Audio CD», número de serie de Windows e identificador de MusicBrainz.
        const int64_t d[] = {150,    9700,   25887,  39297,  53795,  63735,  77517,  94877,
                             107270, 123552, 135522, 148422, 161197, 174790, 192022, 205545,
                             218010, 228700, 239590, 255470, 266932, 288750};
        std::vector<TocEntry> toc;
        for (int i = 0; i < 22; ++i) toc.push_back({i + 1, false, d[i] - 150});
        toc.push_back({0xAA, false, 303602 - 150});
        attach_usb_drive("/lector-usb/4", image_scsi_transport("", toc));
        auto l = usb_optical_drives();
        CHECK(l.size() == 1 && l[0].audio_tracks == 22 && !l[0].data_tracks && l[0].readable);
        CHECK(l[0].label == "Audio CD");
        auto v = volume_of("/lector-usb/4");
        CHECK(v.media_type == 5 && v.serial == windows_audio_serial(toc));
        CHECK(musicbrainz_disc_id(read_toc("/lector-usb/4")) == "xUp1F2NkfP8s8jaeFn_Av3jNEI4-");
        auto r = scan("/lector-usb/4");
        CHECK(r.entries.size() == 22 && r.entries[0].rel_path == "Pista 01");
        detach_usb_drive("/lector-usb/4");
        CHECK(read_toc("/lector-usb/4").empty());
    }
    {  // DVD con UDF (puente UDF/ISO, como los DVD-Vídeo).
        const std::string udf = imagen("udf.iso");
        attach_usb_drive("/lector-usb/5", image_scsi_transport(udf));
        auto l = usb_optical_drives();
        CHECK(l.size() == 1 && l[0].label == "DVD UDF");
        CHECK(volume_of("/lector-usb/5").filesystem == "UDF");
        detach_usb_drive("/lector-usb/5");
        std::remove(udf.c_str());
    }
    {  // Algo que no es un lector (un pendrive, tipo 0): no se apunta.
        struct Pendrive : ScsiTransport {
            int command(const uint8_t* cdb, int, uint8_t* data, uint32_t len, bool, int, uint8_t*) override {
                if (cdb[0] == 0x12 && len >= 36) {
                    std::memset(data, 0, len);
                    std::memcpy(data + 8, "SANDISK ", 8);
                }
                return 0;
            }
        };
        auto info = attach_usb_drive("/lector-usb/6", std::make_unique<Pendrive>());
        CHECK(!info.optical && info.vendor == "SANDISK");
        CHECK(usb_optical_drives().empty());
    }
    std::remove(joliet.c_str());
    if (fallos) std::cerr << fallos << " fallos\n";
    else std::cout << "test_lector_usb: todo bien\n";
    return fallos ? 1 : 0;
}
