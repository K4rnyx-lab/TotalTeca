#!/bin/bash
# Imágenes de prueba NTFS y exFAT (datos inventados).
set -e
D=${1:-/tmp/tt-imagenes}; mkdir -p $D
cd $D; rm -rf m *.img; mkdir m
llenar() {  # $1 = carpeta montada, $2 = carpeta de vídeo
  mkdir -p "$1/Música/Álbum Ñandú" "$1/Vacía" "$1/$2" "$1/Muchos"
  echo hola > "$1/LEEME.TXT"
  yes "cancion" | head -c 5000 > "$1/Música/Álbum Ñandú/01 Canción.mp3"
  yes "video" | head -c 300000 > "$1/$2/grande.vob"
  for i in $(seq 1 200); do echo $i > "$1/Muchos/archivo con un nombre largo número $i.txt"; done
  # Archivo troceado: llenar con trozos, borrar uno de cada dos y escribir uno grande.
  mkdir "$1/t"; for i in $(seq 1 40); do head -c 40000 /dev/zero > "$1/t/$i"; done
  for i in $(seq 1 2 40); do rm "$1/t/$i"; done
  yes "troceado" | head -c 600000 > "$1/Troceado.bin"
  rm -rf "$1/t"
  mkdir -p "$1/System Volume Information"; echo x > "$1/System Volume Information/x"
  touch -d "2020-05-17 10:30:00 UTC" "$1/LEEME.TXT"
}
truncate -s 16M ntfs.img; mkntfs -q -F -f -L "NTFS PRUEBA" ntfs.img >/dev/null 2>&1
ntfs-3g ntfs.img m; llenar m VIDEO_TS; umount m
truncate -s 8M exfat.img; mkfs.exfat -L "EXFAT PRUEB" exfat.img >/dev/null
L=$(losetup -f --show exfat.img); mount.exfat-fuse $L m; llenar m BDMV; umount m; sleep 1; losetup -d $L
# Disco con MBR: FAT pequeña (como UEFI_NTFS de Rufus) y NTFS.
truncate -s 20M mbr.img
printf 'label: dos\nstart=2048, size=32768, type=7\nstart=34816, size=2048, type=ef\n' | sfdisk -q mbr.img
dd if=ntfs.img of=mbr.img bs=512 seek=2048 conv=notrunc status=none
# Disco con GPT y exFAT.
truncate -s 10M gpt.img
printf 'label: gpt\nstart=2048, size=16384, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7\n' | sfdisk -q gpt.img
dd if=exfat.img of=gpt.img bs=512 seek=2048 conv=notrunc status=none
ls -la *.img
