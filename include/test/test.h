/**
 * @file test/test.h
 * @brief Macros for Objective-C tests.
 */
#pragma once
#include <picofuse/sys.h>
#include <runtime/gcc/objc.h>
#include <string.h>

/**
 * @def test_assert(condition)
 * @brief Asserts that a condition is true, panicking if it is not. Always
 * checked, regardless of NDEBUG. The condition can have commas in it, which aren't
 * otherwise allowed within brackets.
 */
#define test_assert(...)                                                       \
  do {                                                                         \
    if (!(__VA_ARGS__)) {                                                      \
      sys_panicf("[TEST] FAIL: %s, file %s, line %d", #__VA_ARGS__, __FILE__,  \
                 __LINE__);                                                    \
    }                                                                          \
  } while (0)

/**
 * @def test_assert_strequal(actual, expected)
 * @brief Asserts that two null-terminated strings are equal.
 */
#define test_assert_strequal(actual, expected)                                 \
  do {                                                                         \
    const char *_test_actual = (actual);                                       \
    const char *_test_expected = (expected);                                   \
    if (_test_actual == NULL || strcmp(_test_actual, _test_expected) != 0) {   \
      sys_panicf("[TEST] FAIL: expected \"%s\" but got \"%s\", file %s, "      \
                 "line %d",                                                    \
                 _test_expected, _test_actual, __FILE__, __LINE__);            \
    }                                                                          \
  } while (0)

/**
 * @def TEST_STDIO
 * @brief The standard I/O a test's output goes to: RTT, which a debug probe
 * reads, or USB with TEST_STDIO_USB defined, as it is when a board's tests are
 * run with picotool (see test/CMakeLists.txt).
 * @def TEST_FEATURE_STDIO
 * @brief The same, as an NXApplicationFeatures flag, for a test which starts
 * with NXApplicationMain().
 */
#ifdef TEST_STDIO_USB
#define TEST_STDIO sys_stdio_usb
#define TEST_FEATURE_STDIO NXApplicationFeatureStdioUSB
#else
#define TEST_STDIO sys_stdio_rtt
#define TEST_FEATURE_STDIO NXApplicationFeatureStdioRTT
#endif

/**
 * @brief Waits, over USB on a board, up to 10s for the runner to open the port,
 * as what's written before then is dropped; and otherwise returns at once. Call
 * it once standard I/O has started.
 */
#if defined(SYSTEM_NAME_PICO) && defined(TEST_STDIO_USB)
bool tud_cdc_n_connected(uint8_t itf); // TinyUSB's, which USB standard I/O links
static inline void test_stdio_wait(void) {
  for (int ms = 0; ms < 10000 && !tud_cdc_n_connected(0); ms += 10) {
    sys_sleep_ms(10);
  }
}
#else
static inline void test_stdio_wait(void) {}
#endif

/**
 * @def test_main(arena_size)
 * @brief Declares a test's entry point in place of main(), with the same
 * markers around the test body as picofuse's own tests.
 * @param arena_size Forwarded to sys_init().
 */
#define test_main(arena_size)                                                  \
  static void _test_main(void);                                                \
  int main(int argc, char *argv[]) {                                           \
    sys_init(argc, argv, (arena_size), TEST_STDIO);                            \
    test_stdio_wait();                                                         \
    sys_printf("[TEST] [INIT] %s\n", sys_env_name());                          \
    _test_main();                                                              \
    sys_printf("[TEST] [EXIT] %s\n", sys_env_name());                          \
    sys_exit();                                                                \
    return 0;                                                                  \
  }                                                                            \
  static void _test_main(void)
