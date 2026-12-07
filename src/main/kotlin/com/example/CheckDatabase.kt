package com.example

import java.sql.DriverManager

fun main() {
    System.setOut(java.io.PrintStream(System.out, true, "UTF-8"))
    val connection = DriverManager.getConnection("jdbc:sqlite:club.db")

    val statement = connection.createStatement()
    val result = statement.executeQuery(
        "SELECT id, title, status, organizer_id, club_name FROM activities"
    )

    println("===== Activities 数据库记录 =====")

    while (result.next()) {
        println("活动名称: ${result.getString("title")}")
        println("活动状态: ${result.getString("status")}")
        println("组织者ID: ${result.getString("organizer_id")}")
        println("社团名称: ${result.getString("club_name")}")
        println("----------------------------")
    }

    result.close()
    statement.close()
    connection.close()
}
