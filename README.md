<p align="center">
  <img src="Sources/OpenKey/macOS/ModernKey/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" height="128" alt="Biểu tượng LexKey">
</p>

<h1 align="center">LexKey</h1>

<p align="center">
  Bộ gõ tiếng Việt mã nguồn mở cho macOS và Windows: <b>chỉ Telex, chỉ Unicode</b>, gọn nhẹ và không gạch chân.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/giấy_phép-GPL--3.0-blue.svg" alt="Giấy phép GPL-3.0"></a>
  <img src="https://img.shields.io/badge/macOS-12%2B-black.svg?logo=apple" alt="macOS 12 trở lên">
  <img src="https://img.shields.io/badge/Windows-x86%20%7C%20x64-0078D6.svg?logo=windows" alt="Windows x86 và x64">
  <a href="https://github.com/tuyenvm/OpenKey"><img src="https://img.shields.io/badge/dựa_trên-OpenKey-orange.svg" alt="Dựa trên OpenKey"></a>
</p>

> [!IMPORTANT]
> **LexKey sử dụng lại mã nguồn của [OpenKey](https://github.com/tuyenvm/OpenKey)**, bộ gõ tiếng Việt mã nguồn mở của tác giả **Mai Vũ Tuyên** và cộng đồng đóng góp, phát hành theo giấy phép GNU GPL v3. LexKey là một nhánh (fork) đã được tinh gọn và thiết kế lại giao diện. Toàn bộ công lao về bộ máy xử lý tiếng Việt thuộc về các tác giả của OpenKey. LexKey **không phải** sản phẩm chính thức của OpenKey.

## Mục lục

- [Giới thiệu](#giới-thiệu)
- [Kiểu gõ và bảng mã được hỗ trợ](#kiểu-gõ-và-bảng-mã-được-hỗ-trợ)
- [Tính năng](#tính-năng)
- [Ảnh chụp màn hình](#ảnh-chụp-màn-hình)
- [Yêu cầu hệ thống](#yêu-cầu-hệ-thống)
- [Cài đặt](#cài-đặt)
- [Build từ mã nguồn](#build-từ-mã-nguồn)
- [Cấu trúc mã nguồn](#cấu-trúc-mã-nguồn)
- [Khác biệt so với OpenKey](#khác-biệt-so-với-openkey)
- [Đóng góp](#đóng-góp)
- [Ghi công](#ghi-công)
- [Giấy phép](#giấy-phép)

## Giới thiệu

Bộ gõ mặc định của macOS dùng cơ chế "preedit" nên chữ đang gõ luôn bị gạch chân và hay lỗi trong trình duyệt, Excel hay ô tìm kiếm. LexKey (kế thừa từ OpenKey) bắt phím ở mức hệ thống rồi thay chữ bằng cách gửi phím **Backspace** kèm ký tự đã có dấu. Nhờ vậy không có gạch chân và gõ được trong hầu hết ứng dụng.

LexKey chọn hướng tối giản: chỉ một kiểu gõ, một bảng mã, không màn hình giới thiệu, không tự kiểm tra cập nhật, không gửi dữ liệu ra ngoài.

## Kiểu gõ và bảng mã được hỗ trợ

| | Hỗ trợ | Không hỗ trợ |
|---|---|---|
| **Kiểu gõ** | Telex | VNI, Simple Telex và **mọi kiểu gõ khác** |
| **Bảng mã** | Unicode dựng sẵn (precomposed) | TCVN3 (ABC), VNI Windows, Unicode tổ hợp, CP1258 và **mọi bảng mã khác** |

LexKey **chỉ** hỗ trợ kiểu gõ Telex và bảng mã Unicode dựng sẵn. Nếu bạn cần VNI hay TCVN3, hãy dùng [OpenKey](https://github.com/tuyenvm/OpenKey) bản gốc.

## Tính năng

**Gõ tiếng Việt**
- Đặt dấu kiểu mới (oà, uý) hoặc kiểu cũ (òa, úy).
- Bỏ dấu tự do: gõ dấu ở bất kỳ đâu trong từ.
- Kiểm tra chính tả, tự khôi phục phím khi gõ từ không phải tiếng Việt.
- Cho phép z, w, j, f làm phụ âm đầu; tạm tắt kiểm tra chính tả bằng phím ⌃ (Ctrl).
- Gõ nhanh phụ âm: `cc→ch`, `gg→gi`, `kk→kh`, `nn→ng`, `qq→qu`, `pp→ph`, `tt→th`.
- Gõ tắt phụ âm đầu (`f→ph`, `j→gi`, `w→qu`) và phụ âm cuối (`g→ng`, `h→nh`, `k→ch`).
- Tự viết hoa chữ cái đầu câu.

**Chuyển chế độ**
- Phím tắt chuyển Việt / Anh tuỳ chọn (mặc định `⌥Z`), có thể kèm tiếng beep.
- Nhớ chế độ gõ riêng cho từng ứng dụng.
- macOS: tự tắt tiếng Việt khi bạn dùng nguồn nhập khác của hệ thống (ví dụ tiếng Nhật).
- Tạm tắt LexKey bằng phím ⌘ (macOS) hoặc Alt (Windows) cho từ đang gõ.

**Gõ tắt (macro)**
- Bảng gõ tắt không giới hạn độ dài, nhập và xuất ra tệp văn bản.
- Viết hoa theo từ viết tắt: `ko → không`, `Ko → Không`, `KO → KHÔNG`.
- Dùng được cả khi đang ở chế độ tiếng Anh.

**Công cụ chuyển mã**
- Đổi chữ hoa / thường / hoa đầu câu / hoa đầu mỗi từ và bỏ dấu tiếng Việt cho văn bản Unicode trong clipboard.
- Phím tắt chuyển mã nhanh: sao chép, nhấn phím tắt, dán.

**Tương thích**
- Sửa lỗi lặp chữ ở thanh địa chỉ trình duyệt, Excel và các ô tự hoàn thành; sửa lỗi riêng cho Chrome, Brave, Edge.
- Tương thích bàn phím Dvorak, Colemak (thử nghiệm).
- macOS: tự phục hồi khi hệ thống tắt luồng bắt phím, cảnh báo khi một ứng dụng đang bật Secure Input.

## Ảnh chụp màn hình

| Bộ gõ | Gõ tắt |
|---|---|
| ![Tab Bộ gõ](docs/images/settings-typing.png) | ![Tab Gõ tắt](docs/images/settings-macro.png) |
| **Chuyển mã** | **Hệ thống (giao diện tối)** |
| ![Tab Chuyển mã](docs/images/settings-convert.png) | ![Tab Hệ thống](docs/images/settings-system-dark.png) |

## Yêu cầu hệ thống

| Nền tảng | Phiên bản | Ghi chú |
|---|---|---|
| macOS | 12 Monterey trở lên | Cần quyền Trợ năng (Accessibility) |
| Windows | Windows 10 trở lên, x86 và x64 | Bật tuỳ chọn "Chạy với quyền Admin" nếu cần gõ tiếng Việt trong game |

> [!WARNING]
> Hãy tắt hẳn các bộ gõ tiếng Việt khác (OpenKey, EVKey, Unikey, bộ gõ tiếng Việt của hệ điều hành…) khi dùng LexKey. Hai bộ gõ chạy cùng lúc sẽ xung đột và làm sai chữ.

## Cài đặt

Tải bản mới nhất ở trang [Releases](https://github.com/hant35/LexKey/releases/latest):

| Tệp | Dành cho |
|---|---|
| `LexKey-<phiên bản>-macOS.zip` | macOS 12 trở lên (Apple Silicon và Intel) |
| `LexKey-<phiên bản>-Windows.zip` | Windows 10 trở lên, gồm `LexKey64.exe` và `LexKey32.exe` |

Bạn cũng có thể [build từ mã nguồn](#build-từ-mã-nguồn).

### macOS

1. Giải nén, kéo `LexKey.app` vào thư mục **Applications**.
2. Bản phát hành chưa được Apple công chứng (notarize), nên lần đầu macOS sẽ chặn. Bấm chuột phải vào `LexKey.app` → **Mở** → **Mở**. Nếu vẫn bị chặn, vào **Cài đặt hệ thống → Quyền riêng tư & Bảo mật**, bấm **Vẫn mở**, hoặc chạy lệnh:
   ```bash
   xattr -dr com.apple.quarantine /Applications/LexKey.app
   ```
3. Vào **Cài đặt hệ thống → Quyền riêng tư & Bảo mật → Trợ năng**, bật **LexKey**.
4. Biểu tượng LexKey xuất hiện trên thanh menu. Bấm vào để bật / tắt tiếng Việt hoặc mở **Cài đặt…**.

Mỗi lần thay bản build khác, macOS có thể yêu cầu cấp lại quyền Trợ năng: gỡ LexKey khỏi danh sách rồi thêm lại.

Nếu trước đây bạn dùng OpenKey, LexKey sẽ tự chép cài đặt và bảng gõ tắt của OpenKey sang trong lần mở đầu tiên.

### Windows

1. Giải nén rồi chạy `LexKey64.exe` (Windows 64-bit) hoặc `LexKey32.exe` (32-bit).
2. Tệp chưa được ký số nên Windows SmartScreen có thể cảnh báo: bấm **Thông tin thêm → Vẫn chạy**.
3. Biểu tượng LexKey xuất hiện ở khay hệ thống. Bấm chuột phải để mở bảng điều khiển.

Cài đặt được lưu trong registry tại `HKEY_CURRENT_USER\SOFTWARE\Hana\LexKey`. Cài đặt cũ của OpenKey được chép sang tự động ở lần chạy đầu.

## Build từ mã nguồn

Dự án không có bộ kiểm thử tự động; cách kiểm tra là build rồi gõ thử trong ứng dụng thật.

### macOS

Yêu cầu: Xcode 15 trở lên.

```bash
git clone https://github.com/hant35/LexKey.git
cd LexKey
xcodebuild -project Sources/OpenKey/macOS/OpenKey.xcodeproj -scheme OpenKey -configuration Release build
```

Bạn cũng có thể mở `Sources/OpenKey/macOS/OpenKey.xcodeproj` trong Xcode và chọn **Product → Archive**. Nếu không có chứng chỉ ký của nhóm phát triển, hãy chọn nhóm của bạn trong mục *Signing & Capabilities* hoặc build với chữ ký ad-hoc:

```bash
xcodebuild -project Sources/OpenKey/macOS/OpenKey.xcodeproj -scheme OpenKey -configuration Release \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= build
```

Biểu tượng ứng dụng được sinh bằng script (chạy trong `Sources/OpenKey/macOS`):

```bash
swift tools/make_app_icon.swift
```

### Windows

Yêu cầu: Visual Studio 2019 trở lên với bộ công cụ *Desktop development with C++*.

```bash
msbuild -m -target:Rebuild -p:Configuration=Release -p:Platform=x64 .\Sources\OpenKey\win32\OpenKey
```

Đổi `x64` thành `x86` để build bản 32-bit. GitHub Actions trong `.github/workflows/msbuild.yml` build cả hai bản cho mỗi lần đẩy mã.

## Cấu trúc mã nguồn

```
Sources/OpenKey/
├── engine/   Bộ máy xử lý tiếng Việt viết bằng C++, dùng chung cho mọi nền tảng
├── macOS/    Ứng dụng macOS (Objective-C / Objective-C++)
│   └── ModernKey/   Mã nguồn chính: bắt phím, thanh menu, cửa sổ cài đặt
├── win32/    Ứng dụng Windows (Win32 C++)
└── linux/    Chưa phát triển
```

- `engine/Engine.cpp`: hàm `vKeyHandleEvent()` nhận từng phím và trả về số phím Backspace cần gửi cùng các ký tự thay thế.
- `macOS/ModernKey/OpenKey.mm` và `win32/OpenKey/OpenKey/OpenKey.cpp`: lớp nối giữa hệ điều hành và bộ máy, mọi thay đổi về cách xử lý phải sửa ở cả hai.
- Tên tệp, lớp và target trong mã nguồn vẫn giữ tên OpenKey để dễ đối chiếu với dự án gốc.

## Khác biệt so với OpenKey

- Đổi tên thành LexKey; định danh ứng dụng `vn.hana.lexkey`.
- Chỉ giữ kiểu gõ Telex và bảng mã Unicode dựng sẵn; bỏ VNI, Simple Telex, TCVN3, VNI Windows, Unicode tổ hợp và CP1258.
- macOS: gộp mọi cửa sổ vào một cửa sổ cài đặt duy nhất theo phong cách macOS hiện đại, hỗ trợ giao diện tối, biểu tượng mới trên thanh menu và Dock.
- Bỏ màn hình giới thiệu, bỏ tự kiểm tra và tự cài bản cập nhật (cả trình cập nhật `OpenKeyUpdate`) trên cả hai nền tảng.
- Tự chuyển cài đặt và bảng gõ tắt từ OpenKey sang trong lần chạy đầu tiên.

Lịch sử thay đổi chi tiết xem tại [CHANGELOG.md](CHANGELOG.md).

## Đóng góp

Mọi đóng góp đều được hoan nghênh:

1. Fork kho mã và tạo nhánh mới từ `master`.
2. Sửa mã, build và gõ thử trên nền tảng bạn thay đổi. Nếu thay đổi bộ máy trong `engine/`, hãy kiểm tra cả macOS và Windows.
3. Mở Pull Request, mô tả rõ vấn đề và cách bạn đã kiểm tra.

Lỗi trong bộ máy xử lý tiếng Việt nhiều khả năng cũng có ở OpenKey; hãy cân nhắc báo cho [dự án gốc](https://github.com/tuyenvm/OpenKey/issues).

## Ghi công

- **[OpenKey](https://github.com/tuyenvm/OpenKey)**: © 2019 Mai Vũ Tuyên và cộng đồng đóng góp. LexKey sử dụng lại bộ máy xử lý tiếng Việt, mã bắt phím và phần lớn mã nguồn của OpenKey.
- Cảm ơn tất cả những người đã đóng góp cho OpenKey qua các Pull Request và báo lỗi.

## Giấy phép

LexKey được phát hành theo giấy phép **GNU General Public License v3.0**, giống như OpenKey. Xem toàn văn tại [LICENSE](LICENSE).

Bạn được tự do sử dụng, sửa đổi và phân phối lại. Nếu phân phối bản sửa đổi, bạn phải công khai mã nguồn theo cùng giấy phép và giữ nguyên thông tin bản quyền của OpenKey và LexKey.
