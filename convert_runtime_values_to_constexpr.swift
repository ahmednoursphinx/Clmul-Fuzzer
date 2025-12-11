#!/usr/bin/env swift

import Foundation

// Constants
let LLONG_MAX: UInt64 = 0x7FFFFFFFFFFFFFFF

// Helper function to format a value with proper casting for C++11
func formatValue(_ valueStr: String) -> String {
    let cleaned = valueStr.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "ULL", with: "")
    
    guard let value = UInt64(cleaned) else {
        return valueStr + "ULL"
    }
    
    // If value > LLONG_MAX, add (long long) cast
    if value > LLONG_MAX {
        return "(long long)\(value)ULL"
    }
    
    return "\(value)ULL"
}

// Helper function to format a hex result value
func formatHexResult(_ hexStr: String) -> String {
    let cleaned = hexStr.trimmingCharacters(in: .whitespaces)
    if cleaned.hasPrefix("0x") {
        return cleaned + "ULL"
    }
    return "0x" + cleaned + "ULL"
}

// Helper function to get test description
func getDescription(_ testNum: Int) -> String {
    switch testNum {
    case 0: return "Edge case: all zeros"
    case 1: return "Edge case: all ones * all ones"
    case 2: return "Edge case: high bit * high bit"
    case 3: return "Edge case: 2^0 * 2^0"
    case 4: return "Edge case: 2^16 * 2^16"
    case 5: return "Edge case: 2^32 * 2^32"
    case 6: return "Edge case: 2^48 * 2^48"
    case 7: return "Fuzz test: random values with imm8=0x00"
    case 8: return "Fuzz test: random values with imm8=0x10"
    default: return "Fuzz test: random values"
    }
}

// Parse EC2 test results
func parseEC2Results(_ filePath: String) -> [(num: Int, a: [String], b: [String], imm8: String, result: [String])] {
    guard let content = try? String(contentsOfFile: filePath, encoding: .utf8) else {
        print("Error: Could not read file: \(filePath)")
        exit(1)
    }
    
    var tests: [(num: Int, a: [String], b: [String], imm8: String, result: [String])] = []
    
    // Pattern: TEST_(\d+): \{([^}]+)\}, \{([^}]+)\}, 0x([0-9a-fA-F]+) -> \[([^\]]+)\]
    let pattern = #"TEST_(\d+):\s*\{([^}]+)\},\s*\{([^}]+)\},\s*0x([0-9a-fA-F]+)\s*->\s*\[([^\]]+)\]"#
    
    let regex = try! NSRegularExpression(pattern: pattern, options: [])
    let nsString = content as NSString
    let matches = regex.matches(in: content, options: [], range: NSRange(location: 0, length: nsString.length))
    
    for match in matches {
        guard match.numberOfRanges == 6 else { continue }
        
        let testNumStr = nsString.substring(with: match.range(at: 1))
        let aStr = nsString.substring(with: match.range(at: 2))
        let bStr = nsString.substring(with: match.range(at: 3))
        let imm8 = nsString.substring(with: match.range(at: 4))
        let resultStr = nsString.substring(with: match.range(at: 5))
        
        guard let testNum = Int(testNumStr) else { continue }
        
        let aValues = aStr.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let bValues = bStr.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let resultValues = resultStr.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        
        tests.append((num: testNum, a: aValues, b: bValues, imm8: imm8, result: resultValues))
    }
    
    return tests.sorted { $0.num < $1.num }
}

// Generate TEST_CONSTEXPR code
func generateConstexprTests(_ tests: [(num: Int, a: [String], b: [String], imm8: String, result: [String])]) -> String {
    var output: [String] = []
    
    output.append("")
    output.append("// EC2-verified runtime test cases for _mm512_clmulepi64_epi128")
    output.append("// These values were verified on EC2 c7i.2xlarge instance with real AVX-512 hardware")
    output.append("// Total: \(tests.count) test cases (TEST_0 through TEST_\(tests.last?.num ?? 0))")
    
    for test in tests {
        // Format input vectors
        let aVec = test.a.map { formatValue($0) }.joined(separator: ", ")
        let bVec = test.b.map { formatValue($0) }.joined(separator: ", ")
        let resultVec = test.result.map { formatHexResult($0) }.joined(separator: ", ")
        
        // Add description for first few tests or every 100 tests
        if test.num <= 8 {
            let desc = getDescription(test.num)
            output.append("// TEST_\(test.num): \(desc)")
        } else if test.num % 100 == 0 {
            output.append("// TEST_\(test.num): Fuzz test with imm8=0x\(test.imm8)")
        }
        
        // Generate TEST_CONSTEXPR line
        let testLine = "TEST_CONSTEXPR(match_m512i(_mm512_clmulepi64_epi128(((__m512i){\(aVec)}), ((__m512i){\(bVec)}), 0x\(test.imm8)), \(resultVec)));"
        output.append(testLine)
    }
    
    return output.joined(separator: "\n")
}

// Main execution
func main() {
    let args = CommandLine.arguments
    
    if args.count < 2 {
        print("Usage: \(args[0]) <ec2_test_results.txt> [output_file]")
        print("")
        print("Example:")
        print("  \(args[0]) ~/Downloads/ec2_test_results.txt vpclmulqdq_ec2_tests.txt")
        exit(1)
    }
    
    let inputFile = args[1]
    let outputFile = args.count > 2 ? args[2] : "vpclmulqdq_ec2_tests.txt"
    
    print("Reading EC2 test results from: \(inputFile)")
    let tests = parseEC2Results(inputFile)
    print("Parsed \(tests.count) test cases")
    
    print("Generating TEST_CONSTEXPR format...")
    let output = generateConstexprTests(tests)
    
    print("Writing to: \(outputFile)")
    do {
        try output.write(toFile: outputFile, atomically: true, encoding: .utf8)
        print("✅ Successfully generated \(outputFile)")
        print("   Total test cases: \(tests.count)")
    } catch {
        print("Error writing file: \(error)")
        exit(1)
    }
}

main()
