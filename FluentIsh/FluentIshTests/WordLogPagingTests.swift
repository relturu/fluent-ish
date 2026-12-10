//
//  WordLogPagingTests.swift
//  FluentIshTests
//
//  The Word Log shows 10 words per page, most recently reviewed first
//  (ProgressTabRules.wordsPerPage / page / pageCount / sorted).
//

import Foundation
import Testing
@testable import FluentIsh

private func entry(_ number: Int, reviewed: Date?) -> WordLogEntry {
    let word = Word(language: "es", term: "palabra \(number)", lemma: "palabra\(number)", gender: nil,
                    partOfSpeech: "noun", definitionEn: "word \(number)", category: "Basics", level: "A1",
                    example: nil, exampleEn: nil, azure: nil)
    return WordLogEntry(id: "w_\(number)", word: word, status: .learning, lastReviewed: reviewed)
}

struct WordLogPagingTests {

    @Test func aPageHoldsTenWords() {
        #expect(ProgressTabRules.wordsPerPage == 10)
    }

    @Test(arguments: [(0, 1), (1, 1), (10, 1), (11, 2), (20, 2), (21, 3), (25, 3), (100, 10)])
    func pageCountRoundsUpAndAlwaysHasAtLeastOnePage(words: Int, pages: Int) {
        #expect(ProgressTabRules.pageCount(words) == pages)
    }

    @Test func eachPageHasTheNextTenWords() {
        let items = Array(0..<25)
        #expect(ProgressTabRules.page(items, page: 0) == Array(0..<10))
        #expect(ProgressTabRules.page(items, page: 1) == Array(10..<20))
        #expect(ProgressTabRules.page(items, page: 2) == Array(20..<25))
    }

    @Test func aPagePastTheEndOrBeforeTheStartIsClamped() {
        let items = Array(0..<25)
        #expect(ProgressTabRules.page(items, page: 9) == Array(20..<25))
        #expect(ProgressTabRules.page(items, page: -3) == Array(0..<10))
        #expect(ProgressTabRules.page([Int](), page: 0).isEmpty)
    }

    @Test func theFirstPageHoldsTheTenMostRecentlyReviewedWords() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // Word 0 is the oldest, word 24 the newest; shuffled on the way in.
        let entries = (0..<25).map { entry($0, reviewed: now.addingTimeInterval(Double($0) * 3600)) }
        let sorted = ProgressTabRules.sorted(entries.shuffled())

        let firstPage = ProgressTabRules.page(sorted, page: 0).map(\.id)
        #expect(firstPage == (15...24).reversed().map { "w_\($0)" })

        let lastPage = ProgressTabRules.page(sorted, page: 2).map(\.id)
        #expect(lastPage == (0...4).reversed().map { "w_\($0)" })
    }

    @Test func wordsNeverReviewedGoAfterEveryReviewedWord() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var entries = (0..<12).map { entry($0, reviewed: nil) }
        entries.append(entry(100, reviewed: now.addingTimeInterval(-86_400 * 300)))   // very old, but reviewed
        let sorted = ProgressTabRules.sorted(entries.shuffled())
        #expect(sorted.first?.id == "w_100")
        #expect(sorted.dropFirst().allSatisfy { $0.lastReviewed == nil })
    }
}
