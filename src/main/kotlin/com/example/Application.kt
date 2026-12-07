package com.example

import io.ktor.server.application.Application
import io.ktor.server.application.install

fun Application.rootModule() {
    install(io.ktor.server.plugins.calllogging.CallLogging)
    Database.init()
    Database.seedDefaultAdmin()

    configureCors()
    configureStatusPages()
    configureSerialization()
    configureRouting()
}
