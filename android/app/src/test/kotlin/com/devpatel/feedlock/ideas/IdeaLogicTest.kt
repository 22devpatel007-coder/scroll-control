package com.devpatel.feedlock.ideas

import com.devpatel.feedlock.data.Project
import com.devpatel.feedlock.data.ProjectStep
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import java.util.Calendar

class IdeaLogicTest {

    @Test
    fun testValidateTimesSortsValidInput() {
        assertEquals(listOf(600, 840, 1200), IdeaLogic.validateTimes(listOf(1200, 600, 840)))
        assertEquals(listOf(0), IdeaLogic.validateTimes(listOf(0)))
        assertEquals(
            listOf(0, 300, 600, 900, 1439),
            IdeaLogic.validateTimes(listOf(1439, 900, 0, 600, 300))
        )
    }

    @Test
    fun testValidateTimesRejectsInvalidCounts() {
        val invalidLists = listOf(
            emptyList(),
            listOf(60, 120, 180, 240, 300, 360)
        )
        for (times in invalidLists) {
            try {
                IdeaLogic.validateTimes(times)
                fail("Expected IdeaException for size ${times.size}")
            } catch (e: IdeaException) {
                assertEquals("INVALID_ARG", e.code)
                assertEquals("Choose between 1 and 5 times.", e.message)
            }
        }
    }

    @Test
    fun testValidateTimesRejectsDuplicates() {
        try {
            IdeaLogic.validateTimes(listOf(600, 840, 600))
            fail("Expected IdeaException for duplicate time")
        } catch (e: IdeaException) {
            assertEquals("INVALID_ARG", e.code)
            assertEquals("Time already added.", e.message)
        }
    }

    @Test
    fun testValidateTimesRejectsOutOfRange() {
        val invalidLists = listOf(
            listOf(-1),
            listOf(600, 1440),
            listOf(2000)
        )
        for (times in invalidLists) {
            try {
                IdeaLogic.validateTimes(times)
                fail("Expected IdeaException for out-of-range times $times")
            } catch (e: IdeaException) {
                assertEquals("INVALID_ARG", e.code)
                assertEquals("Invalid reminder time.", e.message)
            }
        }
    }

    @Test
    fun testNextTriggerMillisSameDayAndRollover() {
        val now = localMillis(year = 2026, month = Calendar.JUNE, day = 15, hour = 10, minute = 30)

        val laterToday = IdeaLogic.nextTriggerMillis(now, 14 * 60)
        assertEquals(
            localMillis(year = 2026, month = Calendar.JUNE, day = 15, hour = 14, minute = 0),
            laterToday
        )

        val exactMatch = IdeaLogic.nextTriggerMillis(now, 10 * 60 + 30)
        assertEquals(
            localMillis(year = 2026, month = Calendar.JUNE, day = 16, hour = 10, minute = 30),
            exactMatch
        )

        val earlierToday = IdeaLogic.nextTriggerMillis(now, 9 * 60 + 15)
        assertEquals(
            localMillis(year = 2026, month = Calendar.JUNE, day = 16, hour = 9, minute = 15),
            earlierToday
        )
    }

    @Test
    fun testNextTriggerMillisRejectsInvalidMinutes() {
        val now = localMillis(year = 2026, month = Calendar.JUNE, day = 15, hour = 10, minute = 0)
        for (minutes in listOf(-1, 1440, 2000)) {
            try {
                IdeaLogic.nextTriggerMillis(now, minutes)
                fail("Expected IdeaException for invalid minutes $minutes")
            } catch (e: IdeaException) {
                assertEquals("INVALID_ARG", e.code)
                assertEquals("Invalid reminder time.", e.message)
            }
        }
    }

    @Test
    fun testNeedsDetails() {
        val idea = Project(id = "p1", title = "Idea", status = Project.STATUS_IDEA)
        val building = Project(id = "p2", title = "Building", status = Project.STATUS_BUILDING)
        val done = Project(id = "p3", title = "Done", status = Project.STATUS_DONE)
        val withNotes = Project(
            id = "p4",
            title = "With notes",
            understanding = "Some details",
            status = Project.STATUS_IDEA
        )
        val whitespaceNotes = Project(
            id = "p5",
            title = "Blank notes",
            understanding = "   ",
            status = Project.STATUS_IDEA
        )
        val withStep = Project(
            id = "p6",
            title = "With step",
            status = Project.STATUS_IDEA,
            steps = listOf(ProjectStep(id = "s1", text = "First step", done = false))
        )

        assertTrue(IdeaLogic.needsDetails(idea))
        assertTrue(IdeaLogic.needsDetails(building))
        assertFalse(IdeaLogic.needsDetails(done))
        assertFalse(IdeaLogic.needsDetails(withNotes))
        assertTrue(IdeaLogic.needsDetails(whitespaceNotes))
        assertFalse(IdeaLogic.needsDetails(withStep))
    }

    @Test
    fun testPickIdeaOrderingRotationAndFiltering() {
        assertNull(IdeaLogic.pickIdea(emptyList(), null))

        val done = Project(id = "done", title = "Done", status = Project.STATUS_DONE, createdAt = 10L)
        val detailed = Project(
            id = "detailed",
            title = "Detailed",
            understanding = "Notes",
            status = Project.STATUS_IDEA,
            createdAt = 20L
        )
        val withSteps = Project(
            id = "steps",
            title = "Steps",
            status = Project.STATUS_IDEA,
            createdAt = 30L,
            steps = listOf(ProjectStep(id = "s1", text = "Step", done = false))
        )
        assertNull(IdeaLogic.pickIdea(listOf(done, detailed, withSteps), null))

        val oldestB = Project(id = "b", title = "B", status = Project.STATUS_IDEA, createdAt = 100L)
        val oldestA = Project(id = "a", title = "A", status = Project.STATUS_IDEA, createdAt = 100L)
        val newest = Project(id = "c", title = "C", status = Project.STATUS_BUILDING, createdAt = 200L)
        val all = listOf(newest, done, oldestB, detailed, oldestA, withSteps)

        assertEquals("a", IdeaLogic.pickIdea(all, null)?.id)
        assertEquals("b", IdeaLogic.pickIdea(all, "a")?.id)
        assertEquals("c", IdeaLogic.pickIdea(all, "b")?.id)
        assertEquals("a", IdeaLogic.pickIdea(all, "c")?.id)
        assertEquals("a", IdeaLogic.pickIdea(all, "unknown")?.id)
        assertEquals("a", IdeaLogic.pickIdea(all, "done")?.id)
    }

    @Test
    fun testTitleAndDetails() {
        assertNull(IdeaLogic.titleAndDetails(""))
        assertNull(IdeaLogic.titleAndDetails("   \n\t  "))

        val short = IdeaLogic.titleAndDetails("  Quick idea  ")
        assertEquals(IdeaTitleAndDetails(title = "Quick idea", understanding = ""), short)

        val exact100 = "x".repeat(100)
        assertEquals(
            IdeaTitleAndDetails(title = exact100, understanding = ""),
            IdeaLogic.titleAndDetails("  $exact100  ")
        )

        val over100 = "a".repeat(150)
        val over100Result = IdeaLogic.titleAndDetails("  $over100  ")
        assertEquals(over100.take(100), over100Result?.title)
        assertEquals(over100, over100Result?.understanding)

        val over2000 = "b".repeat(2500)
        val over2000Result = IdeaLogic.titleAndDetails(over2000)
        assertEquals(100, over2000Result?.title?.length)
        assertEquals(over2000.take(100), over2000Result?.title)
        assertEquals(2000, over2000Result?.understanding?.length)
        assertEquals(over2000.take(2000), over2000Result?.understanding)
    }

    private fun localMillis(year: Int, month: Int, day: Int, hour: Int, minute: Int): Long {
        val cal = Calendar.getInstance()
        cal.set(year, month, day, hour, minute, 0)
        cal.set(Calendar.MILLISECOND, 0)
        return cal.timeInMillis
    }
}
