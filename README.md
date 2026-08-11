# BLE Data Tool (ToolChangeServer)

Ứng dụng iOS nội bộ dùng để migrate/đồng bộ dữ liệu nhà Homegy giữa Firebase và AWS IoT Shadow.

## 1) Tổng quan

Project này là app iOS (`ToolChangeServer`) xây bằng UIKit + CocoaPods.

Các chức năng chính:

- Đăng nhập Firebase và AWS.
- Đọc dữ liệu nhà từ Firestore collection `HomegyPro`.
- Chuyển đổi format room/wall/device cũ từ Firebase.
- Publish dữ liệu đã chuyển đổi lên AWS IoT Thing Shadow (named shadows).
- Lấy dữ liệu room/wall hiện có từ AWS và publish lại theo format phân trang chuẩn hóa.

## 2) Công nghệ sử dụng

- Swift (UIKit)
- Firebase:
  - Auth
  - Firestore
  - Storage
  - Crashlytics
- AWS:
  - AWSMobileClient
  - AWSIoT
  - AWSS3

Cấu hình dependency nằm ở `Podfile`.

## 3) Cấu trúc project

```text
ToolChangeServer/
  AppDelegate.swift         # khởi tạo app (Firebase + AWS)
  ViewController.swift      # action UI: sync/create/get-data
  AWSDataManager.swift      # kết nối AWS IoT, subscribe, publish, parse shadow
  DatabaseManager.swift     # đọc Firestore + chuyển đổi schema cũ
  DataManager.swift         # state dùng chung trong bộ nhớ
  HomegyModel.swift         # model room/wall/device
  Constants.swift           # hằng số key, enum, thông số AWS
  Functions.swift           # hàm tiện ích
  Extensions.swift          # extension UIKit/Foundation

ToolChangeServer.xcodeproj/
ToolChangeServer.xcworkspace/
Podfile
Podfile.lock
```

Lưu ý: `ToolChangeServer/BLEMeshHomegy/AWSDataManager.swift` có trong repo nhưng không nằm trong target source hiện tại của app.

## 4) Luồng dữ liệu

### A. Đồng bộ Firebase -> AWS

1. `DatabaseManager.getAllHomeInfo` hoặc `firebaseSyncHomeInfo` đọc document Firestore từ `HomegyPro`.
2. `processDataFirebase` parse:
   - floor, room, wall, device
   - scene
   - metadata đặc biệt (curtain, audio, RTSP, mapping loại thiết bị đặc biệt)
3. Ảnh wall được tải từ Firebase Storage, lấy kích thước để tính lại tọa độ.
4. Dữ liệu được chia theo page size và publish lên named shadow:
   - `r_<page>` cho room/wall
   - `s_<page>` cho scene
   - shadow thông tin account

### B. Lấy dữ liệu AWS + chuẩn hóa

1. `registerSubscriptions` subscribe topic:
   - `$aws/things/<homeId>/shadow/name/+/get/accepted`
2. App gửi request lấy account + các trang room/wall.
3. `handleMessage` parse payload vào model trong bộ nhớ.
4. `checkFinishLoad` publish lại room/wall theo phân trang chuẩn hóa lên AWS.

## 5) Build & Run

### Yêu cầu

- macOS + Xcode (build qua workspace)
- Đã cài CocoaPods
- File cấu hình Firebase hợp lệ: `ToolChangeServer/GoogleService-Info.plist`
- AWS IoT/Cognito cấu hình đúng trong `Constants.swift`
- Cấu hình signing/provisioning hợp lệ để chạy app iOS

### Cài dependency

```bash
pod install
```

Luôn mở project bằng:

```bash
open ToolChangeServer.xcworkspace
```

Sau đó:

1. Chọn target `ToolChangeServer`.
2. Chọn simulator hoặc thiết bị.
3. Build và Run bằng Xcode.

## 6) Chức năng trên màn hình chính

- `Sync All`: duyệt tất cả home trong Firestore và đồng bộ.
- `Sync Sample`: chỉ đồng bộ home ID nhập ở ô text.
- `Get Data`: lấy shadow AWS của home ID nhập vào, sau đó publish lại room/wall theo format chuẩn.
- `Create`: tạo AWS Thing cho home ID nhập vào và khởi tạo dữ liệu room/wall mặc định.
- `Gen Pass`: tạo mật khẩu HMAC xác định từ email và copy vào clipboard.

## 7) Ghi chú cấu hình

Các hằng số AWS nằm trong `ToolChangeServer/Constants.swift`:

- `IOT_ENDPOINT_*`
- `IDENTITY_POOL_ID_*`
- `ARN_CERTIFICATE_*`
- `POLICY_NAME_*`
- cờ `ACCOUNT_DS` để chuyển profile account

Cấu hình lúc app khởi động:

- Firebase init trong `AppDelegate`
- AWS service registration trong `AWSDataManager.configureAWS`

## 8) Cảnh báo bảo mật (Quan trọng)

Source hiện tại đang chứa thông tin nhạy cảm hardcode, bao gồm:

- AWS identifiers và certificate ARN
- thông tin đăng nhập AWS hardcode trong `ViewController.loginAWS`
- logic auth/password có tính xác định trong các hàm helper

Khuyến nghị hardening:

1. Đưa secrets sang runtime config an toàn hoặc CI secret manager.
2. Bỏ credential hardcode khỏi source.
3. Rotate toàn bộ credential/certificate đã lộ.
4. Giới hạn policy AWS IoT theo nguyên tắc quyền tối thiểu.

## 9) Xử lý sự cố

- Build lỗi Pod mismatch:
  - chạy lại `pod install` rồi build lại.
- AWS không lên trạng thái `.connected`:
  - kiểm tra endpoint, identity pool, certificate, IoT policy.
- Firebase sync trả dữ liệu rỗng:
  - kiểm tra collection `HomegyPro` và user đăng nhập app.
- Không có tọa độ theo ảnh wall:
  - kiểm tra key ảnh trong Firebase Storage và quyền tải ảnh.

## 10) Gợi ý bảo trì

- Giữ `Constants.swift` sạch, tránh commit thêm credential.
- Nên bổ sung unit test cho:
  - parser room/wall/device
  - parser scene
  - logic tách trang theo kích thước payload
- Bổ sung log chi tiết topic publish + kích thước payload để debug production dễ hơn.
# homegy_tool_v1--v2
# homegy_tool_v1--v2
