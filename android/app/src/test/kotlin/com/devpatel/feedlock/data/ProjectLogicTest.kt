package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class ProjectLogicTest {

    @Test
    fun testMaxLimitsConstants() {
        assertEquals(50, ProjectLogic.MAX_PROJECTS)
        assertEquals(100, ProjectLogic.MAX_TITLE_LENGTH)
        assertEquals(2000, ProjectLogic.MAX_UNDERSTANDING_LENGTH)
        assertEquals(20, ProjectLogic.MAX_STEPS)
        assertEquals(100, ProjectLogic.MAX_STEP_LENGTH)
    }

    @Test
    fun testTitleTrimAndLengthValidation() {
        assertEquals("Build app", ProjectLogic.validateTitle("  Build app  "))
        assertEquals(100, ProjectLogic.validateTitle("a".repeat(100)).length)

        val invalidTitles = listOf(null, "", "   ", "a".repeat(101))
        for (raw in invalidTitles) {
            try {
                ProjectLogic.validateTitle(raw)
                fail("Expected ProjectException for invalid title")
            } catch (e: ProjectException) {
                assertEquals("INVALID_ARG", e.code)
            }
        }
    }

    @Test
    fun testUnderstandingTrimAndLengthValidation() {
        assertEquals("", ProjectLogic.validateUnderstanding(null))
        assertEquals("", ProjectLogic.validateUnderstanding("   "))
        assertEquals("Some notes", ProjectLogic.validateUnderstanding("  Some notes  "))
        assertEquals(2000, ProjectLogic.validateUnderstanding("u".repeat(2000)).length)

        try {
            ProjectLogic.validateUnderstanding("u".repeat(2001))
            fail("Expected ProjectException for 2001 char understanding")
        } catch (e: ProjectException) {
            assertEquals("INVALID_ARG", e.code)
        }
    }

    @Test
    fun testStatusValidation() {
        assertEquals(Project.STATUS_IDEA, ProjectLogic.validateStatus(0))
        assertEquals(Project.STATUS_BUILDING, ProjectLogic.validateStatus(1))
        assertEquals(Project.STATUS_DONE, ProjectLogic.validateStatus(2))

        val invalidStatuses = listOf(null, -1, 3, 99)
        for (status in invalidStatuses) {
            try {
                ProjectLogic.validateStatus(status)
                fail("Expected ProjectException for invalid status $status")
            } catch (e: ProjectException) {
                assertEquals("INVALID_ARG", e.code)
            }
        }
    }

    @Test
    fun testStepTextValidationAndTrim() {
        assertEquals("Write tests", ProjectLogic.validateStepText("  Write tests  "))
        assertEquals(100, ProjectLogic.validateStepText("s".repeat(100)).length)

        val invalidTexts = listOf(null, "", "   ", "s".repeat(101))
        for (raw in invalidTexts) {
            try {
                ProjectLogic.validateStepText(raw)
                fail("Expected ProjectException for invalid step text")
            } catch (e: ProjectException) {
                assertEquals("INVALID_ARG", e.code)
            }
        }
    }

    @Test
    fun testValidateStepsPreservesOrderAndEnforcesLimit() {
        val twentySteps = (1..20).map { i ->
            ProjectStepInput(id = "id-$i", text = "  Step $i  ", done = i % 2 == 0)
        }
        val validated = ProjectLogic.validateSteps(twentySteps)
        assertEquals(20, validated.size)
        assertEquals("Step 1", validated[0].text)
        assertEquals("id-1", validated[0].id)
        assertFalse(validated[0].done)
        assertEquals("Step 20", validated[19].text)
        assertEquals("id-20", validated[19].id)
        assertTrue(validated[19].done)

        val twentyOneSteps = twentySteps + ProjectStepInput(id = null, text = "Step 21", done = false)
        try {
            ProjectLogic.validateSteps(twentyOneSteps)
            fail("Expected LIMIT for 21 steps")
        } catch (e: ProjectException) {
            assertEquals("LIMIT", e.code)
        }
    }

    @Test
    fun testSortProjectsActiveFirstThenNewest() {
        val oldest = Project(id = "p1", title = "Oldest", createdAt = 100L)
        val middle = Project(id = "p2", title = "Middle", createdAt = 200L)
        val newest = Project(id = "p3", title = "Newest", createdAt = 300L)

        val sortedWithActive = ProjectLogic.sortProjects(listOf(middle, oldest, newest), activeId = "p1")
        assertEquals(listOf("p1", "p3", "p2"), sortedWithActive.map { it.id })

        val sortedNoActive = ProjectLogic.sortProjects(listOf(oldest, newest, middle), activeId = null)
        assertEquals(listOf("p3", "p2", "p1"), sortedNoActive.map { it.id })

        val sortedMissingActive = ProjectLogic.sortProjects(listOf(oldest, newest, middle), activeId = "missing")
        assertEquals(listOf("p3", "p2", "p1"), sortedMissingActive.map { it.id })
    }

    @Test
    fun testNextStep() {
        val empty = Project(id = "p1", title = "Empty")
        assertNull(ProjectLogic.nextStep(empty))

        val allDone = Project(
            id = "p2",
            title = "All done",
            steps = listOf(
                ProjectStep(id = "s1", text = "One", done = true),
                ProjectStep(id = "s2", text = "Two", done = true)
            )
        )
        assertNull(ProjectLogic.nextStep(allDone))

        val inProgress = Project(
            id = "p3",
            title = "In progress",
            steps = listOf(
                ProjectStep(id = "s1", text = "One", done = true),
                ProjectStep(id = "s2", text = "Two", done = false),
                ProjectStep(id = "s3", text = "Three", done = false)
            )
        )
        assertEquals("s2", ProjectLogic.nextStep(inProgress)?.id)
    }

    @Test
    fun testApplyActiveRules() {
        val idea = Project(id = "p1", title = "Idea", status = Project.STATUS_IDEA)
        val building = Project(id = "p2", title = "Building", status = Project.STATUS_BUILDING)
        val done = Project(id = "p3", title = "Done", status = Project.STATUS_DONE)
        val data = ProjectData(activeId = null, projects = listOf(idea, building, done))

        val activatedIdea = ProjectLogic.applyActiveRules(data, "p1")
        assertEquals("p1", activatedIdea.activeId)
        assertEquals(Project.STATUS_BUILDING, activatedIdea.projects.first { it.id == "p1" }.status)
        assertEquals(Project.STATUS_DONE, activatedIdea.projects.first { it.id == "p3" }.status)

        val cleared = ProjectLogic.applyActiveRules(activatedIdea, null)
        assertNull(cleared.activeId)
        assertEquals(Project.STATUS_BUILDING, cleared.projects.first { it.id == "p1" }.status)

        val activatedBuilding = ProjectLogic.applyActiveRules(data, "p2")
        assertEquals("p2", activatedBuilding.activeId)
        assertEquals(Project.STATUS_BUILDING, activatedBuilding.projects.first { it.id == "p2" }.status)

        try {
            ProjectLogic.applyActiveRules(data, "p3")
            fail("Expected INVALID_ARG when setting a Done project active")
        } catch (e: ProjectException) {
            assertEquals("INVALID_ARG", e.code)
        }

        try {
            ProjectLogic.applyActiveRules(data, "nonexistent")
            fail("Expected NOT_FOUND when setting an unknown project active")
        } catch (e: ProjectException) {
            assertEquals("NOT_FOUND", e.code)
        }
    }

    @Test
    fun testApplyTaskState() {
        val project = Project(
            id = "p1",
            title = "Project",
            steps = listOf(
                ProjectStep(id = "s-completed", text = "Completed task", done = false, taskId = "t-done"),
                ProjectStep(id = "s-deleted", text = "Deleted task", done = false, taskId = "t-gone"),
                ProjectStep(id = "s-deleted-done", text = "Deleted done", done = true, taskId = "t-gone-2"),
                ProjectStep(id = "s-pending", text = "Pending task", done = false, taskId = "t-pending"),
                ProjectStep(id = "s-unlinked", text = "Unlinked", done = false, taskId = null)
            )
        )
        val data = ProjectData(activeId = "p1", projects = listOf(project))

        val synced = ProjectLogic.applyTaskState(
            data = data,
            doneIds = setOf("t-done"),
            existingIds = setOf("t-done", "t-pending")
        )
        val steps = synced.projects[0].steps.associateBy { it.id }

        assertTrue(steps.getValue("s-completed").done)
        assertEquals("t-done", steps.getValue("s-completed").taskId)

        assertFalse(steps.getValue("s-deleted").done)
        assertNull(steps.getValue("s-deleted").taskId)

        assertTrue(steps.getValue("s-deleted-done").done)
        assertNull(steps.getValue("s-deleted-done").taskId)

        assertFalse(steps.getValue("s-pending").done)
        assertEquals("t-pending", steps.getValue("s-pending").taskId)

        assertFalse(steps.getValue("s-unlinked").done)
        assertNull(steps.getValue("s-unlinked").taskId)

        val unchanged = ProjectLogic.applyTaskState(
            data = synced,
            doneIds = setOf("t-done"),
            existingIds = setOf("t-done", "t-pending")
        )
        assertSame(synced, unchanged)
    }

    @Test
    @Suppress("UNCHECKED_CAST")
    fun testToMapExcludesTaskIdAndComputesTaskPending() {
        val project = Project(
            id = "p1",
            title = "Ship feature",
            understanding = "Details",
            status = Project.STATUS_BUILDING,
            createdAt = 1234L,
            steps = listOf(
                ProjectStep(id = "s1", text = "Pending linked", done = false, taskId = "t-pending"),
                ProjectStep(id = "s2", text = "Completed linked", done = true, taskId = "t-done"),
                ProjectStep(id = "s3", text = "Unlinked", done = false, taskId = null)
            )
        )
        val data = ProjectData(activeId = "p1", projects = listOf(project))
        val map = data.toMap(pendingTaskIds = setOf("t-pending"))

        assertEquals("p1", map["activeId"])
        val projects = map["projects"] as List<Map<String, Any?>>
        assertEquals(1, projects.size)
        val projectMap = projects[0]
        assertEquals("p1", projectMap["id"])
        assertEquals("Ship feature", projectMap["title"])
        assertEquals("Details", projectMap["understanding"])
        assertEquals(Project.STATUS_BUILDING, projectMap["status"])
        assertEquals(1234L, projectMap["createdAt"])

        val stepMaps = projectMap["steps"] as List<Map<String, Any?>>
        assertEquals(3, stepMaps.size)
        for (stepMap in stepMaps) {
            assertEquals(setOf("id", "text", "done", "taskPending"), stepMap.keys)
            assertFalse(stepMap.containsKey("taskId"))
        }

        assertEquals(true, stepMaps[0]["taskPending"])
        assertEquals(false, stepMaps[1]["taskPending"])
        assertEquals(false, stepMaps[2]["taskPending"])
    }

    @Test
    fun testAutoActiveIdOnCreate() {
        val activeBuilding = Project(id = "p-active-b", title = "Active Building", status = Project.STATUS_BUILDING)
        val activeIdea = Project(id = "p-active-i", title = "Active Idea", status = Project.STATUS_IDEA)
        val doneProject = Project(id = "p-done", title = "Done", status = Project.STATUS_DONE)

        val newBuilding = Project(id = "p-new-b", title = "New Building", status = Project.STATUS_BUILDING)
        val newIdea = Project(id = "p-new-i", title = "New Idea", status = Project.STATUS_IDEA)
        val newDone = Project(id = "p-new-d", title = "New Done", status = Project.STATUS_DONE)

        // Keeps existing non-Done active project (Building or Idea) regardless of created status.
        val withActiveBuilding = ProjectData(activeId = activeBuilding.id, projects = listOf(activeBuilding))
        assertEquals(activeBuilding.id, ProjectLogic.autoActiveIdOnCreate(withActiveBuilding, newBuilding))
        assertEquals(activeBuilding.id, ProjectLogic.autoActiveIdOnCreate(withActiveBuilding, newIdea))
        assertEquals(activeBuilding.id, ProjectLogic.autoActiveIdOnCreate(withActiveBuilding, newDone))

        val withActiveIdea = ProjectData(activeId = activeIdea.id, projects = listOf(activeIdea))
        assertEquals(activeIdea.id, ProjectLogic.autoActiveIdOnCreate(withActiveIdea, newBuilding))
        assertEquals(activeIdea.id, ProjectLogic.autoActiveIdOnCreate(withActiveIdea, newIdea))
        assertEquals(activeIdea.id, ProjectLogic.autoActiveIdOnCreate(withActiveIdea, newDone))

        // Activates new Building project when activeId is null, points to Done, or is missing.
        val withNullActive = ProjectData(activeId = null, projects = listOf(doneProject))
        val withDoneActive = ProjectData(activeId = doneProject.id, projects = listOf(doneProject))
        val withMissingActive = ProjectData(activeId = "missing", projects = listOf(doneProject))

        assertEquals(newBuilding.id, ProjectLogic.autoActiveIdOnCreate(withNullActive, newBuilding))
        assertEquals(newBuilding.id, ProjectLogic.autoActiveIdOnCreate(withDoneActive, newBuilding))
        assertEquals(newBuilding.id, ProjectLogic.autoActiveIdOnCreate(withMissingActive, newBuilding))

        // Returns null for new Idea or Done when activeId is null, points to Done, or is missing.
        assertNull(ProjectLogic.autoActiveIdOnCreate(withNullActive, newIdea))
        assertNull(ProjectLogic.autoActiveIdOnCreate(withDoneActive, newIdea))
        assertNull(ProjectLogic.autoActiveIdOnCreate(withMissingActive, newIdea))

        assertNull(ProjectLogic.autoActiveIdOnCreate(withNullActive, newDone))
        assertNull(ProjectLogic.autoActiveIdOnCreate(withDoneActive, newDone))
        assertNull(ProjectLogic.autoActiveIdOnCreate(withMissingActive, newDone))
    }
}
