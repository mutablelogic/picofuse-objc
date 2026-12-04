// On a board, Arm's personality routine for the unwind tables clang gives every
// function. Nothing unwinds, as the runtime has no exceptions, so it fails if it's
// ever called, and libgcc's unwinder, with its code in RAM, isn't linked for it.
#if defined(SYSTEM_NAME_PICO)
#define URC_FAILURE 9 // _Unwind_Reason_Code's _URC_FAILURE

int __aeabi_unwind_cpp_pr0(int state, void *ucbp, void *context) {
  (void)state;
  (void)ucbp;
  (void)context;
  return URC_FAILURE;
}
#endif
