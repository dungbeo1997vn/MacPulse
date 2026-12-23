import Darwin
import Testing
@testable import MacPulse

@Suite("SystemMemoryReader")
struct SystemMemoryReaderTests {
    @Test("RAM đã dùng = App (active+inactive+speculative−purgeable) + Wired + Compressor")
    func usedBytesFormula() {
        var stats = vm_statistics64_data_t()
        stats.active_count = 100
        stats.inactive_count = 50
        stats.speculative_count = 10
        stats.purgeable_count = 20
        stats.wire_count = 30
        stats.compressor_page_count = 40

        #expect(SystemMemoryReader.usedBytes(from: stats, pageSize: 16_384) == 210 * 16_384)
    }

    @Test("Purgeable lớn hơn App Memory thì bão hoà ở 0 phần App, không âm")
    func purgeableSaturatesAtZero() {
        var stats = vm_statistics64_data_t()
        stats.active_count = 10
        stats.purgeable_count = 999
        stats.wire_count = 5
        stats.compressor_page_count = 7

        #expect(SystemMemoryReader.usedBytes(from: stats, pageSize: 4096) == 12 * 4096)
    }

    @Test("Giải mã theo word dùng được với count kernel cũ (thiếu trường mới ở cuối)")
    func decodesWordsWithOldKernelCount() {
        // Chỉ 33 word như kernel macOS cũ trả về; các vị trí trường cố định.
        var words = [Int32](repeating: 0, count: 33)
        words[1] = 100   // active
        words[2] = 50    // inactive
        words[3] = 30    // wire
        words[22] = 20   // purgeable
        words[23] = 10   // speculative
        words[32] = 40   // compressor

        #expect(SystemMemoryReader.usedBytes(words: words, returnedCount: 33, pageSize: 16_384) == 210 * 16_384)
        #expect(SystemMemoryReader.usedBytes(words: words, returnedCount: 32, pageSize: 16_384) == nil)

        // Mọi count từ tối thiểu tới dư thừa (mọi phiên bản kernel) đều giải mã như nhau.
        var wide = [Int32](repeating: 0, count: 200)
        for (index, value) in [(1, 100), (2, 50), (3, 30), (22, 20), (23, 10), (32, 40)] {
            wide[index] = Int32(value)
        }
        for returned in [33, 76, 104, 200] {
            #expect(SystemMemoryReader.usedBytes(words: wide, returnedCount: returned, pageSize: 16_384) == 210 * 16_384)
        }
    }

    @Test("Page size 0 không tính tràn và trả nil")
    func invalidPageSizeIsNil() {
        let stats = vm_statistics64_data_t()
        #expect(SystemMemoryReader.usedBytes(from: stats, pageSize: 0) == nil)
    }
}
