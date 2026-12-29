/* Written by `oschema meta`. Do not edit. It has dd464c350b8328abfed286659442ceb864accf497bd7f3e3d001a368d45ac406. */
#include <stdint.h>

#ifdef __APPLE__
#define SYM(x) "_" x
#define LOCAL(x) "L" x
#define BEGIN ".section __TEXT,__const\n"
#define END "\n.text\n"
#else
#define SYM(x) x
#define LOCAL(x) ".L" x
#define BEGIN ".pushsection .rodata\n"
#define END "\n.popsection\n"
#endif
/* The length is worked out here: the linker of a Mac may move what has a name. */
#define CARRY(name, file) \
    __asm__(BEGIN ".balign 16\n" SYM(name) ":\n.incbin \"" file "\"\n" LOCAL(name "_end") ":\n" \
            ".balign 8\n" SYM(name "_len") ":\n.quad " LOCAL(name "_end") " - " SYM(name) "\n" END)
CARRY("hero_carried_files", "carried_files.bin");
CARRY("hero_carried_api", "carried_api.bin");
extern const uint8_t hero_carried_files[] __attribute__((visibility("hidden")));
extern const uint64_t hero_carried_files_len __attribute__((visibility("hidden")));
extern const uint8_t hero_carried_api[] __attribute__((visibility("hidden")));
extern const uint64_t hero_carried_api_len __attribute__((visibility("hidden")));

uint64_t hero_carried_size(uint32_t api) { return api ? hero_carried_api_len : hero_carried_files_len; }

/* `len` is the size from above. */
void hero_carried_copy(uint32_t api, uint8_t *out, uint64_t len) {
    __builtin_memcpy(out, api ? hero_carried_api : hero_carried_files, len);
}