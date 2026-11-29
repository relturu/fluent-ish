//
//  GameRules.swift
//  FluentIsh
//
//  Pure game rules shared by the Today previews and the game screens.
//  Unit tested in FluentIshTests/GameRulesTests.
//

import Foundation

nonisolated enum GameRules {

    // MARK: Crossword

    /// True for black squares, from the one-string-per-row grid ("A#B#R").
    static func blackSquares(_ solution: [String]) -> [[Bool]] {
        solution.map { $0.map { $0 == "#" } }
    }
}
