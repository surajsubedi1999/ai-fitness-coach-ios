package com.surajsubedi.repsprout

import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.testing.FakeHealthConnectClient
import androidx.health.connect.client.testing.FakePermissionController
import java.time.Instant
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class HealthReaderTest {
    @Test fun readRevokeAndDelete() = runBlocking {
        val client = FakeHealthConnectClient()
        val permissions = client.permissionController as FakePermissionController
        val now = Instant.now()
        val record = ExerciseSessionRecord(startTime = now.minusSeconds(1800), startZoneOffset = null,
            endTime = now.minusSeconds(60), endZoneOffset = null, metadata = Metadata.manualEntry(),
            exerciseType = ExerciseSessionRecord.EXERCISE_TYPE_RUNNING)
        val ids = client.insertRecords(listOf(record)).recordIdsList
        permissions.revokeAllPermissions()
        assertTrue(readHealth(client, now).workouts.isEmpty())
        val permission = HealthPermission.getReadPermission(ExerciseSessionRecord::class)
        permissions.grantPermission(permission)
        val row = readHealth(client, now).workouts.single()
        assertEquals("Run", row.label); assertEquals(1740L, row.seconds)
        permissions.revokePermission(permission)
        assertTrue(readHealth(client, now).workouts.isEmpty())
        permissions.grantPermission(permission)
        client.deleteRecords(ExerciseSessionRecord::class, ids, emptyList())
        assertTrue(readHealth(client, now).workouts.isEmpty())
    }
}
