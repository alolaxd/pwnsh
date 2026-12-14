//
//  clearsword_api.h
//  Public API for ClearSword kernel exploit + sandbox escape.
//

#ifndef clearsword_api_h
#define clearsword_api_h

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Set log callback for ClearSword exploit messages.
void cs_set_log_callback(void (*callback)(const char *message));

// Run the ClearSword kernel exploit. Returns 0 on success.
int clearsword_run(void);

// Initialize compatibility globals after exploit succeeds.
void ds_compat_init(void);

// Check if kernel r/w is ready.
bool ds_is_ready(void);

// Get kernel base address.
uint64_t ds_get_kernel_base(void);

// Find our own proc struct in kernel memory.
uint64_t ds_get_our_proc(void);

// Escape the sandbox. Returns 0 on success.
int sbx_escape(uint64_t self_proc);

// Set log callback for sandbox escape messages.
void sbx_setlogcallback(void (*callback)(const char *message));

#ifdef __cplusplus
}
#endif

#endif /* clearsword_api_h */
