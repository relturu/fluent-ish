import Testing
@testable import FluentIsh

/// The `Celebrations` state a screen keeps (Components/Celebrations.swift).
/// The streak and praise rules themselves are in CelebrationRulesTests.
@MainActor
struct CelebrationsTests {
    @Test func everyRightAnswerShowsANewPopup() throws {
        let celebrations = Celebrations()
        celebrations.correct()
        let first = try #require(celebrations.popup)
        celebrations.correct()
        let second = try #require(celebrations.popup)
        // A new id, so the pop-up animates and its chime plays again.
        #expect(second.id != first.id)
    }

    @Test func theThirdRightAnswerInARowIsAStreak() throws {
        let celebrations = Celebrations()
        celebrations.correct()
        celebrations.correct()
        celebrations.correct()
        let shown = try #require(celebrations.popup)
        guard case .streak = shown.celebration else {
            Issue.record("expected a streak, got \(shown.celebration)")
            return
        }
    }

    @Test func aWrongAnswerCountsAMissAndStartsTheStreakAgain() throws {
        let celebrations = Celebrations()
        celebrations.correct()
        celebrations.correct()
        celebrations.wrong()
        #expect(celebrations.misses == 1)
        celebrations.correct()
        celebrations.correct()
        let shown = try #require(celebrations.popup)
        // Only 2 in a row since the miss, so not a streak yet.
        guard case .correct = shown.celebration else {
            Issue.record("expected a correct, got \(shown.celebration)")
            return
        }
    }

    @Test func anOldPopupFinishingDoesNotRemoveANewerOne() throws {
        let celebrations = Celebrations()
        celebrations.correct()
        let old = try #require(celebrations.popup)
        celebrations.correct()
        let new = try #require(celebrations.popup)
        celebrations.popupDone(old.id)
        #expect(celebrations.popup == new)
        celebrations.popupDone(new.id)
        #expect(celebrations.popup == nil)
    }

    @Test func clearPopupRemovesItStraightAway() {
        let celebrations = Celebrations()
        celebrations.correct()
        celebrations.clearPopup()
        // e.g. the next exercise question opened: no praise left over.
        #expect(celebrations.popup == nil)
    }

    @Test func finishShowsTheFinaleUntilItIsDone() throws {
        let celebrations = Celebrations()
        celebrations.finish(perfect: true, detail: "Good job!")
        let finale = try #require(celebrations.finale)
        #expect(finale.celebration == .finish(perfect: true))
        #expect(finale.detail == "Good job!")
        celebrations.finaleDone()
        #expect(celebrations.finale == nil)
    }
}
