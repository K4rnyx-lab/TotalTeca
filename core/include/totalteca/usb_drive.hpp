// TotalTeca 2026 – lectores de CD/DVD/Blu-ray conectados por USB que el sistema no monta (Android): órdenes SCSI
// (MMC) por el protocolo «Bulk-Only» de almacenamiento USB, sobre el descriptor de archivo que da Android
// (UsbDeviceConnection.getFileDescriptor, con la interfaz ya reclamada). El disco se lee con disc_fs y se deja como
// disco virtual (scanner.hpp) y TOC virtual (optical.hpp): añadir, actualizar, la Consulta rápida y MusicBrainz lo
// usan como si estuviera montado.
#pragma once

#include <cstdint>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include "totalteca/optical.hpp"

namespace totalteca {

// Una orden SCSI: cdb, datos que entran (lectura) o salen, y su resultado.
class ScsiTransport {
public:
    virtual ~ScsiTransport() = default;
    // Devuelve 0 si va bien, 1 si el lector dice que ha fallado (ver sense: clave, ASC, ASCQ), -1 si falla el USB.
    virtual int command(const uint8_t* cdb, int cdb_len, uint8_t* data, uint32_t len, bool in, int timeout_ms,
                        uint8_t sense[3]) = 0;
};

// Transferencias en bruto de un dispositivo USB de almacenamiento (Bulk-Only).
struct UsbBulk {
    // Bytes transferidos o -1; *stall = el extremo se ha atascado (STALL).
    std::function<int(uint8_t* buf, uint32_t len, int timeout_ms, bool* stall)> in, out;
    std::function<void(bool in)> clear_halt;
    std::function<void()> reset;  // «Bulk-Only Mass Storage Reset» y limpiar los dos extremos
    uint32_t max_chunk = 16384;   // lo más que se pide de una vez (usbdevfs antiguo no admite más)
};

// Órdenes SCSI por Bulk-Only (CBW, datos, CSW; y REQUEST SENSE si falla).
std::unique_ptr<ScsiTransport> bulk_only_transport(UsbBulk bulk, uint8_t lun = 0);

#if defined(__linux__)
// UsbBulk sobre usbdevfs (Linux y Android): fd del dispositivo, extremos de entrada y salida, y número de interfaz.
UsbBulk usbdevfs_bulk(int fd, int ep_in, int ep_out, int interface_number);
#endif

// Lector de mentira con una imagen de disco dentro (pruebas): INQUIRY, TOC de una pista de datos, capacidad, READ(10)
// y expulsar. Con [audio_toc] (sin imagen), un CD de audio con esa TOC.
std::unique_ptr<ScsiTransport> image_scsi_transport(const std::string& iso_path,
                                                    const std::vector<TocEntry>& audio_toc = {});

// Disco de mentira (pruebas): INQUIRY de disco extraíble, capacidad con bloques de 512 bytes y READ(10) de la imagen.
std::unique_ptr<ScsiTransport> image_disk_transport(const std::string& image_path);

struct UsbDriveInfo {
    bool optical = false;  // es un lector de CD/DVD/Blu-ray (tipo 5 en INQUIRY)
    bool disk = false;     // es un disco o pendrive (tipo 0)
    std::vector<std::string> volumes;  // raíces de sus volúmenes NTFS o exFAT (la primera es [root], luego root-2…)
    std::string vendor, product;
    std::string root;      // raíz con la que se ve («/lector-usb/<id>»)
};

// Pregunta qué es (INQUIRY) y, si es un lector, lo apunta con la raíz [root]. Si es un disco o pendrive con algún
// volumen NTFS o exFAT (que el sistema no ha montado), lo apunta y deja esos volúmenes como discos virtuales (su
// contenido se lee la primera vez que se necesita). Si no, no se apunta.
UsbDriveInfo attach_usb_drive(const std::string& root, std::unique_ptr<ScsiTransport> t);
// Raíces de los volúmenes de los discos USB apuntados.
std::vector<std::string> usb_disk_volumes();
// Lo quita (se ha desconectado o se va a quitar): también su disco virtual y su TOC, o sus volúmenes.
void detach_usb_drive(const std::string& root);

// Lectores USB apuntados y lo que tienen dentro; mira si se ha metido o sacado un disco y, si hay uno nuevo, lee su
// TOC y su sistema de archivos (puede tardar). Lo usa optical_drives() fuera de Windows.
std::vector<OpticalDrive> usb_optical_drives();
// Expulsa el disco de un lector USB, o deja listo para quitar un disco USB (cualquiera de sus volúmenes): "" si se
// ha podido, el motivo si no, o "?" si [root] no es de un lector ni de un disco USB.
std::string usb_eject(const std::string& root);
// Nombre del lector («ASUS SDRW-08D2S-U»), o "" si no es un lector USB apuntado.
std::string usb_drive_name(const std::string& root);

}  // namespace totalteca
