//
//  ds_compat.h
//  Adapter mapping lara's ds_* API to ClearSword's KRW primitives.
//

#ifndef ds_compat_h
#define ds_compat_h

#include "common.h"
#include "krw.h"
#include "kmem.h"

#include <stdbool.h>
#include <stdint.h>
#include <unistd.h>

#ifdef __cplusplus
extern "C" {
#endif

extern uint64_t VM_MIN_KERNEL_ADDRESS;
extern uint64_t t1sz_boot;
extern uint64_t pac_mask;

uint64_t ds_kread64(uint64_t addr);
void ds_kwrite64(uint64_t addr, uint64_t val);
void ds_kread(uint64_t addr, void *buf, uint64_t len);
void ds_kwrite(uint64_t addr, void *buf, uint64_t len);
void ds_kwritezoneelement(uint64_t dst, void *src, uint64_t len);
bool ds_isvalid(uint64_t addr);
bool ds_is_ready(void);
uint64_t ds_get_our_proc(void);
uint64_t ds_get_kernel_base(void);
uint64_t ds_get_kernel_slide(void);

uint64_t ourproc(void);
uint64_t procbyname(const char *procname);
uint64_t procbypid(pid_t targetpid);
bool islcruntime(void);

void ds_compat_init(void);
void cs_set_log_callback(void (*callback)(const char *message));

#ifdef __cplusplus
}
#endif

#endif /* ds_compat_h */
