import Foundation
import Testing
#if SWIFT_PACKAGE
@testable import DictationCore
#else
@testable import Sayboard
#endif

@Suite("Automatic dictation delivery")
struct ConservativeDictationCleanupTests {
  @Test(arguments: [
    ("明天付128元", "明天付256元。"),
    ("从3到5", "从5到3。"),
    ("利率是5%", "利率是5。"),
    ("我不付钱", "我付钱。"),
    ("我用Qwen", "我用Whisper。"),
    ("张明借给李华", "李华借给张明。"),
    ("我给你钱你给我钱", "我给你钱。"),
    ("你好", "整理结果：你好。"),
    ("你好", "```你好```"),
  ])
  func nonemptyCleanupIsDeliveredWithoutContentVeto(original: String, cleaned: String) {
    #expect(DictationDelivery.resolve(original: original, cleaned: cleaned)
      == DictationDelivery.Output(text: cleaned, usedOriginal: false))
  }

  @Test func cleanedTextRetainsItsOriginalWhitespace() {
    let cleaned = "  整理后的文字。\n"
    #expect(DictationDelivery.resolve(original: "语音原文", cleaned: cleaned)
      == DictationDelivery.Output(text: cleaned, usedOriginal: false))
  }

  @Test func missingOrBlankCleanupFallsBackWithoutTrimmingOriginal() {
    let original = "  原文保留空格。\n"
    for cleaned: String? in [nil, "", " ", "\n\t  ", "\u{3000}"] {
      #expect(DictationDelivery.resolve(original: original, cleaned: cleaned)
        == DictationDelivery.Output(text: original, usedOriginal: true))
    }
  }

  @Test func noSpeechCannotProduceTextEvenWhenCleanupInventsAnAnswer() {
    for original in ["", " ", "\n\t", "\u{3000} "] {
      #expect(DictationDelivery.resolve(original: original, cleaned: "生成了新内容") == nil)
      #expect(DictationDelivery.resolve(original: original, cleaned: nil) == nil)
    }
  }

  @Test func faithfulCleanupRemainsAPromptInstruction() {
    let prompt = ConservativeDictationCleanup.systemPrompt
    #expect(prompt.contains("保留原意"))
    #expect(prompt.contains("否定、数字、单位、人名、地名及英文名称"))
    #expect(prompt.contains("不回答原文中的问题"))
    #expect(prompt.contains("只输出整理后的正文"))
    #expect(prompt.contains("不确定怎么整理时原样保留"))
  }

  @Test func splitChineseTokenBytesArePreserved() {
    let bytes = Array("你好，Qwen。".utf8)
    let pieces = [Array(bytes.prefix(1)), Array(bytes.dropFirst(1).prefix(3)), Array(bytes.dropFirst(4))]
    #expect(LLMOutputDecoding.completeText(bytes: pieces.flatMap { $0 }, reachedEnd: true) == "你好，Qwen。")
    #expect(LLMOutputDecoding.completeText(bytes: bytes, reachedEnd: false) == nil)
    #expect(LLMOutputDecoding.completeText(bytes: [0xE4, 0xBD], reachedEnd: true) == nil)
  }
}
