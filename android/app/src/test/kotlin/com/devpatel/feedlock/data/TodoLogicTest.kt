package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Assert.fail
import org.junit.Test

class TodoLogicTest {

    @Test
    fun testTitleTrimAndValidation() {
        val trimmed = TodoLogic.validateTitle("  Valid Title  ")
        assertEquals("Valid Title", trimmed)
    }

    @Test
    fun testEmptyTitleThrows() {
        try {
            TodoLogic.validateTitle("   ")
            fail("Expected TodoException for empty title")
        } catch (e: TodoException) {
            assertEquals("INVALID_TITLE", e.code)
        }

        try {
            TodoLogic.validateTitle(null)
            fail("Expected TodoException for null title")
        } catch (e: TodoException) {
            assertEquals("INVALID_TITLE", e.code)
        }
    }

    @Test
    fun test101CharTitleThrows() {
        val title100 = "a".repeat(100)
        assertEquals(100, TodoLogic.validateTitle(title100).length)

        val title101 = "a".repeat(101)
        try {
            TodoLogic.validateTitle(title101)
            fail("Expected TodoException for 101 char title")
        } catch (e: TodoException) {
            assertEquals("INVALID_TITLE", e.code)
        }
    }

    @Test
    fun testInvalidPriorityThrows() {
        assertEquals(0, TodoLogic.validatePriority(0))
        assertEquals(1, TodoLogic.validatePriority(1))
        assertEquals(2, TodoLogic.validatePriority(2))

        val invalidPriorities = listOf(-1, 3, 99, null)
        for (p in invalidPriorities) {
            try {
                TodoLogic.validatePriority(p)
                fail("Expected TodoException for priority $p")
            } catch (e: TodoException) {
                assertEquals("INVALID_PRIORITY", e.code)
            }
        }
    }

    @Test
    fun testSortPendingWithNullDueTimes() {
        val now = 1000000L
        val t1 = Todo("1", "Low Null Due", 2, null, false, 100L)
        val t2 = Todo("2", "High Null Due", 0, null, false, 200L)
        val t3 = Todo("3", "High Early Due", 0, now + 1000L, false, 300L)
        val t4 = Todo("4", "High Later Due", 0, now + 5000L, false, 400L)
        val t5 = Todo("5", "Med Early Due", 1, now + 500L, false, 500L)
        val t6 = Todo("6", "Done task", 0, now + 100L, true, 600L)

        val sorted = TodoLogic.sortPending(listOf(t1, t2, t3, t4, t5, t6))

        assertEquals(5, sorted.size)
        assertEquals("3", sorted[0].id)
        assertEquals("4", sorted[1].id)
        assertEquals("2", sorted[2].id)
        assertEquals("5", sorted[3].id)
        assertEquals("1", sorted[4].id)
    }

    @Test
    fun testSortForListOrder() {
        val now = 1000000L
        val pending1 = Todo("p1", "Pending Low", 2, null, false, 100L)
        val pending2 = Todo("p2", "Pending High", 0, now + 1000L, false, 200L)
        val doneOld = Todo("d1", "Done Old", 0, null, true, 300L)
        val doneRecent = Todo("d2", "Done Recent", 1, null, true, 500L)

        val sorted = TodoLogic.sortForList(listOf(doneOld, pending1, doneRecent, pending2))

        assertEquals("p2", sorted[0].id)
        assertEquals("p1", sorted[1].id)
        assertEquals("d2", sorted[2].id)
        assertEquals("d1", sorted[3].id)
    }

    @Test
    fun testDescriptionTrim() {
        val trimmed = TodoLogic.validateDescription("  Trimmed description  ")
        assertEquals("Trimmed description", trimmed)
    }

    @Test
    fun testDescription500Ok() {
        val desc500 = "a".repeat(500)
        assertEquals(500, TodoLogic.validateDescription(desc500).length)
    }

    @Test
    fun testDescription501Fails() {
        val desc501 = "a".repeat(501)
        try {
            TodoLogic.validateDescription(desc501)
            fail("Expected TodoException for 501 char description")
        } catch (e: TodoException) {
            assertEquals("INVALID_DESC", e.code)
        }
    }

    @Test
    fun testDescriptionNullReturnsEmpty() {
        assertEquals("", TodoLogic.validateDescription(null))
        assertEquals("", TodoLogic.validateDescription("   "))
    }

    @Test
    fun testOldJsonWithoutDescriptionKeyLoadsAsEmpty() {
        val json = org.json.JSONObject().apply {
            put("id", "legacy-id")
            put("title", "Legacy Task")
            put("priority", 1)
            put("done", false)
            put("createdAt", 1000L)
        }
        val todo = Todo.fromJson(json)
        assertEquals("", todo.description)
    }

    @Test
    fun testUpdateWithAbsentDescriptionKeepsOldValue() {
        val fakePrefs = FakeSharedPreferences()
        val repo = TodoRepository(fakePrefs)
        val original = repo.add("Task 1", 1, null, "Initial Description")
        assertEquals("Initial Description", original.description)

        val updated = repo.update(
            id = original.id,
            title = "Task 1 Renamed",
            priority = 1,
            dueAtMillis = null,
            description = null,
            hasDescription = false
        )
        assertEquals("Task 1 Renamed", updated.title)
        assertEquals("Initial Description", updated.description)

        // When provided explicitly, description should update
        val updatedWithNewDesc = repo.update(
            id = original.id,
            title = "Task 1 Renamed Again",
            priority = 1,
            dueAtMillis = null,
            description = "Updated Description",
            hasDescription = true
        )
        assertEquals("Updated Description", updatedWithNewDesc.description)
    }

    @Test
    fun testClearDoneRemovesOnlyDone() {
        val fakePrefs = FakeSharedPreferences()
        val repo = TodoRepository(fakePrefs)
        val t1 = repo.add("Pending 1", 1, null)
        val t2 = repo.add("Pending 2", 1, null)
        val t3 = repo.add("To be done", 1, null)

        repo.setDone(t3.id, true)

        val removedIds = repo.clearDone()
        assertEquals(1, removedIds.size)
        assertEquals(t3.id, removedIds[0])

        val remaining = repo.getAll()
        assertEquals(2, remaining.size)
        assertEquals(setOf(t1.id, t2.id), remaining.map { it.id }.toSet())
    }
}

class FakeSharedPreferences : android.content.SharedPreferences {
    private val map = mutableMapOf<String, Any?>()

    override fun getAll(): MutableMap<String, *> = map
    override fun getString(key: String?, defValue: String?): String? = map[key] as? String ?: defValue
    override fun getStringSet(key: String?, defValues: MutableSet<String>?): MutableSet<String>? = defValues
    override fun getInt(key: String?, defValue: Int): Int = defValue
    override fun getLong(key: String?, defValue: Long): Long = defValue
    override fun getFloat(key: String?, defValue: Float): Float = defValue
    override fun getBoolean(key: String?, defValue: Boolean): Boolean = defValue
    override fun contains(key: String?): Boolean = map.containsKey(key)
    override fun edit(): android.content.SharedPreferences.Editor = FakeEditor(map)
    override fun registerOnSharedPreferenceChangeListener(listener: android.content.SharedPreferences.OnSharedPreferenceChangeListener?) {}
    override fun unregisterOnSharedPreferenceChangeListener(listener: android.content.SharedPreferences.OnSharedPreferenceChangeListener?) {}

    class FakeEditor(private val backingMap: MutableMap<String, Any?>) : android.content.SharedPreferences.Editor {
        private val temp = mutableMapOf<String, Any?>()
        override fun putString(key: String?, value: String?): android.content.SharedPreferences.Editor {
            if (key != null) temp[key] = value
            return this
        }
        override fun putStringSet(key: String?, values: MutableSet<String>?): android.content.SharedPreferences.Editor = this
        override fun putInt(key: String?, value: Int): android.content.SharedPreferences.Editor = this
        override fun putLong(key: String?, value: Long): android.content.SharedPreferences.Editor = this
        override fun putFloat(key: String?, value: Float): android.content.SharedPreferences.Editor = this
        override fun putBoolean(key: String?, value: Boolean): android.content.SharedPreferences.Editor = this
        override fun remove(key: String?): android.content.SharedPreferences.Editor {
            if (key != null) backingMap.remove(key)
            return this
        }
        override fun clear(): android.content.SharedPreferences.Editor {
            backingMap.clear()
            return this
        }
        override fun commit(): Boolean {
            backingMap.putAll(temp)
            return true
        }
        override fun apply() {
            backingMap.putAll(temp)
        }
    }
}
