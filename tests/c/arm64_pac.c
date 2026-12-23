/* arm64_pac.c: the ARMv8.3 pointer-auth instructions Dynarmic cannot decode are emulated by Scion
 * (RETAA/RETAB, BRAA/BLRAA, LDRAA/LDRAB, PACGA). No signature is ever created on this path (Scion's PAC
 * is a no-op), so each one must do the underlying operation on the raw pointer. Prints ARM64_PAC OK. */
#include <stdint.h>
#include <stdio.h>

static int fails;
#define CHECK(c) do { if (!(c)) { printf("FAIL line %d: %s\n", __LINE__, #c); fails++; } } while (0)

#ifdef __aarch64__
static volatile int hit;
static void target(void) { hit = 1; }
static uint64_t seen_lr;
static void lr_target(void) { __asm__ volatile("mov %0, x30" : "=r"(seen_lr)); }
#endif

int main(void) {
#ifdef __aarch64__
    void (*t)(void) = target;

    /* BRAA: branch to the raw target (x30 set to the continuation, so the callee can return) */
    hit = 0;
    __asm__ volatile("adr x30, 1f\n braaz %0\n 1:" :: "r"(t) : "x30", "memory");
    CHECK(hit == 1);

    /* BLRAA: branch with link (LR written by the instruction, read inside the callee) */
    hit = 0; seen_lr = 0;
    __asm__ volatile("blraaz %0" :: "r"((void (*)(void))lr_target) : "x30", "memory");
    CHECK(hit == 0 && seen_lr != 0); /* lr_target does not set hit: only the link is checked */

    /* RETAA / RETAB: return through x30 */
    int ret = 0;
    __asm__ volatile("adr x30, 1f\n retaa\n mov %w0, #0\n b 2f\n 1: mov %w0, #1\n 2:" : "=r"(ret) :: "x30");
    CHECK(ret == 1);
    ret = 0;
    __asm__ volatile("adr x30, 1f\n retab\n mov %w0, #0\n b 2f\n 1: mov %w0, #1\n 2:" : "=r"(ret) :: "x30");
    CHECK(ret == 1);

    /* LDRAA/LDRAB: load with the signed offset, scaled by 8 */
    uint64_t arr[3] = { 0x1111, 0x2222, 0x3333 };
    uint64_t v = 0;
    __asm__ volatile("ldraa %0, [%1, #8]" : "=r"(v) : "r"(arr) : "memory");
    CHECK(v == 0x2222);
    v = 0;
    __asm__ volatile("ldrab %0, [%1, #-8]" : "=r"(v) : "r"(arr + 1) : "memory");
    CHECK(v == 0x1111);
    /* pre-index writeback: the base becomes the effective address */
    uint64_t base = (uint64_t)arr; v = 0;
    __asm__ volatile("ldraa %0, [%1, #16]!" : "=r"(v), "+r"(base) : : "memory");
    CHECK(v == 0x3333 && base == (uint64_t)arr + 16);

    /* PACGA: Xd is written and deterministic (Scion's emulation is not a hardware signature) */
    uint64_t p1 = 0x12345678, p2 = 0, p3 = 0;
    __asm__ volatile("pacga %0, %1, %2" : "=r"(p2) : "r"(p1), "r"(0UL));
    __asm__ volatile("pacga %0, %1, %2" : "=r"(p3) : "r"(p1), "r"(0UL));
    CHECK(p2 == p3);
#endif
    printf(fails ? "ARM64_PAC FAIL\n" : "ARM64_PAC OK\n");
    return fails;
}
