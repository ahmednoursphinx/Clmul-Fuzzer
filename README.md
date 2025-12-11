# PCLMULQDQ / VPCLMULQDQ Constexpr Test Generation Workflow

This guide explains the complete workflow for generating runtime test values, converting them to constexpr format, and verifying them using llvm-lit.

## Overview

The workflow consists of 4 main steps:
1. **Generate** test cases using the Swift generator script
2. **Execute** the generated code on hardware with AVX-512 support and save results
3. **Convert** runtime values to constexpr format
4. **Append** to test file and verify with llvm-lit

---

## Prerequisites

- **Swift** (for running generator and converter scripts)
- **C++ Compiler** with AVX-512 support (Clang or GCC)
- **Machine** with AVX-512 VPCLMULQDQ support, or Intel SDE for emulation
- **LLVM Project** built with llvm-lit

### Hardware Requirements

For **256-bit PCLMULQDQ**: Any modern x86-64 CPU with PCLMULQDQ support
For **512-bit VPCLMULQDQ**: Machine with AVX-512 VPCLMULQDQ support, or Intel SDE for emulation

---

## Step 1: Generate Test Cases

The generator script can create tests for both 256-bit and 512-bit operations.

### For 512-bit VPCLMULQDQ Tests

```bash
cd /path/to/Clmul\ Fuzzer

# Generate 512-bit test file
swift generate_pclmul_fuzz_tests.swift --512 > test_output_512_runtime.cpp
```

### For 256-bit PCLMULQDQ Tests

```bash
# Generate 256-bit test file (default, no flag needed)
swift generate_pclmul_fuzz_tests.swift > test_output_256_runtime.cpp
```

---

## Step 2: Execute and Save Runtime Results

Compile and run the generated test file on a machine with AVX-512 support , then save the output.

### On a Machine with AVX-512 Support

```bash
# Install dependencies (if needed)
# Ubuntu/Debian:
sudo apt update
sudo apt install -y build-essential clang g++

# Compile
clang++ -mavx512f -mvpclmulqdq -mevex512 -std=c++11 \
  test_output_512_runtime.cpp -o test_512

# Run and save results
./test_512 > runtime_results.txt
```

```bash
# Download Intel SDE from: https://www.intel.com/content/www/us/en/developer/articles/tool/software-development-emulator.html

# Compile
clang++ -mavx512f -mvpclmulqdq -mevex512 -std=c++11 \
  test_output_512_runtime.cpp -o test_512

# Run with SDE
/path/to/sde -- ./test_512 > runtime_results.txt
```

### Expected Output Format

The output file should contain lines like:
```
TEST_0: {0ULL, 0ULL, ...}, {0ULL, 0ULL, ...}, 0x00 -> [0x0000000000000000, ...]
TEST_1: {18446744073709551615ULL, ...}, {18446744073709551615ULL, ...}, 0x00 -> [0x5555555555555555, ...]
...
All 9 tests executed successfully!
```

---

## Step 3: Convert Runtime Values to Constexpr Format

Use the conversion script to transform runtime results into `TEST_CONSTEXPR` format.

The converter script takes two arguments:
- **Input file:** Runtime test results (e.g., `runtime_results.txt`)
- **Output file:** Converted constexpr format (e.g., `vpclmulqdq_tests.txt`)

### For 512-bit VPCLMULQDQ

```bash
swift convert_runtime_values_to_constexpr.swift \
  runtime_results.txt \
  vpclmulqdq_tests.txt
```

### For 256-bit PCLMULQDQ

```bash
swift convert_runtime_values_to_constexpr.swift \
  runtime_results_256.txt \
  pclmul_tests.txt
```

---

## Step 4: Append to Test File and Verify

### For 512-bit VPCLMULQDQ

1. **Append to `vpclmulqdq-builtins.c`:**
   ```bash
   cd /path/to/llvm-project/clang/test/CodeGen/X86
   
   # Find the insertion point (before #endif in #ifdef __AVX512F__ block)
   # Append the generated tests
   

2. **Verify with llvm-lit:**
   ```bash
   cd /path/to/llvm-project/build
   ./bin/llvm-lit -v ../clang/test/CodeGen/X86/vpclmulqdq-builtins.c
   ```

### For 256-bit PCLMULQDQ

1. **Append to `pclmul-builtins.c`:**
   ```bash
   cd /path/to/llvm-project/clang/test/CodeGen/X86
   
   # Append the generated tests (before the end of the file)
   

2. **Verify with llvm-lit:**
   ```bash
   cd /path/to/llvm-project/build
   ./bin/llvm-lit -v ../clang/test/CodeGen/X86/pclmul-builtins.c
   ```

---

## Complete Workflow Example (512-bit)

Here's a complete example from start to finish:

```bash
# Step 1: Generate test cases
cd /path/to/Clmul\ Fuzzer
swift generate_pclmul_fuzz_tests.swift --512 > test_output_512_runtime.cpp

# Step 2: Compile and run on a machine with AVX-512 support
clang++ -mavx512f -mvpclmulqdq -mevex512 -std=c++11 \
  test_output_512_runtime.cpp -o test_512
./test_512 > runtime_results.txt

# Step 3: Convert to constexpr format
swift convert_runtime_values_to_constexpr.swift \
  runtime_results.txt \
  vpclmulqdq_tests.txt

# Step 4: Append to test file
cd /path/to/llvm-project/clang/test/CodeGen/X86
# Open vpclmulqdq-builtins.c and find the insertion point (before #endif)
# Or use: tail -n +6 vpclmulqdq_tests.txt >> vpclmulqdq-builtins.c

# Step 5: Verify
cd /path/to/llvm-project/build
./bin/llvm-lit -v ../clang/test/CodeGen/X86/vpclmulqdq-builtins.c
```

---

## Complete Workflow Example (256-bit)

```bash
# Step 1: Generate test cases
cd /path/to/Clmul\ Fuzzer
swift generate_pclmul_fuzz_tests.swift > test_output_256_runtime.cpp

# Step 2: Compile and run (works on most modern CPUs)
clang++ -mpclmulqdq -mavx2 -std=c++11 \
  test_output_256_runtime.cpp -o test_256
./test_256 > runtime_results_256.txt

# Step 3: Convert to constexpr format
swift convert_runtime_values_to_constexpr.swift \
  runtime_results_256.txt \
  pclmul_tests.txt

# Step 4: Append to test file
cd /path/to/llvm-project/clang/test/CodeGen/X86
# Append to pclmul-builtins.c (find appropriate location)

# Step 5: Verify
cd /path/to/llvm-project/build
./bin/llvm-lit -v ../clang/test/CodeGen/X86/pclmul-builtins.c
```

---


### Generator Script Options

```bash
# 512-bit tests
swift generate_pclmul_fuzz_tests.swift --512 > output.cpp

# 256-bit tests (default)
swift generate_pclmul_fuzz_tests.swift > output.cpp
```

### Converter Script Usage

```bash
swift convert_runtime_values_to_constexpr.swift <input.txt> [output.txt]
```

### Compilation Flags

**512-bit VPCLMULQDQ:**
```bash
clang++ -mavx512f -mvpclmulqdq -mevex512 -std=c++11 test.cpp -o test
```

**256-bit PCLMULQDQ:**
```bash
clang++ -mpclmulqdq -mavx2 -std=c++11 test.cpp -o test
```

### Verification

```bash
cd /path/to/llvm-project/build
./bin/llvm-lit -v ../clang/test/CodeGen/X86/<test-file>.c
```

## File Structure

```
Clmul Fuzzer/
├── generate_pclmul_fuzz_tests.swift            # Generator script (256/512-bit)
├── convert_runtime_values_to_constexpr.swift    # Converter script
├── test_output_512_runtime.cpp                 # Generated 512-bit test code
├── test_output_256_runtime.cpp                 # Generated 256-bit test code
├── runtime_results.txt                         # Runtime results
├── vpclmulqdq_tests.txt                        # Converted constexpr tests (512-bit)
├── pclmul_tests.txt                            # Converted constexpr tests (256-bit)
└── vpclmulqdq_test_report.xlsx                 # Excel report (optional)
```

---


