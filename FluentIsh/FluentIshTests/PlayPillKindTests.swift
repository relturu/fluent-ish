//
//  PlayPillKindTests.swift
//  FluentIshTests
//
//  Which button a game card on Today shows, from the game's saved result:
//  Play, Continue, or (once finished) Solved.
//

import Testing
@testable import FluentIsh

@MainActor
struct PlayPillKindTests {

    private func result(_ status: GameStatus, score: Double? = nil) -> GameResult {
        GameResult(status: status, score: score, mistakes: nil, solvedGroups: nil, guesses: nil,
                   filledCells: nil, hintsUsed: nil)
    }

    @Test func aGameNotYetOpenedShowsPlay() {
        #expect(PlayPill.Kind(nil) == .play)
        #expect(PlayPill.Kind(result(.notStarted)) == .play)
    }

    @Test func aGameInProgressShowsContinue() {
        #expect(PlayPill.Kind(result(.inProgress, score: 0.4)) == .resume)
    }

    @Test func aFinishedGameThatScoredIsSolved() {
        #expect(PlayPill.Kind(result(.completed, score: 0.75)) == .solved)
        #expect(PlayPill.Kind(result(.completed, score: 1)) == .solved)
    }

    @Test func aFinishedGameWithoutAScoreIsDoneNotSolved() {
        #expect(PlayPill.Kind(result(.completed, score: 0)) == .done)
        #expect(PlayPill.Kind(result(.completed, score: nil)) == .done)
    }
}
