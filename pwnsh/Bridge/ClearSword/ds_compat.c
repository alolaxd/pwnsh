//
//  ds_compat.c
//  Implements lara-compatible utility functions using ClearSword's KRW.
//

#include "ds_compat.h"
#include <sys/sysctl.h>
#include <string.h>
#include <stdio.h>

uint64_t VM_MIN_KERNEL_ADDRESS = 0;
uint64_t t1sz_boot = 0;
uint64_t pac_mask = 0;

static void (*g_cs_log_callback)(const char *) = NULL;

void cs_set_log_callback(void (*callback)(const char *)) {
    g_cs_log_callback = callback;
}

void cs_log_message(const char *msg) {
    if (g_cs_log_callback) g_cs_log_callback(msg);
    fprintf(stderr, "%s\n", msg);
}

uint64_t ds_kread64(uint64_t addr) { return early_kread64(addr); }
void ds_kwrite64(uint64_t addr, uint64_t val) { early_kwrite64(addr, val); }
void ds_kread(uint64_t addr, void *buf, uint64_t len) { kread_length(addr, buf, len); }
void ds_kwrite(uint64_t addr, void *buf, uint64_t len) { kwrite_length(addr, buf, len); }
void ds_kwritezoneelement(uint64_t dst, void *src, uint64_t len) { kwrite_zone_element(dst, src, len); }
bool ds_isvalid(uint64_t addr) { return addr >= VM_MIN_KERNEL_ADDRESS; }
bool ds_is_ready(void) { return g_ctx.kernel_base != 0; }
uint64_t ds_get_our_proc(void) { return find_self_proc(); }
uint64_t ds_get_kernel_base(void) { return g_ctx.kernel_base; }
uint64_t ds_get_kernel_slide(void) { return g_ctx.kernel_slide; }

void ds_compat_init(void) {
    uint64_t kb = g_ctx.kernel_base;
    if (!kb) return;

    // arm64e iOS: T1SZ=25 gives 39-bit VA, standard kernel min address
    t1sz_boot = 25;
    pac_mask = 0xFFFFFF8000000000ULL;
    VM_MIN_KERNEL_ADDRESS = 0xFFFFFE0000000000ULL;

    // sanity: if kernel_base is below our guess, adjust
    if (kb < VM_MIN_KERNEL_ADDRESS) {
        VM_MIN_KERNEL_ADDRESS = kb & 0xFFFFFFC000000000ULL;
    }
}

uint64_t ourproc(void) {
    return find_self_proc();
}

// walk allproc list to find process by name
// ClearSword doesn't expose allproc, so we walk from our own proc
uint64_t procbyname(const char *procname) {
    if (!procname || !ds_is_ready()) return 0;

    uint64_t self = find_self_proc();
    if (!self) return 0;

    // proc->p_list.le_next at offset 0x0 (standard XNU layout)
    uint64_t proc = self;
    for (int i = 0; i < 4096 && proc; i++) {
        // read comm string at OFF_PROC_COMM (0x56c on iOS 17+)
        char comm[17] = {0};
        kread_length(proc + 0x56c, comm, 16);
        if (strncmp(comm, procname, 16) == 0) {
            return proc;
        }
        uint64_t next = early_kread64(proc);
        if (!next || next == proc) break;
        proc = next;
    }
    return 0;
}

uint64_t procbypid(pid_t targetpid) {
    if (!ds_is_ready()) return 0;

    uint64_t self = find_self_proc();
    if (!self) return 0;

    // pid at proc+0x68 (standard for iOS 17+)
    uint64_t proc = self;
    for (int i = 0; i < 4096 && proc; i++) {
        uint32_t pid = (uint32_t)early_kread64(proc + 0x68);
        if (pid == (uint32_t)targetpid) return proc;
        uint64_t next = early_kread64(proc);
        if (!next || next == proc) break;
        proc = next;
    }
    return 0;
}

bool islcruntime(void) {
    return false;
}
