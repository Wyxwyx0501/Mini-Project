# Administrator 账号管理联调说明

## 已完成的功能

- 用户账号列表
- 用户名、姓名、社团名称和学号搜索
- 按角色筛选
- 按启用状态筛选
- 创建账号
- 编辑账号
- 启用或停用账号
- 删除或归档账号
- 当前管理员不能停用或删除自己
- Participant 账号填写学号
- Organizer 账号填写社团名称

## 使用的接口

```text
GET    /api/admin/users
GET    /api/admin/users/{userId}
POST   /api/admin/users
PUT    /api/admin/users/{userId}
PATCH  /api/admin/users/{userId}/status
DELETE /api/admin/users/{userId}
```

所有请求都携带：

```text
Authorization: Bearer <access_token>
Content-Type: application/json; charset=UTF-8
```

## 真实后端联调模式

先启动 Ktor 后端，然后在 `D:\miniproject` 执行：

```powershell
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=http://localhost:8080
```

使用后端数据库中的真实 ADMIN 账号登录。

## 不启动后端的 Mock 预览模式

```powershell
flutter run -d chrome --web-port 5173 --dart-define=USE_MOCK_API=true
```

Mock Administrator 账号：

```text
用户名：administrator
密码：demo123
身份：Administrator
```

Mock 模式中的创建、编辑、启用、停用和删除只影响当前网页内存。刷新网页后恢复初始模拟数据，不会修改真实后端数据库。

## 代码位置

| 文件 | 作用 |
| --- | --- |
| `lib/screens/admin_users_screen.dart` | Administrator 页面、筛选、表格和账号表单 |
| `lib/services/admin_service.dart` | 六个账号管理接口和 JSON 解析 |
| `lib/models/admin_user.dart` | 用户账号和表单数据模型 |
| `lib/config/api_config.dart` | 后端地址和 Mock 模式开关 |
| `lib/screens/home_shell.dart` | Administrator 底部 Accounts 页面入口 |
| `lib/app.dart` | 把真实或 Mock 模式传给 Administrator 页面 |
| `test/admin_service_test.dart` | Bearer Token、列表解析和账号操作测试 |

## 后端列表响应

前端同时兼容以下两种 `data` 格式。

分页格式：

```json
{
  "success": true,
  "data": {
    "items": [],
    "page": 1,
    "pageSize": 20,
    "total": 0,
    "totalPages": 0
  }
}
```

直接数组格式：

```json
{
  "success": true,
  "data": []
}
```

每个账号至少需要：

```json
{
  "id": "user001",
  "username": "dance_club",
  "displayName": "Dance Club",
  "role": "ORGANIZER",
  "clubName": "Dance Club",
  "studentId": null,
  "isActive": true
}
```

## 出现问题时修改哪里

### 后端地址或端口改变

修改启动命令中的：

```text
API_BASE_URL
```

默认地址位于：

```text
lib/config/api_config.dart
```

### Administrator 接口路径或 JSON 字段改变

修改：

```text
lib/services/admin_service.dart
```

### 页面布局、按钮或英文提示改变

修改：

```text
lib/screens/admin_users_screen.dart
```

### 用户字段改变

修改：

```text
lib/models/admin_user.dart
```

### 后端角色字符串改变

修改：

```text
lib/models/user_role.dart
```

### 页面显示 Unable to connect to the server

检查：

1. Ktor 后端是否启动。
2. `API_BASE_URL` 是否正确。
3. 后端是否允许 `localhost:5173` 的 CORS。
4. CORS 是否允许 `Authorization` 和 `Content-Type`。
5. 登录返回的 Token 是否有效。

### 页面显示 unsupported account role

后端 `role` 必须是：

```text
PARTICIPANT
ORGANIZER
REVIEWER
ADMIN
```

### 创建或修改成功但前端解析失败

`POST /api/admin/users` 和 `PUT /api/admin/users/{userId}` 成功后，需要在 `data` 中返回完整账号对象，而不仅是成功消息。
