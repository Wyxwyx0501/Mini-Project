# 校园活动平台二维码与活动提醒功能交接说明

你好，接下来请你负责校园活动平台中的两个功能：

1. 活动二维码生成与展示
2. Participant 移动端扫码报名和活动提醒

这份文档说明当前项目状态、你的开发范围、接口约定、协作规则和验收要求。开始修改公共代码前，如果遇到与本文档不同的情况，请先沟通确认。

## 一 项目基本信息

项目名称：Campus Activities Platform

前端技术：Flutter

项目目录：

```text
D:\miniproject
```

当前主要运行平台：电脑网页端 Flutter Web

后续目标：扩展 Android 移动端，未来条件允许时扩展 iOS

后端技术：Ktor 和 SQLite

后端默认地址：

```text
http://localhost:8080
```

启动前端的参考命令：

```powershell
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=http://localhost:8080
```

## 二 当前项目进度

目前已经完成：

- 英文登录页面
- Participant、Organizer、Reviewer 和 Administrator 身份选择
- 登录和退出真实 API 接入
- 四种角色共用活动首页
- 活动搜索、分页和轮播图
- 活动详情页面
- Participant 报名按钮的前端效果
- Organizer 活动创建、修改、分类查看和报名名单页面
- Reviewer 待审批、审批历史界面、通过、拒绝和场地冲突界面
- 网页端扫码不可用提示

目前仍使用 Mock 数据的部分：

- 活动列表
- 报名数据
- Organizer 活动数据
- Reviewer 审核数据

已经使用真实后端的部分：

- `POST /api/login`
- `POST /api/logout`

当前网页端扫码页面显示：

```text
QR code scanning is not available on the web.
Please use the mobile app to scan an activity code.
```

网页端需要继续保留这个提示，不要求网页浏览器直接调用摄像头扫码。

## 三 你的负责范围

你主要负责以下内容：

### 1 Organizer 活动二维码

- 只有状态为 `APPROVED` 的活动可以生成或显示二维码。
- `PENDING`、`REJECTED` 和 `CANCELLED` 活动不能显示可报名二维码。
- Organizer 只能查看自己活动的二维码。
- 二维码不能包含用户 Token、密码、学生信息或报名成功状态。
- 二维码只包含活动定位信息，例如活动 ID 或活动 Deep Link。

推荐二维码内容：

```text
campusactivities://activities/activity001
```

如果暂时不做 Deep Link，也可以使用简单的版本化 JSON：

```json
{
  "type": "CAMPUS_ACTIVITY",
  "version": 1,
  "activityId": "activity001"
}
```

二维码应当由 Flutter 根据字符串内容本地渲染。后端只需要提供二维码内容，不一定需要保存 PNG 图片。

### 2 Participant 移动端扫码

扫码流程：

```text
Participant 打开 Scan 页面
        ↓
请求相机权限
        ↓
扫描并解析二维码
        ↓
读取 activityId
        ↓
请求活动详情
        ↓
显示活动确认页面
        ↓
Participant 主动点击 Register
        ↓
调用报名接口
```

扫码后不能自动报名。必须先显示以下信息，让学生确认：

- 活动名称
- 活动海报
- 活动时间
- 活动地点
- 活动类型
- 当前报名人数和人数上限
- 当前是否可以报名

报名统一调用：

```text
POST /api/registrations
```

请求：

```json
{
  "activityId": "activity001"
}
```

扫码页面需要处理：

- 非本系统二维码
- 二维码数据格式错误
- 活动不存在
- 活动尚未通过审核
- 活动已经取消
- 报名已经截止
- 报名人数已满
- 当前学生已经报名
- 当前用户不是 Participant
- 相机权限被拒绝
- 网络连接失败

所有用户可见页面文字必须使用英文。

### 3 活动提醒

第一阶段建议实现：

- 应用内提醒设置
- 移动端本地通知

第一阶段暂时不要求：

- 短信提醒
- 邮件提醒
- 微信提醒
- FCM 远程推送

默认提醒规则建议为：

- 活动开始前24小时提醒
- 活动开始前1小时提醒

Participant 可以针对单个已报名活动关闭或修改提醒。

提醒需要处理这些变化：

- 学生报名成功后创建默认提醒。
- 学生取消报名后取消对应提醒。
- Organizer 修改活动时间后重新计算提醒时间。
- 活动被取消后取消全部未发送提醒。
- 活动修改后重新进入 `PENDING` 时暂停提醒。
- 活动重新通过审核后恢复并重新计算提醒。
- 已经过期的提醒不能补发。
- 同一活动不能为同一学生创建重复提醒。

如果第一阶段使用本地通知，提醒设置仍建议保存在后端，避免换设备或重新安装应用后完全丢失。

## 四 建议后端接口

以下接口需要与后端开发人员确认，接口最终以团队共同确认的 API 合同为准。

### 1 获取活动二维码内容

```text
GET /api/activities/{activityId}/qr-code
```

权限：活动所属 Organizer

只有 `APPROVED` 活动允许调用。

推荐响应：

```json
{
  "success": true,
  "data": {
    "activityId": "activity001",
    "qrContent": "campusactivities://activities/activity001"
  }
}
```

### 2 扫码后获取活动详情

优先复用已有活动详情接口：

```text
GET /api/activities/{activityId}
```

后端只允许 Participant 获取 `APPROVED` 活动。

### 3 创建活动提醒

```text
POST /api/activities/{activityId}/reminders
```

请求示例：

```json
{
  "offsetMinutes": 1440,
  "channel": "LOCAL"
}
```

推荐响应：

```json
{
  "success": true,
  "data": {
    "id": "reminder001",
    "activityId": "activity001",
    "remindAt": "2026-12-05T10:00:00+08:00",
    "offsetMinutes": 1440,
    "channel": "LOCAL",
    "isEnabled": true
  }
}
```

### 4 获取我的提醒

```text
GET /api/reminders/my
```

### 5 修改提醒

```text
PATCH /api/reminders/{reminderId}
```

请求示例：

```json
{
  "offsetMinutes": 60,
  "isEnabled": true
}
```

### 6 删除提醒

```text
DELETE /api/reminders/{reminderId}
```

## 五 建议代码目录

你可以主要新增或修改以下目录：

```text
lib/
├── models/
│   ├── activity_qr.dart
│   └── activity_reminder.dart
├── services/
│   ├── qr_service.dart
│   └── reminder_service.dart
├── screens/
│   ├── scan/
│   │   ├── scan_screen.dart
│   │   └── scan_result_screen.dart
│   └── reminders/
│       └── reminder_settings_screen.dart
└── widgets/
    └── activity_qr_card.dart
```

如果要在当前项目增加移动端平台，还可能新增或修改：

```text
android/
ios/
```

Windows 环境可以先完成 Android。iOS 最终编译和签名需要 macOS。

可能使用的 Flutter 包：

```text
mobile_scanner
qr_flutter
flutter_local_notifications
timezone
```

请根据当前 Flutter SDK 选择兼容版本，不要直接复制旧项目中的版本号。

## 六 公共文件修改规则

以下文件属于公共核心文件，修改前请先沟通：

```text
lib/app.dart
lib/screens/home_shell.dart
lib/models/activity.dart
lib/models/user_role.dart
lib/services/auth_service.dart
pubspec.yaml
```

以下现有页面不要整体重写：

```text
lib/screens/login_screen.dart
lib/screens/organizer_activity_detail_screen.dart
lib/screens/reviewer_activity_detail_screen.dart
```

如果需要在 Organizer 活动详情中增加二维码入口，请尽量只增加独立组件和导航入口，不要重写原来的审批状态、修改活动和报名名单逻辑。

如果需要修改 `home_shell.dart` 中的 Scan 页面，请保留网页端提示，并只在支持的移动端进入真实扫码页面。

## 七 GitHub 协作方式

仓库建议使用 Private Repository。

分支约定：

```text
main
develop
feature/qr-code
feature/mobile-scanner
feature/activity-reminders
```

协作要求：

1. 不要直接向 `main` 推送代码。
2. 从最新的 `develop` 创建功能分支。
3. 二维码、扫码和提醒尽量分成独立提交。
4. 完成后提交 Pull Request 到 `develop`。
5. Pull Request 中写明修改文件、接口依赖和测试方法。
6. 如果与公共文件发生冲突，不要直接删除另一方代码，应先沟通后处理。

推荐提交信息：

```text
feat: add approved activity QR display
feat: add participant mobile QR scanner
feat: add scan result confirmation page
feat: add activity reminder settings
test: add QR and reminder tests
```

## 八 不允许提交到 GitHub 的内容

不要提交：

- 真实账号密码
- Bearer Token
- API Key
- Firebase 私钥
- Android 签名文件
- iOS 签名证书
- 包含真实用户数据的 SQLite 数据库
- `.env` 私密配置

上传前确认 `.gitignore` 包含：

```gitignore
.dart_tool/
build/
.idea/
*.iml
.env
.env.*
android/key.properties
android/app/*.jks
android/app/*.keystore
```

如果以后接入 Firebase，`google-services.json` 和 `GoogleService-Info.plist` 是否提交需要团队单独确认，不能自行提交包含敏感配置的文件。

## 九 页面和视觉要求

- 所有用户可见内容使用英文。
- 保持当前项目蓝色主色和圆角卡片风格。
- 电脑端优先，但移动端扫码页面必须适配手机尺寸。
- 页面不能出现 Flutter 布局溢出。
- 网络请求期间要显示加载状态。
- 请求失败时显示清晰的英文提示。
- 同一个提交按钮在请求期间不能重复点击。

## 十 验收标准

### 二维码

- `APPROVED` 活动可以显示正确二维码。
- `PENDING`、`REJECTED` 和 `CANCELLED` 活动不显示可报名二维码。
- 二维码中不包含用户 Token 或个人信息。
- Organizer 不能查看其他 Organizer 活动的二维码。

### 移动端扫码

- 可以请求和处理相机权限。
- 可以识别本系统二维码。
- 非本系统二维码有明确错误提示，不会崩溃。
- 扫码后显示正确的活动详情。
- 扫码后不会自动报名。
- 用户确认后才调用报名接口。
- 已报名、人数已满和报名截止都有正确提示。
- Web 端继续显示使用移动端扫码的提示。

### 活动提醒

- 报名成功后可以创建默认提醒。
- 可以开启、关闭或修改单个活动提醒。
- 取消报名后提醒被取消。
- 活动改期后提醒时间能够更新。
- 活动取消后不会继续提醒。
- 同一活动不会出现重复提醒。
- 已过期提醒不会补发。

### 代码质量

- `flutter analyze` 没有错误。
- 原有自动化测试仍然通过。
- 为二维码解析和提醒时间计算增加测试。
- Pull Request 中写清楚运行步骤和新增依赖。

## 十一 开发前需要确认的事项

开始开发前，请先确认以下内容：

1. 后端是否同意增加二维码内容接口。
2. 后端是否同意增加提醒的增删改查接口。
3. 第一阶段是否确定只做本地通知，不做 FCM。
4. 是否在当前 Flutter 项目中增加 Android 平台，而不是创建独立项目。
5. Android 最低系统版本和测试设备。

如果后端接口尚未完成，可以先使用 Mock Service 开发页面，但 Service 接口需要与最终 API 字段保持一致，方便后续替换。

## 十二 现有参考文档

项目中已有：

```text
BACKEND_API_REQUIREMENTS.md
LOGIN_LOGOUT_INTEGRATION.md
```

开发前请先阅读这两个文件，尤其注意角色名称、活动状态、Token 使用方法和后端地址配置。

