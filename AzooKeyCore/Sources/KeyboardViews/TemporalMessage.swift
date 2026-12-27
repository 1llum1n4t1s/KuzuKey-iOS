//
//  TemporalMessage.swift
//
//
//  Created by ensan on 2023/07/22.
//

import struct SwiftUI.LocalizedStringKey

public enum TemporalMessage: Sendable {
    case doneForgetCandidate
    case doneReportWrongConversion
    case failedReportWrongConversion
    case failedResetLearning

    var title: LocalizedStringKey {
        switch self {
        case .doneForgetCandidate:
            return "候補の学習をリセットしました"
        case .doneReportWrongConversion:
            return "誤変換を報告しました"
        case .failedReportWrongConversion:
            return "誤変換の報告に失敗しました"
        case .failedResetLearning:
            return "学習をリセットできませんでした。次にキーボードを開いて入力したときに、もう一度消去します"
        }
    }

    public enum DismissCondition: Sendable {
        case auto
        case ok
    }

    var dismissCondition: DismissCondition {
        switch self {
        case .doneForgetCandidate, .doneReportWrongConversion, .failedReportWrongConversion: return .auto
        case .failedResetLearning: return .ok
        }
    }
}
