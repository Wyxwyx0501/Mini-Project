# 前端双模式运行与 API 联调说明

## 1. 两种运行模式

前端只维护一套页面，通过启动参数切换数据来源。

### 模拟预览模式

不需要启动后端：

```powershell
cd D:\miniproject
flutter run -d chrome --web-port 5173 --dart-define=USE_MOCK_API=true
```

模拟账号密码：

| 身份 | 用户名 | 密码 |
| --- | --- | --- |
| Participant | `participant` | `demo123` |
| Organizer | `organizer` | `demo123` |
| Reviewer | `reviewer` | `demo123` |
| Administrator | `administrator` | `demo123` |

模拟操作保存在浏览器当前运行内存中，刷新网页后恢复初始数据。

### 真实 API 模式

后端在本机 `8080` 端口时：

```powershell
cd D:\miniproject
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=http://localhost:8080
```

后端在另一台电脑时：

```powershell
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=http://后端电脑局域网IP:8080
```

不要添加 `USE_MOCK_API=true`，否则页面不会调用后端。

## 2. 已接入真实 API 的功能

### Authentication

- `POST /api/login`
- `POST /api/logout`

### Shared activity pages

- `GET /api/activities`
- `GET /api/activities/featured`
- `GET /api/activities/{activityId}`
- `GET /api/activity-categories`
- `GET /api/venues`

### Participant

- `POST /api/registrations`
- `GET /api/registrations/my`
- `DELETE /api/registrations/{registrationId}`

### Organizer activities

- `GET /api/activities/my`
- `POST /api/activities`
- `PUT /api/activities/{activityId}`
- `GET /api/activities/{activityId}/registrations`

创建和修改活动使用 `multipart/form-data`。时间字段使用 ISO 8601，场地提交 `venueId`。

### Reviewer

- `GET /api/reviews/pending`
- `GET /api/reviews/history`
- `POST /api/reviews/{reviewId}/approve`
- `POST /api/reviews/{reviewId}/reject`

### Administrator

- `GET /api/admin/users`
- `POST /api/admin/users`
- `PUT /api/admin/users/{userId}`
- `PATCH /api/admin/users/{userId}/status`
- `DELETE /api/admin/users/{userId}`

### Clubs and recruitment

- `GET /api/clubs`
- `POST /api/memberships`
- `GET /api/clubs/my`
- `PUT /api/clubs/my/recruitment`
- `GET /api/clubs/my/members?status=APPROVED`
- `GET /api/clubs/my/members?status=PENDING`
- `POST /api/clubs/my/members/{membershipId}/approve`
- `POST /api/clubs/my/members/{membershipId}/reject`
- `PATCH /api/clubs/my/members/{membershipId}/position`
- `DELETE /api/clubs/my/members/{membershipId}`

社团接口需要后端按 `RECRUITMENT_API_REQUIRED_CHANGES.md` 补齐职务与招新资料后才能完成真实联调。

### Account issue reports

- `POST /api/account-issues`

请求：

```json
{
  "category": "Unable to access a feature",
  "description": "The approval history is not loading."
}
```

该接口尚未出现在原后端文档中，需要后端补充。

## 3. 联调前的后端设置

Flutter Web 地址通常为 `http://localhost:5173`。后端 CORS 至少允许：

- Origin：`http://localhost:5173`
- Headers：`Content-Type`、`Authorization`
- Methods：`GET`、`POST`、`PUT`、`PATCH`、`DELETE`、`OPTIONS`

所有受保护接口都必须读取：

```http
Authorization: Bearer <token>
```

响应建议明确设置：

```http
Content-Type: application/json; charset=utf-8
```

## 4. 联调检查顺序

1. 登录后在浏览器 Network 中确认获得 Token。
2. 首页确认 `/api/activities` 和 `/api/activities/featured` 返回成功。
3. 打开活动详情，确认请求 `/api/activities/{id}`。
4. Participant 报名后确认数据库生成报名记录。
5. 进入 My Events，确认数据来自 `/api/registrations/my`。
6. 刷新并重新登录，确认报名仍然存在。
7. Organizer 查看活动与报名人员，确认姓名、学号和报名人数一致。
8. Reviewer 通过或拒绝活动，确认 Activity 与 Review 状态同步变化。
9. Administrator 测试账号查询、创建、修改、禁用和删除。
10. 后端完成社团修改合同后，再测试社团职务申请与成员管理。

## 5. 常见问题位置

| 问题 | 优先检查 |
| --- | --- |
| 所有请求都失败 | `API_BASE_URL`、后端端口、CORS |
| 登录成功但其他接口 401 | Bearer Token 是否传递、Token 是否失效 |
| 页面仍显示模拟数据 | 是否错误添加了 `USE_MOCK_API=true` |
| 海报不显示 | `posterUrl` 是否能由浏览器直接访问、图片服务 CORS |
| My Events 为空 | `/api/registrations/my` 是否返回完整 `activity` 对象 |
| Organizer 创建失败 | multipart 字段、`venueId`、ISO 时间是否合法 |
| Reviewer 无法通过 | 是否存在场地冲突，后端是否返回 `409 VENUE_CONFLICT` |
| 社团页面报 404 | 后端尚未实现修改说明中的 `/api/clubs/my` 等接口 |

## 6. 代码位置

- API 地址与模式开关：`lib/config/api_config.dart`
- 登录与退出：`lib/services/auth_service.dart`
- 活动、报名、Organizer、Reviewer、社团和问题上报：`lib/services/campus_service.dart`
- Administrator：`lib/services/admin_service.dart`
- Participant My Events：`lib/screens/participant_events_screen.dart`
- 社团 API 修改说明：`RECRUITMENT_API_REQUIRED_CHANGES.md`
