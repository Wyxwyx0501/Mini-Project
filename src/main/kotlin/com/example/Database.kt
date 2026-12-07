package com.example

import com.example.models.User
import com.example.models.UserRole
import com.example.models.Registration
import com.example.models.Activity
import com.example.models.PageData
import com.example.models.Venue
import com.example.models.VenueConflict
import com.example.models.Club
import com.example.models.ClubPosition
import com.example.models.MembershipStatus
import com.example.models.MyMembership
import com.example.models.MyClubMembership
import com.example.models.WithdrawActivityResult
import com.example.models.ClubMember
import com.example.models.RegistrationParticipant

import java.sql.ResultSet
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.sql.Connection
import java.sql.DriverManager

object Database {
    // 数据库配置与查询常量
    // Database configuration and query constants
    private const val DATABASE_URL = "JDBC:sqlite:club.db"
    private const val USER_COLUMNS =
        "id, username, password, role, club_name, is_active, " +
                "display_name, student_id, created_at, updated_at, is_deleted"

    private val TIMESTAMP_FORMAT = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss")

    // ===== 数据库连接、时间与通用事务 =====
    // ===== Database connections, timestamps and shared transactions =====

    fun nowText(): String = LocalDateTime.now().format(TIMESTAMP_FORMAT)

    private fun getConnection(): Connection {
        return DriverManager.getConnection(System.getProperty("club.database.url", DATABASE_URL))
    }

    // 执行 SELECT COUNT(*) 这类查询
    private fun count(sql: String, vararg params: Any): Int {
        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                params.forEachIndexed { index, value -> statement.setObject(index + 1, value) }
                statement.executeQuery().use { result ->
                    result.next()
                    return result.getInt(1)
                }
            }
        }
    }

    // Serialize writes and translate recognized database conflicts.
    private fun <T> writeTransaction(block: (Connection) -> T): T {
        try {
            getConnection().use { connection ->
                connection.createStatement().use {
                    it.execute("PRAGMA busy_timeout = 5000")
                    it.execute("BEGIN IMMEDIATE")
                }
                try {
                    val result = block(connection)
                    connection.createStatement().use { it.execute("COMMIT") }
                    return result
                } catch (cause: Exception) {
                    try {
                        connection.createStatement().use { it.execute("ROLLBACK") }
                    } catch (rollbackError: java.sql.SQLException) {
                        cause.addSuppressed(rollbackError)
                    }
                    throw cause
                }
            }
        } catch (cause: java.sql.SQLException) {
            val message = cause.message.orEmpty()
            if (message.contains("UNIQUE constraint failed: users.username")) {
                throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                    "USERNAME_EXISTS", "Username already exists")
            }
            if (message.contains("UNIQUE constraint failed: users.club_name")) {
                throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                    "CLUB_ORGANIZER_EXISTS", "This club already has an active organizer")
            }
            if ((cause.errorCode and 255) in listOf(5, 6)) {
                throw ApiException(io.ktor.http.HttpStatusCode.ServiceUnavailable,
                    "DATABASE_BUSY", "Database is busy. Please retry shortly")
            }
            throw cause
        }
    }

    // ===== 表结构、索引与初始化 =====
    // ===== Schema, indexes and initialization =====

    private fun ensureColumn(
        connection: Connection,
        tableName: String,
        columnName: String,
        columnDefinition: String
    ) {
        val exists = connection.createStatement().use { statement ->
            statement.executeQuery("PRAGMA table_info($tableName)").use { result ->
                var found = false

                while (result.next()) {
                    if (result.getString("name") == columnName) {
                        found = true
                        break
                    }
                }

                found
            }
        }

        if (!exists) {
            connection.createStatement().use { statement ->
                statement.executeUpdate(
                    "ALTER TABLE $tableName ADD COLUMN $columnName $columnDefinition"
                )
            }
        }
    }

    fun init() {
        getConnection().use { connection ->
            connection.createStatement().use { statement ->
                statement.executeUpdate(
                    """
                    CREATE TABLE IF NOT EXISTS activities (
                        id TEXT PRIMARY KEY NOT NULL,
                        title TEXT NOT NULL,
                        location TEXT NOT NULL,
                        start_time TEXT NOT NULL DEFAULT '',
                        end_time TEXT NOT NULL DEFAULT '',
                        capacity INTEGER NOT NULL CHECK (capacity >= 0),
                        deadline TEXT NOT NULL,
                        status TEXT NOT NULL DEFAULT 'PENDING',
                        organizer_id TEXT NOT NULL,
                        club_name TEXT NOT NULL
                    )
                    """.trimIndent()
                )

                statement.executeUpdate(
                    """
                    CREATE TABLE IF NOT EXISTS venues (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL UNIQUE,
                    is_active INTEGER NOT NULL DEFAULT 1
                    CHECK (is_active IN (0, 1))
                    )
                    """.trimIndent()
                )

                // Insert initial venues without overwriting existing settings.
                statement.executeUpdate(
                    """
    INSERT INTO venues (id, name, is_active)
    VALUES
        ('venue001', 'North Campus Hall', 1),
        ('venue002', 'Student Center Room 201', 1),
        ('venue003', 'North Campus Square', 1)
    ON CONFLICT(id) DO NOTHING
    """.trimIndent()
                )

                statement.executeUpdate(
                    """
                    CREATE TABLE IF NOT EXISTS registrations (
                        id TEXT PRIMARY KEY NOT NULL,
                        activity_id TEXT NOT NULL,
                        student_id TEXT NOT NULL,
                        student_name TEXT NOT NULL,
                        register_time TEXT NOT NULL
                    )
                    """.trimIndent()
                )
                // Create users table
                statement.executeUpdate(
                    """
                    CREATE TABLE IF NOT EXISTS users (
                    id TEXT PRIMARY KEY NOT NULL,
                    username TEXT NOT NULL UNIQUE,
                    password TEXT NOT NULL,
                    role TEXT NOT NULL CHECK (
                    role IN ('PARTICIPANT', 'ORGANIZER', 'REVIEWER', 'ADMIN')
                    ),
                    club_name TEXT,
                    is_active INTEGER NOT NULL DEFAULT 1
                    )
                    """.trimIndent()
                )

                // 创建社团资料表
// Create the club profiles table
                statement.executeUpdate(
                    """
    CREATE TABLE IF NOT EXISTS clubs (
        id TEXT PRIMARY KEY NOT NULL,
        organizer_id TEXT NOT NULL UNIQUE,
        club_name TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL DEFAULT '',
        description TEXT NOT NULL DEFAULT '',
        advisor_name TEXT NOT NULL DEFAULT '',
        capacity INTEGER NOT NULL CHECK (capacity > 0),
        poster_path TEXT,
        is_recruiting INTEGER NOT NULL DEFAULT 0
            CHECK (is_recruiting IN (0, 1)),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (organizer_id) REFERENCES users(id)
    )
    """.trimIndent()
                )


                // Upgrade activities table

                ensureColumn(
                    connection,
                    "activities",
                    "has_poster",
                    "INTEGER NOT NULL DEFAULT 0"
                )

                ensureColumn(
                    connection,
                    "activities",
                    "poster_path",
                    "TEXT"
                )

                ensureColumn(
                    connection,
                    "activities",
                    "review_comment",
                    "TEXT"
                )

                ensureColumn(
                    connection,
                    "activities",
                    "reviewer_id",
                    "TEXT"
                )

                ensureColumn(
                    connection,
                    "activities",
                    "reviewed_at",
                    "TEXT"
                )

                // Extend existing activities while preserving legacy records.
                ensureColumn(connection, "activities", "cancelled_at", "TEXT")
                ensureColumn(connection, "activities", "description", "TEXT NOT NULL DEFAULT ''")
                ensureColumn(connection, "activities", "category", "TEXT NOT NULL DEFAULT ''")
                ensureColumn(connection, "activities", "venue_id", "TEXT")
                ensureColumn(connection, "activities", "coordinator_name", "TEXT NOT NULL DEFAULT ''")
                ensureColumn(connection, "activities", "schedule", "TEXT NOT NULL DEFAULT ''")

                // Upgrade registrations table

                ensureColumn(
                    connection,
                    "registrations",
                    "status",
                    "TEXT NOT NULL DEFAULT 'REGISTERED'"
                )

                statement.executeUpdate(
                    """
                    CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_active_registration
                    ON registrations(activity_id, student_id)
                    WHERE status = 'REGISTERED'
    """.trimIndent()
                )

                // 给 users 表加新列
                ensureColumn(connection, "users", "display_name", "TEXT NOT NULL DEFAULT ''")
                ensureColumn(connection, "users", "student_id", "TEXT")
                ensureColumn(connection, "users", "created_at", "TEXT NOT NULL DEFAULT ''")
                ensureColumn(connection, "users", "updated_at", "TEXT NOT NULL DEFAULT ''")
                ensureColumn(connection, "users", "is_deleted", "INTEGER NOT NULL DEFAULT 0")

                // 新的组织者索引：只限制"有效"的组织者，停用或删除的不再占用社团
                statement.executeUpdate("DROP INDEX IF EXISTS idx_one_organizer_per_club")
                statement.executeUpdate(
                    """
                    CREATE UNIQUE INDEX IF NOT EXISTS idx_one_active_organizer_per_club
                    ON users(club_name)
                    WHERE role = 'ORGANIZER'
                      AND club_name IS NOT NULL
                      AND is_active = 1
                      AND is_deleted = 0
                    """.trimIndent()
                )

                // 创建入社申请与成员记录表
// Create the membership applications and records table
                statement.executeUpdate(
                    """
    CREATE TABLE IF NOT EXISTS memberships (
        id TEXT PRIMARY KEY NOT NULL,
        club_id TEXT NOT NULL,
        participant_id TEXT NOT NULL,
        position TEXT NOT NULL CHECK (
            position IN (
                'CLUB_MEMBER',
                'DEPARTMENT_MANAGER',
                'CLUB_MANAGER'
            )
        ),
        status TEXT NOT NULL DEFAULT 'PENDING' CHECK (
            status IN (
                'PENDING',
                'APPROVED',
                'REJECTED',
                'LEFT',
                'REMOVED'
            )
        ),
        applied_at TEXT NOT NULL,
        decided_at TEXT,
        FOREIGN KEY (club_id) REFERENCES clubs(id),
        FOREIGN KEY (participant_id) REFERENCES users(id)
    )
    """.trimIndent()
                )

                // 限制同一学生在同一社团只有一条有效申请或成员记录
                // Allow only one active application or membership per student and club
                statement.executeUpdate(
                    """
                    CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_active_membership
                    ON memberships(club_id, participant_id)
                    WHERE status IN ('PENDING', 'APPROVED')
                    """.trimIndent()
                )


            }
        }
    }

    // ===== 用户查询、登录与管理员账号管理 =====
    // ===== User queries, login and administrator account management =====

    // 把查询结果的一行转换成 User
    private fun ResultSet.toUser() = User(
        id = getString("id"),
        username = getString("username"),
        password = getString("password"),
        role = UserRole.valueOf(getString("role")),
        clubName = getString("club_name"),
        isActive = getInt("is_active") == 1,
        displayName = getString("display_name"),
        studentId = getString("student_id"),
        createdAt = getString("created_at"),
        updatedAt = getString("updated_at"),
        isDeleted = getInt("is_deleted") == 1
    )

    private fun queryOneUser(sql: String, value: String): User? {
        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, value)
                statement.executeQuery().use { result ->
                    return if (result.next()) result.toUser() else null
                }
            }
        }
    }

    private fun Connection.requireStoredUser(id: String): User {
        prepareStatement("SELECT $USER_COLUMNS FROM users WHERE id = ? AND is_deleted = 0").use { statement ->
            statement.setString(1, id)
            statement.executeQuery().use { result ->
                if (result.next()) return result.toUser()
                throw ApiException(io.ktor.http.HttpStatusCode.NotFound, "NOT_FOUND", "User not found")
            }
        }
    }

    fun saveUser(user: User) {
        val sql = """
            INSERT INTO users (
                id, username, password, role, club_name, is_active,
                display_name, student_id, created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, user.id)
                statement.setString(2, user.username)
                statement.setString(3, user.password)
                statement.setString(4, user.role.name)
                statement.setString(5, user.clubName)
                statement.setInt(6, if (user.isActive) 1 else 0)
                statement.setString(7, user.displayName)
                statement.setString(8, user.studentId)
                statement.setString(9, user.createdAt)
                statement.setString(10, user.updatedAt)
                statement.executeUpdate()
            }
        }
    }

    // 已删除的用户查不到，所以不能登录，也不能调用接口
    fun getUserByUsername(username: String): User? =
        queryOneUser("SELECT $USER_COLUMNS FROM users WHERE username = ? AND is_deleted = 0", username)

    fun getUserById(id: String): User? =
        queryOneUser("SELECT $USER_COLUMNS FROM users WHERE id = ? AND is_deleted = 0", id)

    // 用户名是否已被占用（已删除的用户也算，因为数据库的 UNIQUE 约束包括它们）
    fun isUsernameTaken(username: String, excludeUserId: String?): Boolean =
        count(
            "SELECT COUNT(*) FROM users WHERE username = ? AND id != ?",
            username, excludeUserId ?: ""
        ) > 0

    // 没有任何有效管理员时，创建一个默认管理员
    fun seedDefaultAdmin() {
        val adminCount = count("SELECT COUNT(*) FROM users WHERE role = 'ADMIN' AND is_deleted = 0")
        if (adminCount > 0 || isUsernameTaken("admin", null)) return

        val now = nowText()
        saveUser(
            User(
                id = "admin-001",
                username = "admin",
                password = "admin123",
                role = UserRole.ADMIN,
                displayName = "System Admin",
                createdAt = now,
                updatedAt = now
            )
        )
    }

    fun searchUsers(search: String?, role: UserRole?, isActive: Boolean?): List<User> {
        val sql = """
            SELECT $USER_COLUMNS FROM users
            WHERE is_deleted = 0
              AND (? IS NULL OR instr(lower(username), lower(?)) > 0
                   OR instr(lower(display_name), lower(?)) > 0
                   OR instr(lower(COALESCE(club_name, '')), lower(?)) > 0)
              AND (? IS NULL OR role = ?)
              AND (? IS NULL OR is_active = ?)
            ORDER BY username, id
        """.trimIndent()
        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                for (index in 1..4) statement.setString(index, search)
                statement.setString(5, role?.name)
                statement.setString(6, role?.name)
                statement.setObject(7, isActive?.let { if (it) 1 else 0 })
                statement.setObject(8, isActive?.let { if (it) 1 else 0 })
                statement.executeQuery().use { result ->
                    val users = mutableListOf<User>()
                    while (result.next()) users.add(result.toUser())
                    return users
                }
            }
        }
    }

    fun createManagedUser(user: User): User = writeTransaction { connection ->
        connection.prepareStatement(
            """
            INSERT INTO users (id, username, password, role, club_name, is_active,
                display_name, student_id, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """.trimIndent()
        ).use { statement ->
            statement.setString(1, user.id)
            statement.setString(2, user.username)
            statement.setString(3, user.password)
            statement.setString(4, user.role.name)
            statement.setString(5, user.clubName)
            statement.setInt(6, if (user.isActive) 1 else 0)
            statement.setString(7, user.displayName)
            statement.setString(8, user.studentId)
            statement.setString(9, user.createdAt)
            statement.setString(10, user.updatedAt)
            statement.executeUpdate()
        }
        user
    }

    fun updateManagedUser(id: String, request: com.example.models.UpdateUserRequest): User =
        writeTransaction { connection ->
            val old = connection.requireStoredUser(id)
            val updated = old.copy(
                username = request.username.trim(),
                password = request.password ?: old.password,
                displayName = request.displayName.trim(),
                role = UserRole.valueOf(request.role),
                clubName = request.clubName?.trim(),
                studentId = request.studentId?.trim(),
                updatedAt = nowText()
            )
            connection.prepareStatement(
                """
                UPDATE users SET username = ?, password = ?, display_name = ?, role = ?,
                    club_name = ?, student_id = ?, updated_at = ?
                WHERE id = ? AND is_deleted = 0
                """.trimIndent()
            ).use { statement ->
                statement.setString(1, updated.username)
                statement.setString(2, updated.password)
                statement.setString(3, updated.displayName)
                statement.setString(4, updated.role.name)
                statement.setString(5, updated.clubName)
                statement.setString(6, updated.studentId)
                statement.setString(7, updated.updatedAt)
                statement.setString(8, id)
                statement.executeUpdate()
            }
            updated
        }

    fun setManagedUserStatus(id: String, isActive: Boolean): User = writeTransaction { connection ->
        val old = connection.requireStoredUser(id)
        val updated = old.copy(isActive = isActive, updatedAt = nowText())
        connection.prepareStatement("UPDATE users SET is_active = ?, updated_at = ? WHERE id = ?").use { statement ->
            statement.setInt(1, if (isActive) 1 else 0)
            statement.setString(2, updated.updatedAt)
            statement.setString(3, id)
            statement.executeUpdate()
        }
        updated
    }

    fun deleteManagedUser(id: String) = writeTransaction { connection ->
        connection.requireStoredUser(id)
        connection.prepareStatement(
            "UPDATE users SET is_deleted = 1, is_active = 0, updated_at = ? WHERE id = ?"
        ).use { statement ->
            statement.setString(1, nowText())
            statement.setString(2, id)
            statement.executeUpdate()
        }
        Unit
    }

    // ===== 场地查询 =====
    // ===== Venue queries =====

    fun getVenues(isActive: Boolean?): List<Venue> {
        val sql = """
        SELECT id, name, is_active
        FROM venues
        WHERE (? IS NULL OR is_active = ?)
        ORDER BY name, id
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                val activeValue = isActive?.let {
                    if (it) 1 else 0
                }

                statement.setObject(1, activeValue)
                statement.setObject(2, activeValue)

                statement.executeQuery().use { result ->
                    val venues = mutableListOf<Venue>()

                    while (result.next()) {
                        venues.add(
                            Venue(
                                id = result.getString("id"),
                                name = result.getString("name"),
                                isActive = result.getInt("is_active") == 1
                            )
                        )
                    }

                    return venues
                }
            }
        }
    }

    fun getVenueById(id: String): Venue? {
        val sql = """
        SELECT id, name, is_active
        FROM venues
        WHERE id = ?
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, id)

                statement.executeQuery().use { result ->
                    if (!result.next()) {
                        return null
                    }

                    return Venue(
                        id = result.getString("id"),
                        name = result.getString("name"),
                        isActive = result.getInt("is_active") == 1
                    )
                }
            }
        }
    }

    // ===== 活动查询、发布、修改与取消 =====
    // ===== Activity queries, creation, editing and cancellation =====

    fun saveActivity(activity: Activity) {
        val sql = """
        INSERT INTO activities (
            id, title, location, start_time, end_time,
            capacity, deadline, status, organizer_id, club_name,
            has_poster, poster_path, review_comment,
            reviewer_id, reviewed_at,
            description, category, venue_id, coordinator_name, schedule
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, activity.id)
                statement.setString(2, activity.title)
                statement.setString(3, activity.location)
                statement.setString(4, activity.startTime)
                statement.setString(5, activity.endTime)
                statement.setInt(6, activity.capacity)
                statement.setString(7, activity.deadline)
                statement.setString(8, activity.status)
                statement.setString(9, activity.organizerId)
                statement.setString(10, activity.clubName)

                statement.setInt(11, if (activity.hasPoster) 1 else 0)
                statement.setString(12, activity.posterPath)
                statement.setString(13, activity.reviewComment)
                statement.setString(14, activity.reviewerId)
                statement.setString(15, activity.reviewedAt)
                statement.setString(16, activity.description)
                statement.setString(17, activity.category)
                statement.setString(18, activity.venueId)
                statement.setString(19, activity.coordinatorName)
                statement.setString(20, activity.schedule)

                statement.executeUpdate()
            }
        }
    }

    fun getAllActivities(): List<Activity> {
        val activities = mutableListOf<Activity>()

        getConnection().use { connection ->
            connection.prepareStatement("SELECT * FROM activities ORDER BY id").use { statement ->
                statement.executeQuery().use { result ->
                    while (result.next()) {
                        activities.add(
                            Activity(
                                id = result.getString("id"),
                                title = result.getString("title"),
                                location = result.getString("location"),
                                startTime = result.getString("start_time"),
                                endTime = result.getString("end_time"),
                                capacity = result.getInt("capacity"),
                                deadline = LocalDateTime.parse(result.getString("deadline")).format(TIMESTAMP_FORMAT),
                                status = result.getString("status"),
                                organizerId = result.getString("organizer_id"),
                                clubName = result.getString("club_name"),

                                hasPoster = result.getInt("has_poster") == 1,
                                posterPath = result.getString("poster_path"),
                                reviewComment = result.getString("review_comment"),
                                reviewerId = result.getString("reviewer_id"),
                                reviewedAt = result.getString("reviewed_at"),
                                description = result.getString("description"),
                                category = result.getString("category"),
                                venueId = result.getString("venue_id"),
                                coordinatorName = result.getString("coordinator_name"),
                                schedule = result.getString("schedule")
                            )
                        )
                    }
                }
            }
        }

        return activities
    }

    fun getApprovedActivitiesPage(
        page: Int,
        pageSize: Int,
        user: User,
        search: String = "",
        category: String = ""
    ): PageData<Activity> {
        val offset = (page.toLong() - 1) * pageSize

        // Both queries must use exactly the same filtering conditions.
        val filterSql = """
        a.status = 'APPROVED'
        AND (
            ? = ''
            OR instr(
                lower(a.title || ' ' || a.category || ' ' || a.location),
                lower(?)
            ) > 0
        )
        AND (? = '' OR a.category = ?)
    """.trimIndent()

        getConnection().use { connection ->
            // Read the total, activities and registrations from one snapshot.
            connection.autoCommit = false

            try {
                val total = connection.prepareStatement(
                    """
                SELECT COUNT(*)
                FROM activities a
                WHERE $filterSql
                """.trimIndent()
                ).use { statement ->
                    statement.setString(1, search)
                    statement.setString(2, search)
                    statement.setString(3, category)
                    statement.setString(4, category)

                    statement.executeQuery().use { result ->
                        result.next()
                        result.getInt(1)
                    }
                }

                val items = mutableListOf<Activity>()
                val now = LocalDateTime.now()

                connection.prepareStatement(
                    """
                SELECT a.*,
                       COALESCE(r.registered_count, 0) AS registered_count,
                       COALESCE(r.my_count, 0) AS my_count
                FROM activities a
                LEFT JOIN (
                    SELECT activity_id,
                           COUNT(*) AS registered_count,
                           SUM(
                               CASE WHEN student_id = ? THEN 1 ELSE 0 END
                           ) AS my_count
                    FROM registrations
                    WHERE status = 'REGISTERED'
                    GROUP BY activity_id
                ) r ON r.activity_id = a.id
                WHERE $filterSql
                ORDER BY datetime(a.start_time), a.id
                LIMIT ? OFFSET ?
                """.trimIndent()
                ).use { statement ->
                    statement.setString(1, user.id)
                    statement.setString(2, search)
                    statement.setString(3, search)
                    statement.setString(4, category)
                    statement.setString(5, category)
                    statement.setInt(6, pageSize)
                    statement.setLong(7, offset)

                    statement.executeQuery().use { result ->
                        while (result.next()) {
                            val registeredCount =
                                result.getInt("registered_count")

                            val capacity = result.getInt("capacity")

                            val deadline = LocalDateTime.parse(
                                result.getString("deadline")
                            )

                            val registrationState = when {
                                user.role != UserRole.PARTICIPANT ->
                                    "UNAVAILABLE"

                                result.getInt("my_count") > 0 ->
                                    "REGISTERED"

                                !deadline.isAfter(now) ->
                                    "CLOSED"

                                registeredCount >= capacity ->
                                    "FULL"

                                else ->
                                    "AVAILABLE"
                            }

                            items.add(
                                Activity(
                                    id = result.getString("id"),
                                    title = result.getString("title"),
                                    location = result.getString("location"),
                                    startTime = result.getString("start_time"),
                                    endTime = result.getString("end_time"),
                                    capacity = capacity,
                                    deadline = deadline.format(TIMESTAMP_FORMAT),
                                    status = result.getString("status"),
                                    organizerId = result.getString("organizer_id"),
                                    clubName = result.getString("club_name"),
                                    hasPoster = result.getInt("has_poster") == 1,
                                    posterPath = result.getString("poster_path"),
                                    reviewComment = result.getString("review_comment"),
                                    reviewerId = result.getString("reviewer_id"),
                                    reviewedAt = result.getString("reviewed_at"),
                                    description = result.getString("description"),
                                    category = result.getString("category"),
                                    venueId = result.getString("venue_id"),
                                    coordinatorName = result.getString("coordinator_name"),
                                    schedule = result.getString("schedule"),
                                    registeredCount = if (
                                        user.role == UserRole.REVIEWER
                                    ) {
                                        null
                                    } else {
                                        registeredCount
                                    },
                                    registrationState = registrationState,
                                    organizer = com.example.models.ActivityOrganizer(
                                        id = result.getString("organizer_id"),
                                        clubName = result.getString("club_name")
                                    )
                                )
                            )
                        }
                    }
                }

                val totalPages =
                    ((total.toLong() + pageSize - 1) / pageSize).toInt()

                connection.commit()

                return PageData(
                    items = items,
                    page = page,
                    pageSize = pageSize,
                    total = total,
                    totalPages = totalPages
                )
            } catch (cause: Exception) {
                try {
                    connection.rollback()
                } catch (rollbackError: java.sql.SQLException) {
                    cause.addSuppressed(rollbackError)
                }

                throw cause
            }
        }
    }

    fun getFeaturedActivities(
        limit: Int,
        user: User
    ): List<Activity> {
        val now = LocalDateTime.now()

        return getAllActivities()
            .filter {
                it.status == "APPROVED" &&
                        LocalDateTime.parse(it.startTime).isAfter(now)
            }
            .sortedWith(
                compareBy<Activity> {
                    LocalDateTime.parse(it.startTime)
                }.thenBy { it.id }
            )
            .take(limit)
            .map { activity ->
                val count = countActiveRegistrations(activity.id)

                val registrationState = when {
                    user.role != UserRole.PARTICIPANT ->
                        "UNAVAILABLE"

                    hasActiveRegistration(activity.id, user.id) ->
                        "REGISTERED"

                    !LocalDateTime.parse(activity.deadline)
                        .isAfter(now) ->
                        "CLOSED"

                    count >= activity.capacity ->
                        "FULL"

                    else ->
                        "AVAILABLE"
                }

                activity.copy(
                    registeredCount = if (user.role == UserRole.REVIEWER) {
                        null
                    } else {
                        count
                    },
                    registrationState = registrationState,
                    organizer = com.example.models.ActivityOrganizer(
                        id = activity.organizerId,
                        clubName = activity.clubName
                    )
                )
            }
    }

    fun getActivityById(id: String): Activity? {
        val sql = """
        SELECT id, title, location,
               start_time, end_time,
               capacity, deadline, status,
               organizer_id, club_name,
               has_poster, poster_path,
               review_comment, reviewer_id, reviewed_at,
               description, category, venue_id, coordinator_name, schedule
        FROM activities
        WHERE id = ?
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, id)

                statement.executeQuery().use { result ->
                    if (result.next()) {
                        return Activity(
                            id = result.getString("id"),
                            title = result.getString("title"),
                            location = result.getString("location"),
                            startTime = result.getString("start_time"),
                            endTime = result.getString("end_time"),
                            capacity = result.getInt("capacity"),
                            deadline = LocalDateTime.parse(result.getString("deadline")).format(TIMESTAMP_FORMAT),
                            status = result.getString("status"),
                            organizerId = result.getString("organizer_id"),
                            clubName = result.getString("club_name"),
                            hasPoster = result.getInt("has_poster") == 1,
                            posterPath = result.getString("poster_path"),
                            reviewComment = result.getString("review_comment"),
                            reviewerId = result.getString("reviewer_id"),
                            reviewedAt = result.getString("reviewed_at"),
                            description = result.getString("description"),
                            category = result.getString("category"),
                            venueId = result.getString("venue_id"),
                            coordinatorName = result.getString("coordinator_name"),
                            schedule = result.getString("schedule")
                        )
                    }
                }
            }
        }

        return null
    }

    fun getActivitiesByOrganizerId(organizerId: String, status: String? = null): List<Activity> {
        val sql = """
        SELECT id, title, location,
               start_time, end_time,
               capacity, deadline, status,
               organizer_id, club_name,
               has_poster, poster_path,
               review_comment, reviewer_id, reviewed_at,
               description, category, venue_id, coordinator_name, schedule,
               (SELECT COUNT(*) FROM registrations r WHERE r.activity_id = activities.id
                AND r.status = 'REGISTERED') AS registered_count
        FROM activities
        WHERE organizer_id = ? AND (? IS NULL OR status = ?)
        ORDER BY start_time
    """.trimIndent()

        val activities = mutableListOf<Activity>()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, organizerId)
                statement.setString(2, status)
                statement.setString(3, status)

                statement.executeQuery().use { result ->
                    while (result.next()) {
                        activities.add(
                            Activity(
                                id = result.getString("id"),
                                title = result.getString("title"),
                                location = result.getString("location"),
                                startTime = result.getString("start_time"),
                                endTime = result.getString("end_time"),
                                capacity = result.getInt("capacity"),
                                deadline = LocalDateTime.parse(result.getString("deadline")).format(TIMESTAMP_FORMAT),
                                status = result.getString("status"),
                                organizerId = result.getString("organizer_id"),
                                clubName = result.getString("club_name"),
                                hasPoster = result.getInt("has_poster") == 1,
                                posterPath = result.getString("poster_path"),
                                reviewComment = result.getString("review_comment"),
                                reviewerId = result.getString("reviewer_id"),
                                reviewedAt = result.getString("reviewed_at"),
                                description = result.getString("description"),
                                category = result.getString("category"),
                                venueId = result.getString("venue_id"),
                                coordinatorName = result.getString("coordinator_name"),
                                schedule = result.getString("schedule"),
                                registeredCount = if (result.getString("status") == "APPROVED") {
                                    result.getInt("registered_count")
                                } else {
                                    null
                                }
                            )
                        )
                    }
                }
            }
        }

        return activities
    }

    fun hasDuplicateActivity(
        organizerId: String,
        title: String,
        location: String,
        startTime: String,
        endTime: String
    ): Boolean {
        val sql = """
        SELECT COUNT(*)
        FROM activities
        WHERE organizer_id = ?
        AND title = ?
        AND location = ?
        AND start_time = ?
        AND end_time = ?
        AND status IN ('PENDING', 'APPROVED')
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->

                statement.setString(1, organizerId)
                statement.setString(2, title)
                statement.setString(3, location)
                statement.setString(4, startTime)
                statement.setString(5, endTime)

                statement.executeQuery().use { result ->
                    result.next()
                    return result.getInt(1) > 0
                }
            }
        }
    }

    fun updateActivityStatus(id: String, newStatus: String) {
        val sql = "UPDATE activities SET status = ? WHERE id = ?"

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, newStatus)
                statement.setString(2, id)

                val updatedRows = statement.executeUpdate()
                check(updatedRows == 1) { "Activity not found: $id" }
            }
        }
    }

    fun updateActivity(
        activityId: String,
        organizerId: String,
        request: com.example.models.UpdateActivityRequest
    ) = writeTransaction { connection ->
        // Read ownership and status inside the write transaction.
        connection.prepareStatement(
            "SELECT organizer_id, status FROM activities WHERE id = ?"
        ).use { statement ->
            statement.setString(1, activityId)

            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.NotFound,
                        "NOT_FOUND",
                        "Activity not found"
                    )
                }

                if (result.getString("organizer_id") != organizerId) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Forbidden,
                        "FORBIDDEN",
                        "You can only modify your own activities"
                    )
                }

                if (result.getString("status") !in listOf("PENDING", "REJECTED")) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "INVALID_ACTIVITY_STATUS",
                        "Only pending or rejected activities can be modified"
                    )
                }
            }
        }

        // Exclude the activity being edited from duplicate detection.
        connection.prepareStatement(
            """
        SELECT COUNT(*)
        FROM activities
        WHERE organizer_id = ?
          AND title = ?
          AND location = ?
          AND start_time = ?
          AND end_time = ?
          AND status IN ('PENDING', 'APPROVED')
          AND id != ?
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, organizerId)
            statement.setString(2, request.title)
            statement.setString(3, request.location)
            statement.setString(4, request.startTime)
            statement.setString(5, request.endTime)
            statement.setString(6, activityId)

            statement.executeQuery().use { result ->
                result.next()

                if (result.getInt(1) > 0) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "DUPLICATE_ACTIVITY",
                        "This activity has already been submitted or approved"
                    )
                }
            }
        }

        connection.prepareStatement(
            """
        UPDATE activities
        SET title = ?,
            location = ?,
            start_time = ?,
            end_time = ?,
            capacity = ?,
            deadline = ?,
            description = ?,
            category = ?,
            venue_id = ?,
            coordinator_name = ?,
            schedule = ?,
            status = 'PENDING',
            review_comment = NULL,
            reviewer_id = NULL,
            reviewed_at = NULL
        WHERE id = ?
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, request.title)
            statement.setString(2, request.location)
            statement.setString(3, request.startTime)
            statement.setString(4, request.endTime)
            statement.setInt(5, request.capacity)
            statement.setString(6, request.deadline)
            statement.setString(7, request.description)
            statement.setString(8, request.category)
            statement.setString(9, request.venueId)
            statement.setString(10, request.coordinatorName)
            statement.setString(11, request.schedule)
            statement.setString(12, activityId)

            statement.executeUpdate()
        }

        Unit
    }

    fun cancelActivity(
        activityId: String,
        organizerId: String
    ) = writeTransaction { connection ->
        // Validate ownership and status inside the transaction.
        connection.prepareStatement(
            "SELECT organizer_id, status FROM activities WHERE id = ?"
        ).use { statement ->
            statement.setString(1, activityId)

            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.NotFound,
                        "ACTIVITY_NOT_FOUND",
                        "The activity could not be found."
                    )
                }

                if (result.getString("organizer_id") != organizerId) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Forbidden,
                        "FORBIDDEN",
                        "You cannot withdraw this activity."
                    )
                }

                val status = result.getString("status")

                if (status !in listOf("PENDING", "REJECTED")) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "INVALID_ACTIVITY_STATUS",
                        "This activity can no longer be withdrawn."
                    )
                }
            }
        }

        // Preserve the activity and its review information.
        val cancelledAt = nowText()
        connection.prepareStatement(
            "UPDATE activities SET status = 'CANCELLED', cancelled_at = ? WHERE id = ?"
        ).use { statement ->
            statement.setString(1, cancelledAt)
            statement.setString(2, activityId)
            statement.executeUpdate()
        }

        // Cancel active registrations in the same transaction.
        connection.prepareStatement(
            """
        UPDATE registrations
        SET status = 'CANCELLED'
        WHERE activity_id = ?
          AND status = 'REGISTERED'
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, activityId)
            statement.executeUpdate()
        }

        WithdrawActivityResult(id = activityId, cancelledAt = cancelledAt)
    }

    // ===== 活动海报关联 =====
    // ===== Activity poster associations =====

    fun replaceActivityPoster(
        activityId: String,
        organizerId: String,
        posterUrl: String?
    ): String? = writeTransaction { connection ->
        val oldPosterUrl: String?

        connection.prepareStatement(
            "SELECT organizer_id, status, poster_path FROM activities WHERE id = ?"
        ).use { statement ->
            statement.setString(1, activityId)

            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.NotFound,
                        "NOT_FOUND",
                        "Activity not found"
                    )
                }

                if (result.getString("organizer_id") != organizerId) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Forbidden,
                        "FORBIDDEN",
                        "You can only manage posters for your own activities"
                    )
                }

                if (result.getString("status") !in
                    listOf("PENDING", "APPROVED", "REJECTED")
                ) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "INVALID_ACTIVITY_STATUS",
                        "Poster cannot be changed in the current activity status"
                    )
                }

                oldPosterUrl = result.getString("poster_path")
            }
        }

        connection.prepareStatement(
            """
        UPDATE activities
        SET has_poster = ?,
            poster_path = ?,
            status = 'PENDING',
            review_comment = NULL,
            reviewer_id = NULL,
            reviewed_at = NULL
        WHERE id = ?
        """.trimIndent()
        ).use { statement ->
            statement.setInt(1, if (posterUrl == null) 0 else 1)
            statement.setString(2, posterUrl)
            statement.setString(3, activityId)
            statement.executeUpdate()
        }

        oldPosterUrl
    }

    // ===== 报名、取消与报名名单 =====
    // ===== Registration, cancellation and attendee lists =====

    fun registerForActivity(activityId: String, user: User): com.example.models.RegistrationResult {
        try {
            getConnection().use { connection ->
                connection.createStatement().use {
                    it.execute("PRAGMA busy_timeout = 5000")
                    // Reserve the writer before reading capacity or registrations.
                    it.execute("BEGIN IMMEDIATE")
                }
                try {
                    var activityCapacity = 0
                    var registeredCount = 0
                    connection.prepareStatement(
                        "SELECT status, deadline, capacity FROM activities WHERE id = ?"
                    ).use { statement ->
                        statement.setString(1, activityId)
                        statement.executeQuery().use { result ->
                            if (!result.next()) {
                                throw ApiException(io.ktor.http.HttpStatusCode.NotFound,
                                    "NOT_FOUND", "Activity not found")
                            }
                            if (result.getString("status") != "APPROVED") {
                                throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                                    "INVALID_ACTIVITY_STATUS", "Only approved activities can be registered")
                            }
                            val deadline =
                                LocalDateTime.parse(result.getString("deadline"))

                            if (!deadline.isAfter(LocalDateTime.now())) {
                                throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                                    "REGISTRATION_CLOSED", "Registration deadline has passed")
                            }
                            val capacity = result.getInt("capacity")
                            activityCapacity = capacity
                            connection.prepareStatement(
                                """
                                SELECT COUNT(*) AS total,
                                    COALESCE(SUM(CASE WHEN student_id = ? THEN 1 ELSE 0 END), 0) AS own
                                FROM registrations
                                WHERE activity_id = ? AND status = 'REGISTERED'
                                """.trimIndent()
                            ).use { countStatement ->
                                countStatement.setString(1, user.id)
                                countStatement.setString(2, activityId)
                                countStatement.executeQuery().use { counts ->
                                    counts.next()
                                    registeredCount = counts.getInt("total")
                                    if (counts.getInt("own") > 0) {
                                        throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                                            "ALREADY_REGISTERED", "You have already registered for this activity")
                                    }
                                    if (counts.getInt("total") >= capacity) {
                                        throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                                            "ACTIVITY_FULL", "Activity capacity is full")
                                    }
                                }
                            }
                        }
                    }
                    val registration = Registration(
                        id = java.util.UUID.randomUUID().toString(),
                        activityId = activityId,
                        studentId = user.id,
                        studentName = user.username,
                        registerTime = nowText(),
                        status = "REGISTERED"
                    )
                    connection.prepareStatement(
                        """
                        INSERT INTO registrations
                            (id, activity_id, student_id, student_name, register_time, status)
                        VALUES (?, ?, ?, ?, ?, ?)
                        """.trimIndent()
                    ).use { statement ->
                        statement.setString(1, registration.id)
                        statement.setString(2, registration.activityId)
                        statement.setString(3, registration.studentId)
                        statement.setString(4, registration.studentName)
                        statement.setString(5, registration.registerTime)
                        statement.setString(6, registration.status)
                        statement.executeUpdate()
                    }
                    connection.createStatement().use { it.execute("COMMIT") }
                    return com.example.models.RegistrationResult(
                        id = registration.id,
                        activityId = registration.activityId,
                        status = registration.status,
                        registeredAt = registration.registerTime,
                        registeredCount = registeredCount + 1,
                        capacity = activityCapacity
                    )
                } catch (cause: Exception) {
                    try {
                        connection.createStatement().use { it.execute("ROLLBACK") }
                    } catch (rollbackError: java.sql.SQLException) {
                        cause.addSuppressed(rollbackError)
                    }
                    throw cause
                }
            }
        } catch (cause: java.sql.SQLException) {
            if ((cause.errorCode and 255) in listOf(5, 6)) {
                throw ApiException(io.ktor.http.HttpStatusCode.ServiceUnavailable,
                    "DATABASE_BUSY", "Database is busy. Please retry shortly")
            }
            if (cause.message.orEmpty().contains(
                    "UNIQUE constraint failed: registrations.activity_id, registrations.student_id")) {
                throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                    "ALREADY_REGISTERED", "You have already registered for this activity")
            }
            throw cause
        }
    }

    fun saveRegistration(reg: Registration) {
        val sql = """
        INSERT INTO registrations (
            id, activity_id, student_id,
            student_name, register_time, status
        ) VALUES (?, ?, ?, ?, ?, ?)
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, reg.id)
                statement.setString(2, reg.activityId)
                statement.setString(3, reg.studentId)
                statement.setString(4, reg.studentName)
                statement.setString(5, reg.registerTime)
                statement.setString(6, reg.status)

                statement.executeUpdate()
            }
        }
    }

    fun hasActiveRegistration(
        activityId: String,
        studentId: String
    ): Boolean {
        val sql = """
        SELECT COUNT(*)
        FROM registrations
        WHERE activity_id = ?
          AND student_id = ?
          AND status = 'REGISTERED'
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, activityId)
                statement.setString(2, studentId)

                statement.executeQuery().use { result ->
                    result.next()
                    return result.getInt(1) > 0
                }
            }
        }
    }

    fun countActiveRegistrations(activityId: String): Int {
        val sql = """
        SELECT COUNT(*)
        FROM registrations
        WHERE activity_id = ?
          AND status = 'REGISTERED'
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, activityId)

                statement.executeQuery().use { result ->
                    result.next()
                    return result.getInt(1)
                }
            }
        }
    }

    fun getRegistrationsByActivityId(
        activityId: String
    ): List<Registration> {

        val registrations = mutableListOf<Registration>()

        val sql = """
        SELECT id, activity_id, student_id,
               student_name, register_time, status
        FROM registrations
        WHERE activity_id = ?
        ORDER BY register_time
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->

                statement.setString(1, activityId)

                statement.executeQuery().use { result ->

                    while (result.next()) {
                        registrations.add(
                            Registration(
                                id = result.getString("id"),
                                activityId = result.getString("activity_id"),
                                studentId = result.getString("student_id"),
                                studentName = result.getString("student_name"),
                                registerTime = result.getString("register_time"),
                                status = result.getString("status")
                            )
                        )
                    }
                }
            }
        }

        return registrations
    }

    fun getMyRegistrations(userId: String, status: String?): List<com.example.models.MyRegistrationResponse> {
        val sql = """
            SELECT a.*, r.id AS registration_id, r.status AS registration_status,
                   r.register_time AS registered_at,
                   (SELECT COUNT(*) FROM registrations active
                    WHERE active.activity_id = a.id AND active.status = 'REGISTERED') AS registered_count
            FROM registrations r
            JOIN activities a ON a.id = r.activity_id
            WHERE r.student_id = ? AND (? IS NULL OR r.status = ?)
            ORDER BY r.register_time DESC, r.id
        """.trimIndent()
        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, userId)
                statement.setString(2, status)
                statement.setString(3, status)
                statement.executeQuery().use { result ->
                    val registrations = mutableListOf<com.example.models.MyRegistrationResponse>()
                    while (result.next()) {
                        val registrationStatus = result.getString("registration_status")
                        val activity = Activity(
                            id = result.getString("id"),
                            title = result.getString("title"),
                            location = result.getString("location"),
                            startTime = result.getString("start_time"),
                            endTime = result.getString("end_time"),
                            capacity = result.getInt("capacity"),
                            deadline = LocalDateTime.parse(result.getString("deadline")).format(TIMESTAMP_FORMAT),
                            status = result.getString("status"),
                            organizerId = result.getString("organizer_id"),
                            clubName = result.getString("club_name"),
                            hasPoster = result.getInt("has_poster") == 1,
                            posterPath = result.getString("poster_path"),
                            reviewComment = result.getString("review_comment"),
                            reviewerId = result.getString("reviewer_id"),
                            reviewedAt = result.getString("reviewed_at"),
                            description = result.getString("description"),
                            category = result.getString("category"),
                            venueId = result.getString("venue_id"),
                            coordinatorName = result.getString("coordinator_name"),
                            schedule = result.getString("schedule"),
                            registeredCount = result.getInt("registered_count"),
                            registrationState = registrationStatus
                        )
                        registrations.add(com.example.models.MyRegistrationResponse(
                            result.getString("registration_id"), registrationStatus,
                            result.getString("registered_at"), activity
                        ))
                    }
                    return registrations
                }
            }
        }
    }

    fun cancelRegistration(registrationId: String, userId: String) = writeTransaction { connection ->
        connection.prepareStatement("SELECT student_id, status FROM registrations WHERE id = ?").use { statement ->
            statement.setString(1, registrationId)
            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(io.ktor.http.HttpStatusCode.NotFound, "NOT_FOUND", "Registration not found")
                }
                if (result.getString("student_id") != userId) {
                    throw ApiException(io.ktor.http.HttpStatusCode.Forbidden, "FORBIDDEN",
                        "You can only cancel your own registrations")
                }
                if (result.getString("status") != "REGISTERED") {
                    throw ApiException(io.ktor.http.HttpStatusCode.Conflict, "REGISTRATION_CANCELLED",
                        "Registration has already been cancelled")
                }
            }
        }
        connection.prepareStatement("UPDATE registrations SET status = 'CANCELLED' WHERE id = ?").use { statement ->
            statement.setString(1, registrationId)
            statement.executeUpdate()
        }
        Unit
    }

    fun getOrganizerRegistrations(
        activityId: String, organizerId: String, status: String?
    ): List<com.example.models.ActivityRegistrationResponse> = writeTransaction { connection ->
        connection.prepareStatement("SELECT organizer_id, status FROM activities WHERE id = ?").use { statement ->
            statement.setString(1, activityId)
            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(io.ktor.http.HttpStatusCode.NotFound, "NOT_FOUND", "Activity not found")
                }
                if (result.getString("organizer_id") != organizerId) {
                    throw ApiException(io.ktor.http.HttpStatusCode.Forbidden, "FORBIDDEN",
                        "You can only view registrations for your own activities")
                }
                if (result.getString("status") != "APPROVED") {
                    throw ApiException(io.ktor.http.HttpStatusCode.Conflict, "INVALID_ACTIVITY_STATUS",
                        "Only approved activities have an accessible registration list")
                }
            }
        }
        connection.prepareStatement(
            """
            SELECT r.id, r.student_id AS participant_id, r.student_name,
                   r.register_time, r.status, u.display_name, u.student_id AS student_number
            FROM registrations r
            LEFT JOIN users u ON u.id = r.student_id
            WHERE r.activity_id = ? AND (? IS NULL OR r.status = ?)
            ORDER BY r.register_time, r.id
            """.trimIndent()
        ).use { statement ->
            statement.setString(1, activityId)
            statement.setString(2, status)
            statement.setString(3, status)
            statement.executeQuery().use { result ->
                val registrations = mutableListOf<com.example.models.ActivityRegistrationResponse>()
                while (result.next()) {
                    registrations.add(com.example.models.ActivityRegistrationResponse(
                        id = result.getString("id"),
                        participant = com.example.models.RegistrationParticipant(
                            id = result.getString("participant_id"),
                            displayName = result.getString("display_name")?.takeIf { it.isNotBlank() }
                                ?: result.getString("student_name"),
                            studentId = result.getString("student_number")
                        ),
                        registeredAt = result.getString("register_time"),
                        status = result.getString("status")
                    ))
                }
                registrations
            }
        }
    }

    // ===== 审核记录、场地冲突与审批 =====
    // ===== Review records, venue conflicts and decisions =====

    fun getPendingActivities(): List<Activity> {
        return getAllActivities().filter { it.status == "PENDING" }
    }

    fun getReviewHistory(decision: String?): List<Activity> {
        val sql = """
        SELECT *
        FROM activities
        WHERE status IN ('APPROVED', 'REJECTED')
          AND (? IS NULL OR status = ?)
        ORDER BY datetime(reviewed_at) DESC, id
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, decision)
                statement.setString(2, decision)

                statement.executeQuery().use { result ->
                    val activities = mutableListOf<Activity>()

                    while (result.next()) {
                        activities.add(
                            Activity(
                                id = result.getString("id"),
                                title = result.getString("title"),
                                location = result.getString("location"),
                                startTime = result.getString("start_time"),
                                endTime = result.getString("end_time"),
                                capacity = result.getInt("capacity"),
                                deadline = LocalDateTime.parse(
                                    result.getString("deadline")
                                ).format(TIMESTAMP_FORMAT),
                                status = result.getString("status"),
                                organizerId = result.getString("organizer_id"),
                                clubName = result.getString("club_name"),
                                hasPoster = result.getInt("has_poster") == 1,
                                posterPath = result.getString("poster_path"),
                                reviewComment = result.getString("review_comment"),
                                reviewerId = result.getString("reviewer_id"),
                                reviewedAt = result.getString("reviewed_at"),
                                description = result.getString("description"),
                                category = result.getString("category"),
                                venueId = result.getString("venue_id"),
                                coordinatorName = result.getString("coordinator_name"),
                                schedule = result.getString("schedule"),
                                registeredCount = null,
                                registrationState = "UNAVAILABLE",
                                organizer = com.example.models.ActivityOrganizer(
                                    id = result.getString("organizer_id"),
                                    clubName = result.getString("club_name")
                                )
                            )
                        )
                    }

                    return activities
                }
            }
        }
    }

    fun getVenueConflicts(activity: Activity): List<VenueConflict> {
        val venueId = activity.venueId ?: return emptyList()
        val sql = """
            SELECT id, title, location, start_time, end_time
            FROM activities
            WHERE id != ?
              AND venue_id = ?
              AND status = 'APPROVED'
              AND datetime(start_time) < datetime(?)
              AND datetime(end_time) > datetime(?)
            ORDER BY start_time, id
        """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, activity.id)
                statement.setString(2, venueId)
                statement.setString(3, activity.endTime)
                statement.setString(4, activity.startTime)
                statement.executeQuery().use { result ->
                    val conflicts = mutableListOf<VenueConflict>()
                    while (result.next()) {
                        conflicts.add(
                            VenueConflict(
                                id = result.getString("id"),
                                title = result.getString("title"),
                                location = result.getString("location"),
                                startTime = result.getString("start_time"),
                                endTime = result.getString("end_time"),
                                venueId = venueId,
                                message = "The venue is already booked during this time"
                            )
                        )
                    }
                    return conflicts
                }
            }
        }
    }

    private fun Connection.hasVenueConflict(
        activityId: String,
        venueId: String,
        startTime: String,
        endTime: String
    ): Boolean {
        val sql = """
        SELECT COUNT(*)
        FROM activities
        WHERE id != ?
          AND venue_id = ?
          AND status = 'APPROVED'
          AND datetime(start_time) < datetime(?)
          AND datetime(end_time) > datetime(?)
    """.trimIndent()

        prepareStatement(sql).use { statement ->
            statement.setString(1, activityId)
            statement.setString(2, venueId)
            statement.setString(3, endTime)
            statement.setString(4, startTime)

            statement.executeQuery().use { result ->
                result.next()
                return result.getInt(1) > 0
            }
        }
    }

    fun approveActivity(
        activityId: String,
        reviewerId: String,
        reviewComment: String?
    ): Boolean = writeTransaction { connection ->
        val venueId: String
        val startTime: String
        val endTime: String

        // Read the latest activity inside the write transaction.
        connection.prepareStatement(
            """
        SELECT status, venue_id, start_time, end_time
        FROM activities
        WHERE id = ?
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, activityId)

            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.NotFound,
                        "NOT_FOUND",
                        "Activity not found"
                    )
                }

                if (result.getString("status") != "PENDING") {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "INVALID_ACTIVITY_STATUS",
                        "Only pending activities can be reviewed"
                    )
                }

                venueId = result.getString("venue_id")
                    ?.takeIf { it.isNotBlank() }
                    ?: throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "VALIDATION_ERROR",
                        "Activity requires a venue before approval"
                    )

                startTime = result.getString("start_time")
                endTime = result.getString("end_time")
            }
        }

        // Recheck that the selected venue is still available for use.
        connection.prepareStatement(
            "SELECT is_active FROM venues WHERE id = ?"
        ).use { statement ->
            statement.setString(1, venueId)

            statement.executeQuery().use { result ->
                if (!result.next() || result.getInt("is_active") != 1) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "VALIDATION_ERROR",
                        "Selected venue is missing or inactive"
                    )
                }
            }
        }

        if (connection.hasVenueConflict(
                activityId = activityId,
                venueId = venueId,
                startTime = startTime,
                endTime = endTime
            )
        ) {
            throw ApiException(
                io.ktor.http.HttpStatusCode.Conflict,
                "VENUE_CONFLICT",
                "The venue is already booked during this time"
            )
        }

        connection.prepareStatement(
            """
        UPDATE activities
        SET status = 'APPROVED',
            review_comment = ?,
            reviewer_id = ?,
            reviewed_at = ?
        WHERE id = ?
          AND status = 'PENDING'
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, reviewComment)
            statement.setString(2, reviewerId)
            statement.setString(3, nowText())
            statement.setString(4, activityId)

            statement.executeUpdate() == 1
        }
    }

    fun rejectActivity(
        activityId: String,
        reviewerId: String,
        reviewComment: String
    ): Boolean {
        val sql = """
        UPDATE activities
        SET status = 'REJECTED',
            review_comment = ?,
            reviewer_id = ?,
            reviewed_at = ?
        WHERE id = ?
          AND status = 'PENDING'
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, reviewComment)
                statement.setString(2, reviewerId)
                statement.setString(3, nowText())
                statement.setString(4, activityId)

                return statement.executeUpdate() == 1
            }
        }
    }

    // ===== 社团资料与招新查询 =====
// ===== Club profiles and recruitment queries =====

    fun getClubs(
        viewer: User,
        organizerId: String? = null
    ): List<Club> {
        val sql = """
        SELECT
            c.id,
            c.club_name,
            c.category,
            c.description,
            c.advisor_name,
            c.capacity,
            c.poster_path,
            c.is_recruiting,
            (
                SELECT COUNT(*)
                FROM memberships members
                WHERE members.club_id = c.id
                  AND members.status = 'APPROVED'
            ) AS member_count,
            mine.status AS my_status,
            mine.position AS my_position
        FROM clubs c
        JOIN users organizer ON organizer.id = c.organizer_id
        LEFT JOIN memberships mine
            ON mine.club_id = c.id
           AND mine.participant_id = ?
           AND mine.status IN ('PENDING', 'APPROVED')
           AND ? = 'PARTICIPANT'
        WHERE organizer.role = 'ORGANIZER'
          AND organizer.is_active = 1
          AND organizer.is_deleted = 0
          AND (? IS NULL OR c.organizer_id = ?)
        ORDER BY c.club_name, c.id
    """.trimIndent()

        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, viewer.id)
                statement.setString(2, viewer.role.name)
                statement.setString(3, organizerId)
                statement.setString(4, organizerId)

                statement.executeQuery().use { result ->
                    val clubs = mutableListOf<Club>()

                    while (result.next()) {
                        val membershipStatus = result.getString("my_status")
                        val requestedPosition = result.getString("my_position")

                        clubs.add(
                            Club(
                                id = result.getString("id"),
                                clubName = result.getString("club_name"),
                                category = result.getString("category"),
                                description = result.getString("description"),
                                advisorName = result.getString("advisor_name"),
                                capacity = result.getInt("capacity"),
                                memberCount = result.getInt("member_count"),
                                posterUrl = result.getString("poster_path"),
                                myMembershipStatus = membershipStatus?.let {
                                    MembershipStatus.valueOf(it)
                                },
                                myRequestedPosition = requestedPosition?.let {
                                    ClubPosition.valueOf(it)
                                },
                                isRecruiting = result.getInt("is_recruiting") == 1,
                                recruitmentStatus = if (result.getInt("is_recruiting") == 1) "OPEN" else "CLOSED"
                            )
                        )
                    }

                    return clubs
                }
            }
        }
    }

    // 将数据库记录转换为学生可见的成员记录
    // Convert a database row to a participant membership record
    private fun ResultSet.toMyMembership() = MyMembership(
        id = getString("id"),
        clubId = getString("club_id"),
        clubName = getString("club_name"),
        position = ClubPosition.valueOf(getString("position")),
        status = MembershipStatus.valueOf(getString("status")),
        appliedAt = getString("applied_at"),
        decidedAt = getString("decided_at")
    )

    // 提交入社申请并检查开放状态、人数与重复记录
    // Apply for membership and check recruitment, capacity and duplicates
    fun applyToClub(
        clubId: String,
        position: ClubPosition,
        user: User
    ): MyMembership = writeTransaction { connection ->
        val applicant = connection.requireStoredUser(user.id)
        if (applicant.role != UserRole.PARTICIPANT || !applicant.isActive) {
            throw ApiException(io.ktor.http.HttpStatusCode.Forbidden,
                "FORBIDDEN", "Only active participants can apply for membership")
        }

        val clubName: String
        val capacity: Int
        connection.prepareStatement(
            """
            SELECT c.club_name, c.capacity, c.is_recruiting,
                   u.role, u.is_active, u.is_deleted
            FROM clubs c
            JOIN users u ON u.id = c.organizer_id
            WHERE c.id = ?
            """.trimIndent()
        ).use { statement ->
            statement.setString(1, clubId)
            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(io.ktor.http.HttpStatusCode.NotFound,
                        "NOT_FOUND", "Club not found")
                }
                if (result.getInt("is_recruiting") != 1 ||
                    result.getString("role") != "ORGANIZER" ||
                    result.getInt("is_active") != 1 || result.getInt("is_deleted") != 0
                ) {
                    throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                        "RECRUITMENT_CLOSED", "This club is not accepting applications")
                }
                clubName = result.getString("club_name")
                capacity = result.getInt("capacity")
            }
        }

        connection.prepareStatement(
            """
            SELECT status FROM memberships
            WHERE club_id = ? AND participant_id = ?
              AND status IN ('PENDING', 'APPROVED')
            """.trimIndent()
        ).use { statement ->
            statement.setString(1, clubId)
            statement.setString(2, user.id)
            statement.executeQuery().use { result ->
                if (result.next()) {
                    if (result.getString("status") == "APPROVED") {
                        throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                            "ALREADY_MEMBER", "You are already a member of this club")
                    }
                    throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                        "APPLICATION_PENDING", "A pending application already exists")
                }
            }
        }

        connection.prepareStatement(
            "SELECT COUNT(*) FROM memberships WHERE club_id = ? AND status = 'APPROVED'"
        ).use { statement ->
            statement.setString(1, clubId)
            statement.executeQuery().use { result ->
                result.next()
                if (result.getInt(1) >= capacity) {
                    throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                        "CLUB_FULL", "Club membership capacity is full")
                }
            }
        }

        val membership = MyMembership(
            id = java.util.UUID.randomUUID().toString(),
            clubId = clubId,
            clubName = clubName,
            position = position,
            status = MembershipStatus.PENDING,
            appliedAt = nowText(),
            decidedAt = null
        )
        connection.prepareStatement(
            """
            INSERT INTO memberships (
                id, club_id, participant_id, position, status, applied_at, decided_at
            ) VALUES (?, ?, ?, ?, 'PENDING', ?, NULL)
            """.trimIndent()
        ).use { statement ->
            statement.setString(1, membership.id)
            statement.setString(2, clubId)
            statement.setString(3, user.id)
            statement.setString(4, position.name)
            statement.setString(5, membership.appliedAt)
            statement.executeUpdate()
        }
        membership
    }

    // 查询当前学生的申请与成员记录
    // Query the current participant's applications and memberships
    fun getMyMemberships(
        participantId: String,
        status: MembershipStatus?
    ): List<MyMembership> {
        val sql = """
            SELECT m.*, c.club_name
            FROM memberships m
            JOIN clubs c ON c.id = m.club_id
            WHERE m.participant_id = ? AND (? IS NULL OR m.status = ?)
            ORDER BY m.applied_at DESC, m.id
        """.trimIndent()
        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, participantId)
                statement.setString(2, status?.name)
                statement.setString(3, status?.name)
                statement.executeQuery().use { result ->
                    val memberships = mutableListOf<MyMembership>()
                    while (result.next()) memberships.add(result.toMyMembership())
                    return memberships
                }
            }
        }
    }

    // 分页查询我的社团，并返回完整社团资料
    // Query memberships with complete club profiles and pagination
    fun getMyClubMemberships(
        participantId: String,
        status: MembershipStatus?,
        page: Int,
        pageSize: Int
    ): PageData<MyClubMembership> {
        // A single SELECT keeps totals and page contents based on the same snapshot.
        val sql = """
            SELECT m.*, c.club_name, c.category, c.description, c.advisor_name,
                   c.capacity, c.poster_path, c.is_recruiting,
                   (SELECT COUNT(*) FROM memberships members
                    WHERE members.club_id = c.id AND members.status = 'APPROVED') AS member_count,
                   (SELECT active.status FROM memberships active
                    WHERE active.club_id = c.id AND active.participant_id = m.participant_id
                      AND active.status IN ('PENDING', 'APPROVED')) AS my_status,
                   (SELECT active.position FROM memberships active
                    WHERE active.club_id = c.id AND active.participant_id = m.participant_id
                      AND active.status IN ('PENDING', 'APPROVED')) AS my_position
            FROM memberships m JOIN clubs c ON c.id = m.club_id
            WHERE m.participant_id = ? AND (? IS NULL OR m.status = ?)
            ORDER BY m.applied_at DESC, m.id
        """.trimIndent()
        getConnection().use { connection ->
            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, participantId)
                statement.setString(2, status?.name)
                statement.setString(3, status?.name)
                statement.executeQuery().use { result ->
                    val items = mutableListOf<MyClubMembership>()
                    val offset = (page.toLong() - 1) * pageSize
                    var total = 0
                    while (result.next()) {
                        val index = total++.toLong()
                        if (index < offset || items.size >= pageSize) continue
                        val membership = result.toMyMembership()
                        val recruiting = result.getInt("is_recruiting") == 1
                        items.add(MyClubMembership(
                            id = membership.id,
                            status = membership.status,
                            position = membership.position,
                            appliedAt = membership.appliedAt,
                            approvedAt = if (membership.status == MembershipStatus.APPROVED) membership.decidedAt else null,
                            club = Club(
                                id = membership.clubId,
                                clubName = membership.clubName,
                                category = result.getString("category"),
                                description = result.getString("description"),
                                advisorName = result.getString("advisor_name"),
                                capacity = result.getInt("capacity"),
                                memberCount = result.getInt("member_count"),
                                posterUrl = result.getString("poster_path")?.let { java.net.URI(it).path },
                                myMembershipStatus = result.getString("my_status")?.let { MembershipStatus.valueOf(it) },
                                myRequestedPosition = result.getString("my_position")?.let { ClubPosition.valueOf(it) },
                                isRecruiting = recruiting,
                                recruitmentStatus = if (recruiting) "OPEN" else "CLOSED"
                            )
                        ))
                    }
                    return PageData(items, page, pageSize, total,
                        ((total.toLong() + pageSize - 1) / pageSize).toInt())
                }
            }
        }
    }

    // 查询当前组织者所属社团的成员或申请记录
// Query membership records for the current organizer's club
    fun getClubMembers(
        organizerId: String,
        status: MembershipStatus?
    ): List<ClubMember> {
        getConnection().use { connection ->

            // Find the club using the authenticated organizer's ID.
            val clubId = connection.prepareStatement(
                "SELECT id FROM clubs WHERE organizer_id = ?"
            ).use { statement ->
                statement.setString(1, organizerId)

                statement.executeQuery().use { result ->
                    if (!result.next()) {
                        throw ApiException(
                            io.ktor.http.HttpStatusCode.NotFound,
                            "NOT_FOUND",
                            "Club profile not found"
                        )
                    }

                    result.getString("id")
                }
            }

            // A null status returns all membership records for this club.
            val sql = """
            SELECT
                m.id,
                m.position,
                m.status,
                m.applied_at,
                m.decided_at,
                u.id AS participant_id,
                u.display_name,
                u.student_id
            FROM memberships m
            JOIN users u ON u.id = m.participant_id
            WHERE m.club_id = ?
              AND (? IS NULL OR m.status = ?)
            ORDER BY m.applied_at DESC, m.id
        """.trimIndent()

            connection.prepareStatement(sql).use { statement ->
                statement.setString(1, clubId)
                statement.setString(2, status?.name)
                statement.setString(3, status?.name)

                statement.executeQuery().use { result ->
                    val members = mutableListOf<ClubMember>()

                    while (result.next()) {
                        members.add(
                            ClubMember(
                                // This is the membership ID, not the user ID.
                                id = result.getString("id"),
                                participant = RegistrationParticipant(
                                    id = result.getString("participant_id"),
                                    displayName = result.getString("display_name"),
                                    studentId = result.getString("student_id")
                                ),
                                position = ClubPosition.valueOf(
                                    result.getString("position")
                                ),
                                status = MembershipStatus.valueOf(
                                    result.getString("status")
                                ),
                                appliedAt = result.getString("applied_at"),
                                decidedAt = result.getString("decided_at")
                            )
                        )
                    }

                    return members
                }
            }
        }
    }

    // 组织者审批申请、修改职务和移除成员
    // Organizer membership decisions, position changes and removal
    fun approveClubMember(id: String, organizerId: String): ClubMember =
        manageClubMember(id, organizerId, MembershipStatus.PENDING, MembershipStatus.APPROVED)

    fun rejectClubMember(id: String, organizerId: String): ClubMember =
        manageClubMember(id, organizerId, MembershipStatus.PENDING, MembershipStatus.REJECTED)

    fun updateClubMemberPosition(id: String, organizerId: String, position: ClubPosition): ClubMember =
        manageClubMember(id, organizerId, MembershipStatus.APPROVED, position = position)

    fun removeClubMember(id: String, organizerId: String): ClubMember =
        manageClubMember(id, organizerId, MembershipStatus.APPROVED, MembershipStatus.REMOVED)

    // Keep ownership, capacity checks and updates inside the same write transaction.
    private fun manageClubMember(
        id: String,
        organizerId: String,
        expectedStatus: MembershipStatus,
        nextStatus: MembershipStatus? = null,
        position: ClubPosition? = null
    ): ClubMember = writeTransaction { connection ->
        val organizer = connection.requireStoredUser(organizerId)
        if (organizer.role != UserRole.ORGANIZER || !organizer.isActive) {
            throw ApiException(io.ktor.http.HttpStatusCode.Forbidden,
                "FORBIDDEN", "Only active organizers can manage club members")
        }

        val member: ClubMember
        val clubId: String
        val capacity: Int
        connection.prepareStatement("""
            SELECT m.*, c.organizer_id, c.capacity, u.display_name, u.student_id
            FROM memberships m
            JOIN clubs c ON c.id = m.club_id
            JOIN users u ON u.id = m.participant_id
            WHERE m.id = ?
        """.trimIndent()).use { statement ->
            statement.setString(1, id)
            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(io.ktor.http.HttpStatusCode.NotFound,
                        "NOT_FOUND", "Membership not found")
                }
                if (result.getString("organizer_id") != organizerId) {
                    throw ApiException(io.ktor.http.HttpStatusCode.Forbidden,
                        "FORBIDDEN", "You can only manage your own club's members")
                }
                clubId = result.getString("club_id")
                capacity = result.getInt("capacity")
                member = ClubMember(
                    id = result.getString("id"),
                    participant = RegistrationParticipant(
                        result.getString("participant_id"),
                        result.getString("display_name"),
                        result.getString("student_id")
                    ),
                    position = ClubPosition.valueOf(result.getString("position")),
                    status = MembershipStatus.valueOf(result.getString("status")),
                    appliedAt = result.getString("applied_at"),
                    decidedAt = result.getString("decided_at")
                )
            }
        }
        if (member.status != expectedStatus) {
            throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                "INVALID_MEMBERSHIP_STATUS", "This action requires a ${expectedStatus.name} membership")
        }
        if (nextStatus == MembershipStatus.APPROVED) {
            connection.prepareStatement(
                "SELECT COUNT(*) FROM memberships WHERE club_id = ? AND status = 'APPROVED'"
            ).use { statement ->
                statement.setString(1, clubId)
                statement.executeQuery().use { result ->
                    result.next()
                    if (result.getInt(1) >= capacity) {
                        throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                            "CLUB_FULL", "Club membership capacity is full")
                    }
                }
            }
        }
        // Only approval and rejection set the decision time; other actions retain it.
        val updated = member.copy(
            status = nextStatus ?: member.status,
            position = position ?: member.position,
            decidedAt = if (expectedStatus == MembershipStatus.PENDING) nowText() else member.decidedAt
        )
        connection.prepareStatement(
            "UPDATE memberships SET status = ?, position = ?, decided_at = ? WHERE id = ?"
        ).use { statement ->
            statement.setString(1, updated.status.name)
            statement.setString(2, updated.position.name)
            statement.setString(3, updated.decidedAt)
            statement.setString(4, id)
            statement.executeUpdate()
        }
        updated
    }

    // 撤回申请或退出社团并保留历史记录
    // Withdraw an application or leave a club while retaining history
    fun leaveClub(membershipId: String, participantId: String): MyMembership =
        writeTransaction { connection ->
            val membership: MyMembership
            connection.prepareStatement(
                """
                SELECT m.*, c.club_name
                FROM memberships m
                JOIN clubs c ON c.id = m.club_id
                WHERE m.id = ?
                """.trimIndent()
            ).use { statement ->
                statement.setString(1, membershipId)
                statement.executeQuery().use { result ->
                    if (!result.next()) {
                        throw ApiException(io.ktor.http.HttpStatusCode.NotFound,
                            "NOT_FOUND", "Membership not found")
                    }
                    if (result.getString("participant_id") != participantId) {
                        throw ApiException(io.ktor.http.HttpStatusCode.Forbidden,
                            "FORBIDDEN", "You can only manage your own memberships")
                    }
                    membership = result.toMyMembership()
                    if (membership.status !in listOf(MembershipStatus.PENDING, MembershipStatus.APPROVED)) {
                        throw ApiException(io.ktor.http.HttpStatusCode.Conflict,
                            "INVALID_MEMBERSHIP_STATUS", "This membership cannot be withdrawn or left")
                    }
                }
            }
            connection.prepareStatement("UPDATE memberships SET status = 'LEFT' WHERE id = ?").use { statement ->
                statement.setString(1, membershipId)
                statement.executeUpdate()
            }
            membership.copy(status = MembershipStatus.LEFT)
        }

    // 发布社团招新资料并同步组织者的社团名称
    // Publish recruitment information and synchronize the organizer's club name
    fun updateClubRecruitment(
        organizerId: String,
        clubName: String,
        category: String,
        description: String,
        advisorName: String,
        capacity: Int,
        posterUrl: String?,
        isRecruiting: Boolean,
        expectedPosterUrl: String?
    ) = writeTransaction { connection ->
        val organizer = connection.requireStoredUser(organizerId)
        if (organizer.role != UserRole.ORGANIZER || !organizer.isActive) {
            throw ApiException(
                io.ktor.http.HttpStatusCode.Forbidden,
                "FORBIDDEN",
                "Only active organizers can publish recruitment information"
            )
        }

        if (capacity <= 0) {
            throw ApiException(
                io.ktor.http.HttpStatusCode.BadRequest,
                "VALIDATION_ERROR",
                "Capacity must be greater than zero"
            )
        }

        val clubId: String

        connection.prepareStatement(
            "SELECT id, poster_path FROM clubs WHERE organizer_id = ?"
        ).use { statement ->
            statement.setString(1, organizerId)

            statement.executeQuery().use { result ->
                if (!result.next()) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.NotFound,
                        "NOT_FOUND",
                        "Club profile not found"
                    )
                }

                clubId = result.getString("id")

                // Prevent a simultaneous upload from replacing a newer poster.
                if (result.getString("poster_path") != expectedPosterUrl) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "CLUB_UPDATED",
                        "Club poster has changed. Please refresh and retry"
                    )
                }
            }
        }

        // Prevent renaming to another club's name.
        connection.prepareStatement(
            "SELECT COUNT(*) FROM clubs WHERE club_name = ? AND id != ?"
        ).use { statement ->
            statement.setString(1, clubName)
            statement.setString(2, clubId)

            statement.executeQuery().use { result ->
                result.next()

                if (result.getInt(1) > 0) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "CLUB_NAME_EXISTS",
                        "Club name already exists"
                    )
                }
            }
        }

        // Existing approved members must fit within the new capacity.
        connection.prepareStatement(
            """
        SELECT COUNT(*)
        FROM memberships
        WHERE club_id = ?
          AND status = 'APPROVED'
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, clubId)

            statement.executeQuery().use { result ->
                result.next()

                if (capacity < result.getInt(1)) {
                    throw ApiException(
                        io.ktor.http.HttpStatusCode.Conflict,
                        "INVALID_CLUB_CAPACITY",
                        "Capacity cannot be smaller than the current member count"
                    )
                }
            }
        }

        val now = nowText()

        connection.prepareStatement(
            """
        UPDATE clubs
        SET club_name = ?,
            category = ?,
            description = ?,
            advisor_name = ?,
            capacity = ?,
            poster_path = ?,
            is_recruiting = ?,
            updated_at = ?
        WHERE id = ?
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, clubName)
            statement.setString(2, category)
            statement.setString(3, description)
            statement.setString(4, advisorName)
            statement.setInt(5, capacity)
            statement.setString(6, posterUrl)
            statement.setInt(7, if (isRecruiting) 1 else 0)
            statement.setString(8, now)
            statement.setString(9, clubId)

            statement.executeUpdate()
        }

        // Keep the organizer account's displayed club name synchronized.
        connection.prepareStatement(
            """
        UPDATE users
        SET club_name = ?,
            updated_at = ?
        WHERE id = ?
        """.trimIndent()
        ).use { statement ->
            statement.setString(1, clubName)
            statement.setString(2, now)
            statement.setString(3, organizerId)

            statement.executeUpdate()
        }

        Unit
    }
}
