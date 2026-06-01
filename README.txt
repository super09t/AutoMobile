# Automobile - Lineage W USB Debug Starter

## Quick start tren may moi
1. Mo PowerShell tai thu muc `D:\Automobile`
2. Chay setup:
   - `./setup.ps1`
3. Gan serial dien thoai:
   - `./set-serial.ps1 -Serial <serial>`
   - Hoac sua tay `config.json`
4. Cam dien thoai USB + bat USB debugging
5. Chay doctor:
   - `./doctor.ps1`
6. Chay thu:
   - `./launch_lineagew_usb.bat`
   - Bam `P` de chup anh FULL + mo crop thu cong
   - Bam `K` de chup anh FULL only (khong crop)
   - Sau do keo chuot tren cua so crop:
     - `ENTER/SPACE` de luu crop
     - `C` de huy crop
   - Bam `Q` de thoat

## File quan trong
- `setup.ps1`: cai moi truong Python + thu vien + bootstrap adb/scrcpy
- `doctor.ps1`: kiem tra nhanh moi thu da san sang
- `set-serial.ps1`: cap nhat serial vao `config.json`
- `config.template.json`: mau config de copy sang `config.json`
- `src/lineagew_usb_bot_starter.py`: script test ADB screenshot/tap
  - Co che do hotkey `P` (capture+crop), `K` (capture-only), `Q` (quit)
  - Moi lan `P` co the crop thu cong bang chuot va luu file `*_crop.png`
  - Khong luu file JSON metadata

## Portable workflow (Git)
- Commit source + scripts + `requirements.txt` + `config.template.json`
- Khong commit `config.json`, `env`, `captures`, `logs`, `tools`
- Tren may moi: clone repo -> chay `setup.ps1` -> chay `doctor.ps1`

## Ghi chu
- Co the override serial tam thoi:
  - PowerShell: `$env:ADB_SERIAL="your_serial"`
- Chay scrcpy:
  - `tools\\scrcpy\\scrcpy.exe -s <serial>`
