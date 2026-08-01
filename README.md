# Downgrade Armbian/OpenHub Kernel 6 → 5.15.201 (HG680P)

Install dan downgrade kernel OpenHub dari kernel 6 ke kernel 5.15.201 pada STB HG680P / B860H dengan Armbian 64-bit.

## DTB

```text
meson-gxl-s905x-p212.dtb
```

---

## Masuk ke Folder Kernel

```bash
cd /boot/
```

```bash
mv -f 5.15.201.tar.gz /root.
```

```bash
tar -xvf 5.15.201.tar.gz
```

```bash
cd ~/5.15.201
```

---

## Ekstrak File Kernel

```bash
tar -xvf boot-5.15.201-ophub.tar.gz
tar -xvf modules-5.15.201-ophub.tar.gz
```

Tidak perlu ekstrak:

- `dtb-amlogic-5.15.201-ophub.tar.gz`
- `header-5.15.201-ophub.tar.gz`

---

## Copy Kernel & Initrd

OpenHub HG680P menggunakan `/boot/zImage`.

```bash
cp -f vmlinuz-5.15.201-ophub /boot/zImage
cp -f uInitrd-5.15.201-ophub /boot/uInitrd
```

---

## Install Modules

```bash
cp -rf 5.15.201-ophub /lib/modules/
```

---

## (Optional) Copy Config & System.map

```bash
cp -f config-5.15.201-ophub /boot/
cp -f System.map-5.15.201-ophub /boot/
```

```bash
cd /boot/dtb/amlogic/
```

```bash
rm -f meson-gxl-s905x-p212.dtb
```

```bash
cp -f meson-gxl-s905x-p212.dtb /boot/dtb/amlogic/
```

```bash
rm 5.15.201.tar.gz
rm -r 5.15.201
```

## Set DTB

Edit:

```bash
nano /boot/uEnv.txt
```

Isi:

```txt
dtb_name=/dtb/amlogic/meson-gxl-s905x-p212.dtb
```

atau:

```txt
fdtfile=amlogic/meson-gxl-s905x-p212.dtb
```

---

## Reboot

```bash
reboot
```

---

## Verify

```bash
uname -r
```

Expected output:

```text
5.15.201-ophub
```

---

## Notes

OpenHub HG680P boot menggunakan:

- `/boot/zImage`
- `/boot/uInitrd`
- `uEnv.txt`

Bukan menggunakan:

- `/boot/Image`
- `extlinux.conf`


---

## Remove Old Kernel (Optional)

Setelah downgrade berhasil ke `5.15.201-ophub`, kernel lama dapat dihapus untuk menghemat storage.

Cek kernel aktif:

```bash
uname -r
```

Pastikan output:

```text
5.15.201-ophub
```

Hapus modules kernel lama:

```bash
rm -rf /lib/modules/6.1.87-ophub
```

Hapus file kernel lama di `/boot`:

```bash
rm -f /boot/*6.1.87-ophub*
```

Cek isi `/boot`:

```bash
ls /boot
```

Pastikan file berikut masih ada dan **jangan dihapus**:

```text
zImage
uInitrd
```

Reboot:

```bash
reboot
```
