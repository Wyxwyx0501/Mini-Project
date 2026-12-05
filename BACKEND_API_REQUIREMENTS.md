# 校园活动平台后端 API 需求

## 1 说明

本文档列出当前 Flutter 前端所需要的后端接口。内容以现有 API 合同为基础，并结合目前已经完成的 Participant、Organizer 和 Reviewer 页面进行补充。

Administrator 前端尚未开始制作，但管理员的账号管理范围已经确定，因此本文档同时保留账号管理接口。网页端扫码页面目前只提示用户使用移动端，所以暂时不需要扫码接口。

## 2 通用约定

### 2.1 基础设置

- 后端基础地址：`http://localhost:8080`
- API 前缀：`/api`
- 需要登录的请求：`Authorization: Bearer <access_token>`
- 普通 JSON 请求：`Content-Type: application/json`
- 包含海报文件的请求：`Content-Type: multipart/form-data`
- 日期和时间统一使用 ISO 8601，例如：`2026-12-02T14:00:00+08:00`
- 用户角色：`PARTICIPANT`、`ORGANIZER`、`REVIEWER`、`ADMIN`
- 活动状态：`PENDING`、`APPROVED`、`REJECTED`、`CANCELLED`
- 报名状态：`REGISTERED`、`CANCELLED`

### 2.2 统一成功响应

```json
{
  "success": true,
  "data": {}
}
```

### 2.3 统一错误响应

```json
{
  "success": false,
  "error": {
    "code": "INVALID_REQUEST",
    "message": "Invalid request data",
    "fieldErrors": {
      "title": "Title is required"
    }
  }
}
```

`fieldErrors` 为可选字段。如果没有具体字段错误，前端直接显示 `error.message`。

### 2.4 分页格式

所有列表接口统一支持：

- `page`：页码，从 `1` 开始，默认为 `1`
- `pageSize`：每页数量，默认为 `20`，最大为 `100`

推荐的列表响应格式：

```json
{
  "success": true,
  "data": {
    "items": [],
    "page": 1,
    "pageSize": 20,
    "total": 48,
    "totalPages": 3
  }
}
```

## 3 公共数据结构

### 3.1 用户信息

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

字段说明：

- `clubName`：Organizer 必须提供，其他角色可以为 `null`
- `studentId`：Participant 必须提供，因为 Organizer 的报名名单需要同时显示姓名和学号
- `isActive`：账号是否可以正常登录和使用系统

### 3.2 活动概要

首页、我的活动、我的报名以及审核列表都需要复用活动概要数据。

```json
{
  "id": "activity001",
  "title": "Design Sprint for Better Campus Life",
  "description": "Activity description",
  "category": "Workshop",
  "venueId": "venue001",
  "location": "Innovation Hall · Room 204",
  "startTime": "2026-12-02T14:00:00+08:00",
  "endTime": "2026-12-02T16:00:00+08:00",
  "registrationDeadline": "2026-12-01T23:59:59+08:00",
  "capacity": 30,
  "registeredCount": 8,
  "status": "APPROVED",
  "hasPoster": true,
  "posterUrl": "http://localhost:8080/uploads/posters/activity001.jpg",
  "organizer": {
    "id": "user001",
    "clubName": "Design Society"
  },
  "coordinatorName": "Alex Chen",
  "schedule": "Check-in, introduction, group activity, and closing notes.",
  "registrationState": "AVAILABLE"
}
```

`registrationState` 取值：

- `AVAILABLE`：当前 Participant 可以报名
- `REGISTERED`：当前 Participant 已经报名
- `FULL`：报名人数已满
- `CLOSED`：超过报名截止时间或活动不再接受报名
- `UNAVAILABLE`：当前用户不是 Participant，不能报名

重要规则：

- Organizer 的活动只有 `APPROVED` 状态才允许返回 `registeredCount`
- `PENDING`、`REJECTED` 和 `CANCELLED` 状态的活动必须省略 `registeredCount`，或者返回 `null`
- Reviewer 的审核活动不需要返回报名人数

### 3.3 活动详情

活动详情包含活动概要的全部字段，并可以增加：

```json
{
  "reviewerComment": "Please change the venue before resubmitting.",
  "reviewedAt": "2026-11-29T15:30:00+08:00",
  "createdAt": "2026-11-28T10:00:00+08:00",
  "updatedAt": "2026-11-29T15:30:00+08:00"
}
```

当 Organizer 的活动状态为 `REJECTED` 时，后端必须返回 `reviewerComment`，前端会在活动详情中显示 Reviewer 的审批意见。

## 4 登录与身份认证接口

| 优先级 | 请求方式 | 接口路径 | 功能 | 权限 |
| --- | --- | --- | --- | --- |
| P0 | POST | `/api/login` | 登录 | 无需登录 |
| P0 | POST | `/api/logout` | 退出并使当前 Token 失效 | 已登录用户 |
| P0 | GET | `/api/me` | 恢复登录状态并获取个人信息 | 已登录用户 |

### 4.1 登录

`POST /api/login`

请求：

```json
{
  "username": "reviewer",
  "password": "examplePassword123"
}
```

响应：

```json
{
  "success": true,
  "data": {
    "token": "generated-access-token",
    "user": {
      "id": "user003",
      "username": "reviewer",
      "displayName": "Campus Reviewer",
      "role": "REVIEWER",
      "clubName": null,
      "studentId": null,
      "isActive": true
    }
  }
}
```

登录页允许用户预先选择身份。前端会把用户选择的身份与 `data.user.role` 进行比较。如果不一致，前端丢弃本次登录结果，并显示统一英文错误：`Incorrect account or password.`

### 4.2 当前用户

`GET /api/me`

返回当前登录用户的完整用户信息，用于刷新网页后恢复登录状态和显示 Profile 页面。

## 5 四种角色共用的活动接口

首页是四种角色共用页面。因此现有 API 合同需要调整权限：`GET /api/activities` 和 `GET /api/activities/{activityId}` 不能只允许 Participant 访问，而应该允许四种已登录角色访问。

| 优先级 | 请求方式 | 接口路径 | 功能 | 权限 |
| --- | --- | --- | --- | --- |
| P0 | GET | `/api/activities` | 已通过活动列表、搜索和分页 | 所有已登录角色 |
| P0 | GET | `/api/activities/{activityId}` | 已通过活动详情 | 所有已登录角色 |
| P0 | GET | `/api/activities/featured` | 首页轮播图的5个活动 | 所有已登录角色 |
| P0 | GET | `/api/activity-categories` | 获取活动类型选项 | Organizer 或所有已登录角色 |
| P0 | GET | `/api/venues` | 获取可选择的校园场地 | Organizer、Reviewer |

### 5.1 活动列表

```text
GET /api/activities?page=1&pageSize=20&search=design&category=Workshop
```

要求：

- 只返回 `APPROVED` 活动
- 搜索范围包括活动名称、活动类型和活动地点
- 默认按照 `startTime` 从近到远排列
- 每页返回20个活动
- 前端只在第1页显示轮播图
- `registrationState` 必须由后端根据当前登录用户计算

### 5.2 首页轮播图

```text
GET /api/activities/featured?limit=5
```

返回最多5个已通过并且尚未开始的活动，数据结构与活动概要一致。

轮播图规则已经确定：按照 `startTime` 从近到远排列，返回最近开始的5个 `APPROVED` 活动。不需要增加 `isFeatured` 字段，也不需要管理员手动设置推荐活动。

### 5.3 活动类型

`GET /api/activity-categories`

```json
{
  "success": true,
  "data": [
    "Workshop",
    "Technology",
    "Music",
    "Community",
    "Skills",
    "Arts",
    "Culture",
    "Sports"
  ]
}
```

### 5.4 校园场地

```text
GET /api/venues?isActive=true
```

```json
{
  "success": true,
  "data": [
    {
      "id": "venue001",
      "name": "Innovation Hall · Room 204",
      "isActive": true
    }
  ]
}
```

Organizer 创建和修改活动时必须提交 `venueId`，不能只提交自由输入的地点文字。

## 6 Participant 接口

| 优先级 | 请求方式 | 接口路径 | 功能 | 权限 |
| --- | --- | --- | --- | --- |
| P0 | POST | `/api/registrations` | 报名活动 | PARTICIPANT |
| P0 | GET | `/api/registrations/my` | 查看我的报名活动 | PARTICIPANT |
| P0 | DELETE | `/api/registrations/{registrationId}` | 取消自己的报名 | PARTICIPANT |

### 6.1 报名活动

`POST /api/registrations`

请求：

```json
{
  "activityId": "activity001"
}
```

推荐响应：

```json
{
  "success": true,
  "data": {
    "id": "registration001",
    "activityId": "activity001",
    "status": "REGISTERED",
    "registeredAt": "2026-11-29T16:00:00+08:00",
    "registeredCount": 9,
    "capacity": 30
  }
}
```

后端必须阻止：

- 重复报名同一活动
- 报名人数已满
- 超过报名截止时间
- 报名已取消的活动
- 报名尚未通过审核的活动
- 非 Participant 角色报名

重复报名和人数已满建议返回 HTTP `409`。报名截止或活动状态不允许建议返回 HTTP `400` 或 `409`，但前后端必须统一。

### 6.2 我的报名

```text
GET /api/registrations/my?page=1&pageSize=20&status=REGISTERED
```

现有 API 文档只返回 `activityId` 和 `activityTitle`，无法满足前端需要。Participant 的 My Events 页面使用与首页相同的活动卡片，所以每条报名记录必须包含完整活动概要。

```json
{
  "id": "registration001",
  "status": "REGISTERED",
  "registeredAt": "2026-11-29T16:00:00+08:00",
  "activity": {
    "id": "activity001",
    "title": "Design Sprint for Better Campus Life",
    "category": "Workshop",
    "location": "Innovation Hall · Room 204",
    "startTime": "2026-12-02T14:00:00+08:00",
    "endTime": "2026-12-02T16:00:00+08:00",
    "capacity": 30,
    "registeredCount": 9,
    "posterUrl": "http://localhost:8080/uploads/posters/activity001.jpg",
    "registrationState": "REGISTERED"
  }
}
```

### 6.3 取消报名

`DELETE /api/registrations/{registrationId}`

要求：

- Participant 只能取消自己的报名
- 取消后不再占用活动名额
- 建议把状态修改为 `CANCELLED`，不要物理删除记录
- 后端必须防止重复取消

## 7 Organizer 接口

| 优先级 | 请求方式 | 接口路径 | 功能 | 权限 |
| --- | --- | --- | --- | --- |
| P0 | POST | `/api/activities` | 创建并提交新活动 | ORGANIZER |
| P0 | GET | `/api/activities/my` | 查看自己创建的活动 | ORGANIZER |
| P0 | GET | `/api/activities/{activityId}` | 查看活动详情和审批意见 | 活动所属 ORGANIZER |
| P0 | PUT | `/api/activities/{activityId}` | 修改待审核或被拒绝的活动 | 活动所属 ORGANIZER |
| P0 | GET | `/api/activities/{activityId}/registrations` | 查看已通过活动的报名名单 | 活动所属 ORGANIZER |
| P1 | DELETE | `/api/activities/{activityId}` | 取消活动 | 活动所属 ORGANIZER |

### 7.1 创建和修改活动字段

创建活动：`POST /api/activities`

修改活动：`PUT /api/activities/{activityId}`

两种请求都使用 `multipart/form-data`。

| 字段 | 类型 | 是否必填 | 说明 |
| --- | --- | --- | --- |
| `title` | String | 是 | 活动名称 |
| `description` | String | 是 | 活动简介 |
| `category` | String | 是 | 必须来自活动类型接口 |
| `coordinatorName` | String | 是 | 活动负责人姓名 |
| `schedule` | String | 是 | 活动安排 |
| `venueId` | String | 是 | 必须来自场地接口 |
| `startTime` | String | 是 | ISO 8601 格式 |
| `endTime` | String | 是 | 必须晚于 `startTime` |
| `registrationDeadline` | String | 是 | 不能晚于活动开始时间 |
| `capacity` | Integer | 是 | 必须大于0 |
| `hasPoster` | Boolean | 是 | 是否提供海报 |
| `poster` | File | 条件必填 | `hasPoster=true` 且不保留旧海报时必填 |
| `removeExistingPoster` | Boolean | 仅修改时使用 | 为 true 时删除原海报关联 |

后端自动确定：

- `activityId`
- `organizerId`
- `clubName`
- 初始活动状态 `PENDING`

当前 Save draft 按钮只在前端显示 `Draft saved.`，暂时不需要草稿保存接口。

### 7.2 Organizer 的活动列表

```text
GET /api/activities/my?status=PENDING&page=1&pageSize=20
```

支持状态：

- `APPROVED`
- `PENDING`
- `REJECTED`
- `CANCELLED`

要求：

- 被拒绝的活动需要返回最新 `reviewerComment`
- 只有 `APPROVED` 活动可以返回 `registeredCount`
- 其他状态的 `registeredCount` 必须为 `null` 或不返回
- Organizer 只能查询自己创建或自己社团创建的活动

### 7.3 修改活动

`PUT /api/activities/{activityId}`

当前前端允许 Organizer 修改 `PENDING` 和 `REJECTED` 活动。修改后活动需要重新进入审核流程，状态变为 `PENDING`。

如果后端未来允许修改 `APPROVED` 活动，修改后也必须重新变为 `PENDING`，并暂时停止对 Participant 展示，直到再次通过审核。

### 7.4 已通过活动的报名名单

```text
GET /api/activities/{activityId}/registrations?page=1&pageSize=50&status=REGISTERED
```

只有活动已经 `APPROVED` 并且属于当前 Organizer 时，才允许访问该接口。

报名名单已经确定同时显示学生姓名和学号，因此每一条记录都必须包含 `displayName` 和 `studentId`。

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "registration001",
        "participant": {
          "id": "user100",
          "displayName": "Jamie Lee",
          "studentId": "2026001001"
        },
        "registeredAt": "2026-11-29T16:00:00+08:00",
        "status": "REGISTERED"
      }
    ],
    "page": 1,
    "pageSize": 50,
    "total": 1,
    "totalPages": 1
  }
}
```

## 8 Reviewer 接口

| 优先级 | 请求方式 | 接口路径 | 功能 | 权限 |
| --- | --- | --- | --- | --- |
| P0 | GET | `/api/reviews/pending` | 获取待审核活动 | REVIEWER |
| P0 | GET | `/api/reviews/history` | 获取已经通过和拒绝的审核历史 | REVIEWER |
| P0 | GET | `/api/reviews/{reviewId}` | 查看活动、海报、场地冲突和审批详情 | REVIEWER |
| P0 | GET | `/api/reviews/{reviewId}/venue-conflicts` | 检查该活动的场地冲突 | REVIEWER |
| P0 | POST | `/api/reviews/{reviewId}/approve` | 审核通过 | REVIEWER |
| P0 | POST | `/api/reviews/{reviewId}/reject` | 填写原因并拒绝 | REVIEWER |

现有 API 文档已经包含待审核、详情、通过、拒绝和场地冲突的基本概念。还需要补充审核历史接口，并明确每个接口的完整响应字段。

### 8.1 待审核列表

```text
GET /api/reviews/pending?page=1&pageSize=20&hasPoster=true&hasVenueConflict=false
```

需要支持：

- 是否包含海报筛选：`hasPoster`
- 是否存在场地冲突筛选：`hasVenueConflict`
- 分页

### 8.2 审核历史

```text
GET /api/reviews/history?page=1&pageSize=20&decision=APPROVED
```

`decision` 支持 `APPROVED` 和 `REJECTED`。

### 8.3 审核记录结构

```json
{
  "id": "review001",
  "activityId": "activity001",
  "submittedAt": "2026-11-28T11:10:00+08:00",
  "decision": "PENDING",
  "reviewerComment": null,
  "reviewedAt": null,
  "hasPoster": true,
  "posterUrl": "http://localhost:8080/uploads/posters/activity001.jpg",
  "hasVenueConflict": true,
  "conflicts": [
    {
      "activityId": "activity009",
      "activityTitle": "Robotics Society Meeting",
      "venueId": "venue001",
      "location": "Innovation Hall · Room 204",
      "startTime": "2026-12-02T14:30:00+08:00",
      "endTime": "2026-12-02T16:30:00+08:00",
      "message": "The venue is already reserved from 14:30 to 16:30."
    }
  ],
  "activity": {}
}
```

`activity` 必须包含完整活动详情和 Organizer 信息，但不需要报名人数。

### 8.4 场地冲突检查

`GET /api/reviews/{reviewId}/venue-conflicts`

后端使用以下字段检查冲突：

- `venueId`
- `startTime`
- `endTime`

同一个有效场地中，两场活动的时间范围发生重叠，就视为场地冲突。

前端发现冲突后会禁用 Approve 按钮，但后端仍然必须再次验证。如果存在冲突，`POST /approve` 必须返回 HTTP `409` 和错误码 `VENUE_CONFLICT`，不能只依靠前端限制。

### 8.5 审核通过

`POST /api/reviews/{reviewId}/approve`

```json
{
  "comment": "Activity information and poster approved."
}
```

`comment` 为选填字段。

成功后：

- Review 状态变为 `APPROVED`
- Activity 状态变为 `APPROVED`
- 活动可以出现在四种角色共用的活动首页

### 8.6 审核拒绝

`POST /api/reviews/{reviewId}/reject`

```json
{
  "comment": "Please choose another venue before resubmitting."
}
```

`comment` 为必填字段。

成功后：

- Review 状态变为 `REJECTED`
- Activity 状态变为 `REJECTED`
- 审批意见必须通过 Organizer 的活动列表和详情接口返回

Reviewer 的所有接口中，路径里的 `{reviewId}` 统一表示审核记录 ID。活动 ID 使用独立字段 `activityId` 返回，避免两个 ID 混淆。

## 9 Administrator 账号管理接口

当前 Administrator 只负责账号管理。暂时不制作社团管理、独立角色管理和权限配置页面。

| 优先级 | 请求方式 | 接口路径 | 功能 | 权限 |
| --- | --- | --- | --- | --- |
| P1 | GET | `/api/admin/users` | 用户列表、搜索和筛选 | ADMIN |
| P1 | GET | `/api/admin/users/{userId}` | 用户详情 | ADMIN |
| P1 | POST | `/api/admin/users` | 创建用户账号 | ADMIN |
| P1 | PUT | `/api/admin/users/{userId}` | 修改用户信息 | ADMIN |
| P1 | PATCH | `/api/admin/users/{userId}/status` | 启用或停用账号 | ADMIN |
| P1 | DELETE | `/api/admin/users/{userId}` | 删除或归档账号 | ADMIN |

### 9.1 用户列表

```text
GET /api/admin/users?page=1&pageSize=20&search=dance&role=ORGANIZER&isActive=true
```

支持：

- 用户名、姓名或社团名称搜索
- 角色筛选
- 启用状态筛选
- 分页

每个用户返回：

```json
{
  "id": "user001",
  "username": "dance_club",
  "displayName": "Dance Club",
  "role": "ORGANIZER",
  "clubName": "Dance Club",
  "studentId": null,
  "isActive": true,
  "createdAt": "2026-11-01T09:00:00+08:00",
  "updatedAt": "2026-11-29T10:00:00+08:00"
}
```

### 9.2 创建账号

`POST /api/admin/users`

```json
{
  "username": "dance_club",
  "password": "temporaryPassword123",
  "displayName": "Dance Club",
  "role": "ORGANIZER",
  "clubName": "Dance Club",
  "studentId": null
}
```

要求：

- 用户名必须唯一
- 密码必须安全哈希后保存
- 每个社团只能拥有一个有效 Organizer 账号
- 角色只能是四种规定角色
- Participant 需要学号
- Organizer 需要社团名称

### 9.3 修改账号

`PUT /api/admin/users/{userId}`

修改账号时 `password` 为可选字段。不提交密码表示保留原密码。

### 9.4 启用或停用账号

`PATCH /api/admin/users/{userId}/status`

```json
{
  "isActive": false
}
```

账号停用后，用户不能继续访问需要登录的接口。后端还需要决定是否立即使该用户现有 Token 失效，推荐立即失效。

### 9.5 删除账号

如果账号已经关联活动、报名或审批记录，后端应该优先使用软删除或归档，不建议物理删除数据。

## 10 海报文件要求

- 允许的格式需要固定，推荐：`image/jpeg`、`image/png`、`image/webp`
- 文件大小上限需要固定，推荐最大 5 MB
- `posterUrl` 必须可以被前端直接读取
- 后端需要正确配置 CORS
- 替换或移除海报时必须同步更新文件关联
- 没有海报时返回 `hasPoster=false` 和 `posterUrl=null`

## 11 前端需要的错误码

| 错误码 | 建议 HTTP 状态码 | 含义 |
| --- | --- | --- |
| `INVALID_CREDENTIALS` | 401 | 用户名或密码错误 |
| `ACCOUNT_INACTIVE` | 403 | 账号已经停用 |
| `FORBIDDEN` | 403 | 当前角色或资源归属不允许操作 |
| `NOT_FOUND` | 404 | 资源不存在 |
| `VALIDATION_ERROR` | 400 | 请求字段验证失败 |
| `ALREADY_REGISTERED` | 409 | 已经报名该活动 |
| `ACTIVITY_FULL` | 409 | 活动人数已满 |
| `REGISTRATION_CLOSED` | 400 | 已经过报名截止时间 |
| `INVALID_ACTIVITY_STATUS` | 409 | 当前活动状态不允许执行该操作 |
| `VENUE_CONFLICT` | 409 | 场地和时间发生冲突 |
| `USERNAME_EXISTS` | 409 | 用户名已经存在 |

登录页面会把以下情况统一显示为英文账号错误：

- 用户名不存在
- 密码错误
- 账号停用
- 后端返回的角色与用户选择的角色不一致

统一显示：`Incorrect account or password.`

## 12 当前不需要的接口

- 活动草稿保存：当前 Draft 按钮只提供前端提示
- 二维码生成和扫码：网页端暂时提示使用移动端
- Administrator 暂时不负责社团管理；Participant 和 Organizer 的社团招新、申请与成员管理接口要求见 `RECRUITMENT_API_REQUIRED_CHANGES.md`
- 独立角色和权限配置：不在当前 Administrator 范围内
- 手动设置 Featured：轮播图自动使用最近开始的5个已通过活动

## 13 建议后端开发顺序

1. 登录、退出和 `/api/me`
2. 公共活动列表、详情、轮播图、类型和场地接口
3. Participant 报名、我的报名和取消报名
4. Organizer 创建、列表、详情、修改、审批意见和报名名单
5. Reviewer 待审核、审核历史、详情、场地冲突、通过和拒绝
6. Administrator 账号管理
7. 社团招新、成员申请审批和成员职务管理
8. 非管理员用户的账号问题上报

## 14 已经确认的产品决定

1. 轮播图自动显示开始时间最近的5个 `APPROVED` 活动，不增加手动 Featured 管理。
2. Organizer 的报名名单同时显示 Participant 的姓名和学号。
3. Organizer 的非 `APPROVED` 活动不显示报名人数。
4. 被拒绝的活动必须向 Organizer 显示 Reviewer 的审批意见。
5. 网页端暂时不支持扫码，只提示用户使用移动端。
6. Administrator 当前只进行账号管理。
