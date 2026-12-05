# 社团招新 API 需要修改的部分

本文档用于补充后端提供的 `RECRUITMENT_API.md` 草案，使接口能够满足当前已经确认的前端页面需求。

## 1. 当前结论

原草案中的成员状态流转、申请审批、撤回、退出和移除设计可以保留，但以下两类数据必须补充：

1. 社团招新资料：类型、简介、指导老师、容量和海报。
2. 申请职务：社团成员、部门管理人员、社团管理人员。

如果不补充这些字段，Participant 的社团列表、职务选择和 Organizer 的社团招新、成员职务展示都无法与后端联动。

## 2. 标识方式

### 必须修改

社团应使用不可变的 `id` 作为主键，`clubName` 仅用于显示。

```json
{
  "id": "club001",
  "clubName": "Dance Club"
}
```

不建议继续只用 `clubName` 关联成员记录。管理员修改社团名称时，稳定的 `clubId` 可以保证原有申请和成员关系不丢失。

## 3. 职务枚举

统一使用以下值：

| API 值 | 英文显示 | 中文含义 |
| --- | --- | --- |
| `CLUB_MEMBER` | Club Member | 社团成员 |
| `DEPARTMENT_MANAGER` | Department Manager | 部门管理人员 |
| `CLUB_MANAGER` | Club Manager | 社团管理人员 |

Participant 申请时必须提交职务，Organizer 的成员列表和待审批列表必须返回职务。

## 4. Club 数据结构

`GET /api/clubs` 和 `GET /api/clubs/my` 返回的 Club 至少需要包含：

```json
{
  "id": "club001",
  "clubName": "Dance Club",
  "category": "Arts",
  "description": "A welcoming campus dance community.",
  "advisorName": "Professor Smith",
  "capacity": 50,
  "memberCount": 12,
  "posterUrl": "http://localhost:8080/uploads/clubs/club001.jpg",
  "myMembershipStatus": "PENDING",
  "myRequestedPosition": "DEPARTMENT_MANAGER"
}
```

字段要求：

- `capacity` 必须大于 0。
- `memberCount` 只统计 `APPROVED` 成员。
- `myMembershipStatus` 对 Participant 返回 `PENDING`、`APPROVED` 或 `null`；其他角色返回 `null`。
- `myRequestedPosition` 没有有效申请时返回 `null`。
- 社团人数达到 `capacity` 后，后端应拒绝新的申请并返回 `409 CLUB_FULL`。

## 5. Membership 数据结构

### 5.1 Participant 看到的记录

```json
{
  "id": "m001",
  "clubId": "club001",
  "clubName": "Dance Club",
  "position": "DEPARTMENT_MANAGER",
  "status": "PENDING",
  "appliedAt": "2026-12-04T10:00:00+08:00",
  "decidedAt": null
}
```

### 5.2 Organizer 看到的成员记录

```json
{
  "id": "m001",
  "participant": {
    "id": "user001",
    "displayName": "Test Student",
    "studentId": "2024000001"
  },
  "position": "DEPARTMENT_MANAGER",
  "status": "APPROVED",
  "appliedAt": "2026-12-04T10:00:00+08:00",
  "decidedAt": "2026-12-04T12:00:00+08:00"
}
```

## 6. 修改后的接口

### 6.1 浏览社团

```http
GET /api/clubs
```

权限：所有已登录用户。

成功响应中的 `data` 直接为 Club 数组。

### 6.2 申请加入社团

```http
POST /api/memberships
Content-Type: application/json
```

```json
{
  "clubId": "club001",
  "position": "DEPARTMENT_MANAGER"
}
```

成功返回 HTTP `201`，`data` 为新建的 Membership，状态为 `PENDING`。

后端必须检查：

- 社团是否存在和是否开放招新。
- 是否达到人数上限。
- 是否已有 `PENDING` 申请。
- 是否已经是 `APPROVED` 成员。
- `position` 是否为允许值。

### 6.3 Participant 查看自己的申请和社团

```http
GET /api/memberships/my
GET /api/memberships/my?status=APPROVED
```

返回包含完整 `clubId`、`clubName` 和 `position` 的 Membership 数组。

### 6.4 Participant 撤回申请或退出社团

```http
DELETE /api/memberships/{membershipId}
```

保持原草案设计：`PENDING` 或 `APPROVED` 改为 `LEFT`，不物理删除记录。

### 6.5 Organizer 获取自己的社团资料

```http
GET /api/clubs/my
```

返回第 4 节的完整 Club 数据。

### 6.6 Organizer 发布或修改招新资料

```http
PUT /api/clubs/my/recruitment
Content-Type: multipart/form-data
```

字段：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `clubName` | String | 是 | 社团名称 |
| `category` | String | 是 | 社团类型 |
| `description` | String | 是 | 社团简介 |
| `advisorName` | String | 是 | 社团指导老师 |
| `capacity` | Integer | 是 | 成员人数上限 |
| `hasPoster` | Boolean | 是 | 是否有海报 |
| `poster` | File | 否 | 新海报文件 |
| `removeExistingPoster` | Boolean | 否 | 是否移除原海报 |

成功后返回更新后的完整 Club。

当前前端的 Save draft 按钮仍然只显示本地提示，不要求草稿接口。

### 6.7 Organizer 获取成员和待审批申请

```http
GET /api/clubs/my/members?status=APPROVED
GET /api/clubs/my/members?status=PENDING
```

返回第 5.2 节的成员记录数组，必须包含 `id`、学号、姓名和 `position`。

### 6.8 Organizer 通过或拒绝申请

```http
POST /api/clubs/my/members/{membershipId}/approve
POST /api/clubs/my/members/{membershipId}/reject
```

无需请求体。成功返回修改后的完整成员记录。

### 6.9 Organizer 修改成员职务

```http
PATCH /api/clubs/my/members/{membershipId}/position
Content-Type: application/json
```

```json
{
  "position": "CLUB_MANAGER"
}
```

只有 `APPROVED` 成员可以修改职务。

### 6.10 Organizer 移除成员

```http
DELETE /api/clubs/my/members/{membershipId}
```

保持原草案设计：状态改为 `REMOVED`，不物理删除记录。

## 7. 错误响应格式

建议继续使用后端草案中的嵌套结构：

```json
{
  "success": false,
  "error": {
    "code": "APPLICATION_PENDING",
    "message": "A pending application already exists."
  }
}
```

需要新增：

| 错误码 | HTTP | 含义 |
| --- | --- | --- |
| `CLUB_FULL` | 409 | 社团人数已满 |
| `INVALID_CLUB_POSITION` | 400 | 职务值不合法 |
| `RECRUITMENT_CLOSED` | 409 | 社团当前未开放招新 |

## 8. 招新活动与社团页面的关系

活动类型可以增加 `Recruitment`，但它不能替代独立的社团招新资料和成员管理。

如果活动详情需要提供“申请加入社团”按钮，活动响应必须额外返回稳定的 `clubId`，前端再调用：

```http
POST /api/memberships
```

社团长期资料、成员关系和职务不应只保存在活动记录中。

## 9. 前后端联调验收

1. Participant 登录后读取社团列表。
2. 选择职务并提交申请，数据库产生 `PENDING` Membership。
3. 刷新网页后，社团卡片仍显示申请中和已申请职务。
4. Organizer 能在待审批列表看到同一条记录及学生姓名、学号、职务。
5. Organizer 通过后，记录变为 `APPROVED`，`memberCount` 增加。
6. Participant 的已加入社团接口能够返回该记录。
7. Organizer 修改职务后，双方重新读取均得到新职务。
8. Participant 退出或 Organizer 移除后，状态正确变为 `LEFT` 或 `REMOVED`，`memberCount` 减少。
