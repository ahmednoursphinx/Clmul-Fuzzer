#!/usr/bin/env swift
/**
 * Generate fuzz test cases for PCLMULQDQ (256-bit) and VPCLMULQDQ (512-bit).
 * Creates runtime test files that execute and print results
 */

import Foundation

// MARK: - Random Value Generation

func randomUInt64(seed: Int) -> UInt64 {
    srand48(seed)
    let high = UInt64(drand48() * Double(UInt32.max)) << 32
    let low = UInt64(drand48() * Double(UInt32.max))
    return high | low
}

// MARK: - Test Case Generation

struct TestCase256 {
    let a: [UInt64]
    let b: [UInt64]
    let imm8: UInt8
    let description: String
}

struct TestCase512 {
    let a: [UInt64]
    let b: [UInt64]
    let imm8: UInt8
    let description: String
}

func generateEdgeCaseTests256() -> [TestCase256] {
    var tests: [TestCase256] = []
    
    tests.append(TestCase256(a: [0x0, 0x0, 0x0, 0x0], b: [0x0, 0x0, 0x0, 0x0], imm8: 0x00, description: "Edge case 1: all zeros"))
    tests.append(TestCase256(a: [0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0], b: [0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0], imm8: 0x00, description: "Edge case 2: all ones * all ones"))
    tests.append(TestCase256(a: [0x8000000000000000, 0x0, 0x8000000000000000, 0x0], b: [0x8000000000000000, 0x0, 0x8000000000000000, 0x0], imm8: 0x00, description: "Edge case 3: high bit * high bit"))
    
    for i in 0..<4 {
        let val: UInt64 = 1 << (i * 16)
        tests.append(TestCase256(a: [val, 0x0, val, 0x0], b: [val, 0x0, val, 0x0], imm8: 0x00, description: "Edge case \(i+4): 2^\(i*16) * 2^\(i*16)"))
    }
    
    return tests
}

func generateEdgeCaseTests512() -> [TestCase512] {
    var tests: [TestCase512] = []
    
    tests.append(TestCase512(a: [0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0], b: [0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0, 0x0], imm8: 0x00, description: "Edge case 1: all zeros"))
    tests.append(TestCase512(a: [0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0], b: [0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0, 0xFFFFFFFFFFFFFFFF, 0x0], imm8: 0x00, description: "Edge case 2: all ones * all ones"))
    tests.append(TestCase512(a: [0x8000000000000000, 0x0, 0x8000000000000000, 0x0, 0x8000000000000000, 0x0, 0x8000000000000000, 0x0], b: [0x8000000000000000, 0x0, 0x8000000000000000, 0x0, 0x8000000000000000, 0x0, 0x8000000000000000, 0x0], imm8: 0x00, description: "Edge case 3: high bit * high bit"))
    
    for i in 0..<4 {
        let val: UInt64 = 1 << (i * 16)
        tests.append(TestCase512(a: [val, 0x0, val, 0x0, val, 0x0, val, 0x0], b: [val, 0x0, val, 0x0, val, 0x0, val, 0x0], imm8: 0x00, description: "Edge case \(i+4): 2^\(i*16) * 2^\(i*16)"))
    }
    
    return tests
}

func generateTestCase256(seed: Int) -> TestCase256 {
    let a = (0..<4).map { randomUInt64(seed: seed * 10 + $0) }
    let b = (0..<4).map { randomUInt64(seed: seed * 10 + $0 + 4) }
    let imm8Values: [UInt8] = [0x00, 0x01, 0x10, 0x11]
    srand48(seed * 10 + 8)
    let imm8Index = Int(drand48() * 4)
    let imm8 = imm8Values[imm8Index]
    
    return TestCase256(a: a, b: b, imm8: imm8, description: "Fuzz test \(seed): imm8=0x\(String(format: "%02x", imm8))")
}

func generateTestCase512(seed: Int) -> TestCase512 {
    let a = (0..<8).map { randomUInt64(seed: seed * 20 + $0) }
    let b = (0..<8).map { randomUInt64(seed: seed * 20 + $0 + 8) }
    let imm8Values: [UInt8] = [0x00, 0x01, 0x10, 0x11]
    srand48(seed * 20 + 16)
    let imm8Index = Int(drand48() * 4)
    let imm8 = imm8Values[imm8Index]
    
    return TestCase512(a: a, b: b, imm8: imm8, description: "Fuzz test \(seed): imm8=0x\(String(format: "%02x", imm8))")
}

func formatVector256(_ vec: [UInt64]) -> String {
    return vec.map { "\($0)ULL" }.joined(separator: ", ")
}

func formatVector512(_ vec: [UInt64]) -> String {
    return vec.map { "\($0)ULL" }.joined(separator: ", ")
}

func generateRuntimeTest256(_ test: TestCase256, testNum: Int) -> String {
    let aStr = formatVector256(test.a)
    let bStr = formatVector256(test.b)
    let imm8Hex = String(format: "%02x", test.imm8)
    
    let lines = [
        "  // \(test.description)",
        "  {",
        "    __v4du a_u = {\(aStr)};",
        "    __v4du b_u = {\(bStr)};",
        "    __m256i a = (__m256i)a_u;",
        "    __m256i b = (__m256i)b_u;",
        "    ",
        "    __m128i a_lo = _mm256_castsi256_si128(a);",
        "    __m128i b_lo = _mm256_castsi256_si128(b);",
        "    __m128i r_lo = _mm_clmulepi64_si128(a_lo, b_lo, 0x\(imm8Hex));",
        "    __m128i a_hi = _mm256_extracti128_si256(a, 1);",
        "    __m128i b_hi = _mm256_extracti128_si256(b, 1);",
        "    __m128i r_hi = _mm_clmulepi64_si128(a_hi, b_hi, 0x\(imm8Hex));",
        "    __m256i result = _mm256_set_m128i(r_hi, r_lo);",
        "    ",
        "    __v4du v = (__v4du)result;",
        "    printf(\"TEST_\(testNum): {\(aStr)}, {\(bStr)}, 0x\(imm8Hex) -> [0x%016llx, 0x%016llx, 0x%016llx, 0x%016llx]\\n\", v[0], v[1], v[2], v[3]);",
        "  }",
        ""
    ]
    return lines.joined(separator: "\n")
}

func generateRuntimeTest512(_ test: TestCase512, testNum: Int) -> String {
    let aStr = formatVector512(test.a)
    let bStr = formatVector512(test.b)
    let imm8Hex = String(format: "%02x", test.imm8)
    
    let lines = [
        "  // \(test.description)",
        "  {",
        "    __v8du a_u = {\(aStr)};",
        "    __v8du b_u = {\(bStr)};",
        "    __m512i a = (__m512i)a_u;",
        "    __m512i b = (__m512i)b_u;",
        "    ",
        "    __m512i result = _mm512_clmulepi64_epi128(a, b, 0x\(imm8Hex));",
        "    ",
        "    __v8du v = (__v8du)result;",
        "    printf(\"TEST_\(testNum): {\(aStr)}, {\(bStr)}, 0x\(imm8Hex) -> [0x%016llx, 0x%016llx, 0x%016llx, 0x%016llx, 0x%016llx, 0x%016llx, 0x%016llx, 0x%016llx]\\n\", v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7]);",
        "  }",
        ""
    ]
    return lines.joined(separator: "\n")
}

func main() {
    let args = CommandLine.arguments
    
    if args.count < 2 {
        print("Usage: generate_pclmul_fuzz_tests.swift <num_tests> [output_file_prefix] [--512]")
        print("  <num_tests>           Number of random tests to generate")
        print("  [output_file_prefix]  Output file prefix (default: test_output)")
        print("  [--512]               Generate 512-bit VPCLMULQDQ tests instead of 256-bit")
        exit(1)
    }
    
    guard let numTests = Int(args[1]) else {
        print("Error: num_tests must be an integer")
        exit(1)
    }
    
    let outputPrefix = args.count > 2 && !args[2].starts(with: "--") ? args[2] : "test_output"
    let use512 = args.contains("--512")
    
    if use512 {
        // Generate 512-bit tests
        let edgeCases512 = generateEdgeCaseTests512()
        var randomTests512: [TestCase512] = []
        for i in 0..<numTests {
            randomTests512.append(generateTestCase512(seed: i))
        }
        let allTests = edgeCases512 + randomTests512
        
        // Generate runtime test file
        var runtimeLines: [String] = [
            "// Runtime test file - executes and prints results (512-bit VPCLMULQDQ)",
            "// Compile with Clang: clang++ -x c++ -target x86_64-unknown-linux-gnu -mvpclmulqdq -mavx512f -mevex512 -std=c++11 \(outputPrefix)_512_runtime.cpp -o \(outputPrefix)_512_runtime",
            "// Compile with GCC:   g++ -x c++ -mvpclmulqdq -mavx512f -mevex512 -std=c++11 \(outputPrefix)_512_runtime.cpp -o \(outputPrefix)_512_runtime",
            "",
            "#include <immintrin.h>",
            "#include <stdio.h>",
            "",
            "int main() {",
            ""
        ]
        
        for (idx, test) in allTests.enumerated() {
            runtimeLines.append(generateRuntimeTest512(test, testNum: idx))
        }
        
        runtimeLines.append("  printf(\"All \(allTests.count) tests executed successfully!\\n\");")
        runtimeLines.append("  return 0;")
        runtimeLines.append("}")
        
        // Write runtime file
        let runtimeFile = "\(outputPrefix)_512_runtime.cpp"
        do {
            try runtimeLines.joined(separator: "\n").write(toFile: runtimeFile, atomically: true, encoding: .utf8)
            print("Generated 512-bit runtime test file: \(runtimeFile)")
            print("Total: \(allTests.count) test cases (\(edgeCases512.count) edge cases + \(numTests) random)")
            print("")
            print("Compile with:")
            print("  clang++ -x c++ -target x86_64-unknown-linux-gnu -mvpclmulqdq -mavx512f -mevex512 -std=c++11 \(runtimeFile) -o \(outputPrefix)_512_runtime")
            print("  OR")
            print("  g++ -x c++ -mvpclmulqdq -mavx512f -mevex512 -std=c++11 \(runtimeFile) -o \(outputPrefix)_512_runtime")
        } catch {
            print("Error: \(error)")
            exit(1)
        }
    } else {
        // Generate 256-bit tests
        let edgeCases256 = generateEdgeCaseTests256()
        var randomTests256: [TestCase256] = []
        for i in 0..<numTests {
            randomTests256.append(generateTestCase256(seed: i))
        }
        let allTests = edgeCases256 + randomTests256
        
        // Generate runtime test file
        var runtimeLines: [String] = [
            "// Runtime test file - executes and prints results (256-bit PCLMULQDQ)",
            "// Compile with Clang: clang++ -x c++ -target x86_64-unknown-linux-gnu -mpclmulqdq -mavx2 -std=c++11 \(outputPrefix)_runtime.cpp -o \(outputPrefix)_runtime",
            "// Compile with GCC:   g++ -x c++ -mpclmulqdq -mavx2 -std=c++11 \(outputPrefix)_runtime.cpp -o \(outputPrefix)_runtime",
            "",
            "#include <immintrin.h>",
            "#include <stdio.h>",
            "",
            "int main() {",
            ""
        ]
        
        for (idx, test) in allTests.enumerated() {
            runtimeLines.append(generateRuntimeTest256(test, testNum: idx))
        }
        
        runtimeLines.append("  printf(\"All \(allTests.count) tests executed successfully!\\n\");")
        runtimeLines.append("  return 0;")
        runtimeLines.append("}")
        
        // Write runtime file
        let runtimeFile = "\(outputPrefix)_runtime.cpp"
        do {
            try runtimeLines.joined(separator: "\n").write(toFile: runtimeFile, atomically: true, encoding: .utf8)
            print("Generated 256-bit runtime test file: \(runtimeFile)")
            print("Total: \(allTests.count) test cases (\(edgeCases256.count) edge cases + \(numTests) random)")
            print("")
            print("Compile with:")
            print("  clang++ -x c++ -target x86_64-unknown-linux-gnu -mpclmulqdq -mavx2 -std=c++11 \(runtimeFile) -o \(outputPrefix)_runtime")
            print("  OR")
            print("  g++ -x c++ -mpclmulqdq -mavx2 -std=c++11 \(runtimeFile) -o \(outputPrefix)_runtime")
        } catch {
            print("Error: \(error)")
            exit(1)
        }
    }
}

main()
