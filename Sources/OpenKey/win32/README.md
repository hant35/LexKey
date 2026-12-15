# LexKey cho Windows

Mã nguồn ứng dụng LexKey trên Windows (Win32 C++), kế thừa từ [OpenKey](https://github.com/tuyenvm/OpenKey) của Mai Vũ Tuyên.

- Chỉ hỗ trợ kiểu gõ **Telex** và bảng mã **Unicode dựng sẵn**. Không hỗ trợ bất kỳ kiểu gõ hay bảng mã nào khác.
- Giới thiệu, tính năng, cách cài đặt và cách build: xem [README chính](../../../README.md).

Build nhanh (Visual Studio 2019 trở lên):

```bash
msbuild -m -target:Rebuild -p:Configuration=Release -p:Platform=x64 .\OpenKey
```
