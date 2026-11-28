//
//  GameRulesTests.swift
//  FluentIshTests
//

import Testing
@testable import FluentIsh

struct CrosswordGridTests {
    @Test func blackSquaresFromRows() {
        let grid = GameRules.blackSquares(["PLATO", "A#B#R"])
        #expect(grid[0] == [false, false, false, false, false])
        #expect(grid[1] == [false, true, false, true, false])
    }
}
