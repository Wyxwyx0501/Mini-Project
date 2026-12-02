# 登录与退出接口联调说明

## 当前接入范围

本轮只把登录和退出连接到真实后端：

- `POST /api/login`
- `POST /api/logout`

活动、报名、Organizer 和 Reviewer 数据暂时继续使用前端模拟数据。

当前 Token 只保存在应用运行内存中。刷新网页后需要重新登录，这是本轮预期行为。等登录和退出稳定后，再接入 Token 持久化和 `GET /api/me`。

## 前端代码位置

| 文件 | 作用 |
| --- | --- |
| `lib/config/api_config.dart` | 后端基础地址和接口地址拼接 |
| `lib/services/auth_service.dart` | 调用登录和退出接口、解析 JSON、添加 Bearer Token |
| `lib/models/user_role.dart` | 用户角色转换和登录会话数据 |
| `lib/screens/login_screen.dart` | 登录表单、加载状态和英文错误提示 |
| `lib/app.dart` | 保存当前会话、控制登录页和主页切换、执行退出 |
| `lib/screens/home_shell.dart` | Profile 页面和 Sign out 按钮 |
| `lib/data/mock_data.dart` | 仅供自动化测试使用的模拟认证服务 |
| `test/auth_service_test.dart` | 登录响应解析、Token 和角色不匹配测试 |

## 后端应返回的登录响应

```json
{
  "success": true,
  "data": {
    "token": "generated-access-token",
    "user": {
      "id": "user003",
      "username": "reviewer",
      "role": "REVIEWER",
      "isActive": true
    }
  }
}
```

必须保持以下字段名一致：

- `success`
- `data`
- `token`
- `user`
- `id`
- `username`
- `role`
- `isActive`

角色只能返回：

- `PARTICIPANT`
- `ORGANIZER`
- `REVIEWER`
- `ADMIN`

## 启动步骤

### 1 启动后端

确认 Ktor 后端运行在：

```text
http://localhost:8080
```

### 2 启动 Flutter Web

在 `D:\miniproject` 执行：

```powershell
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=http://localhost:8080
```

固定使用 `5173` 端口，便于后端配置 CORS。

### 3 Ktor CORS

后端需要允许 Flutter Web 的来源和请求头：

```kotlin
install(CORS) {
    allowHost("localhost:5173", schemes = listOf("http"))
    allowHost("127.0.0.1:5173", schemes = listOf("http"))

    allowHeader(HttpHeaders.ContentType)
    allowHeader(HttpHeaders.Authorization)

    allowMethod(HttpMethod.Options)
    allowMethod(HttpMethod.Get)
    allowMethod(HttpMethod.Post)
    allowMethod(HttpMethod.Put)
    allowMethod(HttpMethod.Patch)
    allowMethod(HttpMethod.Delete)
}
```

### 4 测试登录

1. 在登录页选择与账号一致的角色。
2. 输入后端数据库中的真实用户名和密码。
3. 点击 `Sign in`。
4. 浏览器 Network 中应出现 `POST /api/login`。
5. 请求成功后应进入对应角色主页。

如果用户选择的角色与后端返回的 `role` 不一致，前端会立即调用 `/api/logout` 使刚获得的 Token 失效，并显示：

```text
Incorrect account or password.
```

### 5 测试退出

1. 进入 Profile 页面。
2. 点击 `Sign out`。
3. 浏览器 Network 中应出现 `POST /api/logout`。
4. 请求头应包含：

```text
Authorization: Bearer <access_token>
```

5. 页面应返回登录页。

即使退出接口超时或后端已经认为 Token 失效，前端仍会清除本地会话并返回登录页。

## 问题定位

### 需要更换后端地址

优先修改启动命令：

```powershell
--dart-define=API_BASE_URL=http://新的地址:端口
```

默认地址定义在：

```text
lib/config/api_config.dart
```

### 后端修改了接口路径

修改：

```text
lib/services/auth_service.dart
```

查找：

```text
/api/login
/api/logout
```

### 后端修改了 JSON 字段名

修改：

```text
lib/services/auth_service.dart
```

登录解析集中在 `ApiAuthService.signIn`。

### 后端增加或修改了角色字符串

修改：

```text
lib/models/user_role.dart
```

查找 `userRoleFromApiValue`。

### 页面显示 Unable to connect to the server

依次检查：

1. Ktor 后端是否已经启动。
2. 后端端口是否为 `8080`。
3. 启动命令中的 `API_BASE_URL` 是否正确。
4. Ktor 是否允许 `localhost:5173` 的 CORS。
5. 浏览器 Console 是否显示 CORS 错误。

### 页面显示 The server response is not valid JSON

检查后端是否返回 HTML 错误页、纯文本或者空响应。登录接口必须返回 JSON。

### 页面显示 missing the token or user information

检查后端是否按合同返回：

```text
data.token
data.user
```

### 页面显示 unsupported account role

检查后端 `role` 是否严格使用四种大写角色值。

### 正确账号仍显示 Incorrect account or password

检查：

1. 用户选择的角色是否与后端返回的 `role` 一致。
2. 后端是否返回了 HTTP `400`、`401` 或 `403`。
3. `isActive` 是否为 `false`。
4. 用户名和密码是否确实存在于后端数据库。

### 退出没有发送 Token

检查：

```text
lib/services/auth_service.dart
```

`ApiAuthService.signOut` 中应设置 `Authorization` 请求头。

### 点击退出没有返回登录页

检查：

```text
lib/app.dart
```

退出后的页面切换由 `_signOut` 中的 `_session = null` 控制。

### 需要修改登录页的错误提示或按钮状态

修改：

```text
lib/screens/login_screen.dart
```

### 需要修改退出按钮或加载状态

修改：

```text
lib/screens/home_shell.dart
```
